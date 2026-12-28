--[[
	Addon: Callboard
	File: Groups/Access.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: What lets the player into a place or keeps them out: keys, the Drakefire Amulet
	and raids they are saved to.
]]

local _, ns = ...
local L = ns.L

local Access = {}
ns.Access = Access

-- Activity ID = item ID, from thott.bot (community data, 2026-12-28). One key in the group is enough.
local KEYS = {
	[797] = 13704, -- Scholomance: Skeleton Key
	[811] = 11000, -- Blackrock Depths: Shadowforge Key
	[814] = 18249, [815] = 18249, -- Dire Maul West and North: Crescent Key
	[827] = 7146, [828] = 7146, -- Scarlet Armory and Cathedral: The Scarlet Key
	[837] = 12344, -- Upper Blackrock Spire: Seal of Ascension
	[1603] = 12382, -- Stratholme (Service Gate): Key to the City
	[1983] = 277507, -- City of Dalaran: Dalaran Sewer Key
}
-- What everyone needs to get in.
local PASSES = { [838] = 16309, [1612] = 16309 } -- Onyxia's Lair: Drakefire Amulet

local owned = {} -- item ID = whether the player has it
local locks = {} -- map ID = { done, total, ends }

local isPass = {}
for _, itemID in pairs(PASSES) do
	isPass[itemID] = true
end

-- A pass in the bank can be fetched, so it counts. A key has to be at hand.
local function Count(itemID)
	return C_Item.GetItemCount(itemID, isPass[itemID] or false) > 0
end

local function Owns(itemID)
	if owned[itemID] == nil then
		owned[itemID] = Count(itemID)
	end
	return owned[itemID]
end

function Access.HasKey(activityID)
	local key = KEYS[activityID]
	return key ~= nil and Owns(key)
end

-- The name of what the player lacks to get in, or nil. The name can take a moment to load.
function Access.Lacks(activityID)
	local pass = PASSES[activityID]
	if not pass or Owns(pass) then
		return nil
	end
	local name = C_Item.GetItemNameByID(pass)
	if not name then
		C_Item.RequestLoadItemDataByID(pass)
	end
	return name
end

function Access.Lock(activityID)
	local info = ns.Activities.Info(activityID)
	local lock = info and locks[info.mapID or 0]
	return lock and lock.ends > GetTime() and lock or nil
end

-- What the list says about it. Second and third return: what is good to know, but no reason to join.
function Access.Reasons(activityID)
	local lacks = Access.Lacks(activityID)
	return Access.HasKey(activityID) and L.HAS_KEY or nil, lacks and L.LACKS:format(lacks) or nil, Access.Lock(activityID) and L.SAVED or nil
end

local function IsSame(old, new)
	for mapID, lock in pairs(new) do
		if not old[mapID] or old[mapID].done ~= lock.done then
			return false
		end
	end
	for mapID in pairs(old) do
		if not new[mapID] then
			return false
		end
	end
	return true
end

local function ReadLocks()
	local old = locks
	locks = {}
	for i = 1, GetNumSavedInstances() do
		local _, _, reset, _, isLocked, _, _, _, _, _, total, done, _, mapID = GetSavedInstanceInfo(i)
		if isLocked and mapID and reset > 0 then
			locks[mapID] = { done = done or 0, total = total or 0, ends = GetTime() + reset }
		end
	end
	if not IsSame(old, locks) then
		ns.Fire("CONTEXT_CHANGED", true)
	end
end

ns.RegisterEvent("BAG_UPDATE_DELAYED", function()
	local hasChanged = false
	for itemID, before in pairs(owned) do
		owned[itemID] = Count(itemID)
		hasChanged = hasChanged or owned[itemID] ~= before
	end
	if hasChanged then
		ns.Fire("CONTEXT_CHANGED", true)
	end
end)
ns.RegisterEvent("ITEM_DATA_LOAD_RESULT", function(itemID, hasLoaded)
	if hasLoaded and isPass[itemID] and C_Item.GetItemNameByID(itemID) then
		ns.Fire("CONTEXT_CHANGED", true)
	end
end)
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
	RequestRaidInfo()
end)
ns.RegisterEvent("UPDATE_INSTANCE_INFO", ReadLocks)
