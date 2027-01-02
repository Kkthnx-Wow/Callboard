--[[
	Addon: Callboard
	File: Chat/ChatReader.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: Turns what people write in chat into board entries. It only listens and never
	sends anything.
]]

local _, ns = ...
local Readable = ns.Readable

local ChatReader = {}
ns.ChatReader = ChatReader

local MOST_DIGITS = 7 -- of a quest's number
local DUNGEONS, RAIDS, QUESTS = 2, 114, 116 -- the game's categories; the names in the first two are worth looking for
local DEADMINES_BELOW = 40 -- "dm" means Deadmines to those below, and Dire Maul to the rest
local TYPO_FROM = 7 -- letters; shorter words are too easily something else
local LONGEST_CUE = 4 -- words between "need" or "lf" and the role it is about

local function Set(words)
	local set = {}
	for word in words:gmatch("%S+") do
		set[word] = true
	end
	return set
end

local ROLE_OF = {}
for role, words in pairs({
	tank = "tank tanks tanking tnak tanky offtank mt ot prot protection",
	healer = "heal heals healer healers healr heler healz heala healing holy resto disc",
	dps = "dps dpser dpsers deeps dd dds damage dmg mage mages rogue rogues warlock warlocks lock locks hunter hunters fury arms ret ele enh enhance boomkin boomie balance shadow spriest",
}) do
	for word in words:gmatch("%S+") do
		ROLE_OF[word] = role
	end
end

-- Sales, guilds and favors, not groups.
local NEVER = Set("wts wtb wtt selling buying sell boost boosts boosting boosted carry carries recruiting recruits recruitment recruit guild raiders core gold price paying tips trustpilot paypal selfplay piloted")
-- Where such a word sells nothing.
local NO_SALE = { "our guild", "guild run", "guild group", "gold farm", "gold run", "no boost", "no boosts", "no boosting", "no selfplay", "no piloted", "not a boost", "selling nothing", "price of" }
-- Two of these make a sale, one alone can be small talk.
local SHOP = Set("discount powerleveling cheap guaranteed delivery")
local ADDRESS_END = Set("com net org shop store gg")
local HARMLESS_SITE = Set("warcraftlogs discord wowhead softres raidhelper youtube twitch")
local NEEDS = Set("need needs needing lf lfm looking missing")
local HAS = Set("have has got with im am")
-- After "need 2 more": people. Any other word is a thing somebody collects.
local PEOPLE = Set("for to then and or any pst whisper inv people ppl person player players at in with dm guy guys warrior warriors priest priests druid druids paladin paladins shaman shamans melee ranged caster casters")
-- Words of a call that do not say what it is for.
local CALL = Set("need want wanna more group looking please whisper anything level anyone invite tonight dungeon dungeons warrior priest druid paladin shaman")
-- What such a call can be for that is no place or monster in the zone.
local NOT_HERE = Set("wsg warsong arathi alterac battleground battlegrounds bgs pvp arena duel duels enchanter enchanting blacksmith blacksmithing alchemist alchemy tailor tailoring leatherworker leatherworking engineer engineering crafter lockpick lockpicking summon port portal")
-- Classes that are also a role somebody can be looking for. The others stand with their role above.
local CLASS = Set("warrior priest druid paladin pally shaman shammy")
local ADVISED = Set("you u youll")
local ANYONE = Set("anyone anybody any1")
local NO_RUN = Set("buff buffs head heart key keys summon summons portal portals mount orb orbs") -- "scholo key anyone?"
local TALK = Set("is isnt was wasnt would wont does doesnt has should") -- "LFG is broken"
local FULL_SIZE = Set("5 10 20 40") -- "lf 5m" wants a group of five, "lf 24m" misses people
local JOINT = Set("run do go come join group kill duo trio") -- "anyone want to ..."
local EVERYONE = Set("all every everything everyone")
local BUT = Set("but except") -- "all but tank"
local HERE = Set("here ready set") -- "healer ready": the group has one
local THANKS = Set("thanks thank thx ty")
-- Role words that mean something else here.
local NO_ROLE = { "lock summon", "lock summons", "lock mount", "lock quest", "warlock mount", "warlock quest", "shadow fang", "shadow resist", "arms cath", "cath arms" }
-- "Missing tank gear" is about a thing.
local GEAR = Set("gear item items piece pieces set quest quests")

