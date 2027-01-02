--[[
	Addon: Callboard
	File: Groups/Board.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: Merges listings and chat posts into one list, drops old ones, filters and ranks
	them. The only file that knows both sources.
]]

local _, ns = ...
local L = ns.L

local Board = {}
ns.Board = Board

local ROLES = { "tank", "healer", "dps" }
local RAIDS = 114 -- the game's category
local DUNGEON_SIZE = 5
local AGE_STEP = 2
local FADE_AFTER, DROP_AFTER = 300, 600
local MOST_RECENT = 20
local SELLER_GAP = 10 -- this far below the lowest place listed, a leader counts as a seller
local SMALL_GROUP = 5 -- more people than this have joined for a real raid
-- Classes that deal damage only from afar.
Board.RANGED = { HUNTER = true, MAGE = true, PRIEST = true, WARLOCK = true }
local WROTE, QUEST, THERE, NEAR, YES, UNKNOWN, NO = 3, 3, 4, 3, 2, 1, 0

-- Ranking

-- Which roles are open. Only a dungeon group has a fixed make-up: a tank and a healer, and damage for the rest.
function Board.Missing(filled, maxMembers)
	if not filled or maxMembers ~= DUNGEON_SIZE then
		return nil
	end
	local places = maxMembers - filled.tank - filled.healer - filled.dps
	local tank, healer = places > 0 and filled.tank == 0, places > 0 and filled.healer == 0
	return { tank = tank, healer = healer, dps = places > (tank and 1 or 0) + (healer and 1 or 0) }
end

-- Do any of the roles one side has match what the other side wants? Second return: which.
local function MatchRoles(have, want)
	if not have or not want then
		return UNKNOWN
	end
	local answer, any = NO, false
	for _, role in ipairs(ROLES) do
		if have[role] then
			any = true
			if want[role] then
				return YES, role
			elseif want[role] == nil then
				answer = UNKNOWN
			end
		end
	end
	return any and answer or UNKNOWN
end

