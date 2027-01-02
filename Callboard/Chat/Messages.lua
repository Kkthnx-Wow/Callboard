--[[
	Addon: Callboard
	File: Chat/Messages.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: Writes what goes out: whispers that fit the group or player they are for, and
	posts for a channel.
]]

local _, ns = ...
local L = ns.L

local Messages = {}
ns.Messages = Messages

local ROLES = { "tank", "healer", "dps" }
local MAX_BYTES = 255 -- the game cuts longer lines without a word
local MOST_PLACES = 3 -- named in a post
local PARTY_SIZE = 5
local MOST_USED = 25 -- this many other lines are sent before one repeats

local drafts = {} -- the prepared line for each person, kept until it is sent
local used = {} -- lines sent lately, the oldest first

-- Filling in the {words}

local WIDE_COMMAS = { "，", "、", "；", "：" } -- several bytes each, so no pattern class takes them

-- An unknown {word} goes, together with the comma and space before it.
function Messages.Fill(template, facts)
	local text = template
	for _, comma in ipairs(WIDE_COMMAS) do
		text = text:gsub(comma .. "%s*{(%w+)}", function(word)
			return not facts[word] and "" or nil
		end)
	end
	text = text:gsub("([,;:]?%s*){(%w+)}", function(gap, word)
		local value = facts[word]
		return value and gap .. value or ""
	end)
	return strtrim(text)
end

-- "My gs is {gs}. Room?" says nothing while the number is unknown, so that part goes as a whole.
-- One that also has another {word} in it stays, and only loses the number.
local function WithoutUnknownGear(template, facts)
	local text = template
	for _, word in ipairs({ "gs", "ilvl" }) do
		if not facts[word] then
			text = text:gsub("[^.!?,;]*{" .. word .. "}[^.!?,;]*[.!?,;]?", function(part)
				local others = part:gsub("{(%w+)}", function(name)
					return (name == "gs" or name == "ilvl") and not facts[name] and "" or nil
				end)
				return not others:find("{") and "" or nil
			end)
		end
	end
	if text == template then
		return template
	end
	text = strtrim((text:gsub("[,;]%s*$", "")))
	return text ~= "" and text or template
end

-- Cuts between letters, as some letters are longer than one byte.
function Messages.Cut(text, limit)
	limit = limit or MAX_BYTES
	if #text <= limit then
		return text
	end
	while limit > 0 and text:byte(limit + 1) >= 128 and text:byte(limit + 1) < 192 do
		limit = limit - 1
	end
	return text:sub(1, limit)
end

-- The place to name: one the player picked, or else the first. An invite is always for the own pick.
local function ActivityID(entry)
	local picks, chosen = ns.Context.Picks(), entry.rank and entry.rank.first or entry.activities[1]
	if not picks[chosen or 0] then
		if entry.kind == "player" then
			chosen = next(picks) or chosen
		end
		for _, id in ipairs(entry.activities) do
			if picks[id] then
				chosen = id
				break
			end
		end
	end
	return chosen
end

local function ActivityName(entry)
	local chosen = ActivityID(entry)
	local info = chosen and ns.Activities.Info(chosen)
	return info and info.name
end

