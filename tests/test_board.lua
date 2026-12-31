--[[
	Addon: Callboard
	File: tests/test_board.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Tests for Groups/Board.lua: merging, aging and filtering.
]]

local function setup(saved)
	local ns, game = load_addon({ "Core", "Text", "Data", "People", "Access", "Gear", "Board" }, saved)
	ns.Activities = { FitsLevel = function() return true end,
		Info = function(id) return { id = id, category = id >= 100 and 114 or 2 } end }
	return ns.Board, game, ns
end
local CONTEXT = { category = 2, picks = {}, roles = { healer = true }, level = 58, zone = "", now = 1000 }
local function listing(name, id, fields)
	local e = { key = name or "Party-" .. id, name = name, kind = "group", source = "listing", resultID = id,
		partyGUID = "Party-" .. id, activities = { 1 }, at = 900 }
	for k, v in pairs(fields or {}) do e[k] = v end
	return e
end
local function chat(name, at, fields)
	local e = { key = name, name = name, kind = "group", source = "chat", activities = { 1 }, chatText = "LFM", at = at }
	for k, v in pairs(fields or {}) do e[k] = v end
	return e
end
local function names(rows)
	local out = {}
	for i, e in ipairs(rows) do out[i] = e.name or "?" end
	return out
end
local function build(board, filters, now) return board.Build(CONTEXT, filters or {}, now or 1000) end

