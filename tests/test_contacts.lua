--[[
	Addon: Callboard
	File: tests/test_contacts.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Tests for Chat/Contacts.lua and Chat/Messages.lua.
]]

local function setup(options)
	local o = options or {}
	o.sent, o.invited, o.party = {}, {}, o.party or {}
	local ns, game = load_addon({ "Core", "Text", "Data", "People", "Access", "Gear", "Board", "Phrases", "Messages", "Contacts" }, {
		CallboardDB = o.account or { askMessage = "Hi! {level} {class}, {role}. Room for {activity}?", inviteMessage = "Hi! Want to join {activity}?" }, CallboardCharDB = { contacts = o.contacts, category = 2, picks = { [2] = { [8] = true } } },
		C_ChatInfo = { InChatMessagingLockdown = function() return o.lockdown or false end,
			SendChatMessage = function(text, kind, _, name) o.sent[#o.sent + 1] = { text, kind, name } end },
		C_PartyInfo = { InviteUnit = function(name) o.invited[#o.invited + 1] = name end, IsPartyFull = function() return o.full or false end },
		IsInGroup = function() return o.grouped or false end, IsInRaid = function() return false end,
		UnitIsGroupLeader = function() return o.leader or false end, UnitIsGroupAssistant = function() return o.assistant or false end,
		GetNumGroupMembers = function() return #o.party + 1 end, UnitName = function(unit) return (o.party[tonumber(unit:match("%d+"))] or ""):match("^(%S+) (%S+)$") end,
		Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = " " } }, INVITE = "Invite",
		UnitClass = function() return "Priest", "PRIEST" end, LOCALIZED_CLASS_NAMES_MALE = { MAGE = "Mage" }, UnitLevel = function() return 58 end,
		ERR_DECLINE_GROUP_S = o.declines or "%s declines your group invitation.", ERR_ALREADY_IN_GROUP_S = "%s is already in a group.",
		ERR_BAD_PLAYER_NAME_S = "Cannot find player '%s'.",
		ERR_CHAT_PLAYER_NOT_FOUND_S = o.notFound or "No player named '%s' is currently playing.",
	})
	ns.Activities = { Info = function(id) return ({ [7] = { name = "Deadmines" }, [8] = { name = "Scholomance" } })[id] end }
	ns.Context = { Roles = function() return o.roles or { tank = true, healer = true, dps = false } end, Picks = function() return { [8] = true } end, Needs = function() return o.needs end, OpenSpots = function() return o.open end }
	ns.Rows = { Age = function(s) return s .. "s" end }
	return ns.Contacts, game, o, ns, ns.Messages
end
local GROUP = { kind = "group", name = "Ann Oak", activities = { 7, 8 }, wants = { tank = false, healer = true, dps = false } }
local PLAYER = { kind = "player", name = "Bob Elm", activities = { 7 } }
local function state(contacts, game, name) return (contacts.State(name, game.time())) end

test("a message fills its words and drops unknown ones with their comma", function()
	local _, _, _, _, m = setup()
	local text = "Hi! {level} {class}, {role}. Room for {activity}?"
	eq(m.Fill(text, { level = 58, class = "Priest", activity = "Scholomance" }), "Hi! 58 Priest. Room for Scholomance?")
	eq(m.Fill(text, { level = 58, class = "Priest", role = "healer", activity = "100% Fun" }), "Hi! 58 Priest, healer. Room for 100% Fun?")
	eq(m.Fill("{level} hi {nonsense}", {}), "hi")
	eq(m.Fill("你好，{level}级，{role}，还有位置吗？", { level = 20 }), "你好，20级，还有位置吗？")
	eq(m.Fill("去{activity}、{role}；{class}", { activity = "A", class = "B" }), "去A；B")
end)
test("a long message is cut between letters", function()
	local _, _, _, _, m = setup()
	eq(#m.Cut(("\195\169"):rep(200), 255), 254)
	eq(m.Cut("short", 255), "short")
	eq(#m.Cut(("a"):rep(300), 255), 255)
end)
test("asking whispers the leader once, names the picked place and the role they need", function()
	local c, game, o = setup()
	eq(c.Ask(GROUP), true)
	eq(o.sent, { { "Hi! 58 Priest, healer. Room for Scholomance?", "WHISPER", "Ann Oak" } })
	eq(state(c, game, "Ann Oak"), "asked")
end)
test("ask sends once and is refused for 2 seconds, for anyone", function()
	local c, game, o = setup()
	c.Ask(GROUP)
	eq(c.Invite(PLAYER), false)
	game.wait(1.9) eq(c.Invite(PLAYER), false)
	game.wait(0.2) eq(c.Invite(PLAYER), true)
	eq({ #o.sent, #o.invited }, { 1, 1 })
end)
test("asking an asked person needs a second click within 4 seconds", function()
	local c, game, o = setup()
	c.Ask(GROUP) game.wait(3)
	eq({ c.Ask(GROUP), c.Action(GROUP, game.time()).text }, { false, "Ask again?" })
	game.wait(4.1) eq({ c.Ask(GROUP), #o.sent }, { false, 1 })
	game.wait(1) eq({ c.Ask(GROUP), #o.sent }, { true, 2 })
end)
test("a failed send leaves no state", function()
	local c, game, o = setup({ lockdown = true })
	eq({ c.Ask(GROUP), state(c, game, "Ann Oak"), #o.sent }, { false, nil, 0 })
	c = setup({ account = { askMessage = "{nothing}" } })
	eq(c.Ask(GROUP), false)
end)
test("a group without a leader name cannot be asked", function()
	local c, game = setup()
	local nameless = { kind = "group", activities = { 7 } }
	eq({ c.Ask(nameless), c.Action(nameless, game.time()).enabled }, { false, false })
end)
test("a reply and an invite from someone asked are noticed", function()
	local c, game = setup()
	c.Ask(GROUP)
	game.fire("CHAT_MSG_WHISPER", "sure", "Ann Oak") eq(state(c, game, "Ann Oak"), "replied")
	game.fire("PARTY_INVITE_REQUEST", "Ann Oak") eq(state(c, game, "Ann Oak"), "invitedyou")
	game.fire("CHAT_MSG_WHISPER", "come", "Ann Oak") eq(state(c, game, "Ann Oak"), "invitedyou")
end)
test("a reply or invite from someone never asked is ignored", function()
	local c, game = setup()
	game.fire("CHAT_MSG_WHISPER", "hi", "Ann Oak") game.fire("PARTY_INVITE_REQUEST", "Ann Oak")
	eq(state(c, game, "Ann Oak"), nil)
end)
test("a secret whisper is ignored", function()
	local c, game = setup()
	c.Ask(GROUP)
	game.fire("CHAT_MSG_WHISPER", SECRET, SECRET) game.fire("CHAT_MSG_SYSTEM", SECRET)
	eq(state(c, game, "Ann Oak"), "asked")
end)
test("the game's answers to an invite are noticed", function()
	for text, expected in pairs({ ["Bob Elm declines your group invitation."] = "declined", ["Bob Elm is already in a group."] = "ingroup",
		["No player named 'Bob Elm' is currently playing."] = "offline", ["Cannot find player 'Bob Elm'."] = "offline", ["|Hplayer:Bob Elm|h[Bob Elm]|h is already in a group."] = "ingroup",
		["Cy Ash declines your group invitation."] = "invitesent" }) do
		local c, game = setup()
		c.Invite(PLAYER)
		game.fire("CHAT_MSG_SYSTEM", text)
		eq(state(c, game, "Bob Elm"), expected)
	end
end)
test("system patterns work in other languages", function()
	local c, game = setup({ notFound = "\208\159\208\181\209\128\209\129\208\190\208\189\208\176\208\182 \"%s\" (?) \208\189\208\181\209\130." })
	c.Ask(GROUP)
	game.fire("CHAT_MSG_SYSTEM", "\208\159\208\181\209\128\209\129\208\190\208\189\208\176\208\182 \"Ann Oak\" (?) \208\189\208\181\209\130.")
	eq(state(c, game, "Ann Oak"), "offline")
end)
test("an invited player who joins is noticed, an asked one is not", function()
	local c, game, o = setup()
	c.Invite(PLAYER) game.wait(3) c.Ask(GROUP)
	o.grouped, o.party = true, { "Bob Elm", "Ann Oak" }
	game.fire("GROUP_ROSTER_UPDATE")
	eq({ state(c, game, "Bob Elm"), state(c, game, "Ann Oak") }, { "joined", "asked" })
end)
test("a member may not invite, an assistant may", function()
	local c, game, o = setup({ grouped = true })
	eq({ c.Invite(PLAYER), c.Action(PLAYER, game.time()).enabled }, { false, false })
	o.assistant = true
	eq({ c.Action(PLAYER, game.time()).enabled, c.Invite(PLAYER) }, { true, true })
end)
test("the invite whisper is off until switched on", function()
	local c, _, o = setup()
	c.Invite(PLAYER) eq(#o.sent, 0)
	c, _, o = setup({ account = { inviteWhisper = true, inviteMessage = "Hi! Want to join {activity}?" } })
	c.Invite(PLAYER) eq(o.sent, { { "Hi! Want to join Scholomance?", "WHISPER", "Bob Elm" } })
end)
test("a state is gone after 7200 seconds, and is pruned at login", function()
	local c, game, _, ns = setup()
	c.Ask(GROUP)
	eq({ c.State("Ann Oak", game.time() + 7199) }, { "asked", 7199 })
	eq(c.State("Ann Oak", game.time() + 7200), nil)
	local now = game.time()
	c, game, _, ns = setup({ contacts = { Old = { state = "asked", at = now - 7200 }, New = { state = "asked", at = now }, Broken = 5 } })
	game.fire("PLAYER_LOGIN")
	eq(ns.Character("contacts"), { New = { state = "asked", at = now } })
end)
test("the button says what happened and how long ago", function()
	local c, game = setup()
	eq({ c.Action(GROUP, game.time()).text, c.Action(PLAYER, game.time()).text }, { "Ask", "Invite" })
	c.Ask(GROUP)
	eq(c.Action(GROUP, game.time() + 60).text, "Asked 60s")
	game.fire("CHAT_MSG_WHISPER", "sure", "Ann Oak")
	eq(c.Action(GROUP, game.time()).text, "Replied")
end)
test("own words are whispered as typed, cut to size, and set no state", function()
	local c, game, o = setup()
	eq({ c.Whisper("Ann Oak", "hello there"), c.Whisper("Ann Oak", "  ") }, { true, false })
	eq({ o.sent[1][1], #o.sent, state(c, game, "Ann Oak") }, { "hello there", 1 })
end)
test("a hidden player leaves the board", function()
	local c, _, _, ns = setup()
	local told = false
	ns.On("BOARD_CHANGED", function() told = true end)
	c.Hide("Ann Oak")
	eq({ ns.Account("hiddenPlayers"), told }, { { ["Ann Oak"] = true }, true })
end)
test("a message can be tried out before it is saved", function()
	local _, _, _, _, m = setup()
	eq({ m.Preview("group", "{class} for {activity}?") }, { "Priest for Scholomance?", 23 })
	local text, length = m.Preview("player", ("a"):rep(300))
	eq({ #text, length }, { 255, 300 })
end)
test("a click too soon for someone else says so, a double click does not", function()
	local c, game = setup()
	c.Ask(GROUP) c.Ask(GROUP)
	eq(game.complaint, nil)
	c.Invite(PLAYER)
	eq(game.complaint, "Wait a moment before you ask or invite someone else.")
end)
test("a fresh invite from the group is answered in the game's popup, not with another whisper", function()
	local c, game = setup()
	c.Ask(GROUP) game.fire("PARTY_INVITE_REQUEST", "Ann Oak")
	local action = c.Action(GROUP, game.time())
	eq({ action.enabled, action.problem }, { false, "Accept the invite in the game's own window." })
	game.wait(60)
	eq(c.Action(GROUP, game.time()).enabled, true)
	game.fire("PARTY_INVITE_REQUEST", "Ann Oak") -- they try again
	eq(c.Action(GROUP, game.time()).enabled, false)
end)
test("after a reply the button is for answering", function()
	local c, game = setup()
	c.Ask(GROUP) eq(c.Action(GROUP, game.time()).answers, false)
	game.fire("CHAT_MSG_WHISPER", "sure", "Ann Oak")
	eq({ c.Action(GROUP, game.time()).answers, c.Action(GROUP, game.time()).enabled }, { true, true })
end)
test("the message for chat asks for who is missing, or offers the player", function()
	local _, _, o, ns, m = setup()
	local base = { picks = { [8] = true, [7] = true }, level = 58, roles = { healer = true } }
	eq(m.Advert(base), "LFG Deadmines/Scholomance, 58 Priest healer")
	base.leading, base.needs = true, { tank = true, healer = false, dps = true }
	o.party = { "Ann Oak", "Bob Elm" } ns.Activities.Info = function(id) return { name = id == 7 and "Deadmines" or "Scholomance", maxMembers = 5, minLevel = id } end
	eq(m.Advert(base), "LF2M Deadmines/Scholomance, need tank/dps")
	base.needs = nil o.party = { "a a", "b b", "c c", "d d" }
	eq(m.Advert(base), "LFM Deadmines/Scholomance")
	eq(m.Advert({ picks = {}, level = 58, roles = {} }), "LFG 58 Priest")
end)
test("posting goes to the channel once, then waits half a minute", function()
	local c, game, o = setup()
	eq({ c.CanPost(), c.Post(4, " LFM | now "), c.CanPost(), c.Post(4, "again") }, { true, true, false, false })
	eq(o.sent, { { "LFM  now", "CHANNEL", 4 } })
	game.wait(30) eq(c.CanPost(), true)
	o.lockdown = true eq(c.CanPost(), false)
end)
test("someone in my group is not invited again", function()
	local c, game, _, ns = setup()
	ns.People.InGroup = function() return true end
	local action = c.Action(PLAYER, game.time())
	eq({ action.text, action.enabled, action.problem }, { "In your group", false, "Already in your group." })
end)
local function presets(options)
	options = options or {} options.account = options.account or {}
	local c, game, o, ns, m = setup(options)
	ns.Phrases = {
		ask = { any = { "any {level} {class}", "any {role}" }, role = { "role {role}" }, last = { "last {role}" }, raid = { "raid {activity}" }, chat = { "chat" }, key = { "key {activity}" }, known = { "known" }, again = { "again" } },
		invite = { any = { "any {activity}", "any {class}" }, role = { "role {role}" }, last = { "last" }, chat = { "chat" }, known = { "known" }, wrote = { "wrote" } },
		quickGroup = { "omw" }, quickPlayer = { "full now, sorry" },
	}
	return c, game, o, ns, m
end
local function choices(m, entry)
	local texts = m.Choices(entry, 99)
	table.sort(texts)
	return texts
end
local function with(entry, fields)
	local copy = {} for k, v in pairs(entry) do copy[k] = v end for k, v in pairs(fields) do copy[k] = v end
	return copy
end
test("only lines that are true for the group are offered", function()
	local _, _, o, ns, m = presets()
	eq(choices(m, { kind = "group", name = "Ann Oak", activities = { 8 } }), { "any 58 Priest", "any tank/healer" })
	eq(choices(m, GROUP), { "any 58 Priest", "any healer", "role healer" })
	eq(choices(m, with(GROUP, { numMembers = 4, maxMembers = 5 })), { "any 58 Priest", "any healer", "last healer", "role healer" })
	eq(choices(m, with(GROUP, { wants = { tank = false, healer = false, dps = true }, numMembers = 4, maxMembers = 5 })), { "any 58 Priest", "any tank/healer" })
	eq(choices(m, { kind = "group", name = "Ann Oak", activities = { 8 }, maxMembers = 40, chatText = "LFM" }), { "any 58 Priest", "any tank/healer", "chat", "raid Scholomance" })
	ns.Account("people")["Ann Oak"] = { groups = 1, at = 1 } o.roles = {}
	eq(choices(m, { kind = "group", name = "Ann Oak", activities = {} }), { "any 58 Priest", "known" })
end)
test("whoever carries the key says so first", function()
	local _, _, _, ns, m = presets()
	ns.Access.HasKey = function(id) return id == 8 end
	eq({ choices(m, GROUP), choices(m, with(GROUP, { activities = { 7 } })) }, { { "key Scholomance" }, { "any 58 Priest", "any healer", "role healer" } })
end)
test("asking the same leader again uses the words for that", function()
	local c, game, _, _, m = presets()
	c.Ask(GROUP) game.wait(3)
	eq(choices(m, GROUP), { "again" })
end)
test("invites speak of the player's class and role and of my own pick", function()
	local _, _, o, _, m = presets({ needs = { tank = true, healer = false, dps = false }, open = 1 })
	eq(choices(m, with(PLAYER, { class = "MAGE", roles = { tank = true, dps = true } })), { "any Mage", "any Scholomance", "last", "role tank" })
	eq(choices(m, with(PLAYER, { roles = { healer = true } })), { "any Scholomance" })
	eq(choices(m, with(PLAYER, { source = "recent" })), { "known" })
	o.open, o.needs = 3, nil
	eq(choices(m, with(PLAYER, { whisper = "inv?", chatText = "lfg" })), { "wrote" })
	eq(choices(m, with(PLAYER, { chatText = "lfg" })), { "any Scholomance", "chat" })
end)
test("what the tooltip shows is what is sent, and the next one differs", function()
	local c, game, o, _, m = presets()
	local seen = {}
	for i = 1, 3 do
		local group = with(GROUP, { name = "Ann " .. i })
		local text = m.Message(group)
		eq(m.Message(group), text)
		c.Ask(group) game.wait(3)
		eq(o.sent[i][1], text)
		seen[text] = true
	end
	eq(seen, { ["any 58 Priest"] = true, ["any healer"] = true, ["role healer"] = true })
	eq(#m.Message(with(GROUP, { name = "Ann 4" })) > 0, true) -- all used: they start over
end)
test("a line that stops being true is replaced before it is sent", function()
	local _, _, _, ns, m = presets()
	ns.Phrases.ask.any = {}
	eq(m.Message(GROUP), "role healer")
	ns.Phrases.ask.any = { "still true" }
	eq(m.Message(with(GROUP, { wants = { tank = false, healer = false, dps = true } })), "still true")
end)
test("a line chosen from the menu is sent at once, also a second time", function()
	local c, game, o = presets()
	c.Ask(GROUP, "my pick") game.wait(3) c.Ask(GROUP, "other pick")
	eq({ o.sent[1][1], o.sent[2][1], state(c, game, "Ann Oak") }, { "my pick", "other pick", "asked" })
end)
test("the player's own message is used instead of the prepared ones", function()
	local _, _, _, _, m = presets({ account = { askMessage = "mine {class}" } })
	eq(m.Message(GROUP), "mine Priest")
end)
test("every prepared line fits, names only known words and leaves none open", function()
	local _, _, _, ns, m = setup()
	local facts, seen = { level = 58, class = "Priest", role = "tank/healer", activity = "Stratholme (Service Gate)" }, {}
	local function check(line)
		eq({ line, seen[line] }, { line, nil }) seen[line] = true
		for word in line:gmatch("{(.-)}") do assert(facts[word], line) end
		local text = m.Fill(line, facts)
		assert(#text > 0 and #text <= 255 and not text:find("[|{}\226]") and not line:find("%f[%w][Aa]n? {level}"), line)
	end
	for _, kind in ipairs({ "ask", "invite" }) do for _, lines in pairs(ns.Phrases[kind]) do assert(#lines >= 8) for _, line in ipairs(lines) do check(line) end end end
	for _, kind in ipairs({ "quickGroup", "quickPlayer" }) do for _, line in ipairs(ns.Phrases[kind]) do assert(not line:find("{"), line) check(line) end end
end)
test("a post names no free places when the picks differ in size, and its needs without any pick", function()
	local _, _, _, ns, m = setup()
	ns.Activities.Info = function(id) return { name = id == 7 and "Molten Core" or "Zul'Gurub", maxMembers = id == 7 and 40 or 20 } end
	local context = { picks = { [7] = true, [8] = true }, leading = true, needs = { healer = true }, level = 58 }
	eq(m.Advert(context), "LFM Molten Core/Zul'Gurub, need healer")
	context.picks = {}
	eq(m.Advert(context), "LFM need healer")
end)
test("inviting into a full party leaves it to the game's question", function()
	local c, game, o = setup({ grouped = true, leader = true, full = true, account = { inviteWhisper = true } })
	c.Invite(PLAYER, true)
	eq({ o.invited, #o.sent, state(c, game, "Bob Elm") or "none" }, { { "Bob Elm" }, 0, "none" })
end)
test("a whisper or post the game does not take now says so", function()
	local c, game = setup({ lockdown = true })
	eq({ c.Whisper("Ann Oak", "hi"), game.complaint }, { false, "The game blocks addon messages right now. Try again after the fight." })
	game.complaint = nil
	eq({ c.Post(4, "LFM"), game.complaint ~= nil }, { false, true })
end)
test("words about a post are only used when it said the same", function()
	local _, _, _, _, m = presets()
	eq(choices(m, with(PLAYER, { chatText = "LFM", chatKind = "group" })), { "any Scholomance" })
	eq(choices(m, with(GROUP, { chatText = "lfg", chatKind = "player" })), { "any 58 Priest", "any healer", "role healer" })
	eq(choices(m, with(PLAYER, { chatText = "lfg", chatKind = "player" })), { "any Scholomance", "chat" })
end)
test("the line chosen from the menu rests, not the one that was only shown", function()
	local c, _, _, ns, m = presets()
	ns.Phrases.ask = { any = { "one", "two" }, role = {}, last = {}, chat = {}, known = {}, again = {} }
	local shown = m.Message(GROUP)
	local other = shown == "one" and "two" or "one"
	local texts, lines = m.Choices(GROUP, 9)
	c.Ask(GROUP, other, lines[texts[1] == other and 1 or 2])
	eq(m.Message(with(GROUP, { name = "Cy Ash" })), shown)
end)
test("a message names the place the row names, when it is a pick", function()
	local c, _, o, ns = setup()
	ns.Context.Picks = function() return { [7] = true, [8] = true } end
	c.Ask({ kind = "group", name = "Ann Oak", activities = { 7, 8 }, wants = { healer = true }, rank = { first = 8 } })
	eq(o.sent[1][1], "Hi! 58 Priest, healer. Room for Scholomance?")
end)
test("my own words for an invite call an unknown place our group, those for asking your group", function()
	local _, _, _, ns, m = setup()
	ns.Context.Picks = function() return {} end
	ns.SetAccount("inviteMessage", "Join {activity}?") ns.SetAccount("askMessage", "Room in {activity}?")
	eq({ m.Message({ kind = "player", name = "Bob Elm", activities = {} }), m.Message({ kind = "group", name = "Ann Oak", activities = {} }) },
		{ "Join our group?", "Room in your group?" })
end)
test("an invited player whose name loads late has joined", function()
	local c, game, o = setup()
	c.Invite(PLAYER)
	game.UNKNOWNOBJECT = "Unknown"
	local isLate, real = true, game.UnitName
	game.UnitName = function(unit) if unit == "party1" and isLate then return "Unknown" end return real(unit) end
	o.grouped, o.party = true, { "Bob Elm" }
	game.fire("GROUP_ROSTER_UPDATE") isLate = false
	game.fire("UNIT_NAME_UPDATE", "nameplate1") eq(state(c, game, "Bob Elm"), "invitesent")
	game.fire("UNIT_NAME_UPDATE", "party1") eq(state(c, game, "Bob Elm"), "joined")
end)
test("an answer stands out on the button until its writer is in the group", function()
	local c, game, o, ns = setup()
	eq(c.Action({ kind = "group", name = "Bob Elm" }, game.time()).isNews, false)
	c.Ask({ kind = "group", name = "Bob Elm", activities = {} }, "hi")
	game.fire("CHAT_MSG_WHISPER", "sure", "Bob Elm")
	eq(c.Action({ kind = "group", name = "Bob Elm" }, game.time()).isNews, true)
end)

test("a system link can display a first name and still identify exactly one invite", function()
	local c, game = setup()
	c.Invite(PLAYER)
	game.wait(3)
	c.Invite({ name = "Bob Oak", kind = "player", activities = {} })
	game.fire("CHAT_MSG_SYSTEM", "|cnHIGHLIGHT_FONT_COLOR:|Hplayer:Bob Elm:7:WHISPER|h[Bob]|h|r declines your group invitation.")
	eq({ state(c, game, "Bob Elm"), state(c, game, "Bob Oak") }, { "declined", "invitesent" })
end)

test("never apply a different player's linked answer to the visible name", function()
	local c, game = setup()
	c.Invite(PLAYER)
	game.fire("CHAT_MSG_SYSTEM", "|Hplayer:Bob Oak|h[Bob Elm]|h is already in a group.")
	eq(state(c, game, "Bob Elm"), "invitesent")
end)

test("a cancelled invite restores the reply and its original time, including after a repeat", function()
	local c, game = setup()
	c.Ask(GROUP)
	game.fire("CHAT_MSG_WHISPER", "yes", "Ann Oak")
	game.wait(8)
	game.fire("PARTY_INVITE_REQUEST", "Ann Oak")
	game.fire("PARTY_INVITE_REQUEST", "Ann Oak")
	game.wait(2)
	game.fire("PARTY_INVITE_CANCEL")
	eq({ c.State("Ann Oak", game.time()) }, { "replied", 10 })
	eq(c.Action(GROUP, game.time()).answers, true)
end)

test("an invite that times out releases the old action without a new chat event", function()
	local c, game = setup()
	c.Ask(GROUP)
	game.fire("PARTY_INVITE_REQUEST", "Ann Oak")
	game.wait(30)
	game.fire("PARTY_INVITE_REQUEST", "Ann Oak")
	game.wait(31)
	eq(state(c, game, "Ann Oak"), "invitedyou")
	game.wait(29)
	eq({ c.State("Ann Oak", game.time()) }, { "asked", 90 })
end)

test("accepting an incoming invite wins over a later cancel notification", function()
	local c, game, o = setup()
	c.Ask(GROUP)
	game.fire("PARTY_INVITE_REQUEST", "Ann Oak")
	o.grouped, o.party = true, { "Ann Oak" }
	game.fire("GROUP_ROSTER_UPDATE")
	game.fire("PARTY_INVITE_CANCEL")
	eq(state(c, game, "Ann Oak"), "joined")
end)

test("a pending invite from another player releases the old popup and ignores strangers", function()
	local c, game = setup()
	c.Ask(GROUP)
	game.fire("PARTY_INVITE_REQUEST", "Ann Oak")
	game.fire("PARTY_INVITE_REQUEST", "Ann Ash")
	eq({ state(c, game, "Ann Oak"), state(c, game, "Ann Ash") }, { "asked" })
end)

test("a row menu left open across a join cannot invite or ask a groupmate again", function()
	local c, game, o = setup({ grouped = true, leader = true, party = { "Ann Oak", "Bob Elm" } })
	game.fire("GROUP_ROSTER_UPDATE")
	eq({ c.Invite(PLAYER, true), c.Ask(GROUP, "Room?"), #o.invited, #o.sent }, { false, false, 0, 0 })
	eq(c.Whisper("Bob Elm", "Hi"), true)
end)

test("a blocked ask never marks the contact or consumes the next click", function()
	local c, game, o = setup()
	local send = game.C_ChatInfo.SendChatMessage
	game.C_ChatInfo.SendChatMessage = function() game.fire("ADDON_ACTION_BLOCKED", "Callboard", "C_ChatInfo.SendChatMessage()") end
	eq({ c.Ask(GROUP), state(c, game, "Ann Oak") }, { false })
	game.C_ChatInfo.SendChatMessage = send
	eq({ c.Ask(GROUP), #o.sent }, { true, 1 })
end)

test("a forbidden invite never sends its extra whisper", function()
	local c, game, o = setup({ account = { inviteWhisper = true, inviteMessage = "Hi" } })
	game.C_PartyInfo.InviteUnit = function() game.fire("ADDON_ACTION_FORBIDDEN", "Callboard", "InviteUnit()") end
	eq({ c.Invite(PLAYER), #o.sent, state(c, game, "Bob Elm") }, { false, 0 })
end)

test("a block during a post leaves the cooldown free and unrelated blocks do not", function()
	local c, game = setup()
	local addon = "Callboard"
	game.C_ChatInfo.SendChatMessage = function() game.fire("ADDON_ACTION_BLOCKED", addon, "SendChatMessage()") end
	eq({ c.Post(3, "test"), c.PostWait() }, { false, 0 })
	addon = "Another"
	eq({ c.Post(3, "test"), c.PostWait() }, { true, 30 })
end)

test("a damaged contact cannot stop a row from drawing", function()
	local c, game = setup({ contacts = { ["Ann Oak"] = { at = 1700000999, state = "oldstate" } } })
	game.fire("PLAYER_LOGIN")
	eq(c.Action(GROUP, game.time()).text, "Ask")
end)

test("an unrelated system line does not visit every previous contact", function()
	local contacts = {}
	for i = 1, 200 do contacts["Ann " .. i] = { at = 1700000990, state = "asked" } end
	local _, game, _, ns = setup({ contacts = contacts })
	local reads, read = 0, ns.Character
	ns.Character = function(key) reads = reads + 1 return read(key) end
	game.fire("CHAT_MSG_SYSTEM", "You have joined the queue.")
	assert(reads <= 1, "looked up contacts " .. reads .. " times")
end)

test("a numbered format and the two surnames still select the right person", function()
	local c, game = setup({ notFound = "Offline (%1$s)!" })
	c.Ask(GROUP)
	game.fire("CHAT_MSG_SYSTEM", "Offline (Ann Ash)!")
	eq(state(c, game, "Ann Oak"), "asked")
	game.fire("CHAT_MSG_SYSTEM", "Offline (Ann Oak)!")
	eq(state(c, game, "Ann Oak"), "offline")
end)

test("a changed contact state needs its own confirmation", function()
	local c, game, o = setup()
	c.Ask(GROUP)
	game.wait(3)
	eq(c.Ask(GROUP), false)
	game.fire("CHAT_MSG_SYSTEM", "No player named 'Ann Oak' is currently playing.")
	eq({ c.Ask(GROUP), #o.sent }, { false, 1 })
end)

test("regional names never send to a first name alone and preserve the client's separator", function()
	local sent = {}
	local ns = load_addon({ "Core", "Text", "Data", "People", "Messages", "Contacts" }, {
		RegionalUniqueNamesEnabled = function() return true end,
		Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = "·" } },
		C_ChatInfo = { InChatMessagingLockdown = function() return false end,
			SendChatMessage = function(_, _, _, name) sent[#sent + 1] = name end },
	})
	local c = ns.Contacts
	eq({ c.Whisper("Ann", "hi"), c.Whisper("Ann·", "hi"), c.Whisper("Ann·Öak", "hi") }, { false, false, true })
	eq(sent, { "Ann·Öak" })
end)

test("accepting counts as joined also when the invite closes before the roster changes", function()
	local c, game, o = setup()
	c.Ask(GROUP)
	game.fire("PARTY_INVITE_REQUEST", "Ann Oak")
	game.fire("PARTY_INVITE_CANCEL")
	o.grouped, o.party = true, { "Ann Oak" }
	game.fire("GROUP_ROSTER_UPDATE")
	eq(state(c, game, "Ann Oak"), "joined")
end)

test("a block without the name of the function still counts", function()
	local c, game = setup()
	game.C_ChatInfo.SendChatMessage = function() game.fire("ADDON_ACTION_FORBIDDEN", "Callboard", "UNKNOWN()") end
	eq(c.Ask(GROUP), false)
	eq(state(c, game, "Ann Oak"), nil)
end)
