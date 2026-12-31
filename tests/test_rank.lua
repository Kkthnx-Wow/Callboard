--[[
	Addon: Callboard
	File: tests/test_rank.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Tests for the ranking in Groups/Board.lua.
]]

local ns = load_addon({ "Core", "Text", "Data", "People", "Access", "Gear", "Board" })
ns.Activities = { FitsLevel = function(id, level) if not level then return nil end return id ~= 50 end, Info = function() end,
	Nearness = function(id, zone) return zone == "Westfall" and "entrance" or zone == "Loch Modan" and "there" or nil end }
local Board = ns.Board
local HEAL, TANK_ONLY = { healer = true }, { tank = true, healer = false, dps = false }

local function group(fields)
	local e = { key = "Zed Last", kind = "group", source = "listing", activities = { 1 }, at = 0 }
	for k, v in pairs(fields) do e[k] = v end
	return e
end
local function context(fields)
	local c = { picks = {}, roles = HEAL, level = 58, zone = "Durotar", now = 1000 }
	for k, v in pairs(fields or {}) do c[k] = v end
	return c
end
local function first(a, b, c)
	a.key, b.key = a.key .. "2", b.key .. "1" -- the tie rule would put b first
	eq({ Board.Compare(a, b, c), Board.Compare(b, a, c) }, { true, false })
end
local needsHealer = { tank = false, healer = true, dps = false }

test("needing my role beats a fuller group", function()
	first(group({ wants = needsHealer, numMembers = 2, maxMembers = 5 }), group({ wants = TANK_ONLY, numMembers = 4, maxMembers = 5 }), context())
end)
test("a picked activity beats everything else", function()
	first(group({ activities = { 3 } }), group({ wants = needsHealer, relation = "friend", numMembers = 4, maxMembers = 5 }), context({ picks = { [3] = true } }))
end)
test("unknown sits between yes and no", function()
	first(group({ wants = needsHealer }), group({}), context())
	first(group({}), group({ wants = TANK_ONLY }), context())
end)
test("a role that is partly known is unknown, not no", function()
	first(group({ wants = { tank = false } }), group({ wants = TANK_ONLY }), context())
end)
test("the right level beats a friend", function()
	first(group({}), group({ activities = { 50 }, relation = "friend" }), context())
end)
test("a friend outranks a fuller group", function()
	first(group({ relation = "friend", numMembers = 2, maxMembers = 5 }), group({ numMembers = 4, maxMembers = 5 }), context())
end)
test("40 percent of a raid is less full than 60 percent of a dungeon", function()
	first(group({ numMembers = 3, maxMembers = 5 }), group({ numMembers = 16, maxMembers = 40 }), context())
end)
test("my zone beats a newer group", function()
	first(group({ zone = "Durotar", at = 1 }), group({ zone = "Tirisfal Glades", at = 900 }), context())
end)
test("the newer of two like groups comes first", function() first(group({ at = 900 }), group({ at = 1 }), context()) end)
test("equal entries keep one order in both directions", function()
	local a, b = group({ key = "Ann Oak" }), group({ key = "Bob Elm" })
	eq({ Board.Compare(a, b, context()), Board.Compare(b, a, context()), Board.Compare(a, a, context()) }, { true, false, false })
end)
test("reasons are the yes answers in question order", function()
	eq(Board.Reasons(group({ wants = needsHealer, relation = "guild", zone = "Durotar" }), context({ allLevels = true })), { "needs healer", "your level", "guild", "your zone" })
	eq(Board.Reasons(group({ zone = "Durotar" }), context()), { "your level", "your zone" })
end)
test("a group without room for my role says what it still needs", function()
	local wants = { tank = true, healer = false, dps = true }
	eq(Board.Reasons(group({ wants = wants }), context()), { "needs tank or damage", "your level" })
	eq(Board.Reasons(group({ wants = { tank = false, healer = false, dps = false } }), context()), { "your level" })
	eq(Board.Reasons(group({ wants = { tank = true } }), context()), { "your level" }) -- it may want a healer too
end)
test("an unknown level gives no level reason", function() eq(Board.Reasons(group({}), context({ level = false })), {}) end)
test("a player is judged by their roles and level", function()
	local player = group({ kind = "player", roles = { tank = true, healer = true, dps = false }, level = 57 })
	eq(Board.Reasons(player, context({ needs = { tank = true, healer = false, dps = true } })), { "tank", "right level" })
end)
test("needs nil makes the role question unknown for players", function()
	local tank = group({ kind = "player", roles = { tank = true }, at = 1 })
	first(group({ kind = "player", roles = { dps = true }, at = 9 }), tank, context())
end)
test("missing roles of a group with tank and healer is damage only", function()
	eq(Board.Missing({ tank = 1, healer = 1, dps = 1 }, 5), { tank = false, healer = false, dps = true })
end)
test("no more roles are missing than the group has places", function()
	eq(Board.Missing({ tank = 2, healer = 0, dps = 2 }, 5), { tank = false, healer = true, dps = false })
	eq(Board.Missing({ tank = 0, healer = 0, dps = 4 }, 5), { tank = true, healer = true, dps = false })
	eq(Board.Missing({ tank = 2, healer = 0, dps = 1 }, 5), { tank = false, healer = true, dps = true })
	eq(Board.Missing({ tank = 0, healer = 0, dps = 5 }, 5), { tank = false, healer = false, dps = false })
end)
test("a raid's missing roles are unknown", function() eq(Board.Missing({ tank = 1, healer = 1, dps = 1 }, 40), nil) end)
test("near the entrance beats my zone, and the zone is said", function()
	first(group({ zone = "Westfall", at = 1 }), group({ zone = "Durotar", at = 900 }), context())
	eq({ Board.Reasons(group({ zone = "Westfall" }), context()), Board.Reasons(group({ zone = "Loch Modan" }), context()) }, { { "your level", "in Westfall" }, { "your level", "already there" } })
end)
test("your level takes no place from a reason that is shown", function()
	eq(Board.Reasons(group({ wants = needsHealer, relation = "guild", zone = "Westfall" }), context()), { "needs healer", "your level", "guild", "in Westfall" })
end)
test("the level of a player takes no place from another reason either", function()
	local player = group({ kind = "player", roles = { tank = true }, level = 57, relation = "guild", zone = "Westfall" })
	eq(Board.Reasons(player, context({ needs = { tank = true } })), { "tank", "right level", "guild", "in Westfall" })
end)
local fits, near = ns.Activities.FitsLevel, ns.Activities.Nearness
local function with_two_dungeons(func) -- 60: for level 13 to 20, far off; 61: only to 18, its entrance is in Orgrimmar
	ns.Activities.FitsLevel = function(id, level) return level >= 13 and level <= (id == 60 and 20 or 18) end
	ns.Activities.Nearness = function(id, zone) return id == 61 and zone == "Orgrimmar" and "entrance" or id == 60 and zone == "Loch Modan" and "there" or nil end
	func()
	ns.Activities.FitsLevel, ns.Activities.Nearness = fits, near
