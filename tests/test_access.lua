--[[
	Addon: Callboard
	File: tests/test_access.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Keys, the Drakefire Amulet and raid locks.
]]

local SCHOLO, ONYXIA, DEADMINES = 797, 838, 799

local function setup(items, saved)
	local asked = { count = 0, raids = 0 }
	local ns, game = load_addon({ "Core", "Text", "Data", "People", "Access", "Gear", "Board" }, {
		C_Item = {
			GetItemCount = function(id, withBank) asked.count = asked.count + 1 return items[id] or (withBank and items["bank" .. id]) or 0 end,
			GetItemNameByID = function(id) return id == 16309 and items.named ~= false and "Drakefire Amulet" or nil end,
			RequestLoadItemDataByID = function(id) asked.loaded = id end,
		},
		IsInGroup = function() return false end,
		RequestRaidInfo = function() asked.raids = asked.raids + 1 end,
		GetNumSavedInstances = function() return #saved end,
		GetSavedInstanceInfo = function(i) local s = saved[i] return "Name", 77, s.reset, 1, s.locked, false, 0, true, 40, "", s.total, s.done, false, s.map end,
	})
	local maps = { [SCHOLO] = 289, [ONYXIA] = 249, [DEADMINES] = 36 }
	ns.Activities = {
		Info = function(id) return { id = id, name = "Place", category = 2, minLevel = 10, maxLevel = 60, maxMembers = 5, mapID = maps[id] } end,
		FitsLevel = function() return true end, Nearness = function() end,
	}
	game.C_QuestLog = { IsOnQuest = function() return false end, IsComplete = function() return false end }
	return ns, game, asked
end
local CONTEXT = { category = 2, picks = {}, roles = {}, level = 60 }
local function reasons(ns, id, kind)
	return ns.Board.Reasons({ kind = kind or "group", source = "listing", name = "Ann Oak", activities = { id }, at = 1, resultID = 1 }, CONTEXT)
end
test("a group for a place says when the player carries its key", function()
	local ns = setup({ [13704] = 1 }, {})
	eq({ reasons(ns, SCHOLO), reasons(ns, DEADMINES), reasons(ns, SCHOLO, "player") }, { { "your level", "you have the key" }, { "your level" }, { "right level" } })
end)
test("a missing key is not mentioned, because one in the group is enough", function()
	eq(reasons(setup({}, {}), SCHOLO), { "your level" })
end)
test("everyone needs the Drakefire Amulet, so its lack is said, but not while it lies in the bank", function()
	eq(reasons(setup({}, {}), ONYXIA), { "your level", "you lack Drakefire Amulet" })
	eq({ reasons(setup({ [16309] = 1 }, {}), ONYXIA), reasons(setup({ bank16309 = 1 }, {}), ONYXIA) }, { { "your level" }, { "your level" } })
	local ns, _, asked = setup({ named = false }, {})
	eq({ reasons(ns, ONYXIA), asked.loaded }, { { "your level" }, 16309 })
end)
test("the bags are looked through once, and again when they change", function()
	local items = {}
	local ns, game, asked = setup(items, {})
	reasons(ns, SCHOLO) reasons(ns, SCHOLO)
	eq(asked.count, 1)
	items[13704] = 1
	game.fire("BAG_UPDATE_DELAYED")
	eq({ reasons(ns, SCHOLO), asked.count }, { { "your level", "you have the key" }, 2 })
end)
test("a raid the player is saved to says so, an old or open lock does not", function()
	local saved = { { map = 249, reset = 90000, locked = true, done = 1, total = 3 } }
	local ns, game, asked = setup({ [16309] = 1 }, saved)
	local fired = 0
	ns.On("CONTEXT_CHANGED", function() fired = fired + 1 end)
	game.fire("PLAYER_ENTERING_WORLD")
	eq({ asked.raids, reasons(ns, ONYXIA) }, { 1, { "your level" } }) -- the answer comes later
	game.fire("UPDATE_INSTANCE_INFO")
	eq({ reasons(ns, ONYXIA), ns.Access.Lock(ONYXIA), fired }, { { "your level", "you're saved" }, { done = 1, total = 3, ends = 91000 }, 1 })
	game.fire("UPDATE_INSTANCE_INFO")
	eq(fired, 1) -- nothing new, nothing to draw
	game.now = 91001
	eq(ns.Access.Lock(ONYXIA), nil)
	game.now, saved[1].locked = 1000, false
	game.fire("UPDATE_INSTANCE_INFO")
	eq({ ns.Access.Lock(ONYXIA) or "none", fired }, { "none", 2 })
end)
test("every place of a listing is looked at, not only the first", function()
	local ns, game = setup({ [13704] = 1 }, { { map = 249, reset = 90000, locked = true, done = 1, total = 3 } })
	game.fire("UPDATE_INSTANCE_INFO")
	eq(ns.Board.Reasons({ kind = "group", source = "listing", name = "Ann Oak", activities = { DEADMINES, SCHOLO, ONYXIA }, at = 1, resultID = 1 }, CONTEXT),
		{ "your level", "you have the key", "you lack Drakefire Amulet", "you're saved" })
end)
test("the list is drawn again when a key comes or goes, or the amulet's name has loaded", function()
	local items = { named = false }
	local ns, game = setup(items, {})
	local fired = 0
	ns.On("CONTEXT_CHANGED", function() fired = fired + 1 end)
	reasons(ns, SCHOLO) reasons(ns, ONYXIA)
	game.fire("BAG_UPDATE_DELAYED")
	eq(fired, 0) -- other things moved
	items[13704] = 1
	game.fire("BAG_UPDATE_DELAYED")
	eq(fired, 1)
	game.fire("ITEM_DATA_LOAD_RESULT", 16309, false) -- no name, so drawing would only ask again
	game.fire("ITEM_DATA_LOAD_RESULT", 5, true)
	eq(fired, 1)
	items.named = true
	game.fire("ITEM_DATA_LOAD_RESULT", 16309, true)
	eq({ fired, reasons(ns, ONYXIA) }, { 2, { "your level", "you lack Drakefire Amulet" } })
end)
