--[[
	Addon: Callboard
	File: Groups/Gear.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: GearScore and item level: the player's own, and those people write in chat. The
	formula is the one from Hallmark, so a change there belongs here too.
]]

local _, ns = ...
local L, Readable = ns.L, ns.Readable

local Gear = {}
ns.Gear = Gear

-- The formula

-- Every slot that counts: all but the shirt (4) and the tabard (19).
local SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
local SCALE = 1.8618

-- By quality: an item scores (level - from) / per, times the factor. Above the last number
-- the formula is not known.
local QUALITY = {
	[0] = { 8, 2, 0.005, 120 },
	[1] = { 8, 2, 0.005, 120 },
	[2] = { 8, 2, 1, 120 },
	[3] = { 0.75, 1.8, 1, 120 },
	[4] = { 0.25, 1.6275, 1, 99 },
	[5] = { 0.25, 1.6275, 1.3, 99 },
}

local WEIGHT = {
	INVTYPE_HEAD = 1, INVTYPE_NECK = 0.5625, INVTYPE_SHOULDER = 0.75, INVTYPE_CHEST = 1, INVTYPE_ROBE = 1,
	INVTYPE_WAIST = 0.75, INVTYPE_LEGS = 1, INVTYPE_FEET = 0.75, INVTYPE_WRIST = 0.5625, INVTYPE_HAND = 0.75,
	INVTYPE_FINGER = 0.5625, INVTYPE_TRINKET = 0.5625, INVTYPE_CLOAK = 0.5625,
	INVTYPE_2HWEAPON = 2, INVTYPE_WEAPON = 1, INVTYPE_WEAPONMAINHAND = 1, INVTYPE_WEAPONOFFHAND = 1,
	INVTYPE_SHIELD = 1, INVTYPE_HOLDABLE = 1,
	INVTYPE_RANGED = 0.3164, INVTYPE_RANGEDRIGHT = 0.3164, INVTYPE_THROWN = 0.3164, INVTYPE_RELIC = 0.3164,
}
-- For hunters the ranged weapon counts for more and what they hold in their hands for less.
local HUNTER = { INVTYPE_RANGED = 5.3224, INVTYPE_RANGEDRIGHT = 5.3224, INVTYPE_THROWN = 5.3224, INVTYPE_RELIC = 5.3224 }
for _, equipLoc in ipairs({ "2HWEAPON", "WEAPON", "WEAPONMAINHAND", "WEAPONOFFHAND", "SHIELD", "HOLDABLE" }) do
	HUNTER["INVTYPE_" .. equipLoc] = 0.3164
end

-- items: a list of { quality, level, equipLoc }. Nil when one of them does not fit the formula.
function Gear.Score(items, class)
	local total = 0
	for _, item in ipairs(items) do
		local quality, weight = QUALITY[item.quality], WEIGHT[item.equipLoc]
		if not (quality and weight and item.level) or item.level > quality[4] then
			return nil
		end
		local score = math.max(math.floor((item.level - quality[1]) / quality[2] * weight * SCALE * quality[3]), 0)
		total = total + score * (class == "HUNTER" and HUNTER[item.equipLoc] or 1)
	end
	return math.floor(total)
end

-- The player's own numbers

local own -- { score, level }, each nil while unknown; nil itself when it has to be read again
local loading = {} -- worn items the game has not loaded yet, by ID