-- Short names in English chat. A list of several counts only when none of them was named closer.
local SM = "Scarlet Graveyard;Scarlet Library;Scarlet Armory;Scarlet Cathedral"
local MAUL = "Dire Maul (East);Dire Maul (West);Dire Maul (North)"
local STRAT = "Stratholme (Main Gate);Stratholme (Service Gate)"
local SHORT = {
	["rfc"] = "Ragefire Chasm", ["ragefire"] = "Ragefire Chasm",
	["wc"] = "Wailing Caverns", ["wailing"] = "Wailing Caverns",
	["vc"] = "Deadmines", ["van cleef"] = "Deadmines", ["vancleef"] = "Deadmines", ["deadmine"] = "Deadmines", ["the deadmines"] = "Deadmines", ["dead mines"] = "Deadmines",
	["sfk"] = "Shadowfang Keep", ["shadowfang"] = "Shadowfang Keep",
	["bfd"] = "Blackfathom Deeps", ["black fathom"] = "Blackfathom Deeps", ["black fathom deeps"] = "Blackfathom Deeps", ["blackfathom"] = "Blackfathom Deeps",
	["stocks"] = "Stormwind Stockades", ["stockades"] = "Stormwind Stockades", ["stockade"] = "Stormwind Stockades", ["stocades"] = "Stormwind Stockades",
	["gnomer"] = "Gnomeregan",
	["rfk"] = "Razorfen Kraul", ["kraul"] = "Razorfen Kraul", ["rfd"] = "Razorfen Downs", ["downs"] = "Razorfen Downs",
	["sm"] = SM, ["scarlet monastery"] = SM,
	["gy"] = "Scarlet Graveyard", ["sm graveyard"] = "Scarlet Graveyard", ["graveyard"] = "Scarlet Graveyard",
	["lib"] = "Scarlet Library", ["library"] = "Scarlet Library",
	["arm"] = "Scarlet Armory", ["armory"] = "Scarlet Armory", ["armoury"] = "Scarlet Armory", ["sm arms"] = "Scarlet Armory", ["arms cath"] = "Scarlet Armory;Scarlet Cathedral", ["cath arms"] = "Scarlet Armory;Scarlet Cathedral",
	["cath"] = "Scarlet Cathedral", ["cathedral"] = "Scarlet Cathedral",
	["ulda"] = "Uldaman", ["uld"] = "Uldaman", ["zf"] = "Zul'Farrak", ["zul farrak"] = "Zul'Farrak", ["zulfarak"] = "Zul'Farrak", ["zf gy"] = "Zul'Farrak", ["zf graveyard"] = "Zul'Farrak", ["zulfarrak gy"] = "Zul'Farrak", ["zulfarrak graveyard"] = "Zul'Farrak",
	["mara"] = "Maraudon", ["princess run"] = "Maraudon", ["st"] = "Sunken Temple",
	["brd"] = "Blackrock Depths", ["blackrock depth"] = "Blackrock Depths", ["blackrock dephts"] = "Blackrock Depths", ["blackrock deeps"] = "Blackrock Depths", ["mc attunement"] = "Blackrock Depths", ["attunement to the core"] = "Blackrock Depths", ["mc attune"] = "Blackrock Depths", ["ony attunement"] = "Blackrock Depths", ["ony attune"] = "Blackrock Depths", ["jailbreak"] = "Blackrock Depths",
	["brs"] = "Lower Blackrock Spire;Upper Blackrock Spire", ["blackrock spire"] = "Lower Blackrock Spire;Upper Blackrock Spire",
	["lbrs"] = "Lower Blackrock Spire", ["lower brs"] = "Lower Blackrock Spire", ["ubrs"] = "Upper Blackrock Spire", ["upper brs"] = "Upper Blackrock Spire", ["jed"] = "Upper Blackrock Spire", ["rend"] = "Upper Blackrock Spire",
	["dire maul"] = MAUL,
	["dire maul east west"] = "Dire Maul (East);Dire Maul (West)", ["dm east west"] = "Dire Maul (East);Dire Maul (West)", ["dm e w"] = "Dire Maul (East);Dire Maul (West)",
	["dm east"] = "Dire Maul (East)", ["dme"] = "Dire Maul (East)", ["dm e"] = "Dire Maul (East)",
	["dm west"] = "Dire Maul (West)", ["dmw"] = "Dire Maul (West)", ["dm w"] = "Dire Maul (West)",
	["dm north"] = "Dire Maul (North)", ["dmn"] = "Dire Maul (North)", ["dm n"] = "Dire Maul (North)", ["tribute"] = "Dire Maul (North)",
	["strat"] = STRAT, ["strat live ud"] = STRAT, ["strat live undead"] = STRAT, ["strat ud live"] = STRAT,
	["strat live"] = "Stratholme (Main Gate)", ["strat living"] = "Stratholme (Main Gate)", ["scarlet side"] = "Stratholme (Main Gate)", ["living side"] = "Stratholme (Main Gate)", ["live side"] = "Stratholme (Main Gate)",
	["strat ud"] = "Stratholme (Service Gate)", ["strat undead"] = "Stratholme (Service Gate)",
	["undead side"] = "Stratholme (Service Gate)", ["ud side"] = "Stratholme (Service Gate)", ["baron"] = "Stratholme (Service Gate)",
	["scholo"] = "Scholomance",
	["ony"] = "Onyxia's Lair", ["onyxia"] = "Onyxia's Lair", ["mc"] = "Molten Core", ["bwl"] = "Blackwing Lair",
	["zg"] = "Zul'Gurub", ["naxx"] = "Naxxramas", ["hyjal"] = "Hyjal Summit", ["barrow deeps"] = "The Barrow Deeps", ["barrow"] = "The Barrow Deeps", ["barrows"] = "The Barrow Deeps", ["aq20"] = "Ahn'Qiraj Ruins", ["aq40"] = "Ahn'Qiraj Temple",
	["excavation site"] = "Excavation Site: Wetlands", ["lordaeron"] = "Ruins of Lordaeron", ["ruins of lord"] = "Ruins of Lordaeron",
	["dalaran"] = "City of Dalaran", ["thanes"] = "Hall of Thanes", ["thane"] = "Hall of Thanes", ["drowned city"] = "The Drowned City",
	["kroldok"] = "Krol'dok Stronghold", ["alcaz"] = "Alcaz Prison", ["blackmaw"] = "Blackmaw Hold", ["shapers terrace"] = "The Shaper's Terrace",
}
-- Beginnings that are clear however the rest is spelled.
local STEMS = { [" scholo%a+ "] = " scholo ", [" gnomer%a+ "] = " gnomer ", [" strath%a* "] = " strat " }
-- "dm" as in "message me".
local MESSAGE_ME = { "dm me", "dm for", "dm pls", "dm plz", "dm please", "dm to", "dm if", "dm or pst", "dm or whisper", "pst or dm", "whisper or dm", "inv or dm", "msg or dm", "dm or msg", "w or dm", "send dm", "a dm", "dms" }
local ELSEWHERE = { "mount hyjal", "mt hyjal", "barrow den", "barrow dens", "kodo graveyard", "dead mans", "mc attuned", "ony attuned", "ony key", "onyxia key" } -- what only sounds like a dungeon or part of one

