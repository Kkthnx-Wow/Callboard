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

local SEPARATOR = Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR
local SAME_GROUP = 7200 -- seen again within this many seconds counts as the same evening
local KEEP = 90 * 86400

local members = {} -- names in the group right now, without the player
local leftAt = {} -- when they were last seen leaving, by name
local hasLooked = false

-- Nil until the whole name is known. A first name alone can belong to someone else.
function People.ContactName(name)
	name = Readable(name)
	if not name or name == "" or name == UNKNOWNOBJECT then
		return nil
	end
	if RegionalUniqueNamesEnabled() then
		local first, last = name:find(SEPARATOR, 1, true)
		if not first or first == 1 or last == #name then
			return nil
		end
	end
	return name
end

function People.FullName(unit)
	local first, last = UnitNameUnmodified(unit)
	if not canaccessvalue(first) or not canaccessvalue(last) or not first or first == "" then
		return nil
	end
	local unknown = UNKNOWNOBJECT
	if first == unknown or (last and last == unknown) then
		return nil
	end
	if last and last ~= "" then
		return first .. SEPARATOR .. last
	end
	-- Some responses already contain the joined full name.
	return People.ContactName(first)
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
	local raid, me = IsInRaid(), People.FullName("player")
	local prefix = raid and "raid" or "party"
	local isComplete = true
	-- Raid tokens include the player. Party tokens start with the first companion.
	for i = 1, GetNumGroupMembers() - (raid and 0 or 1) do
		local unit = prefix .. i
		local name = UnitExists(unit) and People.FullName(unit)
		if not name then
			isComplete = false
		end
		if name and name ~= me then
			members[name] = true
			if not inInstance or isDungeon then
				Remember(name, unit, place, not isFirst and not before[name])
			end
		end
	end
	NoteWhoLeft(before)
	hasLooked = hasLooked or isComplete -- names may load a moment after the login
	ns.Fire("MEMBERS_READ", members)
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
