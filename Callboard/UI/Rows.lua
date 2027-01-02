--[[
	Addon: Callboard
	File: UI/Rows.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: The lines of the list: their order, their text and how one line is drawn.
]]

local _, ns = ...
local L = ns.L

local Rows = {}
ns.Rows = Rows

local NEWCOMER_ICON_SIZE = 15
-- Behind the name and the match; people's own words.
local QUIET, QUOTED = "|cffa89e8c%s|r", "|cffd8ccb0%s|r"
local BACKGROUND = { [L.YOUR_LEVEL] = true, [L.RIGHT_LEVEL] = true, [L.YOUR_ZONE] = true, [L.ALREADY_THERE] = true, [L.SAVED] = true }
local MOST_ACTIVITIES = 3
local MINUTE, HOUR, DAY = 60, 3600, 86400
local DUNGEON_SIZE = 5
local ROLES = { "tank", "healer", "dps" }
local ROLE_ATLASES = {
	tank = "UI-LFG-RoleIcon-Tank-Micro-GroupFinder",
	healer = "UI-LFG-RoleIcon-Healer-Micro-GroupFinder",
	dps = "UI-LFG-RoleIcon-DPS-Micro-GroupFinder",
	ranged = "UI-LFG-RoleIcon-RangedDPS-Micro-GroupFinder",
}
-- How full a group is, from sand to green. No red: it is hard to read on the dark rows.
local SAND = "|cffc8bda8%s|r"
local FULLNESS = { { 0.8, "|cff7ddc5a%s|r" }, { 0.6, "|cffffd24a%s|r" }, { 0.4, "|cffe8d27a%s|r" } }
local NEWS = "|cff7ddc5a%s|r" -- on a button: they answered
local OPEN_SLOT_ALPHA, FADED_ALPHA = 0.6, 0.8
local SLOT_TOP, LONE_SLOT_TOP = -8, -18 -- a player's role has nothing below it and stands beside the button
local SLOT_WIDTH, BUTTON_WIDTH, GAP = 18, 114, 6
local LABEL_FOR = 5 -- seconds
local NEW_AGAIN = 600 -- seconds without a word; the next post counts as new
local LABEL_GAP, LABEL_GLOW = 6, 20 -- the label's frame reaches this far around its word
local CLASS_ICON_SIZE, CLASS_ATLAS = 16, "groupfinder-icon-class-"
local DARK_COLOR, LIGHTEN = 0.45, 0.3
Rows.ROLE_ATLASES = ROLE_ATLASES

-- What a row says

function Rows.Age(seconds)
	seconds = math.max(0, math.floor(seconds))
	if seconds < MINUTE then
		return L.SECONDS:format(seconds)
	elseif seconds < HOUR then
		return L.MINUTES:format(math.floor(seconds / MINUTE))
	elseif seconds < DAY then
		return L.HOURS:format(math.floor(seconds / HOUR))
	end
	return L.DAYS:format(math.floor(seconds / DAY))
end

function Rows.ActivityLabel(info)
	if info.minLevel == 0 then
		return info.name
	elseif info.maxLevel == 0 then
		return L.LEVELS_UP:format(info.name, info.minLevel)
	elseif info.minLevel == info.maxLevel then
		return L.COUNTED:format(info.name, info.minLevel)
	end
	return L.LEVELS:format(info.name, info.minLevel, info.maxLevel)
end