-- With one of these words, "hyjal" alone is the zone and not the raid.
local ZONE_WORDS = { "in hyjal", "quest", "quests", "daily", "dailies", "elite", "elites", "rep", "demons" }

-- From chat text to activities

-- What was written, without links, colors, icons and other codes.
function ChatReader.Clean(text)
	text = text:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", ""):gsub("|r", "")
	text = text:gsub("|[TA].-|[ta]", ""):gsub("{%w+}", ""):gsub("|", ""):gsub("%s+", " ")
	return strtrim(text)
end

-- Lower case words with one space on each side, so a search for " brd " finds whole words only.
local function Normal(text)
	text = text:lower():gsub("'", ""):gsub("\226\128\153", "")
	text = text:gsub("(%d:%d%d) ?st%f[%A]", "%1") -- "19:30 st" is server time, not Sunken Temple
	text = " " .. text:gsub("[%c%p%s]+", " ") .. " "
	-- Keep the two Scarlet wings together for both activity and role detection.
	if text:find(" arms ", 1, true) then
		text = text:gsub(" arms or cath ", " arms cath "):gsub(" cath or arms ", " cath arms ")
	end
	return text
end

-- A long word without vowels and double letters: "waling" and "wailing" are the same.
local function Skeleton(word)
	return #word >= TYPO_FROM - 1 and word:sub(1, 2) .. word:sub(3):gsub("[aeiou]", ""):gsub("(%a)%1", "%1") .. word:sub(-1) or ""
end

-- The words, longest phrases first, with the activities each stands for.
local phrases, idsOf, spelled
local correct -- every word of a name in any language, as these need no repair

