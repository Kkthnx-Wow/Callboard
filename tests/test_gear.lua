--[[
	Addon: Callboard
	File: tests/test_gear.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Tests for Groups/Gear.lua, and for gear in whispers and on rows.
]]

-- worn: slot = { quality, level, equipLoc }, or "loading", or SECRET
local function setup(worn, options)
	local o = options or {}
	o.asked = {}
	local function at(slot) return worn[slot] end
	local ns, game = load_addon({ "Core", "Text", "Data", "People", "Access", "Gear", "Board", "Phrases", "Messages" }, {
		CallboardDB = o.account, UnitLevel = function() return 60 end,
		UnitClass = function() return "Class", o.class or "PRIEST" end,
		GetInventoryItemLink = function(_, slot) if rawequal(at(slot), SECRET) then return SECRET end return at(slot) and at(slot) ~= "loading" and slot or nil end,
		GetInventoryItemID = function(_, slot) return at(slot) and slot or nil end,
		GetInventoryItemTexture = function(_, slot) return at(slot) and 1 or nil end,
		GetAverageItemLevel = function() return 70, o.level or 0, 0 end,
		C_Item = { GetItemCount = function() return 0 end, RequestLoadItemDataByID = function(id) o.asked[#o.asked + 1] = id end,
			GetItemInfo = function(slot) if o.unloaded == slot then return nil end return "name", "link", at(slot)[1], 0, 0, "", "", 1, at(slot)[3] end,
			GetDetailedItemLevelInfo = function(slot) return at(slot)[2], false, 0 end },
	})
	ns.Activities = { Info = function() return { name = "Scholomance", category = 2 } end, FitsLevel = function() return true end, InCategory = function() return { 1 } end }
	ns.Context = { Roles = function() return { healer = true } end, Picks = function() return {} end, Needs = function() end, OpenSpots = function() end }
	ns.Contacts = { State = function() end }
	return ns, game, o
end
local HEAD, STAFF = { 4, 66, "INVTYPE_HEAD" }, { 3, 60, "INVTYPE_2HWEAPON" }
local GROUP = { kind = "group", name = "Ann Oak", activities = { 1 } }

test("the score adds up items by quality, level and place", function()
	local ns = setup({})
	eq(ns.Gear.Score({ { quality = 4, level = 66, equipLoc = "INVTYPE_HEAD" } }), 75)
	eq(ns.Gear.Score({ { quality = 3, level = 60, equipLoc = "INVTYPE_2HWEAPON" } }), 122)
	eq(ns.Gear.Score({ { quality = 1, level = 5, equipLoc = "INVTYPE_CHEST" } }), 0)
end)
test("hunters get more for the bow and less for the staff", function()
	local ns = setup({})
	local bow, staff = { quality = 3, level = 60, equipLoc = "INVTYPE_RANGED" }, { quality = 3, level = 60, equipLoc = "INVTYPE_2HWEAPON" }
	eq({ ns.Gear.Score({ bow }, "PRIEST"), ns.Gear.Score({ bow }, "HUNTER"), ns.Gear.Score({ staff }, "HUNTER") }, { 19, 101, 38 })
end)
test("an item the formula does not know leaves the score unknown", function()
	local ns = setup({})
	eq(ns.Gear.Score({ { quality = 7, level = 60, equipLoc = "INVTYPE_HEAD" } }), nil)
	eq(ns.Gear.Score({ { quality = 4, level = 100, equipLoc = "INVTYPE_HEAD" } }), nil)
end)
test("my own numbers are read once, and again after a change of gear", function()
	local worn = { [1] = HEAD, [16] = STAFF }
	local ns, game = setup(worn, { level = 61.9 })
	eq(ns.Gear.Own(), { score = 197, level = 61 })
	worn[1] = nil
	eq(ns.Gear.Own().score, 197)
	game.fire("PLAYER_EQUIPMENT_CHANGED", 1, false)
	eq(ns.Gear.Own().score, 122)
end)
test("an item that is still loading is asked for and never counts as empty", function()
	local worn = { [1] = "loading", [16] = STAFF }
	local ns, game, o = setup(worn, { level = 61 })
	eq({ ns.Gear.Own(), o.asked }, { { level = 61 }, { 1 } })
	worn[1] = HEAD
	game.fire("ITEM_DATA_LOAD_RESULT", 1, true)
	eq(ns.Gear.Own().score, 197)
	ns, game, o = setup({ [16] = STAFF }, { unloaded = 16 })
	eq({ ns.Gear.Own(), o.asked }, { {}, { 16 } })
end)
test("hidden gear is unknown, and is tried again", function()
	local worn = { [1] = SECRET }
	local ns = setup(worn, { level = SECRET })
	eq(ns.Gear.Own(), {})
	worn[1] = HEAD
	eq(ns.Gear.Own().score, 75)
end)
test("nothing worn is no number", function() eq((setup({})).Gear.Own(), {}) end)

test("gear is read however it is written", function()
	local read = (setup({})).Gear.Read
	for text, wanted in pairs({
		["LFG strat 780 GS healer"] = { 780 }, ["780gs mage lfg"] = { 780 }, ["LFM BRD gs 750+"] = { 750 }, ["min GS: 750"] = { 750 },
		["my gs is 803"] = { 803 }, ["gearscore 700-750 pls"] = { 700 }, ["750-800 gs"] = { 750 }, ["GS min 750"] = { 750 }, ["750 min gs"] = { 750 },
		["58 Priest, healer. Room? 780 GS, 61 ilvl"] = { 780, 61 }, ["61 ilvl 780 gs"] = { 780, 61 }, ["gs 780 ilvl 61"] = { 780, 61 },
		["level 60 ilvl 61 mage"] = { nil, 61 }, ["lvl 60 gs 780"] = { 780 }, ["61.5 item level"] = { nil, 61 }, ["ilvl:61"] = { nil, 61 },
	}) do eq({ text, read(text) }, { text, { score = wanted[1], level = wanted[2] } }) end
end)
test("what is no gear, or could be either number, is left alone", function()
	local read = (setup({})).Gear.Read
	for _, text in ipairs({ "LFM BRD need healer", "no gs needed 750", "no gs lvl 60", "wtb eggs 200", "dogs 500", "60 ilvl 61", "17800 gs", "what's your gs?", "5g for repairs", "lf2m brd 4/5", "gs 1.2.3" }) do
		eq({ text, read(text) }, { text, nil })
	end
end)
test("what Callboard writes in any language, it can read", function()
	for _, locale in ipairs({ "deDE", "esES", "esMX", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		local ns = load_addon({ "Core", "Text", "Locales/" .. locale, "Data", "Gear" }, { GetLocale = function() return locale end })
		eq({ locale, ns.Gear.Read(ns.Gear.Words({ score = 780, level = 61 })) }, { locale, { score = 780, level = 61 } })
	end
end)

test("gear stays out of whispers until it is switched on", function()
	local ns = setup({ [1] = HEAD }, { level = 61, account = { askMessage = "Room?" } })
	eq(ns.Messages.Message(GROUP), "Room?")
	for mode, text in pairs({ score = "Room? 75 GS", level = "Room? 61 ilvl", both = "Room? 75 GS, 61 ilvl" }) do
		ns.SetAccount("gearInWhispers", mode)
		eq(ns.Messages.Message(GROUP), text)
	end
end)
test("prepared lines and other words carry the gear, invites do not", function()
	local ns = setup({ [1] = HEAD }, { account = { gearInWhispers = "score" } })
	local message = ns.Messages.Message(GROUP)
	assert(message:find("[%?%.!] 75 GS$") or message:find("[^%?%.!], 75 GS$"), message)
	for _, text in ipairs((ns.Messages.Choices(GROUP, 5))) do assert(text:find("75 GS$"), text) end
	assert(not ns.Messages.Message({ kind = "player", name = "Bob Elm", activities = { 1 } }):find("GS"))
end)
test("a message with a place for the gear gets no second one, whatever the setting", function()
	local ns = setup({ [1] = HEAD }, { level = 61, account = { askMessage = "{gs} {class}, {ilvl}", gearInWhispers = "off" } })
	eq(ns.Messages.Message(GROUP), "75 GS Class, 61 ilvl")
	ns.SetAccount("gearInWhispers", "both")
	eq(ns.Messages.Message(GROUP), "75 GS Class, 61 ilvl")
end)
test("unknown gear is left out of a whisper", function()
	local ns = setup({}, { account = { askMessage = "{class}, {gs}", gearInWhispers = "both" } })
	eq(ns.Messages.Message(GROUP), "Class")
	ns.SetAccount("askMessage", "Room?")
	eq(ns.Messages.Message(GROUP), "Room?")
end)
test("a long message loses its own end and not the gear", function()
	local ns = setup({ [1] = HEAD }, { account = { askMessage = ("a"):rep(255), gearInWhispers = "score" } })
	local text = ns.Messages.Message(GROUP)
	eq({ #text, text:sub(-7) }, { 255, ", 75 GS" })
	eq({ ns.Messages.Preview("group", ("a"):rep(255)) }, { text, 262 })
end)

local CONTEXT = { category = 2, picks = {}, roles = {}, level = 60, zone = "", now = 1000 }
local function post(kind, gear) return { key = "Ann Oak", name = "Ann Oak", kind = kind, source = "chat", activities = { 1 }, chatText = "LFM", at = 990, gear = gear } end
local function reasons(ns, entry) return ns.Board.Reasons(entry, CONTEXT)[1] end
test("a row says what a player has, and what a group wants or whether I am below it", function()
	local ns = setup({ [1] = HEAD }, { level = 61 })
	eq(reasons(ns, post("player", { score = 780, level = 62 })), "780 GS, 62 ilvl")
	eq(reasons(ns, post("group", { score = 75 })), "wants 75 GS")
	eq(reasons(ns, post("group", { score = 750, level = 60 })), "you're below 750 GS")
	eq(reasons(setup({}), post("group", { score = 750 })), "wants 750 GS")
end)
test("a listing takes gear only from a post of its own kind, and a whisper adds a player's", function()
	local ns = setup({})
	local function row(kind) return ns.Board.Build(CONTEXT, {}, 1000)[kind][1].gear end
	ns.Listings = {}
	ns.Board.SetListings({ { key = "Ann Oak", name = "Ann Oak", kind = "group", source = "listing", resultID = 1, partyGUID = "P", activities = { 1 }, at = 900 } }, 2, true)
	ns.Board.AddChat(post("player", { score = 780 }))
	eq(row("groups"), nil)
	ns.Board.AddChat(post("group", { score = 750 }))
	eq(row("groups"), { score = 750 })
	ns.Board.SetListings({}, 2, true)
	ns.Board.AddChat(post("player"))
	ns.Board.AddWhisper({ key = "Ann Oak", name = "Ann Oak", kind = "player", source = "whisper", activities = {}, whisper = "780 gs", at = 995, gear = { score = 780 } })
	ns.Board.AddWhisper({ key = "Ann Oak", name = "Ann Oak", kind = "player", source = "whisper", activities = {}, whisper = "inv?", at = 996 })
	eq(row("players"), { score = 780 })
end)
test("a group's post says what it wants, not what its writer or members have", function()
	local read = (setup({})).Gear.Read
	for _, text in ipairs({ "850 gs tank LFM strat need heals", "Tank 820 GS LF healer strat", "LF2M scholo, I'm 850 gs healer", "LFM strat, group avg gs 780", "LFM strat we are all 800+ gs",
		"LFM MC no 700 gs required", "LFM strat dont need 800 gs", "LFM strat 800 gs not needed", "LFM strat tank 800 gs, dps 700 gs", "LFM ZG HR ilvl 63 trinket", "LFM strat 100 gs each run", "LFM ubrs lvl 60 ilvl check" }) do
		eq({ text, read(text, true) }, { text, nil })
	end
	for text, wanted in pairs({ ["800+ gs LFM MC"] = { 800 }, ["min 750 gs LF healer strat"] = { 750 }, ["LFM strat gs req 750"] = { 750 }, ["LFM strat gs over 750"] = { 750 }, ["LFM strat gs min. 750"] = { 750 },
		["LFM strat 750–800 gs"] = { 750 }, ["LFM MC 1,100 gs"] = { 1100 }, ["LFM MC 25/40 ilvl 60"] = { nil, 60 }, ["LFM AQ20 ilvl 60"] = { nil, 60 }, ["LFM scholo lvl 60 - 63 ilvl"] = { nil, 63 }, ["LFM strat lvl 58-60 ilvl 61"] = { nil, 61 }, ["LFM strat lvl 58-60 min ilvl 61"] = { nil, 61 },
		["need healer strat gs 750"] = { 750 }, ["strat tonight 750 gs"] = { 750 } }) do
		eq({ text, read(text, true) }, { text, { score = wanted[1], level = wanted[2] } })
	end
end)
test("a player's own number counts, a refused one does not", function()
	local read = (setup({})).Gear.Read
	eq({ read("I'm 850 gs healer lfg strat"), read("sorry not 750 gs yet"), read("LFG MC, lvl 60 ilvl?") }, { { score = 850 } })
	eq(read("LFG 装分750"), { score = 750 })
end)
test("a sentence about gear goes as a whole while the number is unknown", function()
	local ns = setup({}, { account = { askMessage = "My gs is {gs}. Room?" } })
	eq(ns.Messages.Message(GROUP), "Room?")
	ns.SetAccount("askMessage", "{level} {class} {gs}, inv?") eq(ns.Messages.Message(GROUP), "60 Class, inv?")
	ns.SetAccount("askMessage", "My gear: {gs}/{ilvl}. Room?") eq(ns.Messages.Message(GROUP), "Room?")
	ns.SetAccount("askMessage", "inv, my gs is {gs}") eq(ns.Messages.Message(GROUP), "inv")
	ns.SetAccount("askMessage", "gs {gs} here") eq(ns.Messages.Message(GROUP), "gs here") -- better than nothing at all
end)
test("a newer post about gear beats an older whisper", function()
	local ns = setup({})
	ns.Board.SetListings({}, 2, true)
	ns.Board.AddWhisper({ key = "Ann Oak", name = "Ann Oak", kind = "player", source = "whisper", activities = {}, whisper = "700 gs", at = 900, gear = { score = 700 } })
	ns.Board.AddChat(post("player", { score = 780 }))
	eq(ns.Board.Build(CONTEXT, {}, 1000).players[1].gear, { score = 780 })
end)
test("only an item the player wears makes the gear be read again", function()
	local ns, game = setup({ [1] = "loading" }, { level = 61 })
	ns.Gear.Own()
	local told = 0
	ns.On("CONTEXT_CHANGED", function() told = told + 1 end)
	game.fire("ITEM_DATA_LOAD_RESULT", 999, true) eq(told, 0)
	game.fire("ITEM_DATA_LOAD_RESULT", 1, true) eq(told, 1)
end)

local function whisperGear(board, at, values)
	board.AddWhisper({ key = "Ann Oak", name = "Ann Oak", kind = "player", source = "whisper",
		activities = {}, whisper = "inv?", at = at, gear = values }, true)
end
local function visibleGear(board, now)
	return board.Build(CONTEXT, {}, now or 1000).players[1].gear
end

test("a listing date cannot let an old whisper replace newer gear from a post", function()
	local board = setup({}).Board
	board.SetListings({ { key = "Ann Oak", name = "Ann Oak", kind = "player", source = "listing", resultID = 1,
		partyGUID = "P", activities = { 1 }, at = 700 } }, 2, true)
	whisperGear(board, 900, { score = 650 })
	board.AddChat(post("player", { score = 780 }))
	eq(visibleGear(board), { score = 780 })
end)

test("a later 'inv?' cannot give an old score a new timestamp", function()
	local board = setup({}).Board
	whisperGear(board, 900, { score = 650 })
	board.AddChat(post("player", { score = 780, level = 59 }))
	whisperGear(board, 995)
	eq(visibleGear(board), { score = 780, level = 59 })
end)

test("a score and item level sent separately both count and each keeps its own age", function()
	local board = setup({}).Board
	whisperGear(board, 900, { score = 650 })
	whisperGear(board, 995, { level = 61 })
	eq(visibleGear(board), { score = 650, level = 61 })
	board.AddChat(post("player", { score = 780, level = 59 }))
	eq(visibleGear(board), { score = 780, level = 61 })
end)
