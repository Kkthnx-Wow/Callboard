--[[
	Addon: Callboard
	File: tests/test_activities.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Tests for Groups/Activities.lua.
]]

local function activity(name, short, min, max, players)
	return { fullName = name, shortName = short, minLevelSuggestion = min, maxLevelSuggestion = max, maxNumPlayers = players or 5 }
end
local ALL = {
	[7] = activity("The Deadmines", "Deadmines", 17, 24), [8] = activity("Scholomance", "", 57, 0),
	[9] = activity("Ragefire Chasm", "Ragefire", 13, 18),
}
local function load_with(ids)
	local ns, game = load_addon({ "Core", "Activities" }, { GetRealZoneText = function(id) return ({ [229] = "Blackrock Spire", [34] = "Stormwind Stockade" })[id] or "" end,
		C_Map = { GetAreaInfo = function(id) return ({ [25] = "Blackrock Mountain", [717] = "The Stockade" })[id] end, GetMapInfo = function(id) return ({ [1436] = { name = "Westfall" }, [1427] = { name = "Searing Gorge" }, [1428] = { name = "Burning Steppes" } })[id] end }, C_LFGList = {
		GetAvailableCategories = function() return { 2 } end,
		GetLfgCategoryInfo = function() return { name = "Dungeons" } end,
		GetAvailableActivities = function() return ids end,
		GetActivityInfoTable = function(id) return ALL[id] end,
	} })
	ns.Activities.Refresh()
	return ns.Activities, game
end
test("an empty short name falls back to the full name", function()
	local a = load_with({ 7, 8 })
	eq(a.Info(7).name, "Deadmines")
	eq(a.Info(8).name, "Scholomance")
end)
test("17 to 24 fits 17 and 24, not 16 or 25", function()
	local a = load_with({ 7 })
	eq({ a.FitsLevel(7, 16), a.FitsLevel(7, 17), a.FitsLevel(7, 24), a.FitsLevel(7, 25) }, { false, true, true, false })
end)
test("a maximum of 0 has no upper limit", function() eq(load_with({ 8 }).FitsLevel(8, 60), true) end)
test("an unknown activity or level gives nil", function()
	local a = load_with({ 7 })
	eq(a.Info(99), nil)
	eq(a.FitsLevel(99, 60), nil)
	eq(a.FitsLevel(7, nil), nil)
end)
test("an activity the game stops describing is left out", function()
	eq(load_with({ 7, 99 }).InCategory(2), { 7 })
end)
test("a category lists low levels first and can keep only my level", function()
	local a = load_with({ 8, 7, 9 })
	eq(a.InCategory(2), { 9, 7, 8 })
	eq(a.InCategory(2, 18), { 9, 7 })
	eq(a.Categories(), { { id = 2, name = "Dungeons" } })
end)
test("the list follows the game when it changes", function()
	local ids = { 7 }
	local a, game = load_with(ids)
	ids[2] = 9
	game.fire("LFG_LIST_AVAILABILITY_UPDATE")
	eq(a.InCategory(2), { 9, 7 })
end)
test("a group size of 0 means there is no limit", function()
	ALL[10] = activity("Elwynn Forest", "", 1, 10, 0)
	eq({ load_with({ 10 }).Info(10).maxMembers or "none", load_with({ 7 }).Info(7).maxMembers }, { "none", 5 })
	ALL[10] = nil
end)
test("who is in the zone of the entrance is near, who is in the place itself is there", function()
	ALL[7].mapID, ALL[8].mapID = 36, 230
	ALL[11] = activity("Durotar", "", 1, 10, 0)
	local a = load_with({ 7, 8, 9, 11 })
	eq({ a.Nearness(7, "Westfall"), a.Nearness(7, "Durotar") or "no", a.Nearness(8, "Searing Gorge"), a.Nearness(8, "Burning Steppes") }, { "entrance", "no", "entrance", "entrance" })
	eq({ a.Nearness(11, "Durotar"), a.Nearness(9, "Westfall") or "no", a.Nearness(99, "Westfall") or "no" }, { "there", "no", "no" })
	ALL[7].mapID, ALL[8].mapID, ALL[11] = nil, nil, nil
end)
test("the door of a mountain counts as the entrance, and the map's own name as inside", function()
	ALL[12], ALL[13] = activity("Upper Blackrock Spire", "", 55, 60, 10), activity("Stormwind Stockades", "", 24, 32)
	ALL[12].mapID, ALL[13].mapID = 229, 34
	local a = load_with({ 12, 13 })
	eq({ a.Nearness(12, "Blackrock Mountain"), a.Nearness(12, "Blackrock Spire"), a.Nearness(13, "Stormwind Stockade"), a.Nearness(13, "The Stockade"), a.Nearness(13, "") or "no" },
		{ "entrance", "there", "there", "there", "no" })
	ALL[12], ALL[13] = nil, nil
end)
