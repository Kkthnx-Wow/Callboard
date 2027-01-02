--[[
	Addon: Callboard
	File: Groups/Listings.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: Searches Blizzard's group finder and turns its results into board entries.
]]

local ADDON_NAME, ns = ...
local Board, Readable = ns.Board, ns.Readable

local Listings = {}
ns.Listings = Listings

local ANSWER_TIMEOUT = 15
local PAUSE = 3 -- seconds between two searches, so clicks can't flood the game

local state = "idle" -- "idle", "searching", "failed", "refused" or "locked"
local pending -- category of our own running search
local calling = false -- inside the game's search, where a block names itself or stays UNKNOWN()
local wanted, answered -- what is searched, and what the last answer was about, as text
local seen = {} -- the rows of that answer, true for those that were new in it
local timeout, answeredAt
local lastCategory, lastOwn = nil, false
local resting = false -- in the pause after a search
local refused = false -- the game did not take one of our searches for a click
local reported = {} -- by party: nameless listings the player reported
local unread = false -- an answer came while the game hid everything

local function SetState(new)
	state = new
	ns.Fire("LISTINGS_STATE", new)
end

function Listings.State()
	return state
end

function Listings.WasRefused()
	return refused
end

-- Seconds since our own last answered search.
function Listings.Age(now)
	return answeredAt and now - answeredAt or nil
end

-- Reading one result