-- Returns nil while an item is missing, and "hidden" when the game keeps them from addons. An item
-- that has not loaded yet must never count as an empty slot.
local function WornItems()
	local items, isLoading = {}, false
	for _, slot in ipairs(SLOTS) do
		local link, id, icon = GetInventoryItemLink("player", slot), GetInventoryItemID("player", slot), GetInventoryItemTexture("player", slot)
		if not (canaccessvalue(link) and canaccessvalue(id) and canaccessvalue(icon)) then
			return nil, "hidden"
		end
		if link or id or icon then
			local quality, equipLoc, _
			if link then
				_, _, quality, _, _, _, _, _, equipLoc = C_Item.GetItemInfo(link)
			end
			if quality then
				items[#items + 1] = { quality = quality, level = (C_Item.GetDetailedItemLevelInfo(link)), equipLoc = equipLoc }
			else
				isLoading = true
				if id then
					loading[id] = true
					C_Item.RequestLoadItemDataByID(id)
				end
			end
		end
	end
	return not isLoading and items or nil
end

-- As Blizzard's character sheet works it out.
local function WornLevel()
	local _, equipped = GetAverageItemLevel()
	return math.floor(math.max(C_PaperDollInfo.GetMinItemLevel() or 0, Readable(equipped, 0)))
end

-- Naked is no number to tell anyone, so 0 counts as unknown.
local function Known(number)
	return number and number > 0 and number or nil
end

function Gear.Own()
	if own then
		return own
	end
	wipe(loading)
	local items, problem = WornItems()
	local numbers = {
		score = items and Known(Gear.Score(items, (select(2, UnitClass("player"))))),
		level = Known(WornLevel()),
	}
	if problem ~= "hidden" then -- no event says when they can be read again
		own = numbers
	end
	return numbers
end

local function ReadAgain()
	if own then
		own = nil
		ns.Fire("CONTEXT_CHANGED", true)
	end
end

ns.RegisterEvent("PLAYER_EQUIPMENT_CHANGED", ReadAgain)
ns.RegisterEvent("PLAYER_AVG_ITEM_LEVEL_UPDATE", ReadAgain)
ns.RegisterEvent("ITEM_DATA_LOAD_RESULT", function(itemID, hasLoaded)
	if loading[itemID] and hasLoaded then
		ReadAgain()
	end
end)

-- Numbers in words

-- "780 GS, 61 ilvl", or nil without any.
function Gear.Words(numbers)
	local score = numbers.score and L.GEAR_SCORE:format(numbers.score)
	local level = numbers.level and L.GEAR_LEVEL:format(numbers.level)
	return score and level and score .. L.COMMA .. level or score or level or nil
end

-- What a row says about it: what a player has, or what a group wants. Second return: the player has enough.
function Gear.Reason(entry)
	local gear = entry.gear
	if not gear then
		return nil
	elseif entry.kind == "player" then
		return Gear.Words(gear)
	end
	local mine = Gear.Own()
	local below = Gear.Words({
		score = gear.score and mine.score and mine.score < gear.score and gear.score or nil,
		level = gear.level and mine.level and mine.level < gear.level and gear.level or nil,
	})
	if below then
		return L.BELOW_GEAR:format(below), false
	end
	return L.WANTS_GEAR:format(Gear.Words(gear)), true
end

-- Numbers people write

local function Set(text)
	local set = {}
	for word in text:gmatch("%S+") do
		set[word] = true
	end
	return set
end

-- Longer names first. The last ones are what Callboard itself writes in other languages, and what players there write.
local SCORE_NAMES = { "gearscore", "gear score", "gs", "гс", "ГС", "装分", "裝分" }
local LEVEL_NAMES = { "item level", "itemlevel", "item lvl", "ilevel", "ilvl", "илвл", "装等", "裝等", "템렙" }
-- What a real number lies between. The best score known on 2026-12-29 was 925.
local LOWEST_SCORE, HIGHEST_SCORE = 100, 1500
local LOWEST_LEVEL, HIGHEST_LEVEL = 15, 120
-- Words between a number and its name: "gs min 750", "my gs is 780".
local BETWEEN = { "min", "minimum", "req", "required", "over", "above", "is", "of", "at least", "around", "about", "avg", "average" }
-- What makes a number a demand, also in front of the call: "800+ gs LFM MC".
local DEMANDS = { "%d%s*%+", ">", "%f[%a]min%f[%A]", "%f[%a]minimum", "%f[%a]req", "%f[%a]over%f[%A]", "%f[%a]above%f[%A]", "at least" }
local CALLS = { "%f[%w]lf%d*m?%f[%W]", "%f[%a]need", "%f[%a]looking for%f[%A]" }

-- Words close to a number that make it mean something else.
local DENIES = Set("no not dont don't doesnt doesn't without")
local RESERVED = Set("hr sr reserved reserve")
local MINE = Set("i im i'm i've ive my me we we're our us")
local AFTER_OTHER = Set("not isnt isn't each per trinket ring neck cloak weapon staff sword dagger mace axe bow gun shield item") -- "100 gs each" is gold
local NEAR = 3 -- words

local function Plain(text)
	text = text:lower():gsub("–", "-"):gsub("’", "'"):gsub("%f[%d](%d),(%d%d%d)%f[%D]", "%1%2")
	for _, name in ipairs(LEVEL_NAMES) do -- "lvl 58-60 ilvl 61": only the last number is about gear
		text = text:gsub("%f[%w]le?ve?l%s*%d+%s*%-%s*%d+([%a%s]-" .. name .. "[%s:=]*%d)", ",%1")
	end
	text = text:gsub("(%f[%w]le?ve?l%s*%d+)%s*%-", "%1 ,") -- "lvl 60 - 63 ilvl" is no range
	text = text:gsub("(%d)%s*%+?%s*%-%s*%d+", "%1") -- "750-800": 750 is enough
	return text
end

local function WithoutFiller(text)
	text = text:gsub("[%+~>]", " ")
	for _, word in ipairs(BETWEEN) do
		text = text:gsub("%f[%w]" .. word .. "%f[%W]%.?", " ")
	end
	return (text:gsub("%s+", " "))
end

-- A group's writer often names their own gear first: "850 gs tank LFM strat". What counts then comes after the call.
local function Demanded(text)
	if text:find("%f[%a]avg%f[%A]") or text:find("%f[%a]average%f[%A]") then
		return "" -- what the group has
	end
	local call
	for _, pattern in ipairs(CALLS) do
		local at = text:find(pattern)
		call = at and math.min(at, call or at) or call
	end
	local head = call and text:sub(1, call - 1) or ""
	for _, pattern in ipairs(DEMANDS) do
		if head:find(pattern) then
			return text
		end
	end
	return call and text:sub(call) or text
end

local function Within(digits, lowest, highest)
	local number = tonumber(digits)
	return number and number >= lowest and number <= highest and math.floor(number) or nil
end

-- Does what stands around the number, in the same part of the sentence, leave it its meaning?
local function IsMeant(before, after, isGroup)
	local words = {}
	for word in before:match("[^,;.!?|()]*$"):gmatch("%S+") do
		words[#words + 1] = word
	end
	for i = math.max(1, #words - NEAR + 1), #words do
		local word = words[i]
		if DENIES[word] or RESERVED[word] or (isGroup and MINE[word]) then
			return false
		end
	end
	return not AFTER_OTHER[after:match("^ ?([%a']+)")]
end

-- The number that belongs to the name between first and last. Nil when it could be either side.
local function NumberAt(text, first, last, lowest, highest, isGroup)
	local before, after = text:sub(1, first - 1), text:sub(last + 1)
	if before:find("%a$") or after:find("^%a") or (text:find("^[\208\209]", first) and (before:find("[\128-\255]$") or after:find("^[\128-\255]"))) then
		return nil -- inside another word
	end
	local ahead, digits = before:match("^(.-)(%d[%d.]*) ?$")
	local given, rest = after:match("^ ?[:=] ?(%d[%d.]*)(.*)")
	if given then
		return IsMeant(before, rest, isGroup) and Within(given, lowest, highest) or nil
	end
	local left = Within(digits, lowest, highest)
	if left and (ahead:find("%f[%w]le?ve?l ?$") or ahead:find("%d[/:]$") or ahead:find("%a$")) then
		left = nil -- "level 60 ilvl 61", "25/40 ilvl 60", "AQ20 ilvl 60"
	end
	local other, behind = after:match("^ ?(%d[%d.]*)(.*)")
	local right = Within(other, lowest, highest)
	if (left and right) or not (left or right) then
		return nil
	end
	return IsMeant(left and ahead or before, left and after or behind, isGroup) and (left or right) or nil
end

-- Nil as well when two different numbers are named: they are for different roles, or one is not about gear.
local function Find(text, names, lowest, highest, isGroup)
	local found
	for _, name in ipairs(names) do
		local first, last = text:find(name, 1, true)
		while first do
			local number = NumberAt(text, first, last, lowest, highest, isGroup)
			if number and found and number ~= found then
				return nil
			end
			found = found or number
			first, last = text:find(name, last + 1, true)
		end
	end
	return found
end

-- { score, level } from what someone wrote, or nil. In a group's post, only what it asks of others.
function Gear.Read(text, isGroup)
	if not text:find("%d") then
		return nil
	end
	text = Plain(text)
	text = WithoutFiller(isGroup and Demanded(text) or text)
	local score = Find(text, SCORE_NAMES, LOWEST_SCORE, HIGHEST_SCORE, isGroup)
	local level = Find(text, LEVEL_NAMES, LOWEST_LEVEL, HIGHEST_LEVEL, isGroup)
	return (score or level) and { score = score, level = level } or nil
end
