--[[
	Addon: Callboard
	File: tests/test_alerts.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Tests for UI/Alerts.lua.
]]

local PLACES = {
	[7] = { name = "Deadmines", category = 2, maxMembers = 5 }, [8] = { name = "Scholomance", category = 2, maxMembers = 5 },
	[30] = { name = "Molten Core", category = 114, maxMembers = 40 },
}
local function setup(options)
	local o = options or {}
	o.toasts, o.sounds, o.registered, o.flashes = {}, 0, 0, 0
	local function part() return { SetText = function(self, text) self.text = text end, SetMask = function() end, SetTexture = function() end } end
	local ns, game = load_addon({ "Core", "Text", "Data", "People", "Access", "Gear", "Board", "Listings", "Context", "Rows", "Alerts" }, {
		CallboardDB = { alerts = o.alerts ~= false or nil, alertSound = o.sound, alertFlash = o.flash, hiddenPlayers = o.hidden },
		CallboardCharDB = { category = 2, picks = o.picks or { [2] = { [7] = true, [8] = true } }, filters = o.filters },
		C_LFGListRoles = { GetRoles = function() return { healer = true } end },
		IsInGroup = function() return (o.members or 0) > 0 end, IsInRaid = function() return false end,
		UnitGroupRolesAssigned = function() return "NONE" end, UnitExists = function(unit) return unit == "player" end,
		UnitIsGroupLeader = function() return o.leader or false end, UnitIsGroupAssistant = function() return false end,
		GetNumGroupMembers = function() return o.members or 0 end, UnitLevel = function() return 20 end, UnitClass = function() return "Priest", "PRIEST" end,
		GetRealZoneText = function() return "Durotar" end, GetClassColorObj = function() end,
		InCombatLockdown = function() return o.combat or false end, IsInInstance = function() return o.instance or false, "none" end,
		PlaySound = function(id) assert(id == 47615) o.sounds = o.sounds + 1 end, SOUNDKIT = { UI_GROUP_FINDER_RECEIVE_APPLICATION = 47615 },
		FlashClientIcon = function() o.flashes = o.flashes + 1 end,
		AlertFrame_SetDuration = function(toast, seconds) toast.duration = seconds end,
		AlertFrame_PauseOutAnimation = function(toast) toast.isPaused = true end, AlertFrame_ResumeOutAnimation = function(toast) toast.isPaused = false end,
		GameTooltip = { SetOwner = function() o.tip = {} end, Show = function() end, Hide = function() o.tip = nil end },
		GameTooltip_SetTitle = function(_, text) table.insert(o.tip, text) end, GameTooltip_AddHighlightLine = function(_, text) table.insert(o.tip, text) end,
		GameTooltip_AddNormalLine = function(_, text) table.insert(o.tip, text) end, GameTooltip_AddInstructionLine = function(_, text) table.insert(o.tip, text) end,
		AlertFrame_OnClick = function(_, button) return button == "RightButton" end,
		C_LFGList = { HasActiveEntryInfo = function() return false end, Search = function() end,
			GetFilteredSearchResults = function() return #o.results, o.results end },
		AlertFrame = { AddQueuedAlertFrameSubSystem = function(_, template, setUp)
			eq(template, "CallboardAlertTemplate")
			o.registered = o.registered + 1
			return { CheckQueuedAlerts = function() o.asked = (o.asked or 0) + 1 end, AddAlert = function(_, data)
				if o.reject then return false end
				local toast = { Icon = part(), Title = part(), Name = part(), Count = part(), Why = part(), Tip = part(), scripts = {} }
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
	eq({ o.toasts[1].Title.text, o.toasts[1].Name.text, o.toasts[1].Why.text }, { "Scholomance", "Ann Oak", "needs healer" })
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
	local o, ns = setup({ picks = { [2] = {}, [114] = { [30] = true } } })
	o.found(group("Ann", 30))
	eq(#o.toasts, 1)
	o.toasts[1].scripts.OnClick(o.toasts[1], "LeftButton")
	eq({ ns.Character("category"), o.opened, o.toasts[1].hidden }, { 114, { "P-Ann", "groups" }, true })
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
	o = setup({ members = 5, picks = { [114] = { [30] = true } } }) o.found(group("Ann", 30)) eq(#o.toasts, 1)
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
	eq({ #o.toasts, o.toasts[1].Name.text }, { 1, "Ann" })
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
local function posted(name, activity, more)
	local entry = { kind = "group", key = name, name = name, source = "chat", at = 1000, activities = { activity or 7 }, wants = { tank = false, healer = true, dps = false } }
	for key, value in pairs(more or {}) do entry[key] = value end
	return entry
end
local function say(ns, entry) if ns.Board.AddChat(entry) then ns.Fire("CHAT_ADDED", entry) end end
test("a post is judged with the listing its row shows", function()
	local o, ns, game = setup({ filters = { noBosses = true } })
	local ann = group("Ann") ann.bossesDefeated = 2
	o.found(ann) say(ns, posted("Ann")) game.wait(1)
	eq(#o.toasts, 0)
	o, ns, game = setup({ filters = { needsMyRole = true } })
	o.found(group("Ann", 7, { tank = true, healer = false, dps = false }))
	say(ns, posted("Ann")) game.wait(1)
	eq(#o.toasts, 0)
end)
test("a leader hears of players for a picked place, whatever category is open", function()
	local function toasts(category)
		local o, ns, game = setup({ members = 3, picks = { [2] = { [7] = true } } })
		game.UnitIsGroupLeader = function() return true end
		game.UnitExists = function(unit) return unit == "player" or unit == "party1" or unit == "party2" end
		game.UnitGroupRolesAssigned = function(unit) return unit == "player" and "TANK" or "DAMAGER" end
		ns.Activities.InCategory = function(c) return c == 3 and { 30 } or { 7, 8 } end
		ns.SetCharacter("category", category)
		say(ns, posted("Bob", 7, { kind = "player", roles = { healer = true } })) game.wait(1)
		return #o.toasts
	end
	eq({ toasts(2), toasts(3) }, { 1, 1 })
end)
test("an alert that waited for the end of a fight needs its own group, not just its number", function()
	local o, ns, game = setup({ combat = true })
	local full = { tank = true, healer = false, dps = false }
	o.found(group("Ann", 7, full))
	ns.Fire("LISTING_UPDATED", group("Ann")) game.wait(1)
	local zed = group("Zed", 7, full) zed.resultID = 1
	ns.Board.SetListings({ zed }, 2, false) ns.Fire("SEARCH_LOST")
	o.combat = false game.fire("PLAYER_REGEN_ENABLED") game.wait(1)
	eq(#o.toasts, 0)
end)
test("a leader still alone in the listing alerts with the post that looks for members", function()
	local o, ns, game = setup()
	local ann = group("Ann", 8) ann.kind, ann.numMembers, ann.wants = "player", 1, nil
	o.found(ann)
	ann.activities = { 7 }
	say(ns, posted("Ann")) game.wait(1)
	eq(#o.toasts, 1)
end)
test("pointing at a toast keeps it and says everything, also what the toast leaves out", function()
	local o, ns = setup()
	o.found(group("Ann"))
	local toast = o.toasts[1]
	eq({ toast.duration, toast.Tip.text }, { 7, "" })
	toast.scripts.OnEnter(toast)
	eq({ toast.isPaused, o.tip }, { true, { "Deadmines", "Ann", "needs healer \194\183 your level", ns.L.ALERT_CLICKS } })
	toast.scripts.OnLeave(toast)
	eq({ toast.isPaused, o.tip }, { false, nil })
end)
test("many matches in one toast only say how to see them", function()
	local o, ns = setup()
	o.found(group("Ann"), group("Bob"), group("Cy"), group("Di"))
	local toast = o.toasts[1]
	eq({ toast.Name.text, toast.Count.text, toast.Why.text, toast.Tip.text }, { "", "", "", ns.L.NEW_MATCHES_TIP })
	toast.scripts.OnEnter(toast)
	eq(o.tip, { "4 new matches", ns.L.ALERT_CLICKS })
	toast.scripts.OnClick(toast, "LeftButton")
	eq({ toast.hidden, o.tip }, { true, nil })
end)

test("an edited post that no longer fits cancels the pending alert and keeps its next chance", function()
	local o, ns, game = setup()
	say(ns, posted("Ann Oak"))
	say(ns, posted("Ann Oak", 7, { wants = { tank = true, healer = false } }))
	game.wait(1)
	eq({ #o.toasts, o.sounds }, { 0, 0 })
	say(ns, posted("Ann Oak"))
	game.wait(1)
	eq({ #o.toasts, o.sounds }, { 1, 1 })
end)

test("turning chat reading off discards alerts that are still gathering", function()
	local o, ns, game = setup()
	say(ns, posted("Ann Oak"))
	ns.SetAccount("readChat", false)
	ns.Board.ClearChat()
	ns.Fire("SETTING_CHANGED", "readChat")
	game.wait(1)
	eq({ #o.toasts, o.sounds }, { 0, 0 })
end)

test("a delayed listing toast disappears with the listing", function()
	local o, ns = setup({ busy = true })
	o.found(group("Ann"))
	ns.Board.RemoveListing(1)
	eq(o.later(), false)
end)

test("a delayed chat toast cannot outlive the post or a change of filters", function()
	local o, ns, game = setup({ busy = true })
	say(ns, posted("Ann Oak"))
	game.wait(1)
	ns.Character("filters").friendsOnly = true
	eq(o.later(), false)
	ns.Character("filters").friendsOnly = nil
	say(ns, posted("Ann Oak", 7, { wants = { healer = false } }))
	eq(o.later(), false)
end)

test("a fresh search cancels a pending update to the same party under an old answer", function()
	local o, ns, game = setup()
	local wrong = group("Ann", 7, { tank = true, healer = false })
	o.found(wrong)
	ns.Fire("LISTING_UPDATED", group("Ann"))
	o.found(wrong)
	game.wait(1)
	eq(#o.toasts, 0)
end)

test("a raid pick never makes a full five-player activity alert", function()
	local o = setup({ members = 5, picks = { [2] = { [7] = true }, [114] = { [30] = true } } })
	o.found(group("Ann"), group("Bob", 30))
	eq(#o.toasts, 1)
	eq(o.toasts[1].Title.text, "Molten Core")
end)

test("a full activity on a multi-activity row does not use up the smaller pick's alert", function()
	local o = setup({ members = 5, picks = { [2] = { [7] = true }, [114] = { [30] = true } } })
	local ann = group("Ann")
	ann.activities = { 7, 30 }
	o.found(ann)
	eq(o.toasts[1].Title.text, "Molten Core")
	o.members = 4
	o.found(group("Ann"))
	eq(#o.toasts, 2)
end)

test("a queued summary cannot announce a search that was cleared", function()
	local o, ns = setup({ busy = true })
	o.found(group("Ann"), group("Bob"), group("Cy"), group("Di"))
	ns.Board.ClearListings()
	eq(o.later(), false)
end)

test("a queued group that still fits keeps its alert after a member update", function()
	local o, ns = setup({ busy = true })
	o.found(group("Ann"))
	local entry = group("Ann")
	entry.numMembers = 4
	ns.Board.UpdateListing(entry)
	assert(o.later() ~= false)
end)

test("a large search checks each match once before queueing a summary", function()
	local o, ns = setup()
	local check, calls = ns.Board.Matches, 0
	ns.Board.Matches = function(...) calls = calls + 1 return check(...) end
	o.found(group("Ann"), group("Bob"), group("Cy"), group("Di"))
	eq({ calls, #o.toasts }, { 4, 1 })
end)

test("a rejected alert is silent and eligible on the next search", function()
	local o = setup({ reject = true, flash = true })
	o.found(group("Ann"))
	eq({ #o.toasts, o.sounds, o.flashes }, { 0, 0, 0 })
	o.reject = false
	o.found(group("Ann"))
	eq({ #o.toasts, o.sounds, o.flashes }, { 1, 1, 1 })
end)

test("a stale alert that never appeared does not silence a later match", function()
	local o, ns = setup({ busy = true })
	o.found(group("Ann"))
	ns.Board.ClearListings()
	eq(o.later(), false)
	o.busy = false
	o.found(group("Ann"))
	eq(#o.toasts, 1)
end)

test("a repost keeps the toast that waits, and the toast says the newer words", function()
	local o, ns, game = setup({ busy = true })
	say(ns, posted("Ann Oak"))
	game.wait(1)
	say(ns, posted("Ann Oak", 7, { at = 1001 }))
	assert(o.later() ~= false)
end)

test("the same party under another number keeps the toast that waits", function()
	local o = setup({ busy = true })
	o.found(group("Ann"))
	local first, again = o.later, group("Ann")
	again.resultID = 99
	o.found(again)
	assert(first() ~= false)
end)

test("a refused waiting toast lets the next one come", function()
	local o, ns, game = setup({ busy = true })
	o.found(group("Ann"))
	ns.Board.RemoveListing(1)
	eq(o.later(), false)
	game.wait(0)
	eq(o.asked, 1)
end)

test("a failed search keeps the alerts that wait for the end of a fight", function()
	local o, ns, game = setup({ combat = true })
	o.found(group("Ann", 7, { tank = true, healer = false, dps = false }))
	ns.Board.UpdateListing(group("Ann")) ns.Fire("LISTING_UPDATED", group("Ann"))
	game.wait(1)
	ns.Fire("SEARCH_LOST")
	o.combat = false
	game.fire("PLAYER_REGEN_ENABLED")
	game.wait(1)
	eq(#o.toasts, 1)
end)

test("a group that began to fit while mine was full is announced when someone leaves", function()
	local o, ns, game = setup({ members = 5 })
	o.found(group("Ann", 7, { tank = true, healer = false, dps = false }))
	ns.Board.UpdateListing(group("Ann")) ns.Fire("LISTING_UPDATED", group("Ann"))
	game.fire("GROUP_ROSTER_UPDATE")
	game.wait(1)
	eq(#o.toasts, 0)
	o.members = 4
	game.fire("GROUP_ROSTER_UPDATE")
	game.wait(1)
	eq(#o.toasts, 1)
end)

test("a group that began to fit while I was in an instance is announced outside", function()
	local o, ns, game = setup({ instance = true })
	o.found(group("Ann", 7, { tank = true, healer = false, dps = false }))
	ns.Board.UpdateListing(group("Ann")) ns.Fire("LISTING_UPDATED", group("Ann"))
	game.wait(1)
	eq(#o.toasts, 0)
	o.instance = false
	game.fire("PLAYER_ENTERING_WORLD")
	game.wait(1)
	eq(#o.toasts, 1)
end)

test("a picked raid alerts although the game does not say which role is open", function()
	local function raid(name, more)
		local entry = group(name, 30)
		entry.wants, entry.numMembers, entry.maxMembers = nil, 20, 40
		for key, value in pairs(more or {}) do entry[key] = value end
		return entry
	end
	local picks = { [114] = { [30] = true } }
	local o, ns, game = setup({ picks = picks })
	o.found(raid("Ann"))
	eq({ #o.toasts, o.toasts[1].Title.text }, { 1, "Molten Core" })
	assert(o.toasts[1].Why.text ~= "")
	say(ns, posted("Cy Elm", 30, { wants = false }))
	game.wait(1)
	eq(#o.toasts, 2)
	o = setup({ picks = picks })
	o.found(raid("Ann", { wants = { tank = false, healer = false, dps = false } })) -- full
	eq(#o.toasts, 0)
	o = setup({ picks = picks, members = 3, leader = true })
	o.found(raid("Ann"))
	eq(#o.toasts, 0)
end)