local function ReadActivities(info)
	local ids = {}
	for _, id in ipairs(Readable(info.activityIDs, {})) do
		id = Readable(id)
		if id then
			ids[#ids + 1] = id
		end
	end
	return ids
end

-- The group size, if everything the group is listed for agrees on one.
local function ReadSize(activities)
	local size
	for _, id in ipairs(activities) do
		local info = ns.Activities.Info(id)
		if not info or not info.maxMembers or (size and size ~= info.maxMembers) then
			return nil
		end
		size = info.maxMembers
	end
	return size
end

local function ReadRelation(info)
	if Readable(info.numBNetFriends, 0) + Readable(info.numCharFriends, 0) > 0 then
		return "friend"
	end
	return Readable(info.numGuildMates, 0) > 0 and "guild" or nil
end

local function ReadFilled(entry)
	-- The headcount can update before the breakdown. A full group has no vacancy.
	local full = entry.maxMembers and entry.numMembers >= entry.maxMembers
	if full then
		entry.wants = { tank = false, healer = false, dps = false }
	end
	local counts = Readable(C_LFGList.GetSearchResultMemberCounts(entry.resultID))
	local tank = counts and Readable(counts.TANK)
	local healer = counts and Readable(counts.HEALER)
	local dps = counts and Readable(counts.DAMAGER)
	if not (tank and healer and dps) then
		return
	end
	entry.filled = { tank = tank, healer = healer, dps = dps }
	local missing = math.max(0, entry.numMembers - tank - healer - dps)
	entry.unassigned = Readable(counts.NOROLE, missing)
	if full then
		entry.unassigned = math.max(entry.unassigned, missing)
		return
	end
	entry.wants = Board.Missing(entry.filled, entry.maxMembers)
	if entry.wants and entry.unassigned > 0 then
		-- Someone in the group has no role yet and may fill any open one.
		for role, open in pairs(entry.wants) do
			if open then
				entry.wants[role] = nil
			end
		end
	end
end

-- 1 learning, 2 relaxed, 3 competitive, 4 carry offered.
local function ReadPlaystyle(info)
	local playstyle = Readable(info.generalPlaystyle, 0)
	return playstyle > 0 and playstyle or nil
end

local function ReadRoles(leader)
	local roles = Readable(leader.lfgRoles)
	if not roles then
		return nil
	end
	local tank, healer, dps = Readable(roles.tank), Readable(roles.healer), Readable(roles.dps)
	if tank == nil or healer == nil or dps == nil then
		return nil
	end
	return { tank = tank, healer = healer, dps = dps }
end

-- Returns an entry, or nil and why not: "own", "gone" or "hidden".
function Listings.Read(resultID)
	local info = C_LFGList.GetSearchResultInfo(resultID)
	if not info then
		return nil, "gone"
	end
	local numMembers = Readable(info.numMembers)
	if not numMembers then
		return nil, "hidden"
	end
	if Readable(info.hasSelf, false) then
		return nil, "own"
	end
	if Readable(info.isDelisted, false) then
		return nil, "gone"
	end

	local party = Readable(info.partyGUID)
	if not party then
		return nil, "hidden"
	end
	if reported[party] then
		return nil, "gone"
	end

	local isPlayer = numMembers == 1
	local leader = (isPlayer and C_LFGList.GetSearchResultPlayerInfo(resultID, 1)
		or C_LFGList.GetSearchResultLeaderInfo(resultID)) or {}
	local name, questID = ns.People.ContactName(info.leaderName), Readable(info.questID)
	local entry = {
		key = name or party, name = name, source = "listing", kind = isPlayer and "player" or "group",
		resultID = resultID, partyGUID = party,
		activities = ReadActivities(info), numMembers = numMembers,
		class = Readable(leader.classFilename), level = Readable(leader.level), zone = Readable(leader.areaName),
		welcomesNew = Readable(info.newPlayerFriendly, false), playstyle = ReadPlaystyle(info),
		relation = ReadRelation(info), note = Readable(info.comment),
		at = GetTime() - Readable(info.age, 0), quests = questID and { questID } or nil,
	}
	entry.maxMembers = ReadSize(entry.activities)
	if isPlayer then
		entry.roles = ReadRoles(leader)
	else
		ReadFilled(entry)
	end
	entry.bosses = Readable(C_LFGList.GetSearchResultEncounterInfo(resultID), {})
	entry.bossesDefeated = #entry.bosses
	return entry
end

local ROLE_KEYS = { TANK = "tank", HEALER = "healer", DAMAGER = "dps" }
local MOST_MEMBERS = 10

-- Who is in a listed group, as far as the game says. Read only when someone looks.
function Listings.Members(entry)
	local members = {}
	for i = 1, entry.resultID and math.min(entry.numMembers, MOST_MEMBERS) or 0 do
		local info = C_LFGList.GetSearchResultPlayerInfo(entry.resultID, i)
		local name = info and ns.People.ContactName(info.name)
		if name then
			members[#members + 1] = {
				name = name, class = Readable(info.classFilename), level = Readable(info.level),
				role = ROLE_KEYS[Readable(info.assignedRole, "NONE")], zone = Readable(info.areaName),
			}
		end
	end
	return members
end

-- The classes behind each role, false where the game hides one, and how many damage dealers are ranged.
-- Ranged ones come last. Hybrids are not guessed.
function Listings.ClassesByRole(entry)
	if entry.classesByRole then
		return entry.classesByRole, entry.ranged
	end
	local classes, ranged = { tank = {}, healer = {}, dps = {} }, {}
	for i = 1, entry.resultID and entry.numMembers or 0 do
		local info = C_LFGList.GetSearchResultPlayerInfo(entry.resultID, i)
		local role = info and ROLE_KEYS[Readable(info.assignedRole, "NONE")]
		if role then
			local class = Readable(info.classFilename, false)
			table.insert(role == "dps" and ns.Board.RANGED[class] and ranged or classes[role], class)
		end
	end
	for _, class in ipairs(ranged) do
		table.insert(classes.dps, class)
	end
	entry.classesByRole, entry.ranged = classes, #ranged
	return classes, #ranged
end

function Listings.HasClass(entry, class)
	for i = 1, entry.resultID and entry.numMembers or 0 do
		local info = C_LFGList.GetSearchResultPlayerInfo(entry.resultID, i)
		if info and Readable(info.classFilename) == class then
			return true
		end
	end
	return false
end

-- The classes in a listed group as a set. Second return: someone's class can't be read.
function Listings.Classes(entry)
	local classes, hasUnknown = {}, not entry.numMembers
	for i = 1, entry.numMembers or 0 do
		local info = C_LFGList.GetSearchResultPlayerInfo(entry.resultID, i)
		local class = info and Readable(info.classFilename)
		if class then
			classes[class] = true
		else
			hasUnknown = true
		end
	end
	return classes, hasUnknown
end

-- Reporting

local RESULT_WITHIN = 10
local reporting, turnedDown, wentThrough = false, false, false
local reportedAt -- while Blizzard's answer is awaited

-- The number of a listing can pass to another group, its party can't.
function Listings.IsStillThere(entry, needsLeader)
	local info = C_LFGList.GetSearchResultInfo(entry.resultID)
	local party = info and not Readable(info.isDelisted, false) and Readable(info.partyGUID)
	local leader = party and Readable(info.leaderName, "") or ""
	if not party or party ~= Readable(entry.partyGUID) then
		return false
	end
	-- Reporting a party works before the leader loads. Asking or inviting needs a confirmed name.
	if needsLeader then
		return leader ~= "" and leader == entry.name
	end
	return leader == "" or not entry.name or leader == entry.name
end

-- To be called from a click. Returns "sent", "blocked", "failed", or "gone" when that listing is no longer there.
function Listings.ReportAdvert(entry)
	if not Listings.IsStillThere(entry) then
		return "gone"
	end
	reporting, turnedDown, wentThrough, reportedAt = true, false, false, GetTime()
	C_LFGList.ReportGroupAsAdvertisement(entry.resultID)
	local isSent = reporting or wentThrough
	reporting = false
	if not isSent then
		reportedAt = nil
		return "blocked"
	elseif turnedDown then
		return "failed"
	end
	if not entry.name then -- without a name nobody can be hidden, only this listing
		reported[entry.partyGUID] = true
		Board.RemoveListing(entry.resultID)
		ns.Fire("BOARD_CHANGED") -- drawn at once, before a second click
	end
	return "sent"
end

-- Comes from inside the call as well.
ns.RegisterEvent("REPORT_PLAYER_RESULT", function(result, reportType)
	if reportedAt and reportType == Enum.ReportType.GroupFinderPosting then
		wentThrough = result == Enum.SendReportResult.Success
		if not wentThrough and GetTime() - reportedAt < RESULT_WITHIN then
			turnedDown = true
			UIErrorsFrame:AddExternalErrorMessage(ns.L.REPORT_FAILED)
		end
		reportedAt = nil
	end
end)

-- Come from inside the call.
for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
	ns.RegisterEvent(event, function(addon)
		if addon == ADDON_NAME then
			reporting = false
		end
	end)
end

-- Searching

local function StopWaiting()
	if timeout then
		timeout:Cancel()
		timeout = nil
	end
	pending = nil
end

local function Lost()
	StopWaiting()
	answeredAt = nil
	ns.Fire("SEARCH_LOST")
	if state ~= "locked" then
		SetState("failed")
	end
end

-- Only the same search before can tell what is new.
local function MarkNew(entries)
	local before = answered == wanted and seen or nil
	answered, seen = wanted, {}
	for _, entry in ipairs(entries) do
		local id = Board.RowID(entry)
		seen[id] = before ~= nil and before[id] == nil
		entry.isNew = seen[id]
	end
end

-- After a boss fight the same answer is read once more.
local function MarkAgain(entries)
	for _, entry in ipairs(entries) do
		entry.isNew = seen[Board.RowID(entry)]
	end
end

-- The game keeps one result list, whoever searched.
local function ReadResults(categoryID, own, isOld)
	local _, ids = C_LFGList.GetFilteredSearchResults()
	local entries = {}
	for _, resultID in ipairs(ids or {}) do
		local entry = Listings.Read(resultID)
		if entry then
			entries[#entries + 1] = entry
			local info = not categoryID and ns.Activities.Info(entry.activities[1])
			categoryID = categoryID or (info and info.category)
		end
	end
	lastCategory, lastOwn = categoryID, own
	if own then
		(isOld and MarkAgain or MarkNew)(entries)
	end
	Board.SetListings(entries, categoryID, own)
	return entries
end

local function SearchID(categoryID, activityIDs, languages)
	local names = {}
	for language, isOn in pairs(languages or {}) do
		names[#names + 1] = isOn and language or nil
	end
	table.sort(names)
	return categoryID .. "/" .. table.concat(activityIDs, ",") .. "/" .. table.concat(names, ",")
end

function Listings.CanSearch()
	return not resting and state ~= "searching" and state ~= "locked"
end

local function Rest()
	resting = true
	C_Timer.After(PAUSE, function()
		resting = false
		ns.Fire("SEARCH_READY")
	end)
end

-- The game accepts this only from a click or a key press.
function Listings.Search(categoryID, activityIDs, languages)
	if not categoryID or not Listings.CanSearch() then
		return false
	end
	if #activityIDs == 0 then
		activityIDs = ns.Activities.InCategory(categoryID)
	end
	if #activityIDs == 0 then
		return false
	end
	pending, wanted = categoryID, SearchID(categoryID, activityIDs, languages)
	timeout = C_Timer.NewTimer(ANSWER_TIMEOUT, Lost)
	SetState("searching")
	calling = true
	C_LFGList.Search(categoryID, 0, 0, languages, false, nil, activityIDs)
	calling = false
	if state == "refused" or state == "failed" then
		return false
	end
	Rest()
	return true
end

-- Comes from inside the call. Without this the window would wait for an answer in vain.
local function SearchBlocked(addon, func)
	if pending and addon == ADDON_NAME and (calling or (func and func:find("Search", 1, true))) then
		StopWaiting()
		refused, resting = true, false
		if state ~= "locked" then
			SetState("refused")
		end
	end
end

ns.RegisterEvent("ADDON_ACTION_BLOCKED", SearchBlocked)
ns.RegisterEvent("ADDON_ACTION_FORBIDDEN", SearchBlocked)

ns.RegisterEvent("LFG_LIST_SEARCH_RESULTS_RECEIVED", function()
	local categoryID = pending
	StopWaiting()
	answeredAt = categoryID and GetTime() or nil
	if not categoryID then
		ns.Fire("SEARCH_LOST") -- another window's answer took the place of ours
	end
	if state == "locked" then
		lastCategory, lastOwn, unread = categoryID, categoryID ~= nil, true
		return
	end
	local entries = ReadResults(categoryID, categoryID ~= nil)
	SetState("idle")
	if categoryID then
		ns.Fire("SEARCH_ANSWERED", entries)
	end
end)

ns.RegisterEvent("LFG_LIST_SEARCH_FAILED", function()
	if pending then
		Lost()
	end
end)

ns.RegisterEvent("LFG_LIST_SEARCH_RESULT_UPDATED", function(resultID)
	if not Board.HasListing(resultID) then
		return
	end
	local entry, why = Listings.Read(resultID)
	if entry then
		Board.UpdateListing(entry)
		if lastOwn then
			ns.Fire("LISTING_UPDATED", entry)
		end
	elseif why ~= "hidden" then
		Board.RemoveListing(resultID)
	end
end)

local unlockTimer

-- A boss fight hides every listing. The event comes just before the values are hidden.
ns.RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", function(kind, restriction)
	if kind ~= Enum.AddOnRestrictionType.Chat then
		return
	end
	if unlockTimer then
		unlockTimer:Cancel()
		unlockTimer = nil
	end
	if restriction ~= Enum.AddOnRestrictionState.Inactive then
		if state ~= "locked" then
			Board.ClearListings()
			SetState("locked")
		end
	elseif state == "locked" then
		unlockTimer = C_Timer.NewTimer(0, function()
			unlockTimer = nil
			local isNews = unread and lastOwn
			SetState(pending and "searching" or "idle")
			if lastCategory or unread then
				unread = false
				local entries = ReadResults(lastCategory, lastOwn, not isNews)
				if isNews then
					ns.Fire("SEARCH_ANSWERED", entries)
				end
			end
		end)
	end
end)

-- After a /reload in the middle of a fight no event says that it is on.
ns.RegisterEvent("PLAYER_LOGIN", function()
	local restriction = C_RestrictedActions.GetAddOnRestrictionState(Enum.AddOnRestrictionType.Chat)
	if restriction ~= Enum.AddOnRestrictionState.Inactive then
		SetState("locked")
	end
end)