-- "tank or healer", what a group still wants when it has no room for the player's role.
local function OtherRoles(wants)
	local words = {}
	for _, role in ipairs(ROLES) do
		if wants[role] then
			words[#words + 1] = L.ROLE_WORDS[role]
		end
	end
	return #words > 0 and table.concat(words, L.EITHER) or nil
end

local function RoleAnswer(entry, context)
	if entry.kind == "player" then
		return MatchRoles(entry.roles, context.needs)
	end
	return MatchRoles(context.roles, entry.wants)
end

local function PickAnswer(entry, picks)
	if not next(picks) or #entry.activities == 0 then
		return UNKNOWN
	end
	for _, id in ipairs(entry.activities) do
		if picks[id] then
			return YES
		end
	end
	return NO
end

-- Someone listed for several things is judged by those that matter to the player: what is picked, or
-- else what is for the player's level. With nothing of the kind, or with all levels shown, all count.
local function Focus(entry, context)
	local fits = false
	for _, id in ipairs(entry.activities) do
		if context.picks[id] then
			return "picked"
		end
		fits = fits or ns.Activities.FitsLevel(id, context.level) == true
	end
	return fits and not context.allLevels and "level" or nil
end

local function Matters(id, focus, context)
	if focus == "picked" then
		return context.picks[id] == true
	end
	return not focus or ns.Activities.FitsLevel(id, context.level) == true
end

-- The activity to name, best one whose level fits, since the reasons speak of that one.
function Board.First(entry, context, focus)
	focus = focus or Focus(entry, context)
	local level = context.level
	if entry.kind == "player" then
		level = entry.level
	end
	local first
	for _, id in ipairs(entry.activities) do
		if Matters(id, focus, context) then
			if ns.Activities.FitsLevel(id, level) then
				return id
			end
			first = first or id
		end
	end
	return first
end

local function LevelAnswer(entry, context, focus)
	local level = context.level
	if entry.kind == "player" then
		level = entry.level
	end
	local answer = #entry.activities == 0 and UNKNOWN or NO
	for _, id in ipairs(entry.activities) do
		local fits = Matters(id, focus, context) and ns.Activities.FitsLevel(id, level)
		if fits then
			return YES
		elseif fits == nil then
			answer = UNKNOWN
		end
	end
	return answer
end

-- Is it about a quest the player still has to do?
local function IsForMyQuest(entry)
	if not entry.quests then
		return false
	end
	for _, id in ipairs(entry.quests) do
		if C_QuestLog.IsOnQuest(id) and not C_QuestLog.IsComplete(id) then
			return true
		end
	end
	return false
end

-- A friend, a good player or someone from an earlier group. Second return: why.
local function KnownAnswer(entry)
	local person = ns.People.Known(entry.name)
	if entry.relation then
		return YES, entry.relation == "friend" and L.FRIEND or L.GUILD
	elseif person and person.good then
		return YES, L.GOOD
	elseif person and person.groups > 0 then
		return UNKNOWN, L.GROUPED[person.groups] or L.GROUPED_TIMES:format(person.groups)
	end
	return NO
end

-- Who is near the place can start soon, wherever the player is. Second return: why.
local function ZoneAnswer(entry, context, focus)
	if not entry.zone then
		return UNKNOWN
	end
	local isNear = false
	for _, id in ipairs(entry.activities) do
		local nearness = Matters(id, focus, context) and ns.Activities.Nearness(id, entry.zone)
		if nearness == "there" then
			return THERE, L.ALREADY_THERE
		end
		isNear = isNear or nearness == "entrance"
	end
	if isNear then
		return NEAR, L.IN_ZONE:format(entry.zone)
	end
	if entry.zone == context.zone then
		return YES, L.YOUR_ZONE
	end
	return NO
end

local function Fullness(entry)
	if entry.kind == "group" and entry.numMembers and entry.maxMembers then
		return entry.numMembers / entry.maxMembers
	end
	return 0
end

-- Stays the same when a listing changes or its leader's name comes in.
function Board.RowID(entry)
	return entry.partyGUID or entry.key
end

-- Seven sort keys, most important first. Fills the table it is given, so redrawing a long list leaves less garbage.
local function Rank(entry, context, rank)
	rank = rank or {}
	local roleAnswer, role = RoleAnswer(entry, context)
	local knownAnswer, known = KnownAnswer(entry)
	local focus = Focus(entry, context)
	rank[1], rank[2] = entry.whisper and WROTE or PickAnswer(entry, context.picks), roleAnswer
	rank[3], rank[4] = IsForMyQuest(entry) and QUEST or LevelAnswer(entry, context, focus), knownAnswer
	rank[5], rank[7] = Fullness(entry), entry.at or 0
	rank[6], rank.where = ZoneAnswer(entry, context, focus)
	local others = roleAnswer == NO and entry.kind ~= "player" and OtherRoles(entry.wants)
	rank.others = others and L.NEEDS:format(others) or nil
	rank.role, rank.known, rank.tie = role, known, Board.RowID(entry)
	rank.first = Board.First(entry, context, focus)
	rank.gear, rank.hasGear = ns.Gear.Reason(entry)
	rank.key, rank.lacks, rank.saved = nil, nil, nil
	for _, id in ipairs(entry.kind == "group" and entry.activities or {}) do
		if Matters(id, focus, context) then
			local key, lacks, saved = ns.Access.Reasons(id)
			rank.key, rank.lacks, rank.saved = rank.key or key, rank.lacks or lacks, rank.saved or saved
		end
	end
	return rank
end

local function Before(a, b)
	for i = 1, 7 do
		if a[i] ~= b[i] then
			return a[i] > b[i]
		end
	end
	return a.tie < b.tie
end

local function ReasonsFrom(entry, rank, reasons)
	local isPlayer = entry.kind == "player"
	reasons = reasons and wipe(reasons) or {}
	if entry.whisper then
		reasons[1] = L.WROTE
	end
	if rank.role then
		local word = L.ROLE_WORDS[rank.role]
		reasons[#reasons + 1] = isPlayer and word or L.NEEDS:format(word)
	end
	reasons[#reasons + 1] = rank.others
	reasons[#reasons + 1] = rank.gear
	if rank[3] == QUEST then
		reasons[#reasons + 1] = L.YOUR_QUEST
	elseif rank[3] == YES then
		reasons[#reasons + 1] = isPlayer and L.RIGHT_LEVEL or L.YOUR_LEVEL
	end
	if rank.known then
		reasons[#reasons + 1] = rank.known
	end
	reasons[#reasons + 1] = rank.where
	reasons[#reasons + 1] = rank.key
	reasons[#reasons + 1] = rank.lacks
	reasons[#reasons + 1] = rank.saved
	return reasons
end

function Board.Compare(a, b, context)
	return Before(Rank(a, context), Rank(b, context))
end

function Board.Reasons(entry, context)
	return ReasonsFrom(entry, Rank(entry, context))
end

-- What is on the board

local listings, chats, whispers = {}, {}, {} -- by resultID; by full name; by full name
local searched, searchedCategory, searchWasOwn = false, nil, false

function Board.SetListings(entries, categoryID, own)
	listings = {}
	for _, entry in ipairs(entries) do
		listings[entry.resultID] = entry
	end
	searched, searchedCategory, searchWasOwn = true, categoryID, own
	ns.Fire("BOARD_CHANGED")
end

-- Used while the game hides them. What was searched stays known.
function Board.ClearListings()
	listings = {}
	ns.Fire("BOARD_CHANGED")
end

function Board.HasListing(resultID)
	return listings[resultID] ~= nil
end

-- What a post or listing seen earlier says by now. Another search can give the same party another number.
function Board.Current(entry)
	if entry.source == "chat" then
		return chats[entry.name]
	end
	local id, listing = Board.RowID(entry), listings[entry.resultID]
	if listing and Board.RowID(listing) == id then
		return listing
	end
	for _, other in pairs(listings) do
		if Board.RowID(other) == id then
			return other
		end
	end
end

-- After another search the same number can mean another group.
function Board.IsListed(entry)
	local listing = listings[entry.resultID]
	return listing ~= nil and Board.RowID(listing) == Board.RowID(entry)
end

function Board.IsSearched(categoryID)
	return searched and searchedCategory == categoryID
end

-- The game gives ages in whole seconds, so reading a listing again would shift its time and its row.
function Board.UpdateListing(entry)
	local old = listings[entry.resultID]
	if old then
		entry.isNew = old.isNew
		if math.abs(entry.at - old.at) < AGE_STEP then
			entry.at = old.at
		end
	end
	listings[entry.resultID] = entry
	ns.Fire("BOARD_CHANGED", true)
end

function Board.RemoveListing(resultID)
	if listings[resultID] then
		listings[resultID] = nil
		ns.Fire("BOARD_CHANGED", true)
	end
end

local function DropOld(entries, now)
	local dropped = false
	for name, entry in pairs(entries) do
		if now - entry.at >= DROP_AFTER then
			entries[name] = nil
			dropped = true
		end
	end
	return dropped
end

-- Returns whether it was kept.
function Board.AddChat(entry)
	DropOld(chats, entry.at)
	local before = chats[entry.name]
	if entry.isQuest and before and not before.isQuest then
		return false -- a dungeon or raid is the bigger wish
	end
	chats[entry.name] = entry
	ns.Fire("BOARD_CHANGED")
	return true
end

-- Each number keeps the time it was told, so a later "inv?" does not make an old one look new.
local function RememberGear(entry, before)
	local gear, old = entry.gear or {}, before and before.gear or {}
	entry.scoreAt = gear.score and entry.at or before and before.scoreAt
	entry.levelAt = gear.level and entry.at or before and before.levelAt
	local score, level = gear.score or old.score, gear.level or old.level
	entry.gear = (score or level) and { score = score, level = level } or nil
end

-- What someone wrote joins the row they have. With standsAlone they get one without having any.
function Board.AddWhisper(entry, standsAlone)
	DropOld(whispers, entry.at)
	local before = whispers[entry.name]
	RememberGear(entry, before)
	entry.standsAlone = standsAlone or (before and before.standsAlone) or false
	if before then
		entry.roles = entry.roles or before.roles
		if #entry.activities == 0 then
			entry.activities = before.activities
		end
	end
	whispers[entry.name] = entry
	ns.Fire("BOARD_CHANGED")
end

function Board.ClearChat()
	chats, whispers = {}, {}
	ns.Fire("BOARD_CHANGED")
end

function Board.Expire(now)
	local chatsDropped, whispersDropped = DropOld(chats, now), DropOld(whispers, now)
	if chatsDropped or whispersDropped then
		ns.Fire("BOARD_CHANGED")
	end
end

-- Filters

local SWITCHES = { "needsMyRole", "hasTank", "hasHealer", "noBosses", "friendsOnly", "noMyClass", "welcomesNew", "levelSpan", "source" }

function Board.ActiveFilters(filters)
	local count = 0
	for _, key in ipairs({ "languages", "classes", "hasClasses", "playstyles" }) do
		if filters[key] and next(filters[key]) then
			count = count + 1
		end
	end
	for _, key in ipairs(SWITCHES) do
		if filters[key] then
			count = count + 1
		end
	end
	return count
end

local function LacksRole(entry, role)
	return entry.filled and entry.filled[role] == 0 and (entry.unassigned or 0) == 0
end

-- Asking the game about every member takes time, so each listing is asked for once.
local function HasMyClass(entry, context)
	local listing = listings[entry.resultID] or entry -- a merged row is a new copy each time
	if listing.hasMyClass == nil then
		listing.hasMyClass = ns.Listings.HasClass(listing, context.class)
	end
	return listing.hasMyClass
end

-- Is one of these classes missing? A group with someone unreadable may have it.
local function LacksClass(entry, classes)
	local listing = listings[entry.resultID]
	if not listing then
		return false
	end
	if not listing.classes then
		listing.classes, listing.hasUnknownClass = ns.Listings.Classes(listing)
	end
	for class in pairs(classes) do
		if not listing.classes[class] then
			return not listing.hasUnknownClass
		end
	end
	return false
end

local function IsWrongClass(entry, classes)
	return entry.kind == "player" and entry.class and next(classes) and not classes[entry.class]
end

local function IsWrongPlaystyle(entry, playstyles)
	return entry.playstyle and next(playstyles) and not playstyles[entry.playstyle]
end

-- Hides only what is known not to match.
local function Passes(entry, rank, filters, context)
	if filters.needsMyRole and rank[2] == NO then return false end
	if filters.hasTank and LacksRole(entry, "tank") then return false end
	if filters.hasHealer and LacksRole(entry, "healer") then return false end
	if filters.noBosses and (entry.bossesDefeated or 0) > 0 then return false end
	if filters.friendsOnly and rank[4] ~= YES then return false end
	if filters.classes and IsWrongClass(entry, filters.classes) then return false end
	if filters.playstyles and not entry.whisper and IsWrongPlaystyle(entry, filters.playstyles) then return false end
	if filters.noMyClass and entry.kind == "group" and HasMyClass(entry, context) then return false end
	if filters.hasClasses and entry.kind == "group" and LacksClass(entry, filters.hasClasses) then return false end
	if filters.welcomesNew and not entry.whisper and not entry.welcomesNew then return false end
	if filters.source and not entry.whisper and entry.source ~= "both" and entry.source ~= filters.source then return false end
	if filters.levelSpan and entry.kind == "player" and entry.level
		and math.abs(entry.level - context.level) > filters.levelSpan then
		return false
	end
	return true
end

-- Is it about something for the player's own level, a quest of theirs, or something picked?
local function IsForMyLevel(entry, context)
	if context.allLevels or #entry.activities == 0 or IsForMyQuest(entry) then
		return true
	end
	for _, id in ipairs(entry.activities) do
		if context.picks[id] or (context.questZones and context.questZones[id]) or ns.Activities.FitsLevel(id, context.level) ~= false then
			return true
		end
	end
	return false
end

-- The game keeps the words of a listing from addons, but sellers use new characters.
-- One that is far too low for every place it lists can't be going there.
local function IsSeller(entry)
	if not entry.resultID or (entry.level or 0) < 1 or entry.relation or entry.whisper or #entry.activities == 0
		or (entry.numMembers or 0) > SMALL_GROUP or not ns.Account("hideSellers") then
		return false
	end
	for _, id in ipairs(entry.activities) do
		local info = ns.Activities.Info(id)
		if not info or entry.level + SELLER_GAP > (info.minLevel or 0) then
			return false
		end
	end
	local person = entry.name and ns.People.Known(entry.name)
	return not (person and (person.good or person.groups > 0))
end

-- Building the list

-- Two sources speak of the same group when they name the same place, or one names none.
local function IsSameGroup(listing, chat)
	if #listing.activities == 0 or #chat.activities == 0 then
		return true
	end
	for _, id in ipairs(chat.activities) do
		if tContains(listing.activities, id) then
			return true
		end
	end
	return false
end

-- The listing whose row a post goes into, or the post itself.
function Board.ShownAs(chat)
	for _, listing in pairs(listings) do
		if listing.name == chat.name and IsSameGroup(listing, chat) then
			return listing
		end
	end
	return chat
end

local function Joined(a, b)
	if not a or not b then
		return a or b
	end
	local both = CopyTable(a)
	for _, value in ipairs(b) do
		both[#both + 1] = value
	end
	return both
end

-- The newer of what someone posted and whispered, number by number.
local function PlayerGear(post, whisper)
	local gear, told = post.gear, whisper.gear
	if not gear or not told then
		return gear or told
	end
	local score, level = gear.score, gear.level
	if told.score and (not score or whisper.scoreAt >= post.at) then
		score = told.score
	end
	if told.level and (not level or whisper.levelAt >= post.at) then
		level = told.level
	end
	return { score = score, level = level }
end

-- Joins a listing or post with what else its writer said.
local function Merged(base, chat, whisper)
	if not chat and not whisper then
		return base
	end
	local entry = {}
	for key, value in pairs(base) do
		entry[key] = value
	end
	if chat then
		entry.source, entry.chatText, entry.chatKind = "both", chat.chatText, chat.kind
		entry.at = math.max(entry.at or 0, chat.at)
		entry.zone = entry.zone or chat.zone
		entry.quests = Joined(entry.quests, chat.quests)
		entry.class, entry.level = entry.class or chat.class, entry.level or chat.level
		if chat.kind == entry.kind then -- what a group wants is not what its leader has
			entry.wants, entry.roles, entry.gear = entry.wants or chat.wants, entry.roles or chat.roles, chat.gear
		end
	end
	if whisper then
		entry.whisper = whisper.whisper
		entry.at = math.max(entry.at or 0, whisper.at)
		entry.class, entry.level = entry.class or whisper.class, entry.level or whisper.level
		if entry.kind == "player" then
			entry.roles = entry.roles or whisper.roles
			entry.gear = PlayerGear(chat and chat.kind == "player" and chat or base, whisper)
		end
	end
	return entry
end

-- A raid has no fixed make-up, so the game never says which roles are open. Whoever leads a group is not looking for one.
local function IsPickedRaid(entry, context)
	if entry.kind ~= "group" or (context.leading and IsInGroup()) then
		return false
	end
	for _, id in ipairs(entry.activities) do
		local info = context.picks[id] and ns.Activities.Info(id)
		if info and info.category == RAIDS then
			return true
		end
	end
	return false
end

-- Would the list show it, for a picked activity and with a fitting role? For a raid the role may be unknown.
function Board.Matches(entry, context, filters)
	local shown = entry.source == "chat" and Board.ShownAs(entry) or entry
	if shown ~= entry and shown.kind == entry.kind then -- the row says what both know, so both decide
		entry = Merged(shown, entry)
	end -- a leader still alone is listed as a player, so there the post alone says what they look for
	if entry.name and (ns.Account("hiddenPlayers")[entry.name] or ns.People.InGroup(entry.name)) or IsSeller(shown) then
		return false
	end
	local rank = Rank(entry, context)
	local fitsRole = rank[2] == YES or (rank[2] == UNKNOWN and IsPickedRaid(entry, context))
	return rank[1] == YES and fitsRole and Passes(entry, rank, filters, context)
end

local function InCategory(entry, categoryID)
	for _, id in ipairs(entry.activities) do
		local info = ns.Activities.Info(id)
		if info and info.category == categoryID then
			return true
		end
	end
	return false
end

-- Whoever the player grouped with lately, as rows of their own. Folded, they are only counted.
local function Recent(now, isFolded)
	local rows, hiddenPlayers = {}, ns.Account("hiddenPlayers")
	for _, recent in ipairs(ns.People.Recent(MOST_RECENT)) do
		local person, name = recent.person, recent.name
		if isFolded and not hiddenPlayers[name] then
			rows[#rows + 1] = recent
		elseif not hiddenPlayers[name] then
			local reasons = { L.GROUPED[person.groups] or L.GROUPED_TIMES:format(person.groups) }
			reasons[2] = person.good and L.GOOD or nil
			rows[#rows + 1] = {
				key = name, name = name, kind = "player", source = "recent", activities = {}, class = person.class,
				level = person.level, place = person.place, at = now - (time() - person.at), reasons = reasons,
				rank = { tie = "recent/" .. name },
			}
		end
	end
	return rows
end

-- Calls Visit(entry, isForMyLevel, isSeller) for every row of the chosen category that nobody hid.
local function EachRow(context, Visit)
	local hiddenPlayers = ns.Account("hiddenPlayers")
	local merged, used = {}, {} -- names whose post is in a listing's row; who has a row for their whisper

	local function Add(entry)
		if not entry.name or not (hiddenPlayers[entry.name] or ns.People.InGroup(entry.name)) then
			Visit(entry, entry.whisper ~= nil or IsForMyLevel(entry, context), IsSeller(entry))
		end
	end

	if Board.IsSearched(context.category) then
		for _, listing in pairs(listings) do
			local name = listing.name
			if name then
				used[name] = true
				local chat = chats[name]
				merged[name] = chat ~= nil and IsSameGroup(listing, chat)
				Add(Merged(listing, merged[name] and chat, whispers[name]))
			else
				Add(listing)
			end
		end
	end
	for name, chat in pairs(chats) do
		local whisper = not used[name] and whispers[name]
		if not merged[name] and (whisper or InCategory(chat, context.category)) then
			used[name] = true
			Add(Merged(chat, nil, whisper))
		end
	end
	for name, whisper in pairs(whispers) do
		if whisper.standsAlone and not used[name] then
			Add(whisper)
		end
	end
end

local function ListingState(context)
	if Board.IsSearched(context.category) then
		return "ready"
	end
	return searched and not searchWasOwn and "other" or "none"
end

function Board.Build(context, filters, now, isRecentFolded)
	local result = { groups = {}, players = {}, sellers = {}, recent = Recent(now, isRecentFolded), hidden = 0, otherLevels = 0, listingState = "none" }
	if not context.category then
		return result
	end
	result.category, result.listingState = context.category, ListingState(context)
	local rows = {}
	EachRow(context, function(entry, isForMyLevel, isSeller)
		if not isForMyLevel and not isSeller then
			result.otherLevels = result.otherLevels + 1
			return
		end
		local rank = Rank(entry, context, entry.rank)
		if not isSeller and not Passes(entry, rank, filters, context) then
			result.hidden = result.hidden + 1
			return
		end
		entry.rank, entry.reasons = rank, ReasonsFrom(entry, rank, entry.reasons)
		entry.seller = isSeller or nil
		entry.faded = entry.source == "chat" and now - entry.at >= FADE_AFTER
		rows[#rows + 1] = entry
	end)

	table.sort(rows, function(a, b) return Before(a.rank, b.rank) end)
	for _, entry in ipairs(rows) do
		table.insert(entry.seller and result.sellers or entry.kind == "player" and result.players or result.groups, entry)
	end
	return result
end

-- How many rows each choice { filter, value, kind } would leave while the other filters stay as they are.
-- With a kind, only groups or only players count. Empty when there are no rows at all.
function Board.Counts(context, filters, choices)
	local counts = {}
	if not context.category then
		return counts
	end
	local tries = {}
	for i, choice in ipairs(choices) do
		tries[i] = {}
		for key, value in pairs(filters) do
			tries[i][key] = value
		end
		tries[i][choice[1]] = choice[2]
	end
	local rank = {}
	EachRow(context, function(entry, isForMyLevel, isSeller)
		if isSeller or not isForMyLevel then
			return
		end
		rank = Rank(entry, context, rank)
		for i, choice in ipairs(choices) do
			local counted = (not choice[3] or choice[3] == entry.kind) and Passes(entry, rank, tries[i], context)
			counts[i] = (counts[i] or 0) + (counted and 1 or 0)
		end
	end)
	return counts
end
