--[[
	Addon: Callboard
	File: tests/test_rows.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Tests for UI/Rows.lua.
]]

local ns = load_addon({ "Core", "Text", "Data", "People", "Access", "Gear", "Rows" }, { LOCALIZED_CLASS_NAMES_MALE = { MAGE = "Mage", WARRIOR = "Warrior" } })
ns.Activities = { Info = function(id) return id == 1 and { name = "Scholomance" } or id == 2 and { name = "Stratholme" } or nil end }
ns.Board = { RANGED = { MAGE = true } }
ns.Listings = { ClassesByRole = function() return { tank = {}, healer = {}, dps = {} }, 0 end }
local function text(fields, reasons, now)
	local e = { activities = { 1 }, source = "listing", kind = "group", at = 980 }
	for k, v in pairs(fields) do e[k] = v end
	return ns.Rows.Text(e, reasons or {}, now or 1000)
end
test("a full row reads title, size, reasons, source and age", function()
	local t = text({ name = "Ann Oak", numMembers = 4, maxMembers = 5, source = "chat" }, { "needs healer", "your level" })
	eq({ t.title, t.size, t.name, t.why, t.facts }, { "Scholomance", "4/5", "Ann Oak", "needs healer \194\183 your level", "chat, 20s ago" })
end)
test("gear stays on the line beside someone's own words, grey only when I have enough", function()
	local n = load_addon({ "Core", "Text", "Data", "People", "Access", "Gear", "Rows" }, { GetClassColorObj = function() end })
	n.Activities, n.Board = ns.Activities, ns.Board
	local function line(gear, hasGear)
		local e = { kind = "group", source = "chat", activities = { 1 }, at = 980, name = "Ann Oak", chatText = "LFM", rank = { gear = gear, hasGear = hasGear } }
		return n.Rows.Line(e, n.Rows.Text(e, { "needs healer", gear }, 1000))
	end
	local below, enough = line("you're below 750 GS", false), line("wants 750 GS", true)
	eq({ below:find("needs healer", 1, true), below:find("|cff%x+you're below") }, {})
	assert(below:find("you're below 750 GS", 1, true) and enough:find("|c%x+wants 750 GS|r"), enough)
end)
test("a listing shows only its age", function() eq({ text({}).why, text({}).facts }, { nil, "20s ago" }) end)
test("no name is said, no size is left empty", function()
	local t = text({})
	eq({ t.name, t.size }, { "Unknown leader", "" })
end)
test("a player has no size, and an unnamed player is not a leader", function()
	local t = text({ kind = "player", numMembers = 1, maxMembers = 5 })
	eq({ t.name, t.size }, { "Unknown player", "" })
end)
test("a size without a known maximum shows the count", function() eq(text({ numMembers = 7 }).size, "7") end)
test("several activities show the first and how many more", function() eq(text({ activities = { 1, 2, 9 } }).title, "Scholomance +2") end)
test("an unknown activity is said", function() eq(text({ activities = { 9 } }).title, "Unknown activity") end)
test("ages read 20s, 3m, 1h and never below 0", function()
	eq({ ns.Rows.Age(20), ns.Rows.Age(59), ns.Rows.Age(60), ns.Rows.Age(200), ns.Rows.Age(3600), ns.Rows.Age(-4) }, { "20s", "59s", "1m", "3m", "1h", "0s" })
end)
test("role slots of a dungeon group show who is there", function()
	eq(ns.Rows.Slots({ kind = "group", maxMembers = 5, filled = { tank = 1, healer = 0, dps = 2 } }),
		{ { "tank", true }, { "healer", false }, { "dps", true, false }, { "dps", true, false }, { "dps", false, false } })
end)
test("a dungeon group always shows five icons, one lit for each member", function()
	local function drawn(tank, healer, dps, role)
		local slots, lit, open = ns.Rows.Slots({ kind = "group", maxMembers = 5, filled = { tank = tank, healer = healer, dps = dps }, rank = { role = role } }), 0, {}
		for _, slot in ipairs(slots) do if slot[2] then lit = lit + 1 else open[#open + 1] = slot[1] end end
		return #slots, lit, table.concat(open, " ")
	end
	for tank = 0, 5 do for healer = 0, 5 - tank do for dps = 0, 5 - tank - healer do
		local count, lit = drawn(tank, healer, dps)
		eq({ count, lit }, { 5, tank + healer + dps })
	end end end
	local function open(...) return (select(3, drawn(...))) end
	eq({ open(2, 0, 2), open(1, 1, 2), open(2, 0, 1), open(1, 0, 0) }, { "healer", "dps", "healer dps", "healer dps dps dps" })
	eq({ open(0, 0, 4), open(0, 0, 4, "healer") }, { "tank", "healer" }) -- one place for either: the player's own role
end)
test("slots are left out for raids and unknown roles, and players show their own", function()
	eq(ns.Rows.Slots({ kind = "group", maxMembers = 40, filled = { tank = 1, healer = 0, dps = 2 } }), {})
	eq(ns.Rows.Slots({ kind = "group", maxMembers = 5, filled = { tank = 1, healer = 0, dps = 2 }, unassigned = 1 }), {})
	eq(ns.Rows.Slots({ kind = "player", roles = { tank = true, healer = false, dps = true } }), { { "tank", true }, { "dps", true, false } })
end)
local function notice(state, listingState, rows, hidden)
	return { ns.Rows.Notice({ groups = rows or {}, players = {}, hidden = hidden or 0, listingState = listingState }, state) }
end
test("each empty state has its own sentence", function()
	eq(notice("idle", "none"), { "Choose what to do, then click Search." })
	eq(notice("searching", "none"), { "Searching..." })
	eq(notice("idle", "ready"), { "No groups or players found." })
	eq(notice("failed", "ready"), { "The search failed. Try again." })
	eq(notice("locked", "ready"), { "The game hides groups during boss fights." })
	eq(notice("idle", "other"), { "The group finder was used elsewhere. Click Search again." })
end)
test("rows hidden by filters are counted and can be brought back", function()
	eq(notice("idle", "ready", {}, 7), { "Your filters hide all 7 results.", "filters" })
end)
test("with rows on the board only trouble is said", function()
	eq(notice("idle", "ready", { {} }, 7), {})
	eq(notice("failed", "ready", { {} }), { "The search failed. Try again." })
end)
test("leaders see players first, collapsed sections keep only their header", function()
	local a, b, c = { rank = { tie = "a" } }, { rank = { tie = "b" } }, { rank = { tie = "c" } }
	local function ids(leading, collapsed)
		local out = {}
		for i, item in ipairs(ns.Rows.Items({ groups = { a, b }, players = { c } }, leading, collapsed)) do out[i] = item.id end
		return out
	end
	eq(ids(false, {}), { "groups", "a", "b", "players", "c" })
	eq(ids(true, {}), { "players", "c", "groups", "a", "b" })
	eq(ids(false, { groups = true }), { "groups", "players", "c" })
end)
test("an empty board has no headers", function()
	eq(ns.Rows.Items({ groups = {}, players = {} }, false, {}), {})
end)
test("one result hidden by filters is not called all 1", function()
	eq(notice("idle", "ready", {}, 1), { "Your filters hide the only result.", "filters" })
end)
test("what someone wrote is quoted, a whisper before a post before a note", function()
	eq(text({ whisper = "inv?", chatText = "LFM", note = "hi" }).words, "inv?")
	eq({ text({ chatText = "LFM", note = "hi" }).words, text({ note = "two\nlines" }).words, text({ note = "" }).words }, { "LFM", "two lines", nil })
end)
test("only the label calls a listing new, not its text", function() eq(text({ isNew = true }).facts, "20s ago") end)
test("who wrote without naming a place, and recent people, get a fitting title", function()
	eq(text({ activities = {}, source = "whisper" }).title, "Wrote to you")
	eq({ text({ activities = {}, source = "recent" }).title, text({ activities = {}, source = "recent", place = "Deadmines" }).title }, { "Grouped with you", "Deadmines" })
end)
test("recent people are the last section and start folded", function()
	local a = { rank = { tie = "a" } }
	local result = { groups = { a }, players = {}, recent = { a } }
	eq(#ns.Rows.Items(result, false, {}), 4)
	eq(#ns.Rows.Items(result, false, { recent = true }), 5)
	eq(ns.Rows.Items({ groups = {}, players = {}, recent = { a } }, false, {})[1].id, "recent")
end)
test("an empty list says when other levels have something", function()
	eq({ ns.Rows.Notice({ groups = {}, players = {}, hidden = 0, otherLevels = 6, listingState = "ready" }, "idle") }, { "Nothing at your level. \"Show all levels\" adds 6.", "levels" })
end)
test("a name carries its class as icon and colour, and stays plain without one", function()
	local n, game = load_addon({ "Core", "Text", "Data", "People", "Access", "Gear", "Rows" }, {
		GetClassColorObj = function(class)
			return { GetRGB = function() if class == "SHAMAN" then return 0, 0.44, 0.87 end return 0.25, 0.78, 0.92 end, WrapTextInColorCode = function(_, text) return "<" .. text .. ">" end }
		end,
		CreateColor = function(r, g, b) return { WrapTextInColorCode = function(_, text) return ("%.2f %.2f %.2f %s"):format(r, g, b, text) end } end,
		CreateAtlasMarkup = function(atlas, height, width) return "[" .. atlas .. " " .. height .. "x" .. width .. "]" end,
	})
	eq({ n.Rows.WithClass("Ann Oak", "MAGE"), n.Rows.WithClass("Ann Oak") }, { "[groupfinder-icon-class-mage 16x16] <Ann Oak>", "Ann Oak" })
	eq(n.Rows.WithClass("Bonk", "SHAMAN"), "[groupfinder-icon-class-shaman 16x16] 0.30 0.61 0.91 Bonk") -- dark blue is hard to read
end)
test("ages from a day up are in days", function() eq({ ns.Rows.Age(86399), ns.Rows.Age(86400 * 3) }, { "23h", "3d" }) end)
test("damage dealers known to fight from afar get the bow", function()
	ns.Listings = { ClassesByRole = function() return { tank = { "WARRIOR" }, healer = {}, dps = { false, "MAGE" } }, 1 end }
	eq(ns.Rows.Slots({ kind = "player", class = "MAGE", roles = { dps = true } }), { { "dps", true, true } })
	eq(ns.Rows.Slots({ kind = "player", class = "DRUID", roles = { dps = true } }), { { "dps", true, false } })
	eq(ns.Rows.Slots({ kind = "group", resultID = 5, maxMembers = 5, filled = { tank = 1, healer = 0, dps = 2 } }),
		{ { "tank", true, nil, "WARRIOR" }, { "healer", false }, { "dps", true, false }, { "dps", true, true, "MAGE" }, { "dps", false, false } })
end)
test("the line of a post shows its words early, that of a listing its reasons", function()
	local function line(fields, reasons) fields.name = "Ann Oak" return (ns.Rows.Line(fields, text(fields, reasons or {})):gsub("|cffa89e8c(.-)|r", "<%1>"):gsub("|cffd8ccb0(.-)|r", "%1")) end
	local dot = "< \194\183 >"
	eq(line({ source = "chat", chatText = "LFM" }, { "needs healer" }), "Ann Oak" .. dot .. "<chat, 20s>" .. dot .. "\"LFM\"")
	eq(line({ source = "chat", chatText = "LFM" }, { "needs healer", "you have this quest" }), "Ann Oak" .. dot .. "<chat, 20s>" .. dot .. "you have this quest" .. dot .. "\"LFM\"")
	eq(line({ note = "hi" }, { "needs healer", "your level", "your zone" }), "Ann Oak" .. dot .. "<20s>" .. dot .. "needs healer" .. dot .. "<your zone>" .. dot .. "\"hi\"")
	eq(line({ zone = "Westfall" }, { "needs healer", "in Westfall" }), "Ann Oak" .. dot .. "<20s>" .. dot .. "needs healer" .. dot .. "<in Westfall>")
	eq(line({ rank = { others = "needs tank" } }, { "needs tank" }), "Ann Oak" .. dot .. "<20s>" .. dot .. "<needs tank>") -- no match, so grey
	ns.SetCharacter("allLevels", true)
	eq(line({}, { "your level" }), "Ann Oak" .. dot .. "<20s>" .. dot .. "<your level>")
	ns.SetCharacter("allLevels", false)
	eq(line({ isNew = true }), "Ann Oak" .. dot .. "<20s>")
end)
test("a group that welcomes new players carries the game's icon for them", function()
	local ns = load_addon({ "Core", "Text", "Data", "People", "Access", "Gear", "Rows" }, { GetClassColorObj = function() end,
		CreateAtlasMarkup = function(atlas, height, width) return "[" .. atlas .. " " .. height .. "x" .. width .. "]" end })
	eq(ns.Rows.Line({ welcomesNew = true, source = "listing" }, { name = "Ann Oak", age = "20s", reasons = {} }):find("Ann Oak [newplayerchat-chaticon-newcomer 15x15]", 1, true), 1)
end)
test("a refused search says what to do", function()
	eq(ns.Rows.Notice({ groups = {}, players = {}, hidden = 0, listingState = "none" }, "refused"), "The game blocked the search. Click Search to try again.")
	eq(ns.Rows.Notice({ groups = {}, players = {}, hidden = 0, listingState = "none", category = 2 }, "idle"), "Click Search to look for groups.")
end)
test("an activity says its levels", function()
	eq({ ns.Rows.ActivityLabel({ name = "A", minLevel = 17, maxLevel = 24 }), ns.Rows.ActivityLabel({ name = "A", minLevel = 60, maxLevel = 0 }), ns.Rows.ActivityLabel({ name = "A", minLevel = 0, maxLevel = 0 }) },
		{ "A (17-24)", "A (60+)", "A" })
end)
test("a player's row says the level instead of calling it right", function()
	local e = { name = "Ann Oak", kind = "player", source = "listing", level = 22, at = 980, activities = { 1 }, zone = "Westfall" }
	local line = ns.Rows.Line(e, ns.Rows.Text(e, { "damage", "right level", "in Westfall" }, 1000)):gsub("|c%x%x%x%x%x%x%x%x(.-)|r", "%1")
	eq(line, "Ann Oak \194\183 20s \194\183 damage \194\183 level 22 \194\183 in Westfall")
end)
test("the fuller a group, the further its count goes from sand through yellow to green", function()
	local function size(n, most) return ns.Rows.Size({ kind = "group", numMembers = n, maxMembers = most }) end
	local SAND, PALE, YELLOW, GREEN = "|cffc8bda8%s|r", "|cffe8d27a%s|r", "|cffffd24a%s|r", "|cff7ddc5a%s|r"
	local out = {}
	for n = 1, 5 do out[n] = size(n, 5) end
	eq(out, { SAND:format(1) .. SAND:format("/5"), PALE:format(2) .. SAND:format("/5"), YELLOW:format(3) .. SAND:format("/5"),
		GREEN:format(4) .. SAND:format("/5"), SAND:format(5) .. SAND:format("/5") }) -- a full group has no place left
	eq({ size(39, 40), size(10, 40), size(7), size() }, { GREEN:format(39) .. SAND:format("/40"), SAND:format(10) .. SAND:format("/40"), SAND:format(7), "" })
	eq(ns.Rows.Size({ kind = "player", numMembers = 1, maxMembers = 5 }), "")
end)
test("the title names the activity that matters to the player", function()
	local e = { kind = "group", source = "listing", at = 980, activities = { 1, 2 } }
	eq(ns.Rows.Text(e, {}, 1000).title, "Scholomance +1")
	e.rank = { first = 2 }
	eq(ns.Rows.Text(e, {}, 1000).title, "Stratholme +1")
end)
test("a player's class and role are named in words", function()
	eq(ns.Rows.Describe({ kind = "player", class = "MAGE", roles = { healer = false, dps = true } }), "Mage, damage (ranged)")
	eq(ns.Rows.Describe({ kind = "player", class = "WARRIOR", roles = { tank = true, dps = true } }), "Warrior, tank or damage")
	eq(ns.Rows.Describe({ kind = "player", class = "MAGE" }), "Mage, role unknown")
	eq(ns.Rows.Describe({ kind = "player" }), "Role unknown")
end)
test("an activity for one level names it once", function()
	eq(ns.Rows.ActivityLabel({ name = "Onyxia's Lair", minLevel = 60, maxLevel = 60 }), "Onyxia's Lair (60)")
end)
local function tContains(lines, wanted) for _, line in ipairs(lines) do if line == wanted then return true end end return false end
test("in a raid's tooltip each role says its classes, unless that is switched off", function()
	local lines = {}
	local ns, game = load_addon({ "Core", "Text", "Data", "People", "Access", "Gear", "Rows" }, {
		GameTooltip = { AddDoubleLine = function(_, left, right) lines[#lines + 1] = left .. ": " .. right end, SetOwner = function() end, Show = function() end },
		GameTooltip_SetTitle = function() end, GameTooltip_AddBlankLineToTooltip = function() end, GameTooltip_AddHighlightLine = function() end, GameTooltip_AddInstructionLine = function() end,
		GameTooltip_AddNormalLine = function(_, line) lines[#lines + 1] = line end, GetClassColorObj = function() end, LOCALIZED_CLASS_NAMES_MALE = {},
		CreateAtlasMarkup = function(atlas) return atlas:match("%w+$") end,
	})
	ns.Activities, ns.Board = { Info = function() end }, { RANGED = {} }
	ns.Listings = { Members = function() return {} end, ClassesByRole = function() return { tank = { "WARRIOR" }, healer = {}, dps = { "MAGE", "ROGUE", false, "ROGUE" } }, 0 end }
	local entry = { kind = "group", source = "listing", activities = {}, at = 0, maxMembers = 40, numMembers = 5, filled = { tank = 1, healer = 0, dps = 4 }, reasons = {} }
	ns.Rows.ShowTooltip({}, { entry = entry })
	eq({ tContains(lines, "tank (1): warrior 1"), tContains(lines, "damage (4): rogue 2  mage 1"), tContains(lines, "1 tank, 0 healer, 4 damage") }, { true, true, false })
	lines = {}
	ns.SetAccount("showClasses", false)
	ns.Rows.ShowTooltip({}, { entry = entry })
	eq({ tContains(lines, "1 tank, 0 healer, 4 damage"), tContains(lines, "tank (1): warrior 1") }, { true, false })
end)
test("a row and its tooltip say how the group wants to play, in the game's own word", function()
	local ns = load_addon({ "Core", "Text", "Data", "People", "Access", "Gear", "Rows" }, { GetClassColorObj = function() end, GROUP_FINDER_GENERAL_PLAYSTYLE2 = "Relaxed" })
	local entry = { playstyle = 2, source = "listing", kind = "group", name = "Ann Oak", activities = {}, at = 980 }
	local text = ns.Rows.Text(entry, {}, 1000)
	eq(ns.Rows.Line(entry, text):find("Relaxed", 1, true) ~= nil, true)
	eq(text.facts, "Relaxed \194\183 20s ago")
	entry.playstyle = 9
	eq(ns.Rows.Text(entry, {}, 1000).facts, "20s ago")
end)
test("what fits the player stands before playstyle, level and place, so a narrow row cuts those", function()
	local ns = load_addon({ "Core", "Text", "Data", "People", "Access", "Gear", "Rows" }, { GetClassColorObj = function() end, GROUP_FINDER_GENERAL_PLAYSTYLE2 = "Relaxed" })
	ns.Activities = { Info = function() end }
	local function line(fields, reasons)
		fields.playstyle, fields.source, fields.name, fields.activities, fields.at = 2, "listing", "Ann Oak", {}, 980
		return (ns.Rows.Line(fields, ns.Rows.Text(fields, reasons, 1000)):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub(" \194\183 ", "/"))
	end
	eq(line({ kind = "group", zone = "Westfall" }, { "needs damage", "in Westfall" }), "Ann Oak/20s/needs damage/Relaxed/in Westfall")
	eq(line({ kind = "group", rank = { others = "needs tank" } }, { "needs tank" }), "Ann Oak/20s/Relaxed/needs tank")
	eq(line({ kind = "player", level = 21 }, { "tank" }), "Ann Oak/20s/tank/Relaxed/level 21")
end)
