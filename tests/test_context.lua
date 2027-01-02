--[[
	Addon: Callboard
	File: tests/test_context.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Tests for Groups/Context.lua.
]]

local function setup(options)
	local o = options or {}
	o.units = o.units or {}
	local ns, game = load_addon({ "Core", "Text", "Data", "People", "Access", "Gear", "Board", "Context" }, {
		GetCurrentRegionName = function() return "EU" end, UnitLevel = function() return 58 end, UnitClass = function() return "Priest", "PRIEST" end, GetRealZoneText = function() return "Durotar" end,
		IsInGroup = function() return next(o.units) ~= nil end, IsInRaid = function() return o.raid or false end,
		UnitIsGroupLeader = function() return o.leader or false end, UnitIsGroupAssistant = function() return false end,
		UnitExists = function(unit) return unit == "player" or o.units[unit] ~= nil end,
		UnitGroupRolesAssigned = function(unit) return o.units[unit] or "NONE" end,
		C_LFGListRoles = { GetRoles = function() return { tank = false, healer = true, dps = false } end },
		C_LFGList = { HasActiveEntryInfo = function() return o.listed or false end },
		CallboardCharDB = { category = 2 },
	})
	ns.Activities = { InCategory = function(_, level) return level and { 8 } or { 7, 8 } end, Info = function(id) return { id = id, maxMembers = id == 70 and 40 or 5 } end }
	ns.Listings = { Search = function(...) o.searched = { ... } return true end }
	return ns.Context, game, o, ns