end
test("only the activities that matter to the player are judged", function()
	with_two_dungeons(function()
		local both = { kind = "player", activities = { 61, 60 }, level = 13, zone = "Orgrimmar" }
		eq(Board.Reasons(group(both), context({ level = 20 })), { "right level" }) -- 61 is not for level 20
		eq(Board.Reasons(group(both), context({ level = 16 })), { "right level", "in Orgrimmar" })
		eq(Board.Reasons(group(both), context({ level = 20, allLevels = true })), { "right level", "in Orgrimmar" })
		eq(Board.Reasons(group(both), context({ level = 20, picks = { [61] = true } })), { "right level", "in Orgrimmar" })
		eq(Board.Reasons(group(both), context({ level = 16, picks = { [60] = true } })), { "right level" })
	end)
end)
test("who is there already comes before who is only in the zone", function()
	first(group({ zone = "Loch Modan", at = 1 }), group({ zone = "Westfall", at = 9 }), context())
end)
test("something else that was not picked changes nothing about the level", function()
	with_two_dungeons(function()
		local c = context({ level = 30, picks = { [60] = true } })
		first(group({ activities = { 60 }, at = 9 }), group({ activities = { 60, 61 }, at = 1 }), c)
	end)
end)
test("the first activity that matters is one whose level fits", function()
	with_two_dungeons(function()
		local function named(entry, c) return Board.First(group(entry), c) end
		-- 61 ends at level 18, 60 at 20: both matter to a player of 16, only 60 fits one of 19
		eq(named({ kind = "player", activities = { 61, 60 }, level = 19 }, context({ level = 16 })), 60)
		eq(named({ activities = { 61, 60 } }, context({ level = 19, picks = { [60] = true, [61] = true } })), 60)
		eq(named({ activities = { 61, 60 } }, context({ level = 40, picks = { [60] = true, [61] = true } })), 61)
		eq(named({ activities = {} }, context()) or "none", "none")
	end)
end)
