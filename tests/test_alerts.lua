--[[
	Addon: Callboard
	File: tests/test_alerts.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Tests for UI/Alerts.lua.
]]

local PLACES = {
	[7] = { name = "Deadmines", category = 2, maxMembers = 5 }, [8] = { name = "Scholomance", category = 2, maxMembers = 5 },
	[30] = { name = "Molten Core", category = 3, maxMembers = 40 },
}
local function setup(options)
	local o = options or {}
	o.toasts, o.sounds, o.registered, o.flashes = {}, 0, 0, 0
	local function part() return { SetText = function(self, text) self.text = text end, SetMask = function() end, SetTexture = function() end } end
	local ns, game = load_addon({ "Core", "Text", "Data", "People", "Access", "Board", "Listings", "Context", "Rows", "Alerts" }, {
		CallboardDB = { alerts = o.alerts ~= false or nil, alertSound = o.sound, alertFlash = o.flash, hiddenPlayers = o.hidden },
		CallboardCharDB = { category = 2, picks = o.picks or { [2] = { [7] = true, [8] = true } }, filters = o.filters },
		C_LFGListRoles = { GetRoles = function() return { healer = true } end },
		IsInGroup = function() return (o.members or 0) > 0 end, IsInRaid = function() return false end,
		UnitIsGroupLeader = function() return false end, UnitIsGroupAssistant = function() return false end,
		GetNumGroupMembers = function() return o.members or 0 end, UnitLevel = function() return 20 end, UnitClass = function() return "Priest", "PRIEST" end,
		GetRealZoneText = function() return "Durotar" end, GetClassColorObj = function() end,
		InCombatLockdown = function() return o.combat or false end, IsInInstance = function() return o.instance or false, "none" end,
		PlaySound = function(id) assert(id == 47615) o.sounds = o.sounds + 1 end, SOUNDKIT = { UI_GROUP_FINDER_RECEIVE_APPLICATION = 47615 },
		FlashClientIcon = function() o.flashes = o.flashes + 1 end,
		AlertFrame_OnClick = function(_, button) return button == "RightButton" end,
		C_LFGList = { HasActiveEntryInfo = function() return false end, Search = function() end,
			GetFilteredSearchResults = function() return #o.results, o.results end },
		AlertFrame = { AddQueuedAlertFrameSubSystem = function(_, template, setUp)
			eq(template, "CallboardAlertTemplate")
			o.registered = o.registered + 1
			return { AddAlert = function(_, data)
				local toast = { Icon = part(), Title = part(), Name = part(), scripts = {} }
				function toast:SetScript(name, func) self.scripts[name] = func end
				function toast:Hide() self.hidden = true end
				if o.busy then o.later = function() return setUp(toast, data) end return true end
				if setUp(toast, data) ~= false then o.toasts[#o.toasts + 1] = toast end
				return true
			end }
		end },
	})
	ns.Activities = { Info = function(id) return PLACES[id] end, FitsLevel = function() return true end,
		InCategory = function() return { 7, 8 } end }
	ns.Window = { Open = function(id, section) o.opened = { id, section } end }
	game.fire("PLAYER_LOGIN")
	function o.found(...) ns.Board.SetListings({ ... }, 2, true) ns.Fire("SEARCH_ANSWERED", { ... }) end
	return o, ns, game
end
local IDS = { Ann = 1, Bob = 2, Cy = 3, Di = 4, ["Ann Oak"] = 5 }
local function group(name, activity, wants)
	return { kind = "group", key = name, name = name, partyGUID = "P-" .. name, resultID = IDS[name], source = "listing", at = 990, activities = { activity or 7 },
		numMembers = 3, maxMembers = 5, wants = wants or { tank = false, healer = true, dps = false } }
end

test("alerts are off by default, and then nothing is registered", function()
	local o, ns = setup({ alerts = false })
	eq(ns.Account("alerts"), false)
	o.found(group("Ann"))
	eq({ #o.toasts, o.registered }, { 0, 0 })
	ns.SetAccount("alerts", true) ns.Fire("SETTING_CHANGED", "alerts") ns.Fire("SETTING_CHANGED", "alerts")
	o.found(group("Ann"))
	eq({ #o.toasts, o.registered }, { 1, 1 })
end)
test("a match says where, who and why", function()
	local o = setup()
	local ann = group("Ann Oak", 8)
	ann.activities = { 30, 8 }
	o.found(ann)
	eq({ o.toasts[1].Title.text, o.toasts[1].Name.text }, { "Scholomance", "Ann Oak\nneeds healer \194\183 your level" })
end)
test("the same person twice in 10 minutes alerts once", function()
	local o, _, game = setup()
	o.found(group("Ann")) game.wait(599) o.found(group("Ann"))
	eq(#o.toasts, 1)
	game.wait(1) o.found(group("Ann"))
	eq(#o.toasts, 2)
end)
test("the same person for another activity alerts again", function()
	local o = setup()
	o.found(group("Ann", 7)) o.found(group("Ann", 8))
	eq(#o.toasts, 2)
end)
test("three matches are three toasts and one sound, four become one count", function()
	local o = setup()
	o.found(group("Ann"), group("Bob"), group("Cy"))
	eq({ #o.toasts, o.sounds }, { 3, 1 })
	o = setup()
	o.found(group("Ann"), group("Bob"), group("Cy"), group("Di"))
	eq({ #o.toasts, o.toasts[1].Title.text }, { 1, "4 new matches" })
	o.found(group("Ann"))
	eq(#o.toasts, 1)
end)
test("the sound can be off", function()
	local o = setup({ sound = false })
	o.found(group("Ann"))
	eq({ #o.toasts, o.sounds }, { 1, 0 })
end)
test("a pick in a closed category still alerts, and its click opens that category", function()
	local o, ns = setup({ picks = { [2] = {}, [3] = { [30] = true } } })
	o.found(group("Ann", 30))
	eq(#o.toasts, 1)
	o.toasts[1].scripts.OnClick(o.toasts[1], "LeftButton")
	eq({ ns.Character("category"), o.opened, o.toasts[1].hidden }, { 3, { "P-Ann", "groups" }, true })
end)
test("a right click only closes the toast", function()
	local o = setup()
	o.found(group("Ann"))
	o.toasts[1].scripts.OnClick(o.toasts[1], "RightButton")
	eq(o.opened, nil)
end)
test("an unknown role, a wrong place, no picks, a filter or a hidden player do not alert", function()
	local o = setup()
	o.found(group("Ann", 7, { tank = false, dps = false }), group("Bob", 30), group("Cy", 7, { tank = true, healer = false, dps = true }))
	eq(#o.toasts, 0)
	o = setup({ picks = {} }) o.found(group("Ann")) eq(#o.toasts, 0)
	o = setup({ filters = { friendsOnly = true } }) o.found(group("Ann")) eq(#o.toasts, 0)
	o = setup({ hidden = { Ann = true } }) o.found(group("Ann")) eq(#o.toasts, 0)
end)
test("nothing in combat, in an instance or with a full group", function()
	for _, quiet in ipairs({ { combat = true }, { instance = true }, { members = 5 } }) do
		local o = setup(quiet)
		o.found(group("Ann"))
		eq({ #o.toasts, o.sounds }, { 0, 0 })
	end
	local o = setup({ members = 4 }) o.found(group("Ann")) eq(#o.toasts, 1)
	o = setup({ members = 5, picks = { [3] = { [30] = true } } }) o.found(group("Ann", 30)) eq(#o.toasts, 1)
end)
test("a toast that waited until combat is dropped", function()
	local o = setup({ busy = true })
	o.found(group("Ann"))
	o.combat = true
	eq(o.later(), false)
end)
test("a listing that starts to match alerts, one that matched before does not", function()
	local o, ns, game = setup()
	local full = { tank = true, healer = false, dps = false }
	o.found(group("Ann"), group("Bob", 7, full))
	eq(#o.toasts, 1)
	game.wait(700)
	ns.Fire("LISTING_UPDATED", group("Ann")) game.wait(1)
	eq(#o.toasts, 1)
	ns.Fire("LISTING_UPDATED", group("Bob")) game.wait(1)
	eq(#o.toasts, 2)
end)
test("a listing that starts to match in combat alerts when the fight is over, if it still fits", function()
	local full = { tank = true, healer = false, dps = false }
	local o, ns, game = setup({ combat = true })
	o.found(group("Ann", 7, full), group("Bob", 7, full))
	ns.Fire("LISTING_UPDATED", group("Ann")) ns.Fire("LISTING_UPDATED", group("Bob")) game.wait(5)
	ns.Fire("LISTING_UPDATED", group("Bob", 7, full)) game.wait(5)
	eq(#o.toasts, 0)
	o.combat = false
	game.fire("PLAYER_REGEN_ENABLED") game.wait(5)
	eq(#o.toasts, 1)
	game.fire("PLAYER_REGEN_ENABLED") ns.Fire("LISTING_UPDATED", group("Ann")) game.wait(5)
	eq(#o.toasts, 1)
end)
test("a fight that begins while listings are gathered only delays the alert, also through an instance", function()
	local o, ns, game = setup()
	o.found(group("Ann", 7, { tank = true, healer = false, dps = false }))
	ns.Fire("LISTING_UPDATED", group("Ann"))
	o.combat = true game.wait(5)
	eq(#o.toasts, 0)
	o.combat, o.instance = false, true
	game.fire("PLAYER_REGEN_ENABLED") game.wait(5)
	eq(#o.toasts, 0)
	o.instance = false
	game.fire("PLAYER_REGEN_ENABLED") game.wait(5)
	eq(#o.toasts, 1)
end)
test("only our own search alerts", function()
	local o, ns, game = setup({ results = { 1 } })
	ns.Listings.Read = function() return group("Ann") end
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	game.fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1)
	eq(#o.toasts, 0)
	ns.Listings.Search(2, { 7 })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	eq(#o.toasts, 1)
end)
local function nameless(name) local g = group(name) g.name = nil return g end
test("a listing alerts when its name comes in, not before, and only once", function()
	local o, ns, game = setup()
	o.found(nameless("Ann"))
	eq(#o.toasts, 0)
	ns.Fire("LISTING_UPDATED", group("Ann")) ns.Fire("LISTING_UPDATED", group("Ann")) game.wait(1)
	eq({ #o.toasts, o.toasts[1].Name.text }, { 1, "Ann\nneeds healer \194\183 your level" })
	o.found(group("Ann")) eq(#o.toasts, 1)
end)
test("many names coming in one by one make one toast, not one each", function()
	local o, ns, game = setup()
	o.found(nameless("Ann"), nameless("Bob"), nameless("Cy"), nameless("Di"))
	for _, name in ipairs({ "Ann", "Bob", "Cy", "Di" }) do ns.Fire("LISTING_UPDATED", group(name)) end
	game.wait(1)
	eq({ #o.toasts, o.toasts[1].Title.text, o.sounds }, { 1, "4 new matches", 1 })
end)
test("a listing that is gone before its toast does not alert", function()
	local o, ns, game = setup()
	o.found(nameless("Ann"), nameless("Bob"))
	ns.Fire("LISTING_UPDATED", group("Ann")) ns.Fire("LISTING_UPDATED", group("Bob"))
	ns.Board.RemoveListing(1) game.wait(1)
	eq({ #o.toasts, o.toasts[1].Name.text:match("^%a+") }, { 1, "Bob" })
end)
test("a hidden player does not alert when the name comes in", function()
	local o, ns, game = setup({ hidden = { Ann = true } })
	o.found(nameless("Ann")) ns.Fire("LISTING_UPDATED", group("Ann")) game.wait(1)
	eq(#o.toasts, 0)
end)
local function post(name, activity)
	return { kind = "group", key = name, name = name, source = "chat", at = 1000, activities = { activity or 7 }, wants = { tank = false, healer = true, dps = false } }
end
test("a fitting post in chat alerts by itself, and the same person again only after ten minutes", function()
	local o, ns, game = setup()
	ns.Fire("CHAT_ADDED", post("Ann Oak")) game.wait(1)
	eq({ #o.toasts, o.toasts[1].Title.text }, { 1, "Deadmines" })
	ns.Fire("CHAT_ADDED", post("Ann Oak")) game.wait(1) eq(#o.toasts, 1)
	game.wait(600) ns.Fire("CHAT_ADDED", post("Ann Oak")) game.wait(1) eq(#o.toasts, 2)
	ns.Fire("CHAT_ADDED", post("Bob Elm", 30)) game.wait(1) eq(#o.toasts, 2)
end)
test("chat does not alert while alerts are off", function()
	local o, ns, game = setup({ alerts = false })
	ns.Fire("CHAT_ADDED", post("Ann Oak")) game.wait(1)
	eq(#o.toasts, 0)
end)
test("a toast that waited is dropped for someone hidden or in my group by then", function()
	local o, ns = setup({ busy = true })
	o.found(group("Ann"))
	ns.Account("hiddenPlayers")["Ann"] = true eq(o.later(), false)
	ns.Account("hiddenPlayers")["Ann"] = nil
	ns.People.InGroup = function() return true end eq(o.later(), false)
end)
test("the taskbar flashes only when that is switched on, once for one search", function()
	local o, ns = setup()
	o.found(group("Ann"))
	eq({ ns.Account("alertFlash"), #o.toasts, o.flashes }, { false, 1, 0 })
	o = setup({ flash = true, sound = false })
	o.found(group("Ann"), group("Bob"))
	eq({ #o.toasts, o.flashes, o.sounds }, { 2, 1, 0 })
	o.found(group("Ann"))
	eq(o.flashes, 1)
	o = setup({ flash = true, combat = true })
	o.found(group("Ann"))
	eq(o.flashes, 0)
end)
