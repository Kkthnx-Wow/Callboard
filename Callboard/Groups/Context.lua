--[[
	Addon: Callboard
	File: Groups/Context.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: What the player wants: category, picks, roles, and whether they fill a group or
	look for one.
]]

local _, ns = ...

local Context = {}
ns.Context = Context

local QUESTS = 116 -- the game's category "Quests & Zones"

local PARTY = { "player", "party1", "party2", "party3", "party4" }
local ROLES = { "tank", "healer", "dps" }
local ROLE_KEYS = { TANK = "tank", HEALER = "healer", DAMAGER = "dps" }

local manualNeeds -- ticked by hand; forgotten when the group changes or the own listing ends, but kept through a raid
local needsCategory, needsGroup -- what they were ticked for
local searchedFor

local function Changed()
	ns.Fire("CONTEXT_CHANGED")
end

local function ChangedByGame()
	ns.Fire("CONTEXT_CHANGED", true)
end

function Context.Roles()
	local roles = ns.Character("roles") or C_LFGListRoles.GetRoles() or {}
	return { tank = roles.tank or false, healer = roles.healer or false, dps = roles.dps or false }
end

-- In a group everyone has the leader's listing, so only a lone player's listing counts.
local function IsLeading()
	if IsInGroup() then
		return UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")
	end
	return C_LFGList.HasActiveEntryInfo()
end

Context.IsLeading = IsLeading

function Context.Picks()
	local category = ns.Character("category")
	if not category then
		return {}
	end
	local all = ns.Character("picks")
	all[category] = all[category] or {}
	return all[category]
end

-- The picks of every category together.
function Context.AllPicks()
	local all = {}
	for _, picks in pairs(ns.Character("picks")) do
		for id in pairs(picks) do
			all[id] = true
		end
	end
	return all
end

