--[[
	Addon: Callboard
	File: UI/Alerts.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: Shows a toast when someone who fits turns up. Watches the picks of every
	category.
]]

local _, ns = ...
local L = ns.L

local Alerts = {}
ns.Alerts = Alerts

local REPEAT_AFTER = 600
local MOST_TOASTS = 3 -- more from one search become a single toast with their number
local MOST_SHOWN, MOST_WAITING = 2, 4
local GATHER_FOR = 1 -- seconds; the names of a search come in one by one
local SHOWN_FOR = 7 -- seconds; the game's own four are short for reading and deciding
local ICON_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local toasts -- our place in the game's stack of alerts
local alertedAt = {} -- by person and activity
local matched = {} -- which listings fitted when last seen
local missed = {} -- listings that began to fit when no alert could show, by row, until the fight is over
local gathered -- listings that began to fit, by row, until they are announced together

-- Who deserves an alert

local function BuildContext(now)
	local context = ns.Context.Build(now)
	context.picks = ns.Context.AllPicks()
	return context
end

-- Whom a leader needs depends on the size of the group, so on what the entry is about and not on the open category.
local function AimAt(entry, context)
	for _, id in ipairs(context.leading and entry.activities or {}) do
		local info = context.picks[id] and ns.Activities.Info(id)
		if info then
			context.needs = ns.Context.Needs(info.category)
			return
		end
	end
end

-- Without a name nobody can be asked yet, nor recognized as hidden or announced before.
local function Matches(entry, context)
	AimAt(entry, context)
	return entry.name ~= nil and ns.Board.Matches(entry, context, ns.Character("filters"))
end

-- The first picked activity this person was not announced for lately. Marks all of them.
local function TakeNews(entry, picks, now)
	local news
	for _, id in ipairs(entry.activities) do
		if picks[id] then
			local key = entry.name .. "/" .. id
			if not alertedAt[key] or now - alertedAt[key] >= REPEAT_AFTER then
				news = news or id
				alertedAt[key] = now
			end
		end
	end
	return news
end

local function ForgetOld(now)
	for key, at in pairs(alertedAt) do
		if now - at >= REPEAT_AFTER then
			alertedAt[key] = nil
		end
	end
end

