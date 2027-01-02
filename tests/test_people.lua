--[[
	Addon: Callboard
	File: tests/test_people.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Tests for Groups/People.lua.
]]

local function setup(options)
	local o = options or {}
	o.party = o.party or {}
	local ns, game = load_addon({ "Core", "Data", "People" }, {
		CallboardDB = o.account, IsInRaid = function() return false end, IsInGroup = function() return #o.party > 0 end,
		GetNumGroupMembers = function() return #o.party + 1 end, IsInInstance = function() return o.place ~= nil, o.kind or "party" end,
		GetInstanceInfo = function() return o.place end, UnitClass = function() return "Mage", "MAGE" end, UnitLevel = function() return 40 end,
		UnitExists = function(unit) return unit == "player" or o.party[tonumber(unit:match("%d+"))] ~= nil end,
		UnitName = function(unit)
			local name = o.party[tonumber(unit:match("%d+"))]
			if rawequal(name, SECRET) then return SECRET, SECRET end
			return (name or "Me Myself"):match("^(%S+) (%S+)$")
		end,
		Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = " " } },
	})
	return ns.People, game, o, ns
end
test("people in my group are remembered with their class and where we were", function()
	local p, game, o = setup({ party = { "Ann Oak" } })
	game.fire("GROUP_ROSTER_UPDATE")
	eq({ p.InGroup("Ann Oak"), p.InGroup("Me Myself"), p.Known("Ann Oak").groups, p.Known("Me Myself") }, { true, false, 1 })
	o.place = "Scholomance" game.fire("PLAYER_ENTERING_WORLD")
	local ann = p.Known("Ann Oak")
	eq({ ann.class, ann.level, ann.place, ann.groups }, { "MAGE", 40, "Scholomance", 1 })
end)
test("one evening together counts once, the next one again", function()
	local p, game, o = setup({ party = { "Ann Oak" } })
	game.fire("GROUP_ROSTER_UPDATE") game.wait(3600) game.fire("GROUP_ROSTER_UPDATE") game.wait(7000) game.fire("GROUP_ROSTER_UPDATE")
	eq(p.Known("Ann Oak").groups, 1)
	game.wait(7300) game.fire("GROUP_ROSTER_UPDATE")
	eq(p.Known("Ann Oak").groups, 1) -- nobody left in between
	o.party = {} game.fire("GROUP_ROSTER_UPDATE") game.wait(7300)
	o.party = { "Ann Oak" } game.fire("GROUP_ROSTER_UPDATE")
	eq(p.Known("Ann Oak").groups, 2)
end)
test("nobody is remembered from a battleground or under a hidden name", function()
	local p, game = setup({ party = { "Ann Oak" }, place = "Warsong Gulch", kind = "pvp" })
	game.fire("GROUP_ROSTER_UPDATE") eq({ p.InGroup("Ann Oak"), p.Known("Ann Oak") }, { true, nil })
	p, game = setup({ party = { SECRET } })
	game.fire("GROUP_ROSTER_UPDATE") eq(#p.Recent(5), 0)
end)
test("someone who left is no longer in my group", function()
	local p, game, o = setup({ party = { "Ann Oak" } })
	game.fire("GROUP_ROSTER_UPDATE") o.party[1] = nil game.fire("GROUP_ROSTER_UPDATE")
	eq({ p.InGroup("Ann Oak"), p.Recent(5)[1].name }, { false, "Ann Oak" })
end)
test("a mark and a note stay, and taking both back forgets a stranger", function()
	local p, _, _, ns = setup()
	local told = 0
	ns.On("PEOPLE_CHANGED", function() told = told + 1 end)
	p.ToggleGood("Bob Elm") p.SetNote("Bob Elm", "  calm tank ")
	eq({ p.Known("Bob Elm").good, p.Known("Bob Elm").note, told, #p.Recent(5) }, { true, "calm tank", 2, 0 })
	p.ToggleGood("Bob Elm") p.SetNote("Bob Elm", " ")
	eq(p.Known("Bob Elm"), nil)
end)
test("the latest come first, and no more than asked for", function()
	local p, game, o = setup({ party = { "Ann Oak" } })
	game.fire("GROUP_ROSTER_UPDATE") game.wait(60) o.party[1] = "Bob Elm" game.fire("GROUP_ROSTER_UPDATE")
	eq({ p.Recent(5)[1].name, p.Recent(5)[2].name, #p.Recent(1) }, { "Bob Elm", "Ann Oak", 1 })
end)
test("after 90 days only people with a mark or a note stay, and broken entries go", function()
	local old = 1700001000 - 91 * 86400
	local p, game = setup({ account = { people = { ["Ann Oak"] = { groups = 2, at = old }, ["Bob Elm"] = { groups = 1, at = old, good = true }, ["Cy Ash"] = 5, ["Di Fir"] = { groups = 1, at = 1700000000 } } } })
	game.fire("PLAYER_LOGIN")
	eq({ p.Known("Ann Oak"), p.Known("Bob Elm") ~= nil, p.Known("Cy Ash"), p.Known("Di Fir") ~= nil }, { nil, true, nil, true })
end)
test("a member who is not loaded yet has no name", function()
	local ns = load_addon({ "Core", "Text", "Data", "People" }, { UNKNOWNOBJECT = "Unknown", UnitName = function() return "Unknown" end })
	eq(ns.People.FullName("party1"), nil)
end)
test("a name that loads late is noticed then, and a saved unknown one goes", function()
	local p, game, o, ns = setup({ account = { people = { Unknown = { groups = 1, at = 1700000990 } } } })
	game.UNKNOWNOBJECT = "Unknown"
	game.fire("PLAYER_LOGIN") eq(p.Known("Unknown"), nil)
	o.party = { "Ann Oak" }
	game.fire("UNIT_NAME_UPDATE", "nameplate3") eq(p.InGroup("Ann Oak"), false)
	game.fire("UNIT_NAME_UPDATE", "party1") eq(p.InGroup("Ann Oak"), true)
end)
test("a level the game does not know keeps the old one", function()
	local p, game = setup({ party = { "Ann Oak" } })
	game.fire("GROUP_ROSTER_UPDATE")
	game.UnitLevel = function() return 0 end game.fire("GROUP_ROSTER_UPDATE")
	eq(p.Known("Ann Oak").level, 40)
end)
test("a reload within one long group does not count it again", function()
	local at = 1000
	local p, game = setup({ party = { "Ann Oak" }, account = { people = { ["Ann Oak"] = { groups = 1, at = at } } } })
	game.wait(at + 90000 - game.now) p.Known("Ann Oak").at = game.time() - 8000
	game.fire("PLAYER_ENTERING_WORLD")
	eq(p.Known("Ann Oak").groups, 1)
end)
test("names that load late after a login do not count the group again", function()
	local _, game = setup({ party = { "Ann Oak" } })
	game.fire("GROUP_ROSTER_UPDATE")
	local kept = game.CallboardDB
	local again, late = setup({ party = { "Ann Oak" }, account = kept })
	late.wait(9000)
	local name = late.UnitName
	late.UnitName = function(unit) if unit ~= "player" then return "Unknown" end return name(unit) end
	late.UNKNOWNOBJECT = "Unknown"
	late.fire("GROUP_ROSTER_UPDATE")
	late.UnitName = name
	late.fire("GROUP_ROSTER_UPDATE")
	eq(again.Known("Ann Oak").groups, 1)
end)
test("coming back right after a long evening together is the same evening", function()
	local p, game, o = setup({ party = { "Ann Oak" } })
	game.fire("GROUP_ROSTER_UPDATE") game.wait(3 * 3600)
	o.party = {} game.fire("GROUP_ROSTER_UPDATE") game.wait(60)
	o.party = { "Ann Oak" } game.fire("GROUP_ROSTER_UPDATE")
	eq(p.Known("Ann Oak").groups, 1)
end)

test("a hidden or loading surname never creates a first-name contact", function()
	local last = SECRET
	local ns, game = load_addon({ "Core", "Data", "People" }, {
		UNKNOWNOBJECT = "Unknown", UnitName = function(unit)
			if unit == "player" then return "Me", "Myself" end
			return "Ann", last
		end,
		GetNumGroupMembers = function() return 2 end, IsInGroup = function() return true end,
		IsInRaid = function() return false end, UnitLevel = function() return 35 end,
		UnitExists = function(unit) return unit == "party1" end,
	})
	game.fire("GROUP_ROSTER_UPDATE")
	eq(ns.People.Known("Ann"), nil)
	last = "Unknown"
	game.fire("UNIT_NAME_UPDATE", "party1")
	eq(ns.People.Known("Ann Unknown"), nil)
	last = "Oak"
	game.fire("UNIT_NAME_UPDATE", "party1")
	eq({ ns.People.InGroup("Ann Oak"), #ns.People.Recent(10) }, { true, 1 })
end)

test("an already combined full name stays intact while an empty first name is ignored", function()
	local first, last = "Ann Oak", ""
	local ns = load_addon({ "Core", "Data", "People" }, { UnitName = function() return first, last end })
	eq(ns.People.FullName("party1"), "Ann Oak")
	first, last = "", "Oak"
	eq(ns.People.FullName("party1"), nil)
end)

test("a party of five has four party tokens and a raid includes the player", function()
	local raid, seen = false, {}
	local ns, game = load_addon({ "Core", "Data", "People" }, {
		IsInRaid = function() return raid end, IsInGroup = function() return true end,
		GetNumGroupMembers = function() return 5 end, UnitLevel = function() return 45 end,
		UnitExists = function(unit) seen[unit] = true return true end,
		UnitName = function(unit) if unit == "player" or unit == "raid1" then return "Me", "Myself" end return "Ann", unit end,
	})
	game.fire("GROUP_ROSTER_UPDATE")
	eq({ #ns.People.Recent(10), seen.party5 }, { 4 })
	raid = true
	game.fire("GROUP_ROSTER_UPDATE")
	eq({ ns.People.InGroup("Ann raid5"), ns.People.InGroup("Me Myself") }, { true, false })
end)

test("Forever uses the unmodified name, or waits until the surname is ready", function()
	local last = nil
	local ns = load_addon({ "Core", "Data", "People" }, {
		RegionalUniqueNamesEnabled = function() return true end,
		UnitName = function() return "Ann" end,
		UnitNameUnmodified = function() return "Ann", last end,
	})
	eq(ns.People.FullName("party1"), nil)
	last = "Oak"
	eq(ns.People.FullName("party1"), "Ann Oak")
end)