local function BuildPhrases()
	local byName, list, known = {}, {}, {}
	spelled, correct = {}, {}
	local function Add(words, ids)
		words = Normal(words)
		for word in words:gmatch("%a+") do
			if #word >= TYPO_FROM then
				spelled[Skeleton(word)] = word
			end
			correct[word] = true
		end
		for stem, plain in pairs(STEMS) do
			words = words:gsub(stem, plain)
		end
		words = strtrim(words)
		if words ~= "" and #ids > 0 and not known[words] then
			known[words] = ids
			list[#list + 1] = { words = " " .. words .. " ", ids = ids }
		end
	end
	local order = {}
	local function Collect(name, id)
		byName[name] = byName[name] or {}
		if not tContains(byName[name], id) then
			table.insert(byName[name], id)
		end
		order[#order + 1] = name
	end
	local ids = {}
	for _, categoryID in ipairs({ DUNGEONS, RAIDS }) do
		tAppendAll(ids, ns.Activities.InCategory(categoryID))
	end
	for _, id in ipairs(ids) do
		local info = ns.Activities.Info(id)
		Collect(info.name, id)
		Collect(info.fullName, id)
	end
	-- English last: a misspelled word that is close to two languages is read as English.
	for _, id in ipairs(ids) do
		for _, name in ipairs(ns.EnglishNames[id] or {}) do
			Collect(name, id)
		end
	end
	for _, name in ipairs(order) do
		Add(name, byName[name])
	end
	for words, names in pairs(SHORT) do
		local meant = {}
		for name in names:gmatch("[^;]+") do
			tAppendAll(meant, byName[name] or {})
		end
		Add(words, meant)
	end
	table.sort(list, function(a, b)
		if #a.words ~= #b.words then
			return #a.words > #b.words
		end
		return a.words < b.words
	end)
	return list, known
end

-- Puts names right that are misspelled or written in two words, "shadow fang".
local function FixNames(words)
	local list = {}
	for word in words:gmatch("%S+") do
		local before = list[#list]
		local joined = before and spelled[Skeleton(before .. word)]
		if joined and #before > 2 and #word > 2 then
			list[#list] = joined
		else
			list[#list + 1] = correct[word] and word or spelled[Skeleton(word)] or word
		end
	end
	return " " .. table.concat(list, " ") .. " "
end

local function AnyKnown(ids, found)
	for _, id in ipairs(ids) do
		if found[id] then
			return true
		end
	end
	return false
end

local function DropZone(words)
	if words:find(" hyjal summit ", 1, true) or words:find(" raid ", 1, true) or words:find(" %d%d? 20 ") then
		return words
	end
	for _, word in ipairs(ZONE_WORDS) do
		if words:find(" " .. word .. " ", 1, true) then
			return (words:gsub(" hyjal ", " "))
		end
	end
	return words
end

-- What the text is about, low levels first, and the words left over. Expects normal words.
local function FindActivities(words, level)
	words = DropZone(words)
	for _, list in ipairs({ MESSAGE_ME, ELSEWHERE }) do
		for _, phrase in ipairs(list) do
			words = words:gsub(" " .. phrase .. " ", " ")
		end
	end
	if not phrases then
		phrases, idsOf = BuildPhrases()
	end
	words = FixNames(words)
	for stem, plain in pairs(STEMS) do
		words = words:gsub(stem, plain)
	end
	if words:find(" brd ", 1, true) or words:find(" blackrock depths ", 1, true) then -- its princess is Moira, not Maraudon's
		words = words:gsub(" princess run ", " run ")
	end
	local ids, found, several = {}, {}, {}
	local function Take(named)
		if #named > 1 and AnyKnown(named, found) then
			return
		end
		for _, id in ipairs(named) do
			if not found[id] then
				found[id] = true
				ids[#ids + 1] = id
			end
		end
	end
	for _, phrase in ipairs(phrases) do
		local first, last = words:find(phrase.words, 1, true)
		if first then
			-- The words are used up, so that "strat live" is not also "strat".
			words = words:sub(1, first) .. "." .. words:sub(last)
			if #phrase.ids > 1 then
				several[#several + 1] = phrase.ids
			else
				Take(phrase.ids)
			end
		end
	end
	for _, named in ipairs(several) do -- last, or "scarlet monastery lib" would be all four wings
		Take(named)
	end
	if words:find(" dm ", 1, true) then
		Take(idsOf[(level or 0) < DEADMINES_BELOW and "deadmines" or "dire maul"] or {})
	end
	table.sort(ids, ns.Activities.LowLevelFirst)
	return ids, words
end

-- Reading a post

local function Roles(set)
	return { tank = set.tank or false, healer = set.healer or false, dps = set.dps or false }
end

-- Every role a person names.
local function OwnRoles(list)
	local set = {}
	for _, word in ipairs(list) do
		if ROLE_OF[word] then
			set[ROLE_OF[word]] = true
		end
	end
	return next(set) and Roles(set) or nil
end

-- "Healer ready", and both in "tank and healer set": the group has them.
local function IsFilled(list, i)
	local before = list[list[i - 1] == "and" and i - 3 or i - 1]
	if before == "need" or before == "needs" or before == "lf" then
		return false
	end
	local after = list[i + 1]
	if after == "and" and ROLE_OF[list[i + 2]] then
		after = list[i + 3]
	end
	return HERE[after] or false
end

-- "Have tank, no healer yet", but not "no healer drama".
local function LacksRole(list, i)
	local after = list[i + 1]
	return list[i - 1] == "no" and ROLE_OF[list[i]] ~= "dps" and (after == nil or after == "yet" or after == "for" or after == "no")
end

-- The roles a group asks for. "Have tank" names one it already has.
local function WantedRoles(list)
	local isOwned = false -- "have all but tank" wants what "need all but tank" does not
	for i, word in ipairs(list) do
		isOwned = HAS[word] or (isOwned and not NEEDS[word] and not word:find("^lf%d"))
		if BUT[word] and EVERYONE[list[i - 1]] and list[i + 1] ~= "no" then
			local rest = OwnRoles({ unpack(list, i + 1) })
			if isOwned then
				return rest
			end
			return rest and { tank = not rest.tank, healer = not rest.healer, dps = not rest.dps }
		end
	end
	local set, own, has, asked = {}, {}, false, false -- own: named before anything was asked for, "healer lf tank"
	for i, word in ipairs(list) do
		if (HAS[word] or (word == "are" and list[i - 1] == "we")) and not (word == "am" and (list[i - 1] or ""):find("^%d")) then -- "10 am"
			has = true
		elseif NEEDS[word] or word == "room" or word:find("^lf%d") then
			has, asked = false, true
		elseif EVERYONE[word] and (list[i - 1] == "need" or list[i + 1] == "roles") then
			return Roles({ tank = true, healer = true, dps = true })
		elseif ROLE_OF[word] and (not has or (list[i + 1] or ""):find("^spots?$") or LacksRole(list, i)) and not IsFilled(list, i) and not (list[i - 1] == "no" and list[i + 1] == "needed") then
			(not asked and own or set)[ROLE_OF[word]] = true
		end
	end
	set = next(set) and set or own
	return next(set) and Roles(set) or nil
end

-- Is a role or "more" what "need" or "lf" is about?
local function AsksForMembers(list, from)
	if list[from]:find("^need") and (ADVISED[list[from - 1]] or (list[from - 1] == "i" and list[from - 2] == "do")) then
		return false -- "you need a tank for that", "do I need a healer?"
	end
	local first = from + 1
	if list[from] == "looking" and list[first] == "for" then
		first = first + 1
	end
	if list[first] == "a" or list[first] == "another" then
		first = first + 1
	end
	local before, after = list[from - 1], list[first + 1]
	if CLASS[list[first]] and before ~= "you" and before ~= "u" and before ~= "i" and not GEAR[after] and after ~= "group" and after ~= "grp" and after ~= "trainer" then
		return true -- "lf priest for scholo"
	end
	for i = from + 1, math.min(#list, from + LONGEST_CUE) do
		local word = list[i]
		if word == "group" or word == "grp" or word == "party" or word == "run" or (word == "can" and list[i - 1] ~= "who" and list[i - 1] ~= "that") then
			return false
		elseif word == "ppl" or word == "people" then
			return list[i + 1] ~= "like"
		elseif list[from]:find("^need") and (word == "more" or word:find("^%d+$")) then
			local after = list[i + 1]
			if after ~= "more" then
				local second = list[i + 2]
				if not after or ROLE_OF[after] or PEOPLE[after] or (second and ROLE_OF[second]) then
					return true -- also "1 good healer"
				end
				-- Or a name: "need 4 blackrock depths", but not "2 more kills in brd".
				return second ~= "in" and second ~= "for" and #FindActivities(" " .. table.concat(list, " ", i + 1, math.min(#list, i + 3)) .. " ") > 0
			end
		elseif ROLE_OF[word] or word == "more" or word == "members" or word:find("^%dx?$") then
			return true
		end
	end
	return EVERYONE[list[from + 1]] or false
end

-- "Anyone wanna run", "help with", "1 more for".
local function CallsForHelp(words)
	for thanks in pairs(THANKS) do
		if words:find(" " .. thanks .. " .-help ") then
			return false
		end
	end
	local joint = words:match(" any%w+ want to (%a+) ") or words:match(" any%w+ wanna (%a+) ")
	local role, wish = words:match(" any (%a+) want to (%a+) ")
	if not role then
		role, wish = words:match(" any (%a+) wanna (%a+) ")
	end
	return (joint and JOINT[joint]) or (role and ROLE_OF[role] and JOINT[wish]) or words:find(" anyone for ") or words:find(" anybody for ") or words:find(" help with ") or words:find(" help w ") or words:find(" help me w") or words:find(" a hand with ") or words:find(" a hand w ")
		or words:find(" %d more for ") or words:find(" any%w+ up for ")
end

-- "Resto druid here for", but not "the mage here".
local function IsHere(words)
	local first, second = words:match("^ (%a+) (%a+) here ")
	if not first then
		first, second = words:match(" (%a+) (%a+) here for ")
	end
	return first and first ~= "the" and first ~= "our" and first ~= "my" and (ROLE_OF[first] or ROLE_OF[second])
end

-- "We have room for a healer", but not "do you have room for a healer".
local function OffersRoom(words)
	local before = words:match(" (%a+) room for an? ") or words:match(" (%a+) room 4 an? ")
	return (before == "have" or before == "has" or before == "got" or before == "still")
		and not words:find(" you ", 1, true) and not words:find(" u ", 1, true) and not words:find(" any", 1, true) and not words:find(" is there ", 1, true)
end

-- "3 of us doing scholo", but not "all 5 of us doing scholo".
local function IsShortGroup(words)
	local before, count = words:match("(%S*) (%d) of us doing ")
	return count ~= nil and tonumber(count) < 5 and before ~= "all" and before ~= "the"
end

local function OffersInvite(words)
	return words:find(" i can inv ", 1, true) or words:find(" i can invite ", 1, true)
end

-- For a post without the usual words.
local function UnusualIntent(words)
	local wish = words:match(" whos? wants? to (%a+) ") or words:match(" whos? wanna (%a+) ") or words:match(" any%w+ like to (%a+) ")
	local count, role = words:match(" (%d) (%a+) for ")
	if JOINT[wish] or OffersRoom(words) or (count and ROLE_OF[role]) or words:find(" whos up for ") or words:find(" who is up for ") or OffersInvite(words)
		or (words:find(" lets group up ", 1, true) and words:find(" quests? "))
		or words:find(" %d spots? ") or words:find(" %d %a+ spots? ") or words:find(" last spot ") or words:find(" group forming ") or words:find("^ forming .-gro?u?p ") or words:find(" last one can be ") or IsShortGroup(words) or ROLE_OF[words:match(" any%w+ can (%a+) ") or words:match(" any%w+ who can (%a+) ") or ""] then
		return "group"
	elseif ROLE_OF[words:match("^ can (%a+) ") or words:match(" i can (%a+) ") or words:match(" willing to (%a+) ") or words:match(" (%a+) available ") or ""] or IsHere(words)
		or words:find(" room for an? ") or words:find(" room 4 an? ") or words:find(" inv%a* me to ") or words:find(" would love to ") or words:find(" any groups ") then
		return "player"
	end
end

-- "Need group" is one person, "4/5 need group healer" and "need group members" are a group.
-- In "need group, healer" the role is the writer's own.
local function NeedsGroup(words, list, i, hasComma)
	return list[i + 1] == "group" or list[i + 1] == "grp", (ROLE_OF[list[i + 2]] and not hasComma) or list[i + 2] == "members" or list[i + 2] == "mates" or words:find(" %d%d? [124]?[05] ")
end

-- "group", "player" or nil. Second return: how many the group still looks for.
local function Intent(words, list, hasComma)
	local isPlayer, isGroup, askedFirst, anySeen = false, false, false, false -- askedFirst: before any "anyone"
	local hasLFG = words:find(" lfg ", 1, true) ~= nil
	if words:find(" how many .-need ") and not words:find(" lfm ", 1, true) and not words:find(" lfg ", 1, true) then
		return nil
	end
	if words:find(" take me %D") and not words:find(" lfm ", 1, true) then -- not "it will take me 5 mins"
		return "player"
	end
	for i, word in ipairs(list) do
		anySeen = anySeen or word:find("^any") ~= nil
		local open = word:match("^lf(%d+)m?$")
		if word == "lf" then
			open = (list[i + 1] or ""):match("^(%d+)m$")
			open = open and not FULL_SIZE[open] and open or nil
		end
		if open or word == "lfm" then
			isGroup = true
			if open then
				return hasLFG and "player" or "group", tonumber(open)
			end
		elseif word == "missing" and hasLFG and (not ROLE_OF[list[i + 1]] or GEAR[list[i + 2]]) then
			isPlayer = true
		elseif word == "need" or word == "needs" or word == "missing" or word == "lf" or word == "looking" then
			local needsGroup, isOne = NeedsGroup(words, list, i, hasComma)
			if AsksForMembers(list, i) or (needsGroup and isOne) then
				isGroup = true
				askedFirst = askedFirst or not anySeen
			elseif word == "lf" or (word == "need" and needsGroup) or (word == "looking" and (list[i + 1] == "for" or list[i + 1] == "to")) then
				isPlayer = true
			end
		elseif word == "lfg" or word == "lfr" then
			isPlayer = true
		end
	end
	if not askedFirst and not words:find(" lfm ", 1, true) and (words:find(" any%w* needs? ") or words:find(" any gro?u?p .-needs? ") or words:find(" any %S+ gro?u?ps? needs? ")) then
		return (isGroup or isPlayer) and "player" or UnusualIntent(words) -- "anyone need a healer for brd?"
	end
	if CallsForHelp(words) then
		isGroup = true
	elseif words:find(" any%w+ running ") or ROLE_OF[words:match(" (%a+) free for ") or ""] or words:find(" can i join .-gro?u?p ") then
		isPlayer = true
	end
	return isGroup and "group" or isPlayer and "player" or UnusualIntent(words)
end

-- "LFM hogger": a clear call, and a word that says what for.
local function NamesSomething(words, list)
	if not (words:find(" lfm ", 1, true) or words:find(" lfg ", 1, true) or words:find(" lf ?%dm? ") or words:find(" any%w+ want to group ") or words:find(" any%w+ wanna group ")) then
		return false
	end
	local named = false
	for i, word in ipairs(list) do
		if NOT_HERE[word] or (word == "lfg" and (list[i - 1] == "the" or list[i - 1] == "does")) or ((word == "lfg" or word == "lfm") and TALK[list[i + 1]]) then
			return false
		end
		named = named or (#word > 3 and not ROLE_OF[word] and not CALL[word])
	end
	return named
end

-- The size everything named agrees on.
local function GroupSize(ids)
	local size
	for _, id in ipairs(ids) do
		local info = ns.Activities.Info(id)
		if not info.maxMembers or (size and size ~= info.maxMembers) then
			return nil
		end
		size = info.maxMembers
	end
	return size
end

-- "www site com", also spelled "wvw" or "w w w"
local function HasAddress(words)
	for _, start in ipairs({ " [wv][wv][wv] ()", " [wv] [wv] [wv] ()" }) do
		local at = words:match(start)
		local site, ending = words:match("^(%S+) (%S+)", at or #words + 1)
		if site and ADDRESS_END[ending] and not HARMLESS_SITE[site] then
			return true
		end
	end
	return false
end

local function HasRealPrice(words)
	return words:find("%d ?usd ") or words:find("%d ?eur ") or words:find(" usd ?%d")
end

-- Whoever asks for a role may write one of these words, or a web address, without selling.
local function IsSale(words, asksForRole, hasAddress)
	local signs, counted = 0, {}
	local hasCouncil, hasTrial = words:find(" council ", 1, true), words:find(" trials? ")
	if (hasCouncil and hasTrial) or ((hasCouncil or hasTrial) and words:find(" our guild ", 1, true)) then
		return true -- a guild recruits
	end
	for _, phrase in ipairs(NO_SALE) do
		words = words:gsub(" " .. phrase .. " ", " ")
	end
	words = words:gsub(" %d+g for repairs? ", " ")
	for word in words:gmatch("%S+") do
		if SHOP[word] and not counted[word] then
			signs, counted[word] = signs + 1, true
		end
		if NEVER[word] or word:find("^%d+g$") then
			return true
		end
	end
	return signs > 1 and (hasAddress or not asksForRole)
end

local function CountMembers(words, open, size)
	if not size then
		return nil
	end
	local count = tonumber(words:match(" (%d+) " .. size .. " ")) or (open and size - open)
	return count and count >= 1 and count < size and count or nil
end

local function SplitWords(words)
	local list = {}
	if words:find(" meat shield ", 1, true) then
		words = words:gsub(" meat shield ", " tank ")
	end
	for _, phrase in ipairs(NO_ROLE) do
		words = words:gsub(" " .. phrase .. " ", " ")
	end
	words = words:gsub(" sm arms (%a*)", function(word) -- the Armory, not the talents
		return word:find("^war") and " arms " .. word or " " .. word
	end)
	for word in words:gmatch("%S+") do
		local count, role = word:match("^(%dx?)(%a+)$") -- "2dps"
		if role and ROLE_OF[role] then
			list[#list + 1] = count
			word = role
		end
		list[#list + 1] = word
	end
	return list
end

-- "Quests & Zones" has one activity for each zone.
local function QuestActivity(zone)
	for _, id in ipairs(ns.Activities.InCategory(QUESTS)) do
		if ns.Activities.Info(id).inside[zone] then
			return id
		end
	end
end

-- Quests are talked about a lot, so a post without a dungeon counts only when it is clearly a call.
local function IsAboutZone(words, list, hasQuest)
	if NamesSomething(words, list) then
		return true
	elseif not hasQuest and not words:find(" quests? ") and not words:find(" elites? ") then
		return false
	elseif (hasQuest and (words == " lf " or OffersInvite(words))) or CallsForHelp(words) or words:find(" lfm ", 1, true) or words:find(" lfg ", 1, true) or words:find(" lf ?%dm? ") or words:find(" lf more ", 1, true) or words:find(" need %d* ?ppl ") or words:find(" need %d* ?people ") then
		return true
	end
	for _, word in ipairs(list) do
		if word == "group" or word == "grp" or word == "party" or ROLE_OF[word] then
			return true
		end
	end
	return false
end

-- The numbers of the quests a text links, or nil. Longer ones are typed by hand and no quest.
local function LinkedQuests(text)
	local quests
	for id in text:gmatch("|Hquest:(%d+)") do
		if #id <= MOST_DIGITS then
			quests = quests or {}
			quests[#quests + 1] = tonumber(id)
		end
	end
	return quests
end

-- An entry without its writer, or nil when the text is not about a group for something we know.
-- With the zone it was written in, a post about a quest is about that zone.
function ChatReader.Parse(text, level, zone)
	-- The title in a link is not the writer's own words: "[Gold Dust Exchange]" sells nothing, "[Big Game Hunter]" asks for nobody.
	local plain, numLinks = text:gsub("|H.-|h.-|h", " ")
	local hasQuest, quests = text:find("|Hquest:", 1, true) ~= nil, LinkedQuests(text)
	if text:find("<.->") then -- a guild advertises
		return nil
	end
	text = ChatReader.Clean(text)
	local words = Normal(text)
	local own = numLinks > 0 and Normal(ChatReader.Clean(plain)) or words
	local list = SplitWords(own)
	local kind, open = Intent(own, list, text:lower():find("need gro?u?p ?,") ~= nil)
	if not kind and text:find("%f[%d]%d%d?/%d%d?%f[%D]") then -- "4/5"
		kind = "group"
	end
	if not kind and ANYONE[text:lower():match("^%S+ ?%S* (any%w+) ?%?")] and not TALK[list[1]] and not NO_RUN[list[#list - 1]] then -- "scholo anyone?"
		kind = "group"
	end
	if not kind then
		return nil
	end
	local ids, rest = FindActivities(words, level)
	if numLinks > 0 then
		rest = select(2, FindActivities(own, level))
	end
	local isQuest = #ids == 0 and zone ~= nil and IsAboutZone(own, list, hasQuest)
	if isQuest then
		ids[1] = QuestActivity(zone)
	end
	local wants = kind == "group" and WantedRoles(list) or nil
	if #ids == 0 then
		return nil
	end
	local address = HasAddress(words)
	if IsSale(rest, wants, address) or (address and not wants) or HasRealPrice(words) then
		return nil
	end
	local entry = { kind = kind, source = "chat", activities = ids, chatText = text, zone = zone, isQuest = isQuest, quests = quests,
		gear = ns.Gear.Read(numLinks > 0 and ChatReader.Clean(plain) or text, kind == "group") }
	if kind == "player" then
		entry.roles = OwnRoles(list)
	else
		entry.wants = wants
		entry.maxMembers = GroupSize(ids)
		entry.numMembers = CountMembers(own, open, entry.maxMembers)
	end
	return entry
end

-- Listening to channels and whispers

local function ReadRelation(guid)
	if C_BattleNet.GetGameAccountInfoByGUID(guid)
		or (C_FriendList.IsLegacyFriendSystemEnabled() and C_FriendList.IsFriend(guid)) then
		return "friend"
	end
	return IsGuildMember(guid) and "guild" or nil
end

local function AddWriter(entry, name, guid)
	entry.key, entry.name, entry.at = name, name, GetTime()
	guid = Readable(guid)
	if guid and guid ~= "" then
		local _, class, _, _, _, _, _, level = GetPlayerInfoByGUID(guid)
		level = Readable(level)
		entry.class, entry.level = Readable(class), level and level > 0 and level or nil
		entry.relation = ReadRelation(guid)
	end
	return entry
end

-- Returns text and name, unless the game hides them or they are the player's own.
local function ReadMessage(text, name)
	text, name = Readable(text), ns.People.ContactName(name)
	if text and name and ns.Account("readChat") and name ~= ns.People.FullName("player") then
		return text, name
	end
end

-- "General - Westfall" is heard only in Westfall, so whoever writes there is there too.
local function ZoneOfChannel(channel)
	local zone = channel and channel:match(" %- (.+)$")
	return zone ~= nil and zone == GetRealZoneText() and zone or nil
end

local function OnPost(text, name, _, _, _, _, _, _, channel, _, lineID, guid)
	text, name = ReadMessage(text, name)
	local entry = text and ChatReader.Parse(text, UnitLevel("player"), ZoneOfChannel(channel))
	if entry then
		entry.lineID = Readable(lineID)
		if ns.Board.AddChat(AddWriter(entry, name, guid)) then
			ns.Fire("CHAT_ADDED", entry)
		end
	end
end

-- Whoever fills a group gets whispers from strangers. They become rows with class and level.
ns.RegisterEvent("CHAT_MSG_WHISPER", function(text, name, _, _, _, _, _, _, _, _, _, guid)
	text, name = ReadMessage(text, name)
	if not text then
		return
	end
	text = ChatReader.Clean(text)
	local words = Normal(text)
	local ids, own = FindActivities(words, UnitLevel("player")), C_LFGList.GetActiveEntryInfo()
	local roles = OwnRoles(SplitWords(words))
	-- Only whole requests count. "My inventory is full" is not an application.
	local isAboutGroup = #ids > 0 or roles ~= nil or words:find(" inv ", 1, true) ~= nil
		or words:find(" invite ", 1, true) ~= nil or words:find(" reinv ", 1, true) ~= nil
		or words:find(" reinvite ", 1, true) ~= nil
	if #ids == 0 and own then
		ids = CopyTable(Readable(own.activityIDs, {}))
	end
	local entry = { kind = "player", source = "whisper", activities = ids, roles = roles, whisper = text, gear = ns.Gear.Read(text) }
	ns.Board.AddWhisper(AddWriter(entry, name, guid), ns.Context.IsLeading() and isAboutGroup)
end)

local OnTimedPost = ns.Timed("chat", OnPost)
for _, event in ipairs({ "CHAT_MSG_CHANNEL", "CHAT_MSG_GUILD", "CHAT_MSG_YELL" }) do
	ns.RegisterEvent(event, OnTimedPost)
end
ns.On("ACTIVITIES_CHANGED", function()
	phrases = nil
end)
ns.On("SETTING_CHANGED", function(key)
	if key == "readChat" and not ns.Account("readChat") then
		ns.Board.ClearChat()
	end
end)
