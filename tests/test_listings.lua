--[[
	Addon: Callboard
	File: tests/test_listings.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Tests for Groups/Listings.lua.
]]

local function setup(results)
	local searches = {}
	local ns, game = load_addon({ "Core", "Text", "Data", "People", "Activities", "Access", "Gear", "Board", "Listings" }, { C_LFGList = {
		GetAvailableCategories = function() return { 2, 114 } end,
		GetLfgCategoryInfo = function(id) return { name = "Category " .. id } end,
		GetAvailableActivities = function(id) return id == 2 and { 7, 8 } or { 70 } end,
		GetActivityInfoTable = function(id) return { fullName = "A" .. id, shortName = "", minLevelSuggestion = 1, maxLevelSuggestion = 60, maxNumPlayers = id == 70 and 40 or 5 } end,
		Search = function(...) searches[#searches + 1] = { ... } end,
		GetFilteredSearchResults = function()
			local ids = {}
			for id in pairs(results) do ids[#ids + 1] = id end
			table.sort(ids)
			return #ids, ids
		end,
		GetSearchResultInfo = function(id) return results[id] end,
		GetSearchResultLeaderInfo = function(id) return results[id].leader end,
		GetSearchResultPlayerInfo = function(id, i) return results[id].members and results[id].members[i] or results[id].leader end,
		GetSearchResultMemberCounts = function(id) return results[id].counts end,
		GetSearchResultEncounterInfo = function(id) return results[id].bosses end,
	} })
	ns.Activities.Refresh()
	return ns, game, searches
end
local function result(name, fields)
	local r = { leaderName = name, partyGUID = "Party-" .. tostring(name), activityIDs = { 7 }, numMembers = 3, comment = "hi", age = 30,
		isDelisted = false, hasSelf = false, numBNetFriends = 0, numCharFriends = 0, numGuildMates = 0,
		leader = { classFilename = "MAGE", level = 58, areaName = "Durotar", lfgRoles = { tank = false, healer = true, dps = true } },
		counts = { TANK = 1, HEALER = 0, DAMAGER = 2, NOROLE = 0 } }
	for k, v in pairs(fields or {}) do r[k] = v end
	return r
end
local function rows(ns, category)
	return ns.Board.Build({ category = category or 2, picks = {}, roles = {}, now = 1000 }, {}, 1000)
end

test("no pick searches the whole category", function()
	local ns, _, searches = setup({})
	eq(ns.Listings.Search(2, {}, nil), true)
	eq({ searches[1][1], searches[1][2], searches[1][3], searches[1][5], searches[1][7] }, { 2, 0, 0, false, { 7, 8 } })
end)
test("picks are what gets searched", function()
	local ns, _, searches = setup({})
	ns.Listings.Search(2, { 8 }, { enUS = true })
	eq({ searches[1][4], searches[1][7] }, { { enUS = true }, { 8 } })
end)
test("a second search while one runs, or without a category, does nothing", function()
	local ns, _, searches = setup({})
	eq(ns.Listings.Search(nil, {}), false)
	ns.Listings.Search(2, {})
	eq({ ns.Listings.Search(2, {}), #searches, ns.Listings.State() }, { false, 1, "searching" })
end)
test("no answer in 15 seconds is failed, and searching works again", function()
	local ns, game = setup({})
	ns.Listings.Search(2, {})
	game.wait(14) eq(ns.Listings.State(), "searching")
	game.wait(1) eq(ns.Listings.State(), "failed")
	eq(ns.Listings.Search(2, {}), true)
end)
test("an answer stops the timeout", function()
	local ns, game = setup({})
	ns.Listings.Search(2, {})
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	game.wait(20)
	eq({ ns.Listings.State(), ns.Listings.Age(game.now) }, { "idle", 20 })
end)
test("a refused search is failed and keeps the rows", function()
	local ns, game = setup({ [1] = result("Ann Oak") })
	ns.Listings.Search(2, {}) game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	game.wait(3) ns.Listings.Search(2, {}) game.fire("LFG_LIST_SEARCH_FAILED")
	eq({ ns.Listings.State(), #rows(ns).groups }, { "failed", 1 })
end)
test("a group's facts are read", function()
	local ns, game = setup({ [1] = result("Ann Oak", { numGuildMates = 1, bosses = { "Rattlegore" } }) })
	local e = ns.Listings.Read(1)
	eq({ e.kind, e.name, e.class, e.zone, e.numMembers, e.maxMembers, e.relation, e.bossesDefeated, e.at, e.note },
		{ "group", "Ann Oak", "MAGE", "Durotar", 3, 5, "guild", 1, 970, "hi" })
	eq(e.wants, { tank = false, healer = true, dps = true })
end)
test("one member is a player with roles", function()
	local ns = setup({ [1] = result("Ann Oak", { numMembers = 1 }) })
	local e = ns.Listings.Read(1)
	eq({ e.kind, e.level, e.roles }, { "player", 58, { tank = false, healer = true, dps = true } })
end)
test("a friend counts before a guild member", function()
	local ns = setup({ [1] = result("Ann Oak", { numGuildMates = 1, numCharFriends = 1 }) })
	eq(ns.Listings.Read(1).relation, "friend")
end)
test("a member without a role makes open roles unknown, not wanted", function()
	local ns = setup({ [1] = result("Ann Oak", { counts = { TANK = 1, HEALER = 0, DAMAGER = 1, NOROLE = 1 } }) })
	eq(ns.Listings.Read(1).wants, { tank = false })
end)
test("a listing for a dungeon and a raid has no one size", function()
	local ns = setup({ [1] = result("Ann Oak", { activityIDs = { 7, 70 } }) })
	eq({ ns.Listings.Read(1).maxMembers, ns.Listings.Read(1).wants }, {})
end)
test("another addon's search is read but does not set the age", function()
	local ns, game = setup({ [1] = result("Ann Oak") })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	eq({ #rows(ns).groups, ns.Listings.Age(1000) }, { 1 })
end)
test("a search made elsewhere, or a failed one, makes our own answer old", function()
	local ns, game = setup({ [1] = result("Ann Oak") })
	local lost = 0
	ns.On("SEARCH_LOST", function() lost = lost + 1 end)
	ns.Listings.Search(2, {}) game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	eq({ lost, ns.Listings.Age(1000) }, { 0, 0 })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	eq({ lost, ns.Listings.Age(1000) or "none" }, { 1, "none" })
	game.wait(3) ns.Listings.Search(2, {}) game.fire("LFG_LIST_SEARCH_FAILED")
	eq({ lost, ns.Listings.Age(1000) or "none" }, { 2, "none" })
	game.wait(3) ns.Listings.Search(2, {}) game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	game.wait(3) ns.Listings.Search(2, {}) game.wait(15)
	eq({ lost, ns.Listings.Age(1000) or "none" }, { 3, "none" })
end)
test("another window's raid search is not taken for dungeons", function()
	local ns, game = setup({ [1] = result("Ann Oak", { activityIDs = { 70 } }) })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	eq({ rows(ns).listingState, #rows(ns).groups, #rows(ns, 114).groups }, { "other", 0, 1 })
end)
test("a fully secret result makes no entry", function()
	local hidden = {}
	for key in pairs(result("x")) do hidden[key] = SECRET end
	hidden.partyGUID = "Party-1"
	local ns = setup({ [1] = hidden })
	eq(ns.Listings.Read(1), nil)
end)
test("one secret field is unknown and the rest is kept", function()
	local ns = setup({ [1] = result("Ann Oak", { comment = SECRET, leader = { classFilename = SECRET, areaName = "Durotar" } }) })
	local e = ns.Listings.Read(1)
	eq({ e.name, e.note, e.zone, e.class }, { "Ann Oak", nil, "Durotar" })
end)
test("a missing leader name still makes a row, keyed by the group", function()
	local ns = setup({ [1] = result(nil, { partyGUID = "Party-1" }) })
	eq({ ns.Listings.Read(1).key, ns.Listings.Read(1).name }, { "Party-1" })
end)
test("the player's own listing is skipped", function()
	local ns, game = setup({ [1] = result("Me Myself", { hasSelf = true }) })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	eq(#rows(ns).groups, 0)
end)
test("the lock clears listing rows, keeps chat rows, and unlocking reads them again", function()
	local ns, game = setup({ [1] = result("Ann Oak") })
	ns.Listings.Search(2, {}) game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	ns.Board.AddChat({ key = "Bob Elm", name = "Bob Elm", kind = "group", source = "chat", activities = { 7 }, at = 990 })
	game.fire("ADDON_RESTRICTION_STATE_CHANGED", 5, 1)
	eq({ ns.Listings.State(), #rows(ns).groups }, { "locked", 1 })
	game.fire("ADDON_RESTRICTION_STATE_CHANGED", 5, 0) game.wait(0)
	eq({ ns.Listings.State(), #rows(ns).groups }, { "idle", 2 })
end)
test("another kind of restriction changes nothing", function()
	local ns, game = setup({ [1] = result("Ann Oak") })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	game.fire("ADDON_RESTRICTION_STATE_CHANGED", 0, 2)
	eq({ ns.Listings.State(), #rows(ns).groups }, { "idle", 1 })
end)
test("an update fills in a late name, and a delisted one goes", function()
	local results = { [1] = result(nil, { partyGUID = "Party-1" }) }
	local ns, game = setup(results)
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	results[1].leaderName = "Ann Oak" game.fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1)
	eq(rows(ns).groups[1].name, "Ann Oak")
	results[1].isDelisted = true game.fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1)
	eq(#rows(ns).groups, 0)
end)
test("an update for a result that is not in the list adds nothing", function()
	local results = {}
	local ns, game = setup(results)
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	results[9] = result("Ann Oak") game.fire("LFG_LIST_SEARCH_RESULT_UPDATED", 9)
	eq(#rows(ns).groups, 0)
end)
test("members are read, and a hidden or unnamed one is left out", function()
	local ns = setup({ [1] = result("Ann Oak", { numMembers = 3, members = {
		{ name = "Ann Oak", classFilename = "MAGE", level = 58, assignedRole = "DAMAGER", areaName = "Westfall" },
		{ name = SECRET, classFilename = "ROGUE", level = 57, assignedRole = "DAMAGER" },
		{ classFilename = "PRIEST", level = 57, assignedRole = "HEALER" },
	} }) })
	eq(ns.Listings.Members(ns.Listings.Read(1)), { { name = "Ann Oak", class = "MAGE", level = 58, role = "dps", zone = "Westfall" } })
end)
test("a chat row has no members to read", function()
	local ns = setup({})
	eq(ns.Listings.Members({ name = "Ann Oak" }), {})
end)
local function lock(game) game.fire("ADDON_RESTRICTION_STATE_CHANGED", 5, 1) end
local function unlock(game) game.fire("ADDON_RESTRICTION_STATE_CHANGED", 5, 0) game.wait(0) end
test("a search that times out in a boss fight leaves the lock in place", function()
	local ns, game = setup({ [1] = result("Ann Oak") })
	ns.Listings.Search(2, {}) game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	ns.Listings.Search(2, {}) lock(game) game.wait(15)
	eq({ ns.Listings.State(), ns.Listings.Search(2, {}) }, { "locked", false })
	unlock(game)
	eq({ ns.Listings.State(), #rows(ns).groups }, { "idle", 1 })
end)
test("an answer during a boss fight is read after it, under its own category", function()
	local results = { [1] = result("Ann Oak") }
	local ns, game = setup(results)
	local answered = 0
	ns.On("SEARCH_ANSWERED", function() answered = answered + 1 end)
	ns.Listings.Search(2, {}) game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	game.wait(3) ns.Listings.Search(114, {}) lock(game)
	results[1].activityIDs = { 70 }
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	unlock(game)
	eq({ #rows(ns, 114).groups, rows(ns, 114).listingState, #rows(ns).groups, answered }, { 1, "ready", 0, 2 })
end)
test("another window's search during a boss fight is read after it too", function()
	local ns, game = setup({ [1] = result("Ann Oak", { activityIDs = { 70 } }) })
	lock(game) game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") unlock(game)
	eq({ #rows(ns, 114).groups, rows(ns).listingState }, { 1, "other" })
end)
test("a search still running after a boss fight is still waited for", function()
	local ns, game = setup({})
	ns.Listings.Search(2, {}) lock(game) unlock(game)
	eq({ ns.Listings.State(), ns.Listings.Search(2, {}) }, { "searching", false })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	eq(ns.Listings.State(), "idle")
end)
test("a boss fight before any search is not taken for another window's search", function()
	local ns, game = setup({})
	lock(game) eq(rows(ns).listingState, "none")
	unlock(game) eq({ rows(ns).listingState, ns.Listings.State() }, { "none", "idle" })
end)
test("loading during a boss fight starts locked", function()
	local ns, game = setup({})
	game.restriction = 2
	game.fire("PLAYER_LOGIN")
	eq(ns.Listings.State(), "locked")
	unlock(game) eq(ns.Listings.State(), "idle")
end)
test("only the same search can tell what is new", function()
	local results = { [1] = result("Ann Oak") }
	local ns, game = setup(results)
	local function search(ids) game.wait(3) ns.Listings.Search(2, ids) game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
		local new = {} for _, e in ipairs(rows(ns).groups) do if e.isNew then new[#new + 1] = e.name end end return new end
	eq(search({ 7 }), {})
	results[2] = result("Bob Elm")
	eq(search({ 7 }), { "Bob Elm" })
	eq(search({ 7 }), {})
	results[3] = result("Cy Ash")
	eq(search({ 7, 8 }), {})
end)
test("the classes in a group can be asked for, as far as they are readable", function()
	local ns = setup({ [1] = result("Ann Oak", { members = { { classFilename = "MAGE" }, { classFilename = SECRET }, { classFilename = "PRIEST" } } }) })
	local e = ns.Listings.Read(1)
	eq({ ns.Listings.HasClass(e, "PRIEST"), ns.Listings.HasClass(e, "ROGUE"), ns.Listings.HasClass({ kind = "group" }, "MAGE") }, { true, false, false })
end)
test("the classes in a group are a set, and someone unreadable is told", function()
	local ns = setup({ [1] = result("Ann Oak", { numMembers = 2, members = { { classFilename = "MAGE" }, { classFilename = "PRIEST" } } }), [2] = result("Bob Elm", { numMembers = 2, members = { { classFilename = "MAGE" }, { classFilename = SECRET } } }) })
	eq({ ns.Listings.Classes(ns.Listings.Read(1)) }, { { MAGE = true, PRIEST = true }, false })
	eq({ ns.Listings.Classes(ns.Listings.Read(2)) }, { { MAGE = true }, true })
end)
test("damage dealers of ranged classes are counted once", function()
	local ns, game = setup({ [1] = result("Ann Oak", { numMembers = 4, members = { { classFilename = "MAGE", assignedRole = "DAMAGER" }, { classFilename = "ROGUE", assignedRole = "DAMAGER" }, { classFilename = "PRIEST", assignedRole = "HEALER" }, { classFilename = SECRET, assignedRole = "DAMAGER" } } }) })
	local e = ns.Listings.Read(1)
	local classes, ranged = ns.Listings.ClassesByRole(e)
	eq({ classes, ranged }, { { tank = {}, healer = { "PRIEST" }, dps = { "ROGUE", false, "MAGE" } }, 1 }) -- as the icons stand: bows last
	eq({ ns.Listings.ClassesByRole({ kind = "group" }) }, { { tank = {}, healer = {}, dps = {} }, 0 })
	game.C_LFGList.GetSearchResultPlayerInfo = function() error("asked again") end
	eq(select(2, ns.Listings.ClassesByRole(e)), 1)
end)
test("other languages are another search, and new ones stay new after a boss fight", function()
	local results = { [1] = result("Ann Oak") }
	local ns, game = setup(results)
	local function new() local n = 0 for _, e in ipairs(rows(ns).groups) do if e.isNew then n = n + 1 end end return n end
	local function search(languages) game.wait(3) ns.Listings.Search(2, { 7 }, languages) game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") return new() end
	search({ enUS = true }) results[2] = result("Bob Elm")
	eq(search({ enUS = true, deDE = true }), 0)
	results[3] = result("Cy Ash")
	eq(search({ deDE = true, enUS = true }), 1)
	game.fire("ADDON_RESTRICTION_STATE_CHANGED", 5, 2) game.fire("ADDON_RESTRICTION_STATE_CHANGED", 5, 0) game.wait(0)
	eq(new(), 1)
end)
test("a listing says whether new players are welcome", function()
	local ns = setup({ [1] = result("Ann Oak", { newPlayerFriendly = true }), [2] = result("Bob Elm"), [3] = result("Cy Ash", { newPlayerFriendly = SECRET }) })
	eq({ ns.Listings.Read(1).welcomesNew, ns.Listings.Read(2).welcomesNew, ns.Listings.Read(3).welcomesNew }, { true, false, false })
end)
test("a search the game refuses ends at once and is remembered", function()
	local ns, game = setup({})
	game.C_LFGList.Search = function() game.fire("ADDON_ACTION_BLOCKED", "Callboard", "Search()") end
	eq({ ns.Listings.Search(2, { 7 }), ns.Listings.State(), ns.Listings.WasRefused() }, { false, "refused", true })
	game.C_LFGList.Search = function() game.fire("ADDON_ACTION_BLOCKED", "Other", "Search()") end
	eq({ ns.Listings.Search(2, { 7 }), ns.Listings.State() }, { true, "searching" })
end)
test("three seconds pass between two searches, however fast the answer", function()
	local ns, game, searches = setup({})
	local told = 0
	ns.On("SEARCH_READY", function() told = told + 1 end)
	ns.Listings.Search(2, { 7 }) game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	eq({ ns.Listings.Search(2, { 7 }), ns.Listings.CanSearch(), #searches }, { false, false, 1 })
	game.wait(3)
	eq({ told, ns.Listings.CanSearch(), ns.Listings.Search(2, { 7 }), #searches }, { 1, true, true, 2 })
end)
test("a listing made for a quest keeps its number", function()
	local ns = setup({ [1] = result("Ann Oak", { questID = 858 }), [2] = result("Bob Elm") })
	eq({ ns.Listings.Read(1).quests, ns.Listings.Read(2).quests or "none" }, { { 858 }, "none" })
end)
test("an advert is reported once, and never another group that took its number", function()
	local ns, game = setup({ [1] = result("Low Seller") })
	local e, sent = ns.Listings.Read(1), {}
	game.C_LFGList.ReportGroupAsAdvertisement = function(id) sent[#sent + 1] = id end
	eq({ ns.Listings.ReportAdvert(e), sent }, { "sent", { 1 } })
	eq({ ns.Listings.ReportAdvert({ resultID = 9 }), ns.Listings.ReportAdvert({ resultID = 1, partyGUID = "Party-Other" }), #sent }, { "gone", "gone", 1 })
	game.C_LFGList.ReportGroupAsAdvertisement = function() game.fire("ADDON_ACTION_BLOCKED", "Callboard", "ReportGroupAsAdvertisement()") end
	eq(ns.Listings.ReportAdvert(e), "blocked")
	game.C_LFGList.ReportGroupAsAdvertisement = function() game.fire("ADDON_ACTION_FORBIDDEN", "Callboard", "UNKNOWN()") end
	eq(ns.Listings.ReportAdvert(e), "blocked")
end)
test("a report copes with a hidden party", function()
	local ns, game = setup({ [1] = result("Low Seller", { partyGUID = SECRET }) })
	local sent = 0
	game.C_LFGList.ReportGroupAsAdvertisement = function() sent = sent + 1 end
	eq({ ns.Listings.ReportAdvert({ resultID = 1, partyGUID = SECRET }), ns.Listings.ReportAdvert({ resultID = 1, partyGUID = "Party-1" }), sent }, { "gone", "gone", 0 })
end)
test("every class of a raid counts, not only the first ten", function()
	local members = {}
	for i = 1, 30 do members[i] = { classFilename = i > 28 and "MAGE" or "ROGUE", assignedRole = "DAMAGER" } end
	local ns = setup({ [1] = result("Ann Oak", { numMembers = 30, members = members, counts = { TANK = 0, HEALER = 0, DAMAGER = 30, NOROLE = 0 } }) })
	eq(#ns.Listings.ClassesByRole(ns.Listings.Read(1)).dps, 30)
end)
test("my class is found among all members of a raid", function()
	local members = {}
	for i = 1, 30 do members[i] = { classFilename = i == 25 and "PRIEST" or "ROGUE", assignedRole = "DAMAGER" } end
	local ns = setup({ [1] = result("Ann Oak", { numMembers = 30, members = members, counts = { TANK = 0, HEALER = 0, DAMAGER = 30, NOROLE = 0 } }) })
	local entry = ns.Listings.Read(1)
	eq({ ns.Listings.HasClass(entry, "PRIEST"), ns.Listings.HasClass(entry, "MAGE") }, { true, false })
end)
test("a listing says how the group wants to play", function()
	local ns = setup({ [1] = result("Ann Oak", { generalPlaystyle = 2 }), [2] = result("Bob Elm"), [3] = result("Cy Ash", { generalPlaystyle = SECRET }), [4] = result("Dee Fir", { generalPlaystyle = 0 }) })
	eq({ ns.Listings.Read(1).playstyle, ns.Listings.Read(2).playstyle or "none", ns.Listings.Read(3).playstyle or "none", ns.Listings.Read(4).playstyle or "none" }, { 2, "none", "none", "none" })
end)
test("a full group needs nobody, also while a member has no role", function()
	local ns = setup({ [1] = result("Ann Oak", { numMembers = 5, counts = { TANK = 1, HEALER = 0, DAMAGER = 3, NOROLE = 1 } }) })
	eq(ns.Listings.Read(1).wants, { tank = false, healer = false, dps = false })
end)

test("a full listing overrides delayed, hidden and missing role counts", function()
	for _, counts in ipairs({ { TANK = 1, HEALER = 0, DAMAGER = 2, NOROLE = 0 }, SECRET, false }) do
		local ns = setup({ [1] = result("Ann Oak", { numMembers = 5, counts = counts }) })
		eq(ns.Listings.Read(1).wants, { tank = false, healer = false, dps = false })
	end
end)

test("missing role counts do not imply a definite opening", function()
	local ns = setup({ [1] = result("Ann Oak", { numMembers = 4, counts = { TANK = 1, HEALER = 0, DAMAGER = 2, NOROLE = SECRET } }) })
	local entry = ns.Listings.Read(1)
	eq({ entry.unassigned, entry.wants.healer, entry.wants.tank }, { 1, nil, false })
end)

test("a forbidden search releases the pending request immediately", function()
	local ns, game = setup({})
	game.C_LFGList.Search = function() game.fire("ADDON_ACTION_FORBIDDEN", "Callboard", "C_LFGList.Search()") end
	eq({ ns.Listings.Search(2, { 7 }), ns.Listings.State(), ns.Listings.CanSearch() }, { false, "refused", true })
	game.wait(16)
	eq(ns.Listings.State(), "refused")
end)

test("a new lock before the deferred unlock keeps every listing hidden", function()
	local ns, game = setup({ [1] = result("Ann Oak") })
	ns.Listings.Search(2, { 7 }) game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	lock(game)
	game.fire("ADDON_RESTRICTION_STATE_CHANGED", 5, 0)
	lock(game)
	game.wait(0)
	eq({ ns.Listings.State(), #rows(ns).groups }, { "locked", 0 })
	unlock(game)
	eq({ ns.Listings.State(), #rows(ns).groups }, { "idle", 1 })
end)

test("a listing with no readable party identifier cannot enter row comparisons", function()
	local ns = setup({ [1] = result("Ann Oak", { partyGUID = SECRET }) })
	eq({ ns.Listings.Read(1) }, { nil, "hidden" })
end)

test("a synchronous search failure is returned to the caller", function()
	local ns, game = setup({})
	game.C_LFGList.Search = function() game.fire("LFG_LIST_SEARCH_FAILED") end
	eq({ ns.Listings.Search(2, { 7 }), ns.Listings.State() }, { false, "failed" })
end)
