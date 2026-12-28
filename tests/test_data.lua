--[[
	Addon: Callboard
	File: tests/test_data.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Tests for Core/Data.lua.
]]

test("a new character gets defaults and does not share tables", function()
	local a, b = load_addon({ "Core", "Data" }), load_addon({ "Core", "Data" })
	a.Character("picks")[2] = { [7] = true }
	eq(b.Character("picks")[2], nil)
end)
test("a table changed in place is what gets saved", function()
	local ns, game = load_addon({ "Core", "Data" })
	ns.Character("picks")[2] = { [7] = true }
	eq(game.CallboardCharDB.picks[2][7], true)
end)
test("a saved false stays false", function()
	local ns = load_addon({ "Core", "Data" }, { CallboardDB = { alertSound = false } })
	eq(ns.Account("alertSound"), false)
end)
test("a saved value of the wrong type reads as the default", function()
	local ns = load_addon({ "Core", "Data" }, { CallboardDB = { askMessage = 5 } })
	eq(ns.Account("askMessage"), "")
end)
test("a misspelled key is an error", function()
	local ns = load_addon({ "Core", "Data" })
	eq(pcall(ns.Account, "askMesage"), false)
	eq(pcall(ns.SetCharacter, "pick", {}), false)
end)
test("a secret value reads as the fallback", function()
	local ns = load_addon({ "Core" })
	eq(ns.Readable(SECRET, "none"), "none")
	eq(ns.Readable(nil, "none"), "none")
	eq(ns.Readable(false, "none"), false)
end)
test("two listeners for one game event both run", function()
	local ns, game = load_addon({ "Core" })
	local seen = {}
	ns.RegisterEvent("SOME_EVENT", function(value) seen[#seen + 1] = value end)
	ns.RegisterEvent("SOME_EVENT", function(value) seen[#seen + 1] = value * 2 end)
	game.fire("SOME_EVENT", 4)
	eq(seen, { 4, 8 })
end)