-- Returns a list of { entry, activity }, or { count, activity } when there are too many.
function Alerts.Decide(entries, context, now)
	ForgetOld(now)
	local found = {}
	for _, entry in ipairs(entries) do
		local activity = Matches(entry, context) and TakeNews(entry, context.picks, now)
		if activity then
			found[#found + 1] = { entry = entry, activity = activity }
		end
	end
	if #found > MOST_TOASTS then
		return { count = #found, activity = found[1].activity }
	end
	return found
end

-- Full is measured by the biggest group among the picks.
local function IsGroupFull()
	if not IsInGroup() then
		return false
	end
	local size = 0
	for id in pairs(ns.Context.AllPicks()) do
		local info = ns.Activities.Info(id)
		size = math.max(size, info and info.maxMembers or 0)
	end
	return size > 0 and GetNumGroupMembers() >= size
end

local function IsQuiet()
	return not ns.Account("alerts") or InCombatLockdown() or (IsInInstance()) or IsGroupFull()
end

-- Showing the toasts

local function OnClick(toast, mouseButton)
	if AlertFrame_OnClick(toast, mouseButton) then
		return
	end
	local data = toast.data
	GameTooltip:Hide()
	toast:Hide()
	if data.category and data.category ~= ns.Character("category") then
		ns.Context.SetCategory(data.category)
	end
	ns.Window.Open(data.id, data.section)
end

-- Everything there is to say, because the toast cuts its lines at the end. Pointing at it also keeps it there.
local function OnEnter(toast)
	AlertFrame_PauseOutAnimation(toast)
	local data = toast.data
	GameTooltip:SetOwner(toast, "ANCHOR_RIGHT")
	GameTooltip_SetTitle(GameTooltip, data.title)
	if data.who then
		GameTooltip_AddHighlightLine(GameTooltip, data.who)
		GameTooltip_AddHighlightLine(GameTooltip, data.reasons)
	end
	if data.words then
		GameTooltip_AddNormalLine(GameTooltip, L.QUOTE:format(data.words))
	end
	GameTooltip_AddInstructionLine(GameTooltip, L.ALERT_CLICKS)
	GameTooltip:Show()
end

local function OnLeave(toast)
	GameTooltip:Hide()
	AlertFrame_ResumeOutAnimation(toast)
end

-- Also runs for toasts that had to wait, so it asks again whether this is a good time.
local function SetUp(toast, data)
	if IsQuiet() or (data.name and (ns.Account("hiddenPlayers")[data.name] or ns.People.InGroup(data.name))) then
		return false
	end
	toast.data = data
	toast.Icon:SetMask(ICON_MASK)
	toast.Icon:SetTexture(ns.ICON)
	toast.Title:SetText(data.title)
	toast.Name:SetText(data.who or "")
	toast.Count:SetText(data.size or "")
	toast.Why:SetText(data.why or "")
	toast.Tip:SetText(data.tip or "")
	AlertFrame_SetDuration(toast, SHOWN_FOR)
	toast:SetScript("OnClick", OnClick)
	toast:SetScript("OnEnter", OnEnter)
	toast:SetScript("OnLeave", OnLeave)
end

-- Joins the game's stack only once alerts are on, so nobody else has our frames in it.
local function Register()
	if not toasts and ns.Account("alerts") then
		toasts = AlertFrame:AddQueuedAlertFrameSubSystem("CallboardAlertTemplate", SetUp, MOST_SHOWN, MOST_WAITING)
	end
end

-- Every alert fits the player's level, so saying it only takes room, unless all levels are shown or nothing else is known.
local function Shorten(reasons)
	local short = {}
	for _, reason in ipairs(reasons) do
		if ns.Character("allLevels") or (reason ~= L.YOUR_LEVEL and reason ~= L.RIGHT_LEVEL) then
			short[#short + 1] = reason
		end
	end
	return table.concat(short[1] and short or reasons, L.SEPARATOR)
end

local function Describe(found, context, now)
	local entry, info = found.entry, ns.Activities.Info(found.activity)
	local shown = entry.source == "chat" and ns.Board.ShownAs(entry) or entry
	local text = ns.Rows.Text(entry, {}, now)
	AimAt(entry, context)
	local reasons = ns.Board.Reasons(entry, context)
	return {
		title = info and info.name or text.title, who = ns.Rows.WithClass(text.name, entry.class), size = ns.Rows.Size(entry),
		why = Shorten(reasons), reasons = table.concat(reasons, L.SEPARATOR), words = text.words,
		name = entry.name, category = info and info.category, id = ns.Board.RowID(shown), section = shown.kind == "player" and "players" or "groups",
	}
end

local function Show(found, context, now)
	if found.count then
		local info = ns.Activities.Info(found.activity)
		toasts:AddAlert({
			title = L.NEW_MATCHES:format(found.count), tip = L.NEW_MATCHES_TIP, category = info and info.category,
		})
	end
	for _, one in ipairs(found) do
		toasts:AddAlert(Describe(one, context, now))
	end
	if (found.count or found[1]) and ns.Account("alertSound") then
		PlaySound(SOUNDKIT.UI_GROUP_FINDER_RECEIVE_APPLICATION)
	end
	if (found.count or found[1]) and ns.Account("alertFlash") then
		FlashClientIcon()
	end
end

-- Watching listings and chat

local function Announce(entries, context, now)
	if #entries > 0 and not IsQuiet() then
		Show(Alerts.Decide(entries, context, now), context, now)
	end
end

ns.On("SEARCH_ANSWERED", function(entries)
	if not toasts or not ns.Account("alerts") then
		return
	end
	local now = GetTime()
	local context = BuildContext(now)
	matched, missed = {}, {}
	for _, entry in ipairs(entries) do
		matched[ns.Board.RowID(entry)] = Matches(entry, context)
	end
	Announce(entries, context, now)
end)

local function AnnounceGathered()
	local entries = {}
	for _, entry in pairs(gathered) do
		if entry.source == "chat" or ns.Board.IsListed(entry) then
			entries[#entries + 1] = entry
			if entry.source ~= "chat" and IsQuiet() then
				missed[ns.Board.RowID(entry)] = entry
			end
		end
	end
	gathered = nil
	local now = GetTime()
	Announce(entries, BuildContext(now), now)
end

local function Gather(id, entry)
	if not gathered then
		gathered = {}
		C_Timer.After(GATHER_FOR, AnnounceGathered)
	end
	gathered[id] = entry
end

ns.On("CHAT_ADDED", function(entry)
	if toasts and ns.Account("alerts") and Matches(entry, BuildContext(GetTime())) then
		Gather(ns.Board.RowID(entry), entry)
	end
end)

-- A listed group can start to fit later, when its name comes in or its healer leaves.
ns.On("LISTING_UPDATED", function(entry)
	if not toasts or not ns.Account("alerts") then
		return
	end
	local now = GetTime()
	local context, id = BuildContext(now), ns.Board.RowID(entry)
	local before = matched[id]
	matched[id] = Matches(entry, context)
	if gathered and gathered[id] then
		gathered[id] = entry
	elseif missed[id] then
		missed[id] = matched[id] and entry or nil
	elseif matched[id] and not before then
		Gather(id, entry)
	end
end)

ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
	if IsQuiet() then
		return
	end
	local waiting = missed
	missed = {}
	for id, entry in pairs(waiting) do
		Gather(id, entry)
	end
end)

ns.RegisterEvent("PLAYER_LOGIN", Register)
ns.On("SETTING_CHANGED", Register)