local function Title(entry)
	local activities = entry.activities
	if entry.source == "recent" then
		return entry.place or L.GROUPED_WITH_YOU
	elseif #activities == 0 and entry.source == "whisper" then
		return L.WROTE_TITLE
	end
	local first = entry.rank and entry.rank.first or activities[1]
	local info = first and ns.Activities.Info(first)
	local title = info and info.name or L.UNKNOWN_ACTIVITY
	if #activities > 1 then
		return L.MORE:format(title, #activities - 1)
	end
	return title
end

-- The person's own words on one line, the most direct ones first.
local function Words(entry)
	for _, words in ipairs({ entry.whisper or "", entry.chatText or "", entry.note or "" }) do
		if words ~= "" then
			return (words:gsub("%s+", " "))
		end
	end
end

-- "4/5" in color. A full group goes back to sand, because it has no place left.
function Rows.Size(entry)
	local count, most = entry.numMembers, entry.maxMembers
	if entry.kind == "player" or not count then
		return ""
	elseif not most then
		return SAND:format(count)
	end
	local colour = SAND
	for _, step in ipairs(count < most and FULLNESS or {}) do
		if count / most >= step[1] then
			colour = step[2]
			break
		end
	end
	return colour:format(count) .. SAND:format("/" .. most)
end

-- "Relaxed" and the like, in the game's own words.
function Rows.Playstyle(playstyle)
	return playstyle and _G["GROUP_FINDER_GENERAL_PLAYSTYLE" .. playstyle]
end

function Rows.Text(entry, reasons, now)
	local isPlayer = entry.kind == "player"
	local size = ""
	if not isPlayer and entry.numMembers then
		size = entry.maxMembers and entry.numMembers .. "/" .. entry.maxMembers or tostring(entry.numMembers)
	end
	local playstyle = Rows.Playstyle(entry.playstyle)
	local age = Rows.Age(now - entry.at)
	local ago = L.AGO:format(age)
	if entry.source == "chat" then
		age, ago = L.CHAT_AGE:format(age), L.CHAT_AGE:format(ago)
	end
	return {
		title = Title(entry), size = size, reasons = reasons, age = age, playstyle = playstyle,
		name = entry.name or (isPlayer and L.UNKNOWN_PLAYER or L.UNKNOWN_LEADER),
		why = #reasons > 0 and table.concat(reasons, L.SEPARATOR) or nil,
		facts = playstyle and playstyle .. L.SEPARATOR .. ago or ago, words = Words(entry),
	}
end

-- The game's own mark for a listing that welcomes new players.
local function NewcomerIcon()
	return CreateAtlasMarkup("newplayerchat-chaticon-newcomer", NEWCOMER_ICON_SIZE, NEWCOMER_ICON_SIZE)
end

-- The second line, cut at its end when it is too long. What someone wrote says more than our
-- reasons, which the tooltip repeats. Only a quest of the player's own and the gear stay. What fits the player
-- comes before what is only good to know, because a narrow row cuts the end.
function Rows.Line(entry, text)
	local parts = { Rows.WithClass(text.name, entry.class) .. (entry.welcomesNew and " " .. NewcomerIcon() or "") }
	parts[#parts + 1] = QUIET:format(text.age)
	local quiet = { text.playstyle }
	quiet[#quiet + 1] = entry.kind == "player" and entry.level and L.THEIR_LEVEL:format(entry.level) or nil
	local place = entry.zone and L.IN_ZONE:format(entry.zone)
	local others, lacks = entry.rank and entry.rank.others, entry.rank and entry.rank.lacks
	local hasWords = entry.whisper or entry.chatText
	local gear, hasGear = entry.rank and entry.rank.gear, entry.rank and entry.rank.hasGear
	for _, reason in ipairs(text.reasons) do
		-- Unless every level is shown, each row is for the player's level. Of a player the level itself is there.
		if (reason == L.YOUR_QUEST or reason == gear or not hasWords) and reason ~= L.RIGHT_LEVEL and (reason ~= L.YOUR_LEVEL or ns.Character("allLevels")) then
			local isQuiet = BACKGROUND[reason] or reason == place or reason == others or reason == lacks or (reason == gear and hasGear)
			table.insert(isQuiet and quiet or parts, reason)
		end
	end
	for _, fact in ipairs(quiet) do
		parts[#parts + 1] = QUIET:format(fact)
	end
	parts[#parts + 1] = text.words and QUOTED:format(L.QUOTE:format(text.words))
	return table.concat(parts, QUIET:format(L.SEPARATOR))
end

-- Nil for other roles than damage.
local function IsRanged(role, isRanged)
	if role == "dps" then
		return isRanged or false
	end
end

-- How many icons stay grey for each role, as many as there are places. When a tank and a healer are
-- missing but only one can come, it is the role the row matches.
local function OpenSlots(filled, matched)
	local places = DUNGEON_SIZE - filled.tank - filled.healer - filled.dps
	local open = { tank = 0, healer = 0 }
	for _, role in ipairs({ open[matched] and matched or "tank", "tank", "healer" }) do
		if places > 0 and filled[role] + open[role] == 0 then
			open[role], places = 1, places - 1
		end
	end
	open.dps = places
	return open
end

-- The role icons of a row: { role, filled, ranged, class }. Empty when the make-up is not known.
function Rows.Slots(entry)
	local slots = {}
	if entry.kind == "player" then
		for _, role in ipairs(ROLES) do
			if entry.roles and entry.roles[role] then
				slots[#slots + 1] = { role, true, IsRanged(role, ns.Board.RANGED[entry.class or ""]) }
			end
		end
	elseif entry.filled and entry.maxMembers == DUNGEON_SIZE and (entry.unassigned or 0) == 0 then
		local classes, ranged = ns.Listings.ClassesByRole(entry)
		local melee = entry.filled.dps - ranged
		local open = OpenSlots(entry.filled, entry.rank and entry.rank.role)
		for _, role in ipairs(ROLES) do
			for i = 1, entry.filled[role] + open[role] do
				local isFilled = i <= entry.filled[role]
				slots[#slots + 1] = { role, isFilled, IsRanged(role, isFilled and i > melee), isFilled and classes[role][i] or nil }
			end
		end
	end
	return slots
end

-- The one sentence the window has to say, if any. Second return: what helps, "filters" or "levels".
function Rows.Notice(result, state)
	if state == "locked" then
		return L.EMPTY_LOCKED
	elseif state == "searching" then
		return L.EMPTY_SEARCHING
	elseif state == "failed" then
		return L.EMPTY_FAILED
	elseif state == "refused" then
		return L.EMPTY_REFUSED
	elseif result.listingState == "other" then
		return L.OTHER_SEARCH
	elseif #result.groups + #result.players > 0 then
		return nil
	elseif result.hidden > 0 then
		return result.hidden == 1 and L.EMPTY_FILTERED_ONE or L.EMPTY_FILTERED:format(result.hidden), "filters"
	elseif (result.otherLevels or 0) > 0 then
		return L.EMPTY_LEVELS:format(result.otherLevels), "levels"
	elseif result.listingState == "ready" then
		return L.EMPTY_NONE
	end
	return result.category and L.EMPTY_READY or L.EMPTY_START
end

local STARTS_FOLDED = { recent = true, sellers = true } -- here the saved mark means unfolded

function Rows.IsFolded(section, collapsed)
	return (collapsed[section] or false) ~= (STARTS_FOLDED[section] or false)
end

-- The list from top to bottom, headers included. Whoever fills a group sees players first.
function Rows.Items(result, leading, collapsed)
	local items = {}
	local function AddSection(section)
		local isFolded = Rows.IsFolded(section, collapsed)
		items[#items + 1] = { id = section, isHeader = true, count = #result[section], collapsed = isFolded }
		for _, entry in ipairs(isFolded and {} or result[section]) do
			items[#items + 1] = { id = entry.rank.tie, entry = entry, seller = entry.seller }
		end
	end
	if #result.groups + #result.players > 0 then
		AddSection(leading and "players" or "groups")
		AddSection(leading and "groups" or "players")
	end
	if #(result.recent or {}) > 0 then
		AddSection("recent")
	end
	if #(result.sellers or {}) > 0 then
		AddSection("sellers")
	end
	return items
end

-- Drawing a row

-- Shaman blue is too dark for our brown. Blended with white it still reads as the same blue.
local function Lightened(color)
	local r, g, b = color:GetRGB()
	if 0.2126 * r + 0.7152 * g + 0.0722 * b >= DARK_COLOR then
		return color
	end
	return CreateColor(r + (1 - r) * LIGHTEN, g + (1 - g) * LIGHTEN, b + (1 - b) * LIGHTEN)
end

-- The icon says the class to those who cannot tell the colors apart.
function Rows.WithClass(name, class)
	local color = class and GetClassColorObj(class)
	if not color then
		return name
	end
	local icon = CreateAtlasMarkup(CLASS_ATLAS .. class:lower(), CLASS_ICON_SIZE, CLASS_ICON_SIZE)
	return icon .. " " .. Lightened(color):WrapTextInColorCode(name)
end

function Rows.FillHeader(header, item)
	header.Label:SetText(L.SECTIONS[item.id]:format(item.count))
	header.ExpandIcon:SetShown(item.collapsed)
	header.CollapseIcon:SetShown(not item.collapsed)
end

-- Icons stand at the right end of their column, so the last slot is filled last.
local function FillSlots(row, slots, isPlayer)
	local offset = #row.Slots - #slots
	for i, icon in ipairs(row.Slots) do
		local slot = slots[i - offset]
		icon:SetPoint("TOPRIGHT", -BUTTON_WIDTH - (#row.Slots - i) * SLOT_WIDTH, isPlayer and LONE_SLOT_TOP or SLOT_TOP)
		icon:SetShown(slot ~= nil)
		if slot then
			icon:SetAtlas(ROLE_ATLASES[slot[3] and "ranged" or slot[1]])
			icon:SetDesaturated(not slot[2])
			icon:SetAlpha(slot[2] and 1 or OPEN_SLOT_ALPHA)
		end
	end
end

-- An arrow leads from each filled role to the class that fills it. The line below the title ends before the first.
local function FillClasses(row, slots, isWide, isPlayer)
	local offset, right = #row.Slots - #slots, BUTTON_WIDTH
	if isPlayer and #slots > 0 then
		right = right + #slots * SLOT_WIDTH + GAP
	end
	for i = #row.Classes, 1, -1 do
		local slot = slots[i - offset]
		local class = isWide and slot and slot[4] or nil
		row.Arrows[i]:SetShown(class ~= nil)
		row.Classes[i]:SetShown(class ~= nil)
		if class then
			row.Classes[i]:SetAtlas(CLASS_ATLAS .. class:lower())
			right = BUTTON_WIDTH + (#row.Classes - i + 1) * SLOT_WIDTH + GAP
		end
	end
	row.Line:SetPoint("BOTTOMRIGHT", -right, 8)
end

-- The title ends where the size begins, so it gets the room that size and icons leave.
local function PlaceSize(row, size, slotCount)
	local icons = slotCount > 0 and slotCount * SLOT_WIDTH + GAP or 0
	row.Size:SetPoint("TOPRIGHT", -BUTTON_WIDTH - icons, -9)
	row.Size:SetWidth(size ~= "" and math.ceil(row.Size:GetUnboundedStringWidth()) + 2 or 1)
end

-- When each row first carried the label, or false for one that was already there.
local labeled, postedAt = {}, {}

ns.On("SEARCH_ANSWERED", function()
	wipe(labeled)
	wipe(postedAt)
end)

local function IsFresh(item, now)
	local entry, since = item.entry, labeled[item.id]
	local isPost = entry.source == "chat"
	if isPost then
		if postedAt[item.id] and entry.at - postedAt[item.id] >= NEW_AGAIN then
			since = nil
		end
		postedAt[item.id] = entry.at
	end
	if since == nil then
		if entry.isNew or (isPost and now - entry.at < LABEL_FOR) then
			since = now
			C_Timer.After(LABEL_FOR, function() ns.Window.QueueRefresh() end)
		elseif isPost then
			since = false
		end
		labeled[item.id] = since
	end
	return since and not item.gone and now - since < LABEL_FOR or false
end

-- The label stands behind the title, which gives way when the row is narrow.
local function PlaceLabel(row, isFresh)
	local scale = row.New:GetScale() -- its offsets and widths count in its own size
	local room = isFresh and row.New.Label:GetStringWidth() * scale + LABEL_GAP or 0
	row.Title:SetPoint("TOPRIGHT", row.Size, "TOPLEFT", -GAP - room, 0)
	row.New:SetShown(isFresh)
	if isFresh then
		local titleWidth = math.min(row.Title:GetStringWidth(), row.Title:GetWidth())
		row.New:SetPoint("LEFT", row.Title, "LEFT", (titleWidth + LABEL_GAP) / scale - LABEL_GLOW, 0)
	end
end

-- isWide: there is room for the class icons.
function Rows.Fill(row, item, now, selectedID, isWide)
	local entry = item.entry
	local text = Rows.Text(entry, entry.reasons, now)
	row.Title:SetText(text.title)
	row.Size:SetText(Rows.Size(entry))
	row.Line:SetText(Rows.Line(entry, text))
	local slots = Rows.Slots(entry)
	local isPlayer = entry.kind == "player"
	FillSlots(row, slots, isPlayer)
	FillClasses(row, slots, isWide, isPlayer)
	PlaceSize(row, text.size, #slots)
	PlaceLabel(row, IsFresh(item, now))
	local action = ns.Contacts.Action(entry, time())
	row.Action:SetText(item.gone and L.GONE_SHORT or action.isNews and NEWS:format(action.text) or action.text)
	row.Action:SetEnabled(action.enabled and not item.gone)
	row.Selected:SetShown(item.id == selectedID)
	row:SetAlpha((entry.faded or item.gone) and FADED_ALPHA or 1)
end

-- "damage (4): 2 rogues, 1 mage" with icons, the most frequent class first.
local function AddRoleClasses(entry)
	local classes = ns.Listings.ClassesByRole(entry)
	for _, role in ipairs(ROLES) do
		local counts, order, parts = {}, {}, {}
		for _, class in ipairs(classes[role]) do
			if class and not counts[class] then
				order[#order + 1] = class
			end
			if class then
				counts[class] = (counts[class] or 0) + 1
			end
		end
		table.sort(order, function(a, b)
			if counts[a] ~= counts[b] then
				return counts[a] > counts[b]
			end
			return a < b
		end)
		for i, class in ipairs(order) do
			parts[i] = CreateAtlasMarkup(CLASS_ATLAS .. class:lower(), CLASS_ICON_SIZE, CLASS_ICON_SIZE) .. " " .. counts[class]
		end
		GameTooltip:AddDoubleLine(L.COUNTED:format(L.ROLE_WORDS[role], entry.filled[role]), table.concat(parts, "  "), 1, 0.82, 0, 1, 1, 1)
	end
end

-- Whether the list of members says every role by itself.
local function NamesAllRoles(entry, members)
	for _, member in ipairs(members) do
		if not member.role then
			return false
		end
	end
	return #members > 0 and #members == entry.numMembers
end

local function AddMembers(entry, members, size)
	local isRaid = entry.kind == "group" and entry.maxMembers ~= DUNGEON_SIZE and ns.Account("showClasses")
	if entry.filled and (isRaid or not NamesAllRoles(entry, members)) then
		GameTooltip_AddBlankLineToTooltip(GameTooltip)
		if isRaid then
			AddRoleClasses(entry)
		else
			GameTooltip_AddNormalLine(GameTooltip, L.ROLE_COUNTS:format(entry.filled.tank, entry.filled.healer, entry.filled.dps))
		end
	end
	if #members == 0 then
		return
	end
	GameTooltip_AddBlankLineToTooltip(GameTooltip)
	GameTooltip_AddNormalLine(GameTooltip, L.MEMBERS:format(size))
	for _, member in ipairs(members) do
		local details = {}
		details[#details + 1] = member.level and L.MY_LEVEL:format(member.level)
		details[#details + 1] = member.role and L.ROLE_WORDS[member.role]
		details[#details + 1] = member.zone
		GameTooltip:AddDoubleLine(Rows.WithClass(member.name, member.class), table.concat(details, ", "), 1, 1, 1, 1, 1, 1)
	end
	local others = (entry.numMembers or 0) - #members
	if others > 0 then
		GameTooltip_AddNormalLine(GameTooltip, L.MORE_MEMBERS:format(others))
	end
end

-- The one in the title comes first.
local function AddActivities(entry)
	local first = entry.rank and entry.rank.first
	local ids = { first }
	for _, id in ipairs(entry.activities) do
		if id ~= first then
			ids[#ids + 1] = id
		end
	end
	for i = 1, math.min(#ids, MOST_ACTIVITIES) do
		local info = ns.Activities.Info(ids[i])
		if info then
			GameTooltip_AddNormalLine(GameTooltip, Rows.ActivityLabel(info))
		end
	end
	if #ids > MOST_ACTIVITIES then
		GameTooltip_AddNormalLine(GameTooltip, L.MORE_ACTIVITIES:format(#ids - MOST_ACTIVITIES))
	end
end

-- "Molten Core: saved for 3d, 2 of 10 bosses down."
local function AddLocks(entry)
	for _, id in ipairs(entry.kind == "group" and entry.activities or {}) do
		local lock = ns.Access.Lock(id)
		if lock then
			GameTooltip_AddNormalLine(GameTooltip, L.SAVED_TIP:format(ns.Activities.Info(id).name, Rows.Age(lock.ends - GetTime()), lock.done, lock.total))
		end
	end
end

-- "Mage, damage (ranged)", for those who do not know the icons.
function Rows.Describe(entry)
	local roles = {}
	for _, role in ipairs(ROLES) do
		if entry.roles and entry.roles[role] then
			local word = L.ROLE_WORDS[role]
			roles[#roles + 1] = IsRanged(role, ns.Board.RANGED[entry.class or ""]) and L.RANGED:format(word) or word
		end
	end
	local class = entry.class and LOCALIZED_CLASS_NAMES_MALE[entry.class]
	if #roles == 0 and not class then
		return L.ROLE_UNKNOWN_ALONE
	end
	local words = #roles > 0 and table.concat(roles, L.EITHER) or L.ROLE_UNKNOWN
	return class and class .. ", " .. words or words
end

local function AddPlace(entry, members)
	if entry.kind == "player" then
		if entry.source ~= "recent" then
			GameTooltip_AddHighlightLine(GameTooltip, Rows.Describe(entry))
		end
		if entry.level then
			GameTooltip_AddHighlightLine(GameTooltip, L.MY_LEVEL:format(entry.level))
		end
		if entry.zone then
			GameTooltip_AddHighlightLine(GameTooltip, L.ZONE:format(entry.zone))
		end
		return
	end
	for _, member in ipairs(members) do
		if member.name == entry.name then
			return -- said there
		end
	end
	local facts = {}
	facts[#facts + 1] = entry.level and L.THEIR_LEVEL:format(entry.level)
	facts[#facts + 1] = entry.zone
	if #facts > 0 then
		GameTooltip_AddHighlightLine(GameTooltip, L.LEADER:format(table.concat(facts, ", ")))
	end
end

function Rows.ShowTooltip(row, item, anchor, offset)
	local entry = item.entry
	local text = Rows.Text(entry, entry.reasons, GetTime())
	GameTooltip:SetOwner(row, anchor or "ANCHOR_RIGHT", offset or 0)
	GameTooltip_SetTitle(GameTooltip, Rows.WithClass(text.name, entry.class))
	AddActivities(entry)
	if text.why then
		GameTooltip_AddHighlightLine(GameTooltip, text.why)
	end
	GameTooltip_AddHighlightLine(GameTooltip, text.facts)
	if entry.welcomesNew then
		GameTooltip_AddHighlightLine(GameTooltip, NewcomerIcon() .. " " .. L.WELCOMES_NEW)
	end
	local members = entry.kind == "group" and ns.Listings.Members(entry) or {}
	AddPlace(entry, members)
	AddLocks(entry)
	local person = ns.People.Known(entry.name)
	if person and person.note then
		GameTooltip_AddNormalLine(GameTooltip, L.YOUR_NOTE:format(person.note))
	end
	for _, words in ipairs({ entry.whisper or "", entry.note or "", entry.chatText or "" }) do
		if words ~= "" then
			GameTooltip_AddBlankLineToTooltip(GameTooltip)
			GameTooltip_AddHighlightLine(GameTooltip, QUOTED:format(L.QUOTE:format(words)))
		end
	end
	AddMembers(entry, members, text.size)
	if (entry.bossesDefeated or 0) > 0 then
		GameTooltip_AddBlankLineToTooltip(GameTooltip)
		GameTooltip_AddNormalLine(GameTooltip, L.BOSSES)
		for _, boss in ipairs(entry.bosses) do
			GameTooltip_AddErrorLine(GameTooltip, boss)
		end
	end
	GameTooltip_AddBlankLineToTooltip(GameTooltip)
	GameTooltip_AddInstructionLine(GameTooltip, L.MORE_ACTIONS)
	if entry.name then
		GameTooltip_AddInstructionLine(GameTooltip, L.CLICK_TO_HIDE)
	end
	GameTooltip:Show()
end