-- The names of the roles that are in both sets, or nil.
local function RoleNames(roles, wanted)
	local names = {}
	for _, role in ipairs(ROLES) do
		if roles and roles[role] and (not wanted or wanted[role]) then
			names[#names + 1] = L.MESSAGE_ROLES[role]
		end
	end
	return #names > 0 and table.concat(names, "/") or nil
end

local function MyFacts(entry)
	local roles, gear = ns.Context.Roles(), ns.Gear.Own()
	return {
		level = UnitLevel("player"), class = (UnitClass("player")),
		role = RoleNames(roles, entry.wants) or RoleNames(roles), activity = ActivityName(entry),
		gs = ns.Gear.Words({ score = gear.score }), ilvl = ns.Gear.Words({ level = gear.level }),
	}
end

-- A role the group has no room for is not named.
local function TheirFacts(entry)
	return {
		class = entry.class and LOCALIZED_CLASS_NAMES_MALE[entry.class],
		role = RoleNames(entry.roles, ns.Context.Needs()), activity = ActivityName(entry),
	}
end

-- The player's gear at the end of what they ask

local ENDS = { ".", "!", "?", "。", "！", "？" }

local function EndsSentence(text)
	for _, mark in ipairs(ENDS) do
		if text:sub(-#mark) == mark then
			return true
		end
	end
	return false
end

-- Nil when it is switched off, unknown, or the template has a place for it.
local function GearWords(template)
	local mode = ns.Account("gearInWhispers")
	if template:find("{gs}", 1, true) or template:find("{ilvl}", 1, true) then
		return nil
	end
	local gear, isBoth = ns.Gear.Own(), mode == "both"
	return ns.Gear.Words({ score = (isBoth or mode == "score") and gear.score or nil, level = (isBoth or mode == "level") and gear.level or nil })
end

-- Fills in a line for a group or player. Too long, it loses its own end and not the gear.
-- Also returns its length before the cut.
local function Write(kind, template, facts)
	local text, ending = Messages.Fill(WithoutUnknownGear(template, facts), facts), ""
	local gear = kind == "group" and text ~= "" and GearWords(template)
	if gear then
		ending = (EndsSentence(text) and " " or L.COMMA) .. gear
	end
	return Messages.Cut(text, MAX_BYTES - #ending) .. ending, #text + #ending
end

-- Prepared lines

local function WasTogether(entry)
	local person = ns.People.Known(entry.name)
	return person ~= nil and person.groups > 0
end

-- A row can hold a post that looked for the opposite: members, while its writer is listed alone.
local function SaidInChat(entry)
	return entry.chatText ~= nil and (entry.chatKind or entry.kind) == entry.kind
end

-- The sets of Phrases that say something true about this group.
local function AskSets(entry)
	if ns.Contacts.State(entry.name, time()) == "asked" then
		return { "again" }
	end
	local place = ActivityID(entry)
	if place and ns.Access.HasKey(place) then -- worth more to the group than anything else
		return { "key" }
	end
	local sets = { "any" }
	local size = entry.maxMembers
	if entry.wants and RoleNames(ns.Context.Roles(), entry.wants) then
		sets[#sets + 1] = "role"
		if size and entry.numMembers == size - 1 then
			sets[#sets + 1] = "last"
		end
	end
	if size and size > PARTY_SIZE then
		sets[#sets + 1] = "raid"
	end
	if SaidInChat(entry) then
		sets[#sets + 1] = "chat"
	end
	if WasTogether(entry) then
		sets[#sets + 1] = "known"
	end
	return sets
end

local function InviteSets(entry)
	if entry.whisper then
		return { "wrote" }
	elseif entry.source == "recent" then -- not looking for a group, as far as we know
		return { "known" }
	end
	local sets, needs = { "any" }, ns.Context.Needs()
	local fits = needs ~= nil and RoleNames(entry.roles, needs) ~= nil
	if fits then
		sets[#sets + 1] = "role"
	end
	if fits and ns.Context.OpenSpots() == 1 then
		sets[#sets + 1] = "last"
	end
	if SaidInChat(entry) then
		sets[#sets + 1] = "chat"
	end
	if WasTogether(entry) then
		sets[#sets + 1] = "known"
	end
	return sets
end

local function AllKnown(line, facts)
	for word in line:gmatch("{(%w+)}") do
		if not facts[word] then
			return false
		end
	end
	return true
end

-- Every line that is true for this entry, with what to fill in.
local function Fitting(entry)
	local isPlayer = entry.kind == "player"
	local facts = isPlayer and TheirFacts(entry) or MyFacts(entry)
	local phrases, lines = ns.Phrases[isPlayer and "invite" or "ask"], {}
	for _, set in ipairs(isPlayer and InviteSets(entry) or AskSets(entry)) do
		for _, line in ipairs(phrases[set]) do
			if AllKnown(line, facts) then
				lines[#lines + 1] = line
			end
		end
	end
	return lines, facts
end

-- Those not sent lately, or all of them when every one was. Shuffled.
local function Shuffled(lines)
	local resting, fresh = {}, {}
	for _, line in ipairs(used) do
		resting[line] = true
	end
	for _, line in ipairs(lines) do
		if not resting[line] then
			fresh[#fresh + 1] = line
		end
	end
	fresh = #fresh > 0 and fresh or lines
	for i = #fresh, 2, -1 do
		local other = math.random(i)
		fresh[i], fresh[other] = fresh[other], fresh[i]
	end
	return fresh
end

local function DraftID(entry)
	return entry.kind .. "/" .. (entry.name or "")
end

-- The same line until it is sent, so that the tooltip shows what a click will say.
local function Draft(entry)
	local lines, facts = Fitting(entry)
	local id = DraftID(entry)
	if not tContains(lines, drafts[id]) then
		drafts[id] = Shuffled(lines)[1]
	end
	return drafts[id], facts
end

-- Some lines to choose from, filled in. Also returns them as they are in Phrases.
function Messages.Choices(entry, most)
	local lines, facts = Fitting(entry)
	lines = Shuffled(lines)
	local texts = {}
	for i = 1, math.min(#lines, most) do
		texts[i] = Write(entry.kind, lines[i], facts)
	end
	return texts, lines
end

-- line: the one that was sent, if it is not the prepared one.
function Messages.Used(entry, line)
	local id = DraftID(entry)
	used[#used + 1] = line or drafts[id]
	drafts[id] = nil
	if #used > MOST_USED then
		table.remove(used, 1)
	end
end

-- Whole messages

local function OwnFacts(entry)
	local facts = MyFacts(entry)
	facts.activity = facts.activity or (entry.kind == "player" and L.OUR_GROUP or L.YOUR_GROUP)
	return facts
end

-- The player's own message, or a prepared one while they have none.
function Messages.Message(entry)
	local own = ns.Account(entry.kind == "player" and "inviteMessage" or "askMessage")
	if own ~= "" then
		return (Write(entry.kind, own, OwnFacts(entry)))
	end
	local line, facts = Draft(entry)
	return line and (Write(entry.kind, line, facts)) or ""
end

-- What a message would say about one of the player's own picks. Also returns its length before the cut.
function Messages.Preview(kind, template)
	local activity = next(ns.Context.Picks()) or ns.Activities.InCategory(ns.Character("category"))[1]
	return Write(kind, template, OwnFacts({ kind = kind, activities = { activity } }))
end

-- Also returns the group size, when all of them agree on it.
local function PlaceNames(picks)
	local infos, names, size = {}, {}, nil
	for id in pairs(picks) do
		infos[#infos + 1] = ns.Activities.Info(id)
	end
	table.sort(infos, function(a, b)
		return a.name < b.name
	end)
	for i, info in ipairs(infos) do
		if i <= MOST_PLACES then
			names[i] = info.name
		end
		size = (i == 1 or size == info.maxMembers) and info.maxMembers or nil
	end
	return table.concat(names, "/"), size
end

-- What to write in a chat channel: who the group still needs, or what the player offers.
function Messages.Advert(context)
	local places, size = PlaceNames(context.picks)
	if not context.leading then
		local me = strtrim(L.ADVERT_SELF:format(context.level, (UnitClass("player")), RoleNames(context.roles) or ""))
		return L.LF_GROUP .. " " .. (places ~= "" and places .. ", " or "") .. me
	end
	local open = size and size - math.max(1, GetNumGroupMembers())
	local needs = open ~= 0 and RoleNames(context.needs)
	local details = {}
	details[#details + 1] = places ~= "" and places or nil
	details[#details + 1] = needs and L.ADVERT_NEEDS:format(needs) or nil
	return (open and open > 0 and L.LF_MORE:format(open) or L.LF_ANY) .. " " .. table.concat(details, ", ")
end
