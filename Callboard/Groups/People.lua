--[[
	Addon: Callboard
	File: Groups/People.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: Remembers who the player has grouped with and what they noted about them.
	Nothing of it leaves the account.
]]

local _, ns = ...
local Readable = ns.Readable

local People = {}
ns.People = People

local SAME_GROUP = 7200 -- seen again within this many seconds counts as the same evening
local KEEP = 90 * 86400

local members = {} -- names in the group right now, without the player
local leftAt = {} -- when they were last seen leaving, by name
local hasLooked = false

function People.FullName(unit)
	local first, last = UnitName(unit)
	first, last = Readable(first), Readable(last)
	if first == UNKNOWNOBJECT then -- not loaded yet
		return nil
	end
	if first and last and last ~= "" then
		return first .. Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR .. last
	end
	return first
end

function People.InGroup(name)
	return members[name] or false
end

-- { groups, at, class, level, place, good, note }, or nil for a stranger.
function People.Known(name)
	return name and ns.Account("people")[name]
end

local function IsLater(a, b)
	if a.person.at ~= b.person.at then
		return a.person.at > b.person.at
	end
	return a.name < b.name
end

-- The latest first. Runs with every redraw, so it keeps only the few it needs instead of sorting all.
function People.Recent(most)
	local recent = {}
	for name, person in pairs(ns.Account("people")) do
		local last = recent[most]
		if person.groups > 0 and (not last or person.at >= last.person.at) then
			local new, i = { name = name, person = person }, #recent + 1
			while i > 1 and IsLater(new, recent[i - 1]) do
				recent[i] = recent[i - 1]
				i = i - 1
			end
			recent[i] = new
			recent[most + 1] = nil
		end
	end
	return recent
end

-- What the player says about someone

local function Change(name, key, value)
	local people = ns.Account("people")
	local person = people[name] or { groups = 0, at = time() }
	person[key] = value
	people[name] = (person.groups > 0 or person.good or person.note) and person or nil
	ns.Fire("PEOPLE_CHANGED")
end

function People.ToggleGood(name)
	local person = People.Known(name)
	Change(name, "good", not (person and person.good) or nil)
end

function People.SetNote(name, text)
	text = strtrim(text)
	Change(name, "note", text ~= "" and text or nil)
end

-- Noticing who is there

-- isNew: they were not in the group a moment ago. Not known on the first look after a reload.
local function Remember(name, unit, place, isNew)
	local people, now = ns.Account("people"), time()
	local person = people[name] or { groups = 0, at = 0 }
	if person.groups == 0 or (isNew and now - math.max(person.at, leftAt[name] or 0) >= SAME_GROUP) then
		person.groups = person.groups + 1
		person.place = nil
	end
	person.at = now
	person.class = Readable((select(2, UnitClass(unit)))) or person.class
	local level = Readable(UnitLevel(unit), 0)
	person.level = level > 0 and level or person.level
	person.place = place or person.place
	people[name] = person
end

local function NoteWhoLeft(before)
	for name in pairs(before) do
		if not members[name] then
			leftAt[name] = time()
		end
	end
end

local function LookAround()
	local before, isFirst = members, not hasLooked
	members = {}
	if not IsInGroup() then
		NoteWhoLeft(before)
		hasLooked = true
		return
	end
	local inInstance, kind = IsInInstance()
	local isDungeon = inInstance and (kind == "party" or kind == "raid")
	local place = isDungeon and Readable((GetInstanceInfo())) or nil
	local prefix, me = IsInRaid() and "raid" or "party", People.FullName("player")
	local isComplete = true
	for i = 1, GetNumGroupMembers() do
		local unit = prefix .. i
		local name = UnitExists(unit) and People.FullName(unit)
		isComplete = isComplete and name ~= nil
		if name and name ~= me then
			members[name] = true
			if not inInstance or isDungeon then
				Remember(name, unit, place, not isFirst and not before[name])
			end
		end
	end
	NoteWhoLeft(before)
	hasLooked = hasLooked or isComplete -- names may load a moment after the login
end

local function Prune()
	local people, now = ns.Account("people"), time()
	for name, person in pairs(people) do
		if name == UNKNOWNOBJECT or type(person) ~= "table" or type(person.at) ~= "number" or type(person.groups) ~= "number"
			or (now - person.at >= KEEP and not person.good and not person.note) then
			people[name] = nil
		end
	end
end

ns.RegisterEvent("PLAYER_LOGIN", Prune)
ns.RegisterEvent("PLAYER_ENTERING_WORLD", LookAround)
ns.RegisterEvent("GROUP_ROSTER_UPDATE", LookAround)
ns.RegisterEvent("UNIT_NAME_UPDATE", function(unit)
	if unit:find("^party%d") or unit:find("^raid%d") then
		LookAround()
	end
end)