test("listing and chat from one person make one row, listing facts win", function()
	local board = setup()
	board.SetListings({ listing("Ann Oak", 1, { numMembers = 4 }) }, 2, true)
	board.AddChat(chat("Ann Oak", 950, { numMembers = 2 }))
	local rows = build(board).groups
	eq(#rows, 1)
	eq({ rows[1].source, rows[1].numMembers, rows[1].chatText, rows[1].at }, { "both", 4, "LFM", 950 })
end)
test("a listing without a name appears, then keeps its place when the name arrives", function()
	local board = setup()
	board.SetListings({ listing(nil, 1), listing("Bob Elm", 2) }, 2, true)
	eq(names(build(board).groups), { "?", "Bob Elm" })
	board.UpdateListing(listing("Zoe Yew", 1))
	eq(names(build(board).groups), { "Zoe Yew", "Bob Elm" })
end)
test("a late name merges with that person's chat row", function()
	local board = setup()
	board.SetListings({ listing(nil, 1) }, 2, true)
	board.AddChat(chat("Zoe Yew", 950))
	eq(#build(board).groups, 2)
	board.UpdateListing(listing("Zoe Yew", 1))
	eq(names(build(board).groups), { "Zoe Yew" })
end)
test("a newer chat post replaces the older one", function()
	local board = setup()
	board.AddChat(chat("Ann Oak", 900, { chatText = "old" }))
	board.AddChat(chat("Ann Oak", 950, { chatText = "new" }))
	local rows = build(board).groups
	eq({ #rows, rows[1].chatText }, { 1, "new" })
end)
test("chat rows are faded from 300 seconds and gone at 600", function()
	local board = setup()
	board.AddChat(chat("Ann Oak", 1000))
	eq(build(board, nil, 1299).groups[1].faded, false)
	eq(build(board, nil, 1300).groups[1].faded, true)
	board.Expire(1599)
	eq(#build(board, nil, 1599).groups, 1)
	board.Expire(1600)
	eq(#build(board, nil, 1600).groups, 0)
end)
test("a new search drops old listings and keeps chat rows", function()
	local board = setup()
	board.SetListings({ listing("Ann Oak", 1) }, 2, true)
	board.AddChat(chat("Bob Elm", 950))
	board.SetListings({ listing("Cy Ash", 2) }, 2, true)
	eq(names(build(board).groups), { "Bob Elm", "Cy Ash" })
end)
test("a listing that disappears leaves its fresh chat post behind", function()
	local board = setup()
	board.SetListings({ listing("Ann Oak", 1) }, 2, true)
	board.AddChat(chat("Ann Oak", 950))
	board.RemoveListing(1)
	eq(build(board).groups[1].source, "chat")
end)
test("a search in another category gives state other and no listing rows", function()
	local board = setup()
	board.SetListings({ listing("Ann Oak", 1, { activities = { 101 } }) }, 114, false)
	board.AddChat(chat("Bob Elm", 950))
	local result = build(board)
	eq({ result.listingState, names(result.groups) }, { "other", { "Bob Elm" } })
end)
test("listing state is none before a search and ready after an empty one", function()
	local board = setup()
	eq(build(board).listingState, "none")
	board.SetListings({}, 2, true)
	eq(build(board).listingState, "ready")
end)
test("chat about another category waits for that category", function()
	local board = setup()
	board.AddChat(chat("Ann Oak", 950, { activities = { 101 } }))
	eq(#build(board).groups, 0)
end)
test("players and groups are kept apart", function()
	local board = setup()
	board.SetListings({ listing("Ann Oak", 1, { kind = "player" }), listing("Bob Elm", 2) }, 2, true)
	local result = build(board)
	eq({ names(result.players), names(result.groups) }, { { "Ann Oak" }, { "Bob Elm" } })
end)
test("each filter hides only what is known not to match", function()
	local board = setup()
	board.SetListings({
		listing("Known No", 1, { wants = { tank = true, healer = false, dps = false }, filled = { tank = 0, healer = 0, dps = 3 }, bossesDefeated = 2 }),
		listing("Known Yes", 2, { wants = { tank = false, healer = true, dps = false }, filled = { tank = 1, healer = 1, dps = 3 }, relation = "friend", bossesDefeated = 0 }),
		listing("Not Known", 3),
	}, 2, true)
	local function left(filters) local n = names(build(board, filters).groups) table.sort(n) return n end
	local both = { "Known Yes", "Not Known" }
	eq(left({ needsMyRole = true }), both)
	eq(left({ hasTank = true }), both)
	eq(left({ hasHealer = true }), both)
	eq(left({ noBosses = true }), both)
	eq(left({ friendsOnly = true }), { "Known Yes" })
end)
test("a member without a role may be the tank, so has tank does not hide the group", function()
	local board = setup()
	board.SetListings({ listing("Ann Oak", 1, { filled = { tank = 0, healer = 1, dps = 1 }, unassigned = 1 }) }, 2, true)
	eq(#build(board, { hasTank = true }).groups, 1)
end)
test("the level filter counts from my level and keeps unknown levels", function()
	local board = setup()
	board.SetListings({ listing("Low", 1, { kind = "player", level = 52 }), listing("Edge", 2, { kind = "player", level = 53 }), listing("What", 3, { kind = "player" }) }, 2, true)
	local n = names(build(board, { levelSpan = 5 }).players) table.sort(n)
	eq(n, { "Edge", "What" })
end)
test("the source filter keeps rows that come from both", function()
	local board = setup()
	board.SetListings({ listing("Ann Oak", 1), listing("Bob Elm", 2) }, 2, true)
	board.AddChat(chat("Ann Oak", 950)) board.AddChat(chat("Cy Ash", 950))
	local found = names(build(board, { source = "chat" }).groups) table.sort(found)
	eq(found, { "Ann Oak", "Cy Ash" })
	eq(names(build(board, { source = "listing" }).groups), { "Ann Oak", "Bob Elm" })
end)
test("hidden counts the rows filters removed, not hidden players", function()
	local board = setup({ CallboardDB = { hiddenPlayers = { ["Ann Oak"] = true } } })
	board.SetListings({ listing("Ann Oak", 1), listing("Bob Elm", 2), listing("Cy Ash", 3, { relation = "guild" }) }, 2, true)
	local result = build(board, { friendsOnly = true })
	eq({ names(result.groups), result.hidden }, { { "Cy Ash" }, 1 })
end)
test("active filters are counted, and a source of nil or false is off", function()
	local board = setup()
	eq(board.ActiveFilters({ needsMyRole = true, levelSpan = 5, hasTank = false, languages = { frFR = true } }), 3)
	eq(board.ActiveFilters({}), 0)
end)
test("every change is announced", function()
	local board, _, ns = setup()
	local n = 0
	ns.On("BOARD_CHANGED", function() n = n + 1 end)
	board.SetListings({ listing("Ann Oak", 1) }, 2, true) board.UpdateListing(listing("Ann Oak", 1))
	board.AddChat(chat("Bob Elm", 1)) board.RemoveListing(1) board.Expire(5000)
	eq(n, 5)
	board.RemoveListing(99) board.Expire(5001)
	eq(n, 5)
end)
test("without a category nothing counts as searched", function()
	local board = setup()
	board.SetListings({}, nil, false)
	eq(board.Build({ picks = {}, roles = {}, now = 1000 }, {}, 1000).listingState, "none")
end)
local function whisper(name, at, fields)
	local e = { key = name, name = name, kind = "player", source = "whisper", activities = {}, whisper = "inv?", at = at }
	for k, v in pairs(fields or {}) do e[k] = v end
	return e
end
test("someone who wrote to me stands first, and says so", function()
	local board = setup()
	board.SetListings({ listing("Ann Oak", 1, { kind = "player", roles = { healer = true }, relation = "friend" }) }, 2, true)
	board.AddWhisper(whisper("Bob Elm", 990), true)
	local rows = build(board).players
	eq({ names(rows), rows[1].reasons[1] }, { { "Bob Elm", "Ann Oak" }, "wrote to you" })
end)
test("a whisper joins the row its writer already has, and makes none when it should not", function()
	local board = setup()
	board.SetListings({ listing("Ann Oak", 1) }, 2, true)
	board.AddChat(chat("Bob Elm", 950, { kind = "player" }))
	for _, name in ipairs({ "Ann Oak", "Bob Elm", "Cy Ash" }) do board.AddWhisper(whisper(name, 990, { roles = { tank = true }, class = "MAGE" }), false) end
	local result = build(board)
	eq({ names(result.groups), names(result.players) }, { { "Ann Oak" }, { "Bob Elm" } })
	eq({ result.groups[1].whisper, result.groups[1].kind, result.groups[1].source, result.players[1].whisper, result.players[1].roles, result.players[1].class },
		{ "inv?", "group", "listing", "inv?", { tank = true }, "MAGE" })
end)
test("a second whisper keeps what the first one told", function()
	local board = setup()
	board.AddWhisper(whisper("Bob Elm", 900, { roles = { healer = true }, activities = { 7 } }), true)
	board.AddWhisper(whisper("Bob Elm", 990, { whisper = "hello?" }), false)
	local row = build(board).players[1]
	eq({ row.whisper, row.roles, row.activities, row.at }, { "hello?", { healer = true }, { 7 }, 990 })
end)
test("whispers age like chat, and clearing the chat takes both", function()
	local board = setup()
	board.AddWhisper(whisper("Bob Elm", 1000), true) board.Expire(1600)
	eq(#build(board, nil, 1600).players, 0)
	board.AddWhisper(whisper("Bob Elm", 1600), true) board.AddChat(chat("Ann Oak", 1600)) board.ClearChat()
	local result = build(board, nil, 1600)
	eq(#result.players + #result.groups, 0)
end)
test("chat that arrives while the window is closed drops what is too old", function()
	local board = setup()
	board.AddChat(chat("Ann Oak", 100)) board.AddChat(chat("Bob Elm", 900))
	eq(names(build(board, nil, 900).groups), { "Bob Elm" })
end)
test("people in my group are not offered again", function()
	local board, _, ns = setup()
	ns.People.InGroup = function(name) return name == "Ann Oak" end
	board.SetListings({ listing("Ann Oak", 1), listing("Bob Elm", 2) }, 2, true)
	local result = build(board)
	eq({ names(result.groups), result.hidden }, { { "Bob Elm" }, 0 })
end)
test("the class filter keeps the chosen classes, unknown ones and all groups", function()
	local board = setup()
	board.SetListings({ listing("Mage", 1, { kind = "player", class = "MAGE" }), listing("Priest", 2, { kind = "player", class = "PRIEST" }),
		listing("What", 3, { kind = "player" }), listing("Group", 4, { class = "PRIEST" }) }, 2, true)
	local result = build(board, { classes = { MAGE = true } })
	local n = names(result.players) table.sort(n)
	eq({ n, names(result.groups) }, { { "Mage", "What" }, { "Group" } })
	eq(board.ActiveFilters({ classes = { MAGE = true, PRIEST = true } }), 1)
	eq(board.ActiveFilters({ classes = {} }), 0)
end)
test("groups can be asked to have certain classes, and what can't be told stays", function()
	local board, _, ns = setup()
	local classes, asked = { [1] = { MAGE = true, PRIEST = true }, [2] = { MAGE = true }, [3] = { MAGE = true } }, 0
	ns.Listings = { Classes = function(e) asked = asked + 1 return classes[e.resultID], e.resultID == 3 end }
	board.SetListings({ listing("Ann Oak", 1), listing("Bob Elm", 2), listing("Cy Ash", 3) }, 2, true)
	board.AddChat(chat("Dee Fir", 880))
	local filter = { hasClasses = { MAGE = true, PRIEST = true } }
	eq(names(build(board, filter).groups), { "Ann Oak", "Cy Ash", "Dee Fir" })
	build(board, filter)
	eq({ asked, board.ActiveFilters(filter) }, { 3, 1 })
end)
test("a group with someone of my class can be left out, and is looked up once", function()
	local board, _, ns = setup()
	local asked = 0
	ns.Listings = { HasClass = function(e, class) asked = asked + 1 return e.name == "Ann Oak" and class == "PRIEST" end }
	board.SetListings({ listing("Ann Oak", 1), listing("Bob Elm", 2) }, 2, true)
	local context = { category = 2, picks = {}, roles = {}, level = 58, class = "PRIEST", now = 1000 }
	eq(names(board.Build(context, { noMyClass = true }, 1000).groups), { "Bob Elm" })
	board.Build(context, { noMyClass = true }, 1000)
	eq(asked, 2)
end)
test("the source filter does not hide who wrote to me", function()
	local board = setup()
	board.AddWhisper(whisper("Bob Elm", 990), true)
	eq(#build(board, { source = "listing" }).players, 1)
end)
test("new since the last search stays new when the listing changes", function()
	local board = setup()
	board.SetListings({ listing("Ann Oak", 1, { isNew = true }) }, 2, true)
	board.UpdateListing(listing("Ann Oak", 1))
	eq(build(board).groups[1].isNew, true)
end)
test("friends only also keeps good players, and good or known people come before strangers", function()
	local board, _, ns = setup({ CallboardDB = { people = { ["Cy Ash"] = { groups = 0, at = 1, good = true }, ["Bob Elm"] = { groups = 2, at = 1 } } } })
	board.SetListings({ listing("Ann Oak", 1), listing("Bob Elm", 2), listing("Cy Ash", 3) }, 2, true)
	local rows = build(board).groups
	eq({ names(rows), rows[1].reasons, rows[2].reasons }, { { "Cy Ash", "Bob Elm", "Ann Oak" }, { "your level", "good player" }, { "your level", "grouped twice" } })
	eq(names(build(board, { friendsOnly = true }).groups), { "Cy Ash" })
end)
test("recent people are listed latest first, without hidden ones", function()
	local board = setup({ CallboardDB = { hiddenPlayers = { ["Di Fir"] = true }, people = { ["Cy Ash"] = { groups = 1, at = 1700000940, class = "MAGE" }, ["Bob Elm"] = { groups = 3, at = 1700000990 }, ["Di Fir"] = { groups = 3, at = 1700000999 } } } })
	local recent = build(board).recent
	eq({ names(recent), recent[2].class, recent[2].at, recent[1].reasons }, { { "Bob Elm", "Cy Ash" }, "MAGE", 940, { "grouped 3 times" } })
end)
test("groups for other levels are left out and counted, unless picked or asked for", function()
	local board, _, ns = setup()
	ns.Activities.FitsLevel = function(id) return id ~= 50 end
	board.SetListings({ listing("Ann Oak", 1), listing("Bob Elm", 2, { activities = { 50 } }), listing("Cy Ash", 3, { activities = { 50, 1 } }) }, 2, true)
	local result = build(board)
	eq({ names(result.groups), result.otherLevels, result.hidden }, { { "Ann Oak", "Cy Ash" }, 1, 0 })
	eq(#board.Build({ category = 2, picks = {}, roles = {}, level = 20, allLevels = true, now = 1000 }, {}, 1000).groups, 3)
	eq(#board.Build({ category = 2, picks = { [50] = true }, roles = {}, level = 20, now = 1000 }, {}, 1000).groups, 3)
	eq(#board.Build({ category = 2, picks = {}, questZones = { [50] = true }, roles = {}, level = 20, now = 1000 }, {}, 1000).groups, 3)
end)
test("nobody in my group matches an alert", function()
	local board, _, ns = setup()
	local context = { category = 2, picks = { [1] = true }, roles = { healer = true }, level = 58, now = 1000 }
	local post = chat("Ann Oak", 990, { activities = { 1 }, wants = { healer = true } })
	eq(board.Matches(post, context, {}), true)
	ns.People.InGroup = function() return true end
	eq(board.Matches(post, context, {}), false)
end)
test("a post about something else than the listing keeps a row of its own", function()
	local board = setup()
	board.SetListings({ listing("Ann Oak", 1, { activities = { 1 } }) }, 2, true)
	board.AddChat(chat("Ann Oak", 990, { activities = { 2 } })) board.AddWhisper(whisper("Ann Oak", 995), true)
	local rows, whispered = build(board).groups, 0
	for _, row in ipairs(rows) do whispered = whispered + (row.whisper and 1 or 0) end
	eq({ names(rows), whispered, #build(board).players }, { { "Ann Oak", "Ann Oak" }, 1, 0 })
	eq({ board.ShownAs(chat("Ann Oak", 990, { activities = { 2 } })).source, board.ShownAs(chat("Ann Oak", 990, { activities = { 1 } })).source }, { "chat", "listing" })
end)
test("the filter for new players keeps the groups that welcome them, and whoever whispered", function()
	local board = setup()
	board.SetListings({ listing("Ann Oak", 1, { welcomesNew = true }), listing("Bob Elm", 2), listing("Cy Ash", 3) }, 2, true)
	board.AddWhisper(whisper("Cy Ash", 995))
	local result = build(board, { welcomesNew = true })
	eq({ #result.groups, result.hidden, board.ActiveFilters({ welcomesNew = true }) }, { 2, 1, 1 })
end)
test("an update keeps a listing's age unless the group listed again", function()
	local board = setup()
	local function at(new) board.UpdateListing(listing("Ann Oak", 1, { at = new })) return build(board).groups[1].at end
	board.SetListings({ listing("Ann Oak", 1, { at = 900 }) }, 2, true)
	eq({ at(900.9), at(899.2), at(990) }, { 900, 900, 990 })
end)
test("a redraw reuses the tables of a row and leaves nothing old in them", function()
	local board = setup()
	board.SetListings({ listing("Ann Oak", 1, { wants = { healer = true } }) }, 2, true)
	local row = build(board).groups[1]
	local rank, reasons = row.rank, row.reasons
	eq(#reasons, 2)
	row.wants = { healer = false, tank = true }
	row = build(board).groups[1]
	eq({ row.rank == rank, row.reasons == reasons, row.rank.role or "none", row.reasons }, { true, true, "none", { "needs tank", "your level" } })
end)
test("a merged row knows what kind of post it holds", function()
	local board = setup()
	board.SetListings({ listing("Ann Oak", 1, { kind = "player" }) }, 2, true) board.AddChat(chat("Ann Oak", 950))
	eq(build(board).players[1].chatKind, "group")
end)
test("a quest post does not push out a dungeon post, another dungeon post does", function()
	local board = setup()
	board.AddChat(chat("Ann Oak", 900, { chatText = "LFM scholo" }))
	board.AddChat(chat("Ann Oak", 950, { chatText = "LFM quest", isQuest = true }))
	eq(build(board).groups[1].chatText, "LFM scholo")
	board.AddChat(chat("Ann Oak", 960, { chatText = "LFM strat" }))
	eq(build(board).groups[1].chatText, "LFM strat")
	board.AddChat(chat("Ann Oak", 1700, { chatText = "LFM quest", isQuest = true }))
	eq(build(board, nil, 1700).groups[1].chatText, "LFM quest")
end)
test("the zone of a post fills in for a listing without one", function()
	local board, _, ns = setup()
	ns.Activities.Nearness = function() end
	board.SetListings({ listing("Ann Oak", 1) }, 2, true)
	board.AddChat(chat("Ann Oak", 950, { zone = "Westfall" }))
	eq(build(board).groups[1].zone, "Westfall")
end)
local function with_quests(on, complete)
	return { C_QuestLog = { IsOnQuest = function(id) return on[id] or false end, IsComplete = function(id) return complete and complete[id] or false end } }
end
test("a quest of my own comes before the right level and is named", function()
	local board = setup(with_quests({ [858] = true, [900] = true }, { [900] = true }))
	board.AddChat(chat("Ann Oak", 990))
	board.AddChat(chat("Bob Elm", 950, { quests = { 5, 858 } }))
	board.AddChat(chat("Cid Fir", 995, { quests = { 900 } })) -- done, only the way back is left
	local rows = build(board).groups
	eq({ names(rows), rows[1].reasons, rows[2].reasons }, { { "Bob Elm", "Cid Fir", "Ann Oak" }, { "you have this quest" }, { "your level" } })
end)
test("a quest of my own shows whatever level its zone is for", function()
	local board, _, ns = setup(with_quests({ [858] = true }))
	ns.Activities.FitsLevel = function() return false end
	board.AddChat(chat("Ann Oak", 990))
	board.AddChat(chat("Bob Elm", 950, { quests = { 858 } }))
	eq({ names(build(board).groups), build(board).otherLevels }, { { "Bob Elm" }, 1 })
end)
test("a listing takes over the quests of its leader's post", function()
	local board = setup(with_quests({ [858] = true }))
	board.SetListings({ listing("Ann Oak", 1) }, 2, true)
	board.AddChat(chat("Ann Oak", 950, { quests = { 858 } }))
	eq(build(board).groups[1].reasons, { "you have this quest" })
end)
test("a listing for one quest and its leader's post for another count for both", function()
	local board = setup(with_quests({ [858] = true }))
	local own = listing("Ann Oak", 1, { quests = { 5 } })
	board.SetListings({ own }, 2, true)
	board.AddChat(chat("Ann Oak", 950, { quests = { 858 } }))
	eq({ build(board).groups[1].reasons, own.quests }, { { "you have this quest" }, { 5 } })
end)
test("counting for the filter menu keeps the other filters and leaves the rows alone", function()
	local board = setup()
	board.SetListings({
		listing("Ann Oak", 1, { filled = { tank = 1, healer = 0, dps = 1 } }), listing("Bob Elm", 2, { filled = { tank = 0, healer = 1, dps = 0 } }),
		listing("Cid Fir", 3, { kind = "player", class = "MAGE", level = 50 }), listing("Dee Ash", 4, { kind = "player", class = "PRIEST", level = 58 }),
	}, 2, true)
	board.AddChat(chat("Eve Yew", 990))
	local choices = { { "hasTank", true, "group" }, { "hasHealer", true, "group" }, { "classes", { MAGE = true }, "player" }, { "levelSpan", 2, "player" }, { "levelSpan", false, "player" }, { "source", "chat" }, { "source", false } }
	local rank = build(board).groups[1].rank
	eq(board.Counts(CONTEXT, {}, choices), { 2, 2, 1, 1, 2, 1, 5 }) -- a post that says nothing about its tank stays
	eq(board.Counts(CONTEXT, { hasTank = true, classes = { PRIEST = true } }, choices), { 2, 1, 1, 1, 1, 1, 3 })
	eq(build(board).groups[1].rank == rank, true)
	eq({ board.Counts({ picks = {}, roles = {} }, {}, choices), setup().Counts(CONTEXT, {}, choices) }, { {}, {} }) -- no category, no rows
end)
local function raids(ns) -- 1 is a raid for level 60, 2 a dungeon from level 17, 3 has no level
	ns.Activities.Info = function(id) return { id = id, category = 2, minLevel = ({ 60, 17, 0 })[id] } end
end
test("a leader far too low for every place listed is likely a seller, with a section of its own", function()
	local board, _, ns = setup()
	raids(ns)
	board.SetListings({
		listing("Low Seller", 1, { level = 15 }), listing("Real Leader", 2, { level = 60 }), listing("Nearly There", 3, { level = 51 }),
		listing("No Level", 4), listing("Mixed Places", 5, { level = 15, activities = { 1, 2 } }), listing("Any Place", 6, { level = 1, activities = { 3 } }),
		listing("My Friend", 7, { level = 15, relation = "friend" }), listing("Low Player", 8, { level = 50, kind = "player" }), listing("No Place", 9, { level = 1, activities = {} }),
	}, 2, true)
	local result = build(board)
	local sellers = names(result.sellers) table.sort(sellers)
	eq({ sellers, #result.groups, #result.players, result.hidden, result.otherLevels }, { { "Low Player", "Low Seller" }, 7, 0, 0, 0 })
	eq({ result.sellers[1].seller, result.groups[1].seller }, { true, nil })
	eq(board.Counts(CONTEXT, {}, { { "source", false } }), { 7 })
	eq(board.Matches(listing("Low Seller", 1, { level = 15, wants = { healer = true } }), { category = 2, picks = { [1] = true }, roles = { healer = true }, level = 58, zone = "", now = 1000 }, {}), false)
end)
test("someone called a good player, or who wrote to me, is no seller, and the filter can be switched off", function()
	local board, _, ns = setup()
	raids(ns)
	ns.Account("people")["Low Alt"] = { good = true, groups = 1, at = 1 }
	board.SetListings({ listing("Low Alt", 1, { level = 15 }), listing("Low Seller", 2, { level = 15 }) }, 2, true)
	eq(names(build(board).sellers), { "Low Seller" })
	ns.SetAccount("hideSellers", false)
	local result = build(board)
	eq({ #result.sellers, #result.groups, result.groups[1].seller, result.groups[2].seller }, { 0, 2 })
end)
test("other levels do not hide a seller, and a folded filter does not count one", function()
	local board, _, ns = setup()
	raids(ns)
	ns.Activities.FitsLevel = function() return false end
	board.SetListings({ listing("Low Seller", 1, { level = 15 }), listing("Real Leader", 2, { level = 60 }) }, 2, true)
	local result = build(board, nil, { hasTank = true })
	eq({ #result.sellers, #result.groups, result.otherLevels, result.hidden }, { 1, 0, 1, 0 })
end)
test("an unknown level is no low level, and people I grouped with are spared", function()
	local board, _, ns = setup()
	raids(ns)
	ns.Account("people")["Old Mate"] = { groups = 2, at = 1 }
	board.SetListings({ listing("Not Loaded", 1, { level = 0 }), listing("Old Mate", 2, { level = 15 }) }, 2, true)
	eq({ #build(board).sellers, #build(board).groups }, { 0, 2 })
end)
test("a seller's chat post raises no alert either", function()
	local board, _, ns = setup()
	raids(ns)
	board.SetListings({ listing("Low Seller", 1, { level = 15 }) }, 2, true)
	local post = { kind = "group", source = "chat", key = "Low Seller", name = "Low Seller", activities = { 1 }, at = 990, wants = { healer = true } }
	board.AddChat(post)
	eq(board.Matches(post, { category = 2, picks = { [1] = true }, roles = { healer = true }, level = 58, zone = "", now = 1000 }, {}), false)
end)
test("a listing merged with its leader's post is asked for my class once", function()
	local board, _, ns = setup()
	local asked = 0
	ns.Listings = { HasClass = function() asked = asked + 1 return false end }
	board.SetListings({ listing("Ann Oak", 1) }, 2, true)
	board.AddChat({ kind = "group", source = "chat", key = "Ann Oak", name = "Ann Oak", activities = { 1 }, at = 990, chatText = "LFM" })
	local context = { category = 2, picks = {}, roles = {}, level = 58, class = "PRIEST", now = 1000 }
	for _ = 1, 3 do eq(#board.Build(context, { noMyClass = true }, 1000).groups, 1) end
	eq(asked, 1)
end)
test("the playstyle filter hides only other known playstyles", function()
	local board = setup()
	board.SetListings({ listing("Ann Oak", 1, { playstyle = 2 }), listing("Bob Elm", 2, { playstyle = 3 }), listing("Cy Ash", 3) }, 2, true)
	eq(names(build(board, { playstyles = { [2] = true } }).groups), { "Ann Oak", "Cy Ash" })
	eq(#build(board, { playstyles = {} }).groups, 3)
	eq({ board.ActiveFilters({ playstyles = { [2] = true } }), board.ActiveFilters({ playstyles = {} }) }, { 1, 0 })
end)
test("a low leader with a raid already together is no seller", function()
	local board, _, ns = setup()
	raids(ns)
	board.SetListings({ listing("Low Alt", 1, { level = 15, numMembers = 25 }), listing("Low Seller", 2, { level = 15, numMembers = 5 }) }, 2, true)
	eq({ names(build(board).sellers), names(build(board).groups) }, { { "Low Seller" }, { "Low Alt" } })
end)
test("groups that need my role come before fuller ones that don't", function()
	local board = setup()
	local function group(name, id, count, wants) return listing(name, id, { numMembers = count, maxMembers = 5, wants = wants }) end
	board.SetListings({ group("Amusing Alias", 1, 4, { tank = false, healer = true, dps = false }), group("Cows Around", 2, 2, { tank = true, healer = false, dps = true }), group("Forever Kk", 3, 2, { tank = false, healer = true, dps = true }), group("Bobbi Bighammer", 4, 4, { tank = true, healer = false, dps = false }) }, 2, true)
	local rows = names(board.Build({ category = 2, picks = {}, roles = { dps = true }, level = 58, zone = "", now = 1000 }, {}, 1000).groups)
	local first = { rows[1], rows[2] } table.sort(first)
	eq({ #rows, first }, { 4, { "Cows Around", "Forever Kk" } })
end)
test("a listing keeps what only its leader's post says", function()
	local b = setup()
	local C = { category = 2, picks = {}, roles = { healer = true }, level = 58, zone = "", now = 1000 }
	b.AddChat(chat("Ann Oak", 950, { wants = { tank = false, healer = true, dps = false } }))
	b.SetListings({ listing("Ann Oak", 1, { numMembers = 20, maxMembers = 40 }) }, 2, true)
	eq(b.Build(C, {}, 1000).groups[1].reasons[1], "needs healer")
	C.roles, C.needs = {}, { tank = true, healer = false, dps = false }
	b.AddChat(chat("Ann Oak", 950, { kind = "player", roles = { tank = true }, class = "WARRIOR", level = 58 }))
	b.SetListings({ listing("Ann Oak", 1, { kind = "player", numMembers = 1 }) }, 2, true)
	local row = b.Build(C, {}, 1000).players[1]
	eq({ row.reasons[1], row.class, row.level }, { "tank", "WARRIOR", 58 })
end)
