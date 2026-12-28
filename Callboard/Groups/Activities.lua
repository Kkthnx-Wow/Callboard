--[[
	Addon: Callboard
	File: Groups/Activities.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: What the game's group finder knows: dungeons, raids, quests and the rest, with
	their levels, sizes and entrances.
]]

local _, ns = ...

local Activities = {}
ns.Activities = Activities

local categories, byCategory, byID = {}, {}, {}

-- Dungeon or raid map ID = map IDs of the zones its entrance is in.
-- Sources: game files of 1.60.1, Blizzard's news and thott.bot. Unsettled ones are left out.
local BLACKROCK = { 1427, 1428 }
local ENTRANCES = {
	[33] = { 1421 }, [34] = { 1453 }, [36] = { 1436 }, [43] = { 1413 }, [47] = { 1413 }, [48] = { 1440 },
	[70] = { 1418 }, [90] = { 1426 }, [109] = { 1435 }, [129] = { 1413 }, [189] = { 1420 }, [209] = { 1446 },
	[229] = BLACKROCK, [230] = BLACKROCK, [249] = { 1445 }, [289] = { 1422 }, [309] = { 1434 }, [329] = { 1423 },
	[349] = { 1443 }, [389] = { 1454 }, [409] = BLACKROCK, [429] = { 1444 }, [469] = BLACKROCK, [509] = { 1451 },
	[531] = { 1451 }, [533] = { 1423 },
	[2959] = { 1416 }, -- City of Dalaran
	[2970] = { 1434 }, -- The Drowned City
	[2974] = { 1447 }, -- Blackmaw Hold
	[2981] = { 2482 }, -- Hyjal Summit
	[2994] = { 1445 }, -- Alcaz Prison
	[2998] = { 1437 }, -- Excavation Site: Wetlands
	[2999] = { 1420 }, -- Ruins of Lordaeron
	[3001] = { 1449 }, -- The Shaper's Terrace
	[3039] = { 2548 }, -- Krol'dok Stronghold
	[3052] = { 2482, 1452 }, -- The Barrow Deeps
	[3065] = { 1426, 1455 }, -- Hall of Thanes
}

-- Area IDs of places at an entrance that have no map: Blackrock Mountain, The Temple of Atal'Hakkar,
-- Gates of Ahn'Qiraj, Whelgar's Excavation Site.
local ENTRANCE_AREAS = {
	[109] = 1477, [229] = 25, [230] = 25, [409] = 25, [469] = 25, [509] = 3478, [531] = 3478, [2998] = 16876,
}
-- Area IDs of insides whose name differs from their map's: The Stockade, The Deadmines, Ahn'Qiraj.
local INSIDE_AREAS = { [34] = 717, [36] = 1581, [531] = 3428 }

-- Stored as names, because the game gives a player's location only by name.
local function AddArea(zones, areaID)
	local name = areaID and C_Map.GetAreaInfo(areaID)
	if name then
		zones[name] = true
	end
	return zones
end

local function InsideZones(info)
	local zones = { [info.fullName] = true }
	local mapName = ENTRANCES[info.mapID] and GetRealZoneText(info.mapID) or ""
	if mapName ~= "" then
		zones[mapName] = true
	end
	return AddArea(zones, INSIDE_AREAS[info.mapID])
end

local function EntranceZones(mapID)
	local zones = {}
	for _, zoneID in ipairs(ENTRANCES[mapID] or {}) do
		local map = C_Map.GetMapInfo(zoneID)
		if map then
			zones[map.name] = true
		end
	end
	return AddArea(zones, ENTRANCE_AREAS[mapID])
end

function Activities.LowLevelFirst(a, b)
	a, b = byID[a], byID[b]
	if a.minLevel ~= b.minLevel then
		return a.minLevel < b.minLevel
	end
	if a.name ~= b.name then
		return a.name < b.name
	end
	return a.id < b.id
end

function Activities.Refresh()
	categories, byCategory, byID = {}, {}, {}
	for _, categoryID in ipairs(C_LFGList.GetAvailableCategories() or {}) do
		local category = C_LFGList.GetLfgCategoryInfo(categoryID)
		local ids = {}
		for _, id in ipairs(category and C_LFGList.GetAvailableActivities(categoryID) or {}) do
			local info = C_LFGList.GetActivityInfoTable(id)
			if info then
				byID[id] = {
					id = id, category = categoryID, mapID = info.mapID,
					name = info.shortName ~= "" and info.shortName or info.fullName, fullName = info.fullName,
					minLevel = info.minLevelSuggestion, maxLevel = info.maxLevelSuggestion,
					maxMembers = info.maxNumPlayers > 0 and info.maxNumPlayers or nil, -- 0 means no limit
					inside = InsideZones(info), entrances = EntranceZones(info.mapID),
				}
				ids[#ids + 1] = id
			end
		end
		if #ids > 0 then
			table.sort(ids, Activities.LowLevelFirst)
			byCategory[categoryID] = ids
			categories[#categories + 1] = { id = categoryID, name = category.name }
		end
	end
	ns.Fire("ACTIVITIES_CHANGED")
end

function Activities.Categories()
	return categories
end

function Activities.Info(id)
	return byID[id]
end

-- A limit of 0 means there is none.
function Activities.FitsLevel(id, level)
	local info = byID[id]
	if not info or not level then
		return nil
	end
	return level >= info.minLevel and (info.maxLevel == 0 or level <= info.maxLevel)
end

-- "there" for someone in the place itself, "entrance" in the zone of its entrance, or nil.
function Activities.Nearness(id, zone)
	local info = byID[id]
	if not info then
		return nil
	end
	return (info.inside[zone] or zone == info.name) and "there" or info.entrances[zone] and "entrance" or nil
end

-- Without a level: every activity of the category.
function Activities.InCategory(categoryID, level)
	local ids = {}
	for _, id in ipairs(byCategory[categoryID] or {}) do
		if not level or Activities.FitsLevel(id, level) then
			ids[#ids + 1] = id
		end
	end
	return ids
end

ns.RegisterEvent("PLAYER_LOGIN", Activities.Refresh)
ns.RegisterEvent("LFG_LIST_AVAILABILITY_UPDATE", Activities.Refresh)