-- The size of the group being filled, if the picks, or else all that is searched, agree on one.
local function TargetSize(category)
	category = category or ns.Character("category")
	local ids = {}
	for id in pairs(ns.Character("picks")[category or 0] or {}) do
		ids[#ids + 1] = id
	end
	if #ids == 0 then
		ids = ns.Activities.InCategory(category, not ns.Character("allLevels") and UnitLevel("player") or nil)
	end
	local size
	for _, id in ipairs(ids) do
		local info = ns.Activities.Info(id)
		if info then
			if not info.maxMembers or (size and size ~= info.maxMembers) then
				return nil
			end
			size = info.maxMembers
		end
	end
	return size
end

-- Who fills which role in the group. Nil when anyone's role is unknown.
local function FilledRoles(myRoles)
	local filled = { tank = 0, healer = 0, dps = 0 }
	if not IsInGroup() then
		local only, count = nil, 0
		for _, role in ipairs(ROLES) do
			if myRoles[role] then
				only, count = role, count + 1
			end
		end
		if count == 1 then
			filled[only] = 1
		end
		return filled
	end
	for _, unit in ipairs(PARTY) do
		if UnitExists(unit) then
			local role = ROLE_KEYS[ns.Readable(UnitGroupRolesAssigned(unit), "NONE")]
			if not role then
				return nil
			end
			filled[role] = filled[role] + 1
		end
	end
	return filled
end

-- Who is in the group and as what. Hand ticks hold as long as this stays the same.
local function GroupMake()
	local parts = {}
	for i, unit in ipairs(PARTY) do
		if UnitExists(unit) then
			parts[#parts + 1] = ns.Readable(UnitGUID(unit), i) .. ns.Readable(UnitGroupRolesAssigned(unit), "")
		end
	end
	table.sort(parts)
	return table.concat(parts, " ")
end

local function Needs(myRoles, category)
	if manualNeeds and (category or ns.Character("category")) == needsCategory then
		return manualNeeds
	end
	if IsInRaid() then
		return nil
	end
	return ns.Board.Missing(FilledRoles(myRoles), TargetSize(category))
end

-- The roles the player's group still needs, or nil when that is not known. Without a category: for the chosen one.
function Context.Needs(category)
	return Needs(Context.Roles(), category)
end

function Context.OpenSpots()
	local size = TargetSize()
	return size and size - math.max(1, GetNumGroupMembers())
end

-- The quest log's headers are zone names. Zones with quests in them are wanted at any level.
local function QuestZones()
	local titles, ids = {}, {}
	for i = 1, (C_QuestLog.GetNumQuestLogEntries()) do
		local info = C_QuestLog.GetInfo(i)
		if info and info.isHeader then
			titles[ns.Readable(info.title, "")] = true
		end
	end
	for _, id in ipairs(ns.Activities.InCategory(QUESTS)) do
		local info = ns.Activities.Info(id)
		for zone in pairs(info.inside) do
			ids[id] = ids[id] or titles[zone]
		end
	end
	return ids
end

function Context.Build(now)
	local roles, leading = Context.Roles(), IsLeading()
	return {
		category = ns.Character("category"), picks = Context.Picks(), roles = roles,
		leading = leading, needs = leading and Needs(roles) or nil,
		level = UnitLevel("player"), class = (select(2, UnitClass("player"))), allLevels = ns.Character("allLevels"), zone = GetRealZoneText(), now = now,
		questZones = ns.Character("category") == QUESTS and QuestZones() or nil,
	}
end

-- Ticks "I am" or, when leading, "I need".
function Context.ToggleRole(role)
	if IsLeading() then
		local needs = Needs(Context.Roles()) or { tank = false, healer = false, dps = false }
		manualNeeds = { tank = needs.tank, healer = needs.healer, dps = needs.dps }
		manualNeeds[role] = not manualNeeds[role]
		needsCategory, needsGroup = ns.Character("category"), GroupMake()
	else
		local roles = Context.Roles()
		roles[role] = not roles[role]
		ns.SetCharacter("roles", roles)
	end
	Changed()
end

function Context.SetCategory(categoryID)
	ns.SetCharacter("category", categoryID)
	Changed()
end

function Context.TogglePick(id)
	local picks = Context.Picks()
	picks[id] = not picks[id] or nil
	Changed()
end

function Context.ClearPicks()
	wipe(Context.Picks())
	Changed()
end

function Context.ToggleAllLevels()
	ns.SetCharacter("allLevels", not ns.Character("allLevels"))
	Changed()
end

-- False switches a filter off.
function Context.SetFilter(key, value)
	ns.Character("filters")[key] = value or nil
	Changed()
end

function Context.ClearFilters()
	wipe(ns.Character("filters"))
	Changed()
end

local function ToggleIn(key, value)
	local filters = ns.Character("filters")
	local set = filters[key] or {}
	set[value] = not set[value] or nil
	filters[key] = next(set) and set or nil
	Changed()
end

function Context.ToggleLanguage(language)
	ToggleIn("languages", language)
end

-- What a search can add to the player's own languages. Nothing in the US, where the game offers no choice either.
function Context.OtherLanguages()
	if GetCurrentRegionName() == "US" then
		return {}
	end
	local always, others = C_LFGList.GetDefaultLanguageSearchFilter() or {}, {}
	for _, language in ipairs(C_LFGList.GetAvailableLanguageSearchFilter() or {}) do
		others[language] = not always[language] or nil
	end
	return others
end

function Context.HasAllLanguages()
	local extra = ns.Character("filters").languages or {}
	for language in pairs(Context.OtherLanguages()) do
		if not extra[language] then
			return false
		end
	end
	return true
end

function Context.ToggleAllLanguages()
	ns.Character("filters").languages = not Context.HasAllLanguages() and Context.OtherLanguages() or nil
	Changed()
end

function Context.ToggleClass(class)
	ToggleIn("classes", class)
end

function Context.ToggleGroupClass(class)
	ToggleIn("hasClasses", class)
end

function Context.TogglePlaystyle(playstyle)
	ToggleIn("playstyles", playstyle)
end

-- What to search for

-- Without picks: everything for the player's level.
local function PickList()
	local ids = {}
	for id in pairs(Context.Picks()) do
		ids[#ids + 1] = id
	end
	if #ids == 0 and not ns.Character("allLevels") then
		ids = ns.Activities.InCategory(ns.Character("category"), UnitLevel("player"))
		if ns.Character("category") == QUESTS then
			for id in pairs(QuestZones()) do
				if not tContains(ids, id) then
					ids[#ids + 1] = id
				end
			end
		end
	end
	table.sort(ids)
	return ids
end

-- Everything a search depends on, as one text.
local function Wanted()
	local languages = {}
	for language in pairs(ns.Character("filters").languages or {}) do
		languages[#languages + 1] = language
	end
	table.sort(languages)
	return table.concat({
		tostring(ns.Character("category")), table.concat(PickList(), ","), table.concat(languages, ","),
	}, "/")
end

function Context.IsStale()
	return searchedFor ~= Wanted()
end

-- Nil lets the game use the player's own language.
local function SearchLanguages()
	local extra = ns.Character("filters").languages
	if not extra then
		return nil
	end
	local languages = CopyTable(C_LFGList.GetDefaultLanguageSearchFilter() or {})
	for language in pairs(extra) do
		languages[language] = true
	end
	return languages
end

function Context.Search()
	if not ns.Listings.Search(ns.Character("category"), PickList(), SearchLanguages()) then
		return false
	end
	searchedFor = Wanted()
	Changed()
	return true
end

ns.On("SEARCH_LOST", function()
	searchedFor = nil
end)

local function GroupChanged()
	if IsInRaid() then
		needsGroup = nil
	elseif manualNeeds and GroupMake() ~= needsGroup then
		manualNeeds = nil
	end
	ChangedByGame()
end
-- The US menu shows no languages, so one saved earlier could not be taken away there.
ns.RegisterEvent("PLAYER_LOGIN", function()
	if GetCurrentRegionName() == "US" then
		ns.Character("filters").languages = nil
	end
end)
ns.RegisterEvent("GROUP_ROSTER_UPDATE", GroupChanged)
ns.RegisterEvent("PLAYER_ROLES_ASSIGNED", GroupChanged)
ns.RegisterEvent("PARTY_LEADER_CHANGED", ChangedByGame)
ns.RegisterEvent("LFG_LIST_ACTIVE_ENTRY_UPDATE", function()
	if not IsInGroup() and not C_LFGList.HasActiveEntryInfo() then
		manualNeeds = nil
	end
	ChangedByGame()
end)
ns.RegisterEvent("PLAYER_LEVEL_UP", ChangedByGame)
ns.RegisterEvent("ZONE_CHANGED_NEW_AREA", ChangedByGame)