end
test("roles start from the game and stay ours once changed", function()
	local c, _, _, ns = setup()
	eq(c.Build(1000).roles, { tank = false, healer = true, dps = false })
	c.ToggleRole("tank")
	eq(ns.Character("roles"), { tank = true, healer = true, dps = false })
end)
test("becoming leader switches needs on, leaving the group switches back", function()
	local c, game, o = setup({ leader = true, units = { player = "TANK", party1 = "DAMAGER" } })
	local built = c.Build(1000)
	eq({ built.leading, built.needs }, { true, { tank = false, healer = true, dps = true } })
	o.units, o.leader = {}, false
	game.fire("GROUP_ROSTER_UPDATE")
	built = c.Build(1000)
	eq({ built.leading, built.needs }, { false })
end)
test("a member who leads nobody is not leading", function()
	local c = setup({ units = { player = "TANK", party1 = "HEALER" } })
	eq(c.Build(1000).leading, false)
	c = setup({ listed = true, units = { player = "TANK", party1 = "HEALER" } }) -- the leader's listing
	eq(c.Build(1000).leading, false)
end)
test("a member without a role leaves needs empty", function()
	local c = setup({ leader = true, units = { player = "TANK", party1 = "NONE" } })
	eq(c.Build(1000).needs, nil)
end)
test("a hidden role leaves needs empty", function()
	local c = setup({ leader = true, units = { player = "TANK", party1 = SECRET } })
	eq(c.Build(1000).needs, nil)
end)
test("a raid leaves needs empty until the player ticks", function()
	local c = setup({ leader = true, raid = true, units = { player = "TANK" } })
	eq(c.Build(1000).needs, nil)
	c.ToggleRole("healer")
	eq(c.Build(1000).needs, { tank = false, healer = true, dps = false })
end)
test("a solo player with a listing needs the other four", function()
	local c = setup({ listed = true })
	eq(c.Build(1000).needs, { tank = true, healer = false, dps = true })
end)
test("a manual tick wins until the group changes", function()
	local c, game, o = setup({ leader = true, units = { player = "TANK", party1 = "DAMAGER" } })
	c.ToggleRole("dps")
	eq(c.Build(1000).needs, { tank = false, healer = true, dps = false })
	o.units.party2 = "DAMAGER"
	game.fire("GROUP_ROSTER_UPDATE")
	eq(c.Build(1000).needs, { tank = false, healer = true, dps = true })
end)
test("picks of another category survive a category change", function()
	local c = setup()
	c.TogglePick(7) c.SetCategory(114) c.TogglePick(70)
	eq(c.Build(1000).picks, { [70] = true })
	c.SetCategory(2)
	eq(c.Build(1000).picks, { [7] = true })
end)
test("search sends the picks, and stale means picks, category or language differ", function()
	local c, _, o, ns = setup()
	c.TogglePick(8) c.TogglePick(7)
	eq(c.IsStale(), true)
	eq(c.Search(), true)
	eq({ o.searched[1], o.searched[2], c.IsStale() }, { 2, { 7, 8 }, false })
	ns.Character("filters").hasTank = true
	eq(c.IsStale(), false)
	c.TogglePick(8) eq(c.IsStale(), true)
	c.TogglePick(8) eq(c.IsStale(), false)
	ns.Fire("SEARCH_LOST") eq(c.IsStale(), true)
	c.Search() eq(c.IsStale(), false)
	c.ToggleLanguage("frFR") eq(c.IsStale(), true)
end)
test("a filter is saved, switched off without a trace, and all can be cleared", function()
	local c, _, _, ns = setup()
	local told = 0
	ns.On("CONTEXT_CHANGED", function() told = told + 1 end)
	c.SetFilter("hasTank", true) c.SetFilter("levelSpan", 5)
	eq(ns.Character("filters"), { hasTank = true, levelSpan = 5 })
	c.SetFilter("hasTank", false)
	eq(ns.Character("filters"), { levelSpan = 5 })
	c.ClearFilters()
	eq({ ns.Character("filters"), told }, { {}, 4 })
end)
test("others can ask for the player's own roles", function()
	local c = setup()
	eq(c.Roles(), { tank = false, healer = true, dps = false })
end)
test("ticks for a raid stay when someone joins, and go with the raid", function()
	local c, game, o = setup({ leader = true, raid = true, units = { player = "TANK" } })
	c.ToggleRole("healer")
	game.fire("GROUP_ROSTER_UPDATE") game.fire("PLAYER_ROLES_ASSIGNED")
	eq(c.Build(1000).needs, { tank = false, healer = true, dps = false })
	o.raid = false game.fire("GROUP_ROSTER_UPDATE") o.raid = true
	eq(c.Build(1000).needs, nil)
end)
test("changes made by the game are told apart from the player's own", function()
	local c, game, _, ns = setup()
	local seen = {}
	ns.On("CONTEXT_CHANGED", function(byGame) seen[#seen + 1] = byGame or false end)
	c.TogglePick(7) game.fire("ZONE_CHANGED_NEW_AREA") game.fire("PLAYER_LEVEL_UP", 21) game.fire("GROUP_ROSTER_UPDATE")
	eq(seen, { false, true, true, true })
end)
test("without picks only my level is searched, and showing all levels makes the list old", function()
	local c, _, o, ns = setup()
	c.Search() eq({ o.searched[2], c.IsStale() }, { { 8 }, false })
	c.ToggleAllLevels() eq({ ns.Character("allLevels"), c.IsStale() }, { true, true })
	c.Search() eq(o.searched[2], {})
end)
test("the free places of my group are known while the size is", function()
	local c, _, o, ns = setup()
	eq(c.OpenSpots(), 4)
	ns.Activities.Info = function() return nil end
	eq(c.OpenSpots(), nil)
end)
test("without picks the group size comes from the places of my level", function()
	local c, _, _, ns = setup()
	ns.Activities.InCategory = function(_, level) return level and { 8 } or { 8, 70 } end
	eq(c.OpenSpots(), 4)
	ns.SetCharacter("allLevels", true)
	eq(c.OpenSpots(), nil)
end)
test("places without a limit have no size, also next to one that has", function()
	local c, _, _, ns = setup()
	ns.Activities.Info = function(id) return { id = id, maxMembers = id == 7 and 5 or nil } end
	c.TogglePick(9) eq(c.OpenSpots(), nil)
	c.TogglePick(7) eq(c.OpenSpots(), nil)
end)
test("ticks for my own listing go when it ends", function()
	local c, game, o = setup({ listed = true })
	c.ToggleRole("healer")
	eq(c.Build(1000).needs.healer, true)
	game.fire("LFG_LIST_ACTIVE_ENTRY_UPDATE") eq(c.Build(1000).needs.healer, true)
	o.listed = false game.fire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
	o.listed = true
	eq(c.Build(1000).needs.healer, false)
end)
test("all languages can be added at once and taken away again", function()
	local c, game, _, ns = setup()
	game.C_LFGList.GetDefaultLanguageSearchFilter = function() return { enUS = true } end
	game.C_LFGList.GetAvailableLanguageSearchFilter = function() return { "enUS", "frFR", "deDE" } end
	eq(c.HasAllLanguages(), false)
	c.ToggleAllLanguages()
	eq({ ns.Character("filters").languages, c.HasAllLanguages(), c.IsStale() }, { { frFR = true, deDE = true }, true, true })
	c.ToggleAllLanguages()
	eq({ ns.Character("filters").languages or "none", c.HasAllLanguages() }, { "none", false })
	game.C_LFGList.GetAvailableLanguageSearchFilter = function() return { "enUS" } end
	eq(c.HasAllLanguages(), true) -- nothing to add
end)
test("the US has no other languages, as in the game's own window", function()
	local c, game = setup()
	game.GetCurrentRegionName = function() return "US" end
	game.C_LFGList.GetDefaultLanguageSearchFilter = function() return { enUS = true } end
	game.C_LFGList.GetAvailableLanguageSearchFilter = function() return { "enUS", "frFR" } end
	eq({ c.HasAllLanguages(), next(c.OtherLanguages()) == nil }, { true, true })
end)
test("a search for quests takes in the zones I have quests in, whatever their level", function()
	local c, game, o, ns = setup()
	local log = { { title = "Westfall", isHeader = true }, { title = "Red Silk Bandanas" }, { title = "Winterspring", isHeader = true } }
	game.C_QuestLog = { GetNumQuestLogEntries = function() return #log, 1 end, GetInfo = function(i) return log[i] end }
	local zones = { [201] = "Durotar", [202] = "Westfall", [203] = "Silithus", [204] = "Red Silk Bandanas" }
	ns.Activities = { InCategory = function(_, level) return level and { 201 } or { 201, 202, 203, 204 } end, Info = function(id) return { id = id, name = zones[id], inside = { [zones[id]] = true } } end }
	c.SetCategory(116) c.Search()
	eq(o.searched[2], { 201, 202 })
	c.TogglePick(203) c.Search()
	eq(o.searched[2], { 203 })
end)
test("a language filter from before is dropped in the US, where nobody could take it away", function()
	local _, game, _, ns = setup()
	ns.Character("filters").languages = { frFR = true }
	game.fire("PLAYER_LOGIN")
	eq(ns.Character("filters").languages, { frFR = true })
	game.GetCurrentRegionName = function() return "US" end
	game.fire("PLAYER_LOGIN")
	eq(ns.Character("filters").languages, nil)
end)
test("the list knows the zones of my quests, by any of their names", function()
	local c, game, _, ns = setup()
	local infos = { [201] = { inside = { Durotar = true } }, [202] = { inside = { Hinterlands = true, ["The Hinterlands"] = true } }, [203] = { inside = { Hyjal = true, ["Mount Hyjal"] = true } } }
	ns.Activities.InCategory = function(category) return category == 116 and { 201, 202, 203 } or {} end
	ns.Activities.Info = function(id) return infos[id] end
	local titles = { "The Hinterlands", "Mount Hyjal" }
	game.C_QuestLog = { GetNumQuestLogEntries = function() return #titles, 0 end, GetInfo = function(i) return { isHeader = true, title = titles[i] } end }
	eq(c.Build(1000).questZones, nil)
	ns.SetCharacter("category", 116)
	eq(c.Build(1000).questZones, { [202] = true, [203] = true })
end)

test("needs ticked by hand stay when nobody joined or left, and belong to their category", function()
	local c, game, _, ns = setup({ leader = true, units = { player = "TANK", party1 = "DAMAGER" } })
	c.ToggleRole("healer")
	eq(c.Needs().healer, false)
	game.fire("GROUP_ROSTER_UPDATE") -- the same people
	eq(c.Needs().healer, false)
	ns.Character("picks")[3] = { [7] = true }
	eq(c.Needs(3).healer, true)
	eq(c.Needs(2).healer, false)
end)
