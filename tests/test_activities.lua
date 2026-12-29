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
test("a zone the game calls by another name than its activity is still that zone", function()
	ALL[868] = activity("Hinterlands", "Hinterlands", 38, 54, 0)
	local a, game = load_with({ 868 })
	game.C_Map.GetAreaInfo = function(id) return id == 47 and "The Hinterlands" or nil end
	a.Refresh()
	eq({ a.Nearness(868, "The Hinterlands"), a.Nearness(868, "Hinterlands"), a.Nearness(868, "Westfall") or "no" }, { "there", "there", "no" })
	ALL[868] = activity("Mount Hyjal", "Hyjal", 55, 60, 0)
	a.Refresh()
	eq({ a.Info(868).inside["Mount Hyjal"], a.Info(868).inside.Hyjal }, { true, true })
	ALL[868] = nil
end)
local function load_empty(categories)
	local asked = 0
	local ns, game = load_addon({ "Core", "Text", "Activities" }, { C_LFGList = {
		GetAvailableCategories = function() return categories end, GetLfgCategoryInfo = function() return { name = "Dungeons" } end,
		GetAvailableActivities = function() return { 7 } end, GetActivityInfoTable = function(id) return ALL[id] end,
		RequestAvailableActivities = function() asked = asked + 1 end,
	}, GetRealZoneText = function() return "" end })
	return ns, game, function() return asked end
end
test("a list that is still empty at login is asked for, and is there when the answer comes", function()
	local categories = {}
	local ns, game, asked = load_empty(categories)
	game.fire("PLAYER_LOGIN")
	eq({ asked(), ns.Activities.WhyEmpty() }, { 1, "Blizzard's group finder is not loaded yet." })
	categories[1] = 2
	game.fire("LFG_LIST_AVAILABILITY_UPDATE")
	eq({ asked(), #ns.Activities.Categories(), ns.Activities.WhyEmpty() or "full" }, { 1, 1, "full" })
end)
test("a list that is there is not asked for again, but every level may add to it", function()
	local ns, game, asked = load_empty({ 2 })
	game.fire("PLAYER_LOGIN") ns.Activities.Request()
	eq(asked(), 0)
	game.fire("PLAYER_LEVEL_UP", 20)
	eq(asked(), 1)
end)
test("asking takes a list that came without news", function()
	local categories = {}
	local ns, game, asked = load_empty(categories)
	game.fire("PLAYER_LOGIN")
	categories[1] = 2
	ns.Activities.Request()
	eq({ asked(), #ns.Activities.Categories() }, { 1, 1 })
end)
test("who may not use the group finder reads the game's reason", function()
	local ns, game = load_empty({})
	game.C_LFGInfo.CanPlayerUsePremadeGroup = function() return false, "Requires level 10" end
	game.fire("PLAYER_LOGIN")
	eq(ns.Activities.WhyEmpty(), "Requires level 10")
end)
test("an error in one module does not keep the others from starting", function()
	local ns, game = load_empty({ 2 })
	game.allowErrors = true
	local started = {}
	ns.RegisterEvent("SOME_EVENT", function() error("broken") end)
	ns.RegisterEvent("SOME_EVENT", function() started[#started + 1] = "event" end)
	ns.On("SOME_MESSAGE", function() error("broken") end)
	ns.On("SOME_MESSAGE", function() started[#started + 1] = "message" end)
	game.fire("SOME_EVENT") ns.Fire("SOME_MESSAGE")
	eq({ started, #game.errors }, { { "event", "message" }, 2 })
end)
test("names that are still blank are left out and asked for", function()
	local ns, game, asked = load_empty({ 2 })
	local name = ""
	game.C_LFGList.GetLfgCategoryInfo = function() return { name = name } end
	game.fire("PLAYER_LOGIN")
	eq({ asked(), #ns.Activities.Categories() }, { 1, 0 })
	name = "Dungeons"
	game.C_LFGList.GetActivityInfoTable = function() return activity("", "", 17, 24) end
	game.fire("LFG_LIST_AVAILABILITY_UPDATE")
	eq(#ns.Activities.Categories(), 0)
	game.C_LFGList.GetActivityInfoTable = function(id) return ALL[id] end
	ns.Activities.Request()
	eq({ asked(), #ns.Activities.Categories(), ns.Activities.HasCategory(2), ns.Activities.HasCategory(3) }, { 1, 1, true, false })
end)
test("one name that stays blank does not make every opening ask the game", function()
	local ns, game, asked = load_empty({ 2 })
	game.C_LFGList.GetAvailableActivities = function() return { 7, 99 } end
	game.C_LFGList.GetActivityInfoTable = function(id) return id == 99 and activity("", "", 1, 2) or ALL[id] end
	local told = 0
	ns.On("ACTIVITIES_CHANGED", function() told = told + 1 end)
	game.fire("PLAYER_LOGIN") ns.Activities.Request() ns.Activities.Request()
	eq({ asked(), told, ns.Activities.InCategory(2) }, { 0, 1, { 7 } })
	game.C_LFGList.GetActivityInfoTable = function(id) return ALL[id == 99 and 9 or id] end
	ns.Activities.Request()
	eq({ told, #ns.Activities.InCategory(2) }, { 2, 2 })
end)
test("an error while reading the list keeps the list from before", function()
	local ns, game = load_empty({ 2 })
	game.fire("PLAYER_LOGIN")
	game.allowErrors = true
	game.C_LFGList.GetActivityInfoTable = function() error("broken") end
	game.fire("LFG_LIST_AVAILABILITY_UPDATE")
	eq({ #ns.Activities.Categories(), ns.Activities.Info(7).name }, { 1, "Deadmines" })
end)
