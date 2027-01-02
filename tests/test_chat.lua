--[[
	Addon: Callboard
	File: tests/test_chat.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Tests for Chat/ChatReader.lua.
]]

local PLACES = {
	{ 797, "Scholomance", "Scholomance", 58, 60 }, { 799, "Deadmines", "Deadmines", 17, 26 }, { 813, "Dire Maul (East)", "Dire Maul (East)", 54, 60 },
	{ 814, "Dire Maul (West)", "Dire Maul (West)", 56, 60 }, { 815, "Dire Maul (North)", "Dire Maul (North)", 56, 60 },
	{ 816, "Stratholme (Main Gate)", "Stratholme (Main Gate)", 58, 60 }, { 1603, "Stratholme (Service Gate)", "Stratholme (Service Gate)", 58, 60 },
	{ 829, "Scarlet Monastery - Library", "Scarlet Library", 33, 41 }, { 827, "Scarlet Monastery - Armory", "Scarlet Armory", 36, 44 }, { 828, "Scarlet Monastery - Cathedral", "Scarlet Cathedral", 38, 46 },
	{ 808, "Zul'Farrak", "Zul'Farrak", 44, 54 }, { 839, "Molten Core", "Molten Core", 60, 60, 40, 114 }, { 852, "Stratholme Road", "Stratholme Road", 1, 60, 0, 116 }, { 875, "The Barrens", "The Barrens", 8, 28, 0, 116 },
}
local function setup(options)
	local o = options or {}
	local infos, ids = {}, { [2] = {}, [114] = {}, [116] = {} }
	for _, p in ipairs(PLACES) do
		infos[p[1]] = { fullName = o.names and o.names[p[1]] or p[2], shortName = o.names and o.names[p[1]] or p[3], minLevelSuggestion = p[4], maxLevelSuggestion = p[5], maxNumPlayers = p[6] or 5 }
		table.insert(ids[p[7] or 2], p[1])
	end
	local ns, game = load_addon({ "Core", "Text", "Data", "Activities", "People", "Gear", "EnglishNames", "ChatReader" }, {
		CallboardDB = o.account,
		C_LFGList = {
			GetAvailableCategories = function() return { 2, 114, 116 } end, GetLfgCategoryInfo = function(id) return { name = "C" .. id } end,
			GetAvailableActivities = function(id) return ids[id] end, GetActivityInfoTable = function(id) return infos[id] end,
			GetActiveEntryInfo = function() return o.listed and { activityIDs = o.listed } end,
		},
		GetRealZoneText = function() return o.zone or "" end, UnitLevel = function() return o.level or 58 end, UnitName = function() return "Me", "Myself" end,
		IsInRaid = function() return false end, IsInGroup = function() return false end, GetNumGroupMembers = function() return 0 end,
		IsInInstance = function() return false, "none" end, UnitExists = function() return false end,
		GetPlayerInfoByGUID = function(guid) if guid == "G-1" then return "Priest", "PRIEST", "", "", 2, "", "", 57 end end,
		C_FriendList = { IsLegacyFriendSystemEnabled = function() return true end, IsFriend = function() return o.friend or false end },
		C_BattleNet = { GetGameAccountInfoByGUID = function() end }, IsGuildMember = function() return o.guild or false end,
		Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = " " } },
	})
	o.chats, o.whispers = {}, {}
	ns.Board = { AddChat = function(e) o.chats[#o.chats + 1] = e return not o.drops end, AddWhisper = function(e, alone) o.whispers[#o.whispers + 1] = { e, alone } end,
		ClearChat = function() o.cleared = true end }
	ns.Context = { IsLeading = function() return o.leading or false end }
	game.fire("PLAYER_LOGIN")
	return ns, game, o
end
local function names(ns, ids)
	local out = {}
	for i, id in ipairs(ids) do out[i] = ns.Activities.Info(id).name end
	return table.concat(out, ", ")
end
local function roles(list)
	local out = {}
	for _, role in ipairs({ "tank", "healer", "dps" }) do if list and list[role] then out[#out + 1] = role end end
	return table.concat(out, " ")
end

local MAUL = "Dire Maul (East), Dire Maul (North), Dire Maul (West)"
for _, case in ipairs({
	{ "LF1M tank Scholo", 58, "group", "Scholomance", "tank" },
	{ "LF priest for scholo", 58, "group", "Scholomance", "" },
	{ "need druid scholo", 58, "group", "Scholomance", "" },
	{ "priest LF scholo", 58, "player", "Scholomance", "" },
	{ "forming scholo group, need tank", 58, "group", "Scholomance", "tank" },
	{ "lfm strat need heals + 2 dps", 58, "group", "Stratholme (Main Gate), Stratholme (Service Gate)", "healer dps" },
	{ "58 priest healer LFG scholo", 58, "player", "Scholomance", "healer" },
	{ "LF2M DM", 19, "group", "Deadmines", "" },
	{ "LF2M DM", 58, "group", MAUL, "" },
	{ "|cffffffff|Hitem:1|h[Scholomance Key]|h|r LFM {star} healer", 58, "group", "Scholomance", "healer" },
	{ "LFM strat live, have tank, need healer", 58, "group", "Stratholme (Main Gate)", "healer" },
	{ "LFM SM lib/cath all roles", 38, "group", "Scarlet Library, Scarlet Cathedral", "tank healer dps" },
	{ "lf healer for zul'farrak then go", 46, "group", "Zul'Farrak", "healer" },
	{ "tank lf group for ZF", 46, "player", "Zul'Farrak", "tank" },
	{ "LFM DM E jump run, need tank", 60, "group", "Dire Maul (East)", "tank" },
	{ "LF 2dps scholo", 58, "group", "Scholomance", "dps" },
	{ "strat live 4/5 last dps", 58, "group", "Stratholme (Main Gate)", "dps" },
	{ "scholomanse lf1m tank, warlock here", 58, "group", "Scholomance", "tank" },
	{ "molten core tonight need healers", 60, "group", "Molten Core", "healer" },
	{ "LF25M MC tonight, healers", 60, "group", "Molten Core", "healer" },
	{ "Scholo LFM all but tank", 58, "group", "Scholomance", "healer dps" },
	{ "lfm zf everything except heals", 46, "group", "Zul'Farrak", "tank dps" },
	{ "any healers want to come scholo?", 58, "group", "Scholomance", "healer" },
	{ "60 mage free for strat or scholo", 60, "player", "Scholomance, Stratholme (Main Gate), Stratholme (Service Gate)", "dps" },
	{ "can i join a scholo group? 58 warlock", 58, "player", "Scholomance", "dps" },
	{ "LFM scholo need tank, lock summons up", 58, "group", "Scholomance", "tank" },
	{ "DMW lfm tank heals, lock mount run ty", 60, "group", "Dire Maul (West)", "tank healer" },
	{ "lfm scholo, lock and healer", 58, "group", "Scholomance", "healer dps" },
	{ "anyone up for scholo? i'm a healer", 58, "group", "Scholomance", "" },
	{ "im tank, lf healer scholo", 58, "group", "Scholomance", "healer" },
	{ "anyone for scholo?", 58, "group", "Scholomance", "" },
	{ "scholo lf dps mc attuned not required", 60, "group", "Scholomance", "dps" },
	{ "Strat live/ud back to back lf tank", 60, "group", "Stratholme (Main Gate), Stratholme (Service Gate)", "tank" },
	{ "Dire maul east/west librams LFM", 60, "group", "Dire Maul (East), Dire Maul (West)", "" },
	{ "SM Cath/Arms need 1 dps", 41, "group", "Scarlet Armory, Scarlet Cathedral", "dps" },
	{ "zf graveyard lf1m dps", 48, "group", "Zul'Farrak", "dps" },
	{ "4/5 scholo missing a tank", 58, "group", "Scholomance", "tank" },
	{ "scholo 2 spots left", 58, "group", "Scholomance", "" },
	{ "zf last spot, any dps", 48, "group", "Zul'Farrak", "dps" },
	{ "whos up for scholo", 58, "group", "Scholomance", "" },
	{ "who wants to run zf", 48, "group", "Zul'Farrak", "" },
	{ "would anyone like to join us for scholo", 58, "group", "Scholomance", "" },
	{ "2 dps for scholo", 58, "group", "Scholomance", "dps" },
	{ "need ppl for scholo", 58, "group", "Scholomance", "" },
	{ "scholo tonight, i can invite", 58, "group", "Scholomance", "" },
	{ "anyone who can heal scholo?", 58, "group", "Scholomance", "healer" },
	{ "LFM scholo no tank needed just heals", 58, "group", "Scholomance", "healer" },
	{ "LFM scholo healer ready, need tank", 58, "group", "Scholomance", "tank" },
	{ "can tank scholo if someone needs", 58, "player", "Scholomance", "tank" },
	{ "warrior willing to tank scholo", 58, "player", "Scholomance", "tank" },
	{ "tank available for scholo", 58, "player", "Scholomance", "tank" },
	{ "resto druid here for scholo", 58, "player", "Scholomance", "healer" },
	{ "any room for a rogue in scholo", 58, "player", "Scholomance", "dps" },
	{ "take me to scholo pls, mage", 58, "player", "Scholomance", "dps" },
	{ "would love to do scholo, i am a healer", 58, "player", "Scholomance", "healer" },
	{ "any groups for scholo? 58 rogue", 58, "player", "Scholomance", "dps" },
	{ "boomkin lf scholo, can off heal", 58, "player", "Scholomance", "healer dps" },
}) do
	test("chat: " .. case[1] .. " at " .. case[2], function()
		local ns = setup()
		local entry = ns.ChatReader.Parse(case[1], case[2])
		eq({ entry.kind, names(ns, entry.activities), roles(entry.kind == "group" and entry.wants or entry.roles) }, { case[3], case[4], case[5] })
	end)
end
for _, text in ipairs({
	"LFM need healer dm me", "LFG healer dm for invite", "wts strat key 5g", "anyone doing scholo?", "WTS scholo boost lfm 2 spots",
	"who can tell me where scholo is", "our tank can tank scholo half asleep", "no room in my bags after scholo", "need ppl like you in scholo", "the mage here is better than in scholo last week lol", "who wants my scholo loot",
	"thanks for the help with scholo", "ty all for help with scholo", "anything for scholo quests?", "is the scholo key free for all?",
	"<Iron Dawn> LFM for molten core raiders", "LF enchanter", "lfm", "", "|||",
}) do
	test("chat: nothing in " .. text, function() eq(setup().ChatReader.Parse(text, 58), nil) end)
end
test("a group post tells how many are in it", function()
	local ns = setup()
	eq({ ns.ChatReader.Parse("LF2M scholo", 58).numMembers, ns.ChatReader.Parse("LFM scholo 4/5", 58).numMembers, ns.ChatReader.Parse("LFM scholo", 58).numMembers }, { 3, 4 })
	eq({ ns.ChatReader.Parse("LF9M scholo", 58).numMembers, ns.ChatReader.Parse("LF2M strat", 58).maxMembers }, { nil, 5 })
end)
test("the words to show have no links, colours or icons left", function()
	eq(setup().ChatReader.Clean("|cffffffff|Hitem:1|h[Key]|h|r {skull} go | now  "), "[Key] go now")
end)
test("a post becomes an entry with what the game knows about the writer", function()
	local _, game, o = setup({ guild = true })
	game.fire("CHAT_MSG_CHANNEL", "LFM scholo need tank", "Ann Oak", "", "", "", "", 0, 4, "LookingForGroup", 0, 1, "G-1")
	local e = o.chats[1]
	eq({ e.key, e.name, e.source, e.kind, e.class, e.level, e.relation, e.at, e.chatText, e.wants },
		{ "Ann Oak", "Ann Oak", "chat", "group", "PRIEST", 57, "guild", 1000, "LFM scholo need tank", { tank = true, healer = false, dps = false } })
end)
test("own posts, hidden values and chat that is switched off give nothing", function()
	local _, game, o = setup()
	game.fire("CHAT_MSG_CHANNEL", "LFM scholo", "Me Myself") game.fire("CHAT_MSG_CHANNEL", SECRET, "Ann Oak") game.fire("CHAT_MSG_CHANNEL", "LFM scholo", SECRET)
	game.fire("CHAT_MSG_CHANNEL", "LFM scholo", "Ann Oak", "", "", "", "", 0, 4, "", 0, 1, SECRET)
	eq({ #o.chats, o.chats[1].class }, { 1, nil })
	_, game, o = setup({ account = { readChat = false }, leading = true })
	game.fire("CHAT_MSG_CHANNEL", "LFM scholo", "Ann Oak") game.fire("CHAT_MSG_WHISPER", "inv", "Ann Oak")
	eq({ #o.chats, #o.whispers }, { 0, 0 })
end)
test("switching chat off clears what was read", function()
	local ns, _, o = setup()
	ns.SetAccount("readChat", false) ns.Fire("SETTING_CHANGED", "readChat")
	eq(o.cleared, true)
end)
test("a whisper stands alone only for someone who fills a group, and is about the own listing", function()
	local _, game, o = setup({ leading = true, listed = { 797 } })
	game.fire("CHAT_MSG_WHISPER", "hey, can heal, inv?", "Ann Oak", "", "", "", "", 0, 0, "", 0, 1, "G-1")
	local e, alone = o.whispers[1][1], o.whispers[1][2]
	eq({ e.kind, e.source, e.class, e.level, e.activities, roles(e.roles), e.whisper, alone }, { "player", "whisper", "PRIEST", 57, { 797 }, "healer", "hey, can heal, inv?", true })
	_, game, o = setup({ leading = true })
	game.fire("CHAT_MSG_WHISPER", "lunch?", "Ann Oak")
	eq(o.whispers[1][2], false)
	_, game, o = setup({ listed = { 797 } })
	game.fire("CHAT_MSG_WHISPER", "sure, come", "Ann Oak")
	local _, busy, w = setup({ leading = true, listed = { 797 } })
	busy.fire("CHAT_MSG_WHISPER", "lunch?", "Ann Oak")
	eq({ w.whispers[1][2], w.whispers[1][1].activities }, { false, { 797 } })
	eq({ o.whispers[1][2], o.whispers[1][1].roles }, { false, nil })
end)
local QUEST = "|cffffff00|Hquest:97003:0|h[Chol'aruk the Ravener]|h|r"
local function general(game, text) game.fire("CHAT_MSG_CHANNEL", text, "Ann Oak", "", "1. General - The Barrens", "", "", 1, 1, "General - The Barrens", 0, 1, "G-1") end
test("a post about a quest in the zone's own channel belongs to that zone", function()
	local ns, game, o = setup({ zone = "The Barrens" })
	general(game, "LFG " .. QUEST) general(game, "LF 1m " .. QUEST) general(game, "lfm elite quests")
	local out = {}
	for i, e in ipairs(o.chats) do out[i] = { e.kind, names(ns, e.activities), e.zone, e.chatText } end
	eq(out, { { "player", "The Barrens", "The Barrens", "LFG [Chol'aruk the Ravener]" }, { "group", "The Barrens", "The Barrens", "LF 1m [Chol'aruk the Ravener]" },
		{ "group", "The Barrens", "The Barrens", "lfm elite quests" } })
end)
test("a dungeon named in the post wins, and the writer is still in the zone", function()
	local ns, game, o = setup({ zone = "The Barrens" })
	general(game, "LFM scholo quests")
	eq({ names(ns, o.chats[1].activities), o.chats[1].zone }, { "Scholomance", "The Barrens" })
end)
test("without a zone, a quest, or a wish for people a quest post gives nothing", function()
	local _, game, o = setup({ zone = "Durotar" })
	general(game, "LFG " .. QUEST)
	_, game = setup({ zone = "The Barrens" })
	game.fire("CHAT_MSG_CHANNEL", "LFG " .. QUEST, "Ann Oak", "", "", "", "", 0, 4, "LookingForGroup", 0, 1, "G-1")
	general(game, "where is " .. QUEST) general(game, "LFM") general(game, "LFM " .. QUEST .. " 5g")
	eq(#o.chats, 0)
end)
test("LF 1m with a space is a group that misses one", function()
	local e = setup().ChatReader.Parse("LF 1m scholo", 58)
	eq({ e.kind, e.numMembers }, { "group", 4 })
end)
local function kind_of(text, zone)
	local e = setup({ zone = zone }).ChatReader.Parse(text, 58, zone)
	return e and e.kind or "none"
end
test("a player who names the size of the group they want stays a player", function()
	eq({ kind_of("hunter lf 5m scholo"), kind_of("tank LF 10m group scholo"), kind_of("warrior lf 40m molten core") }, { "player", "player", "player" })
end)
test("the title of a quest is not taken for the writer's own words", function()
	local function quest(title) return "|cffffff00|Hquest:1:0|h[" .. title .. "]|h|r" end
	eq({ kind_of("LFM " .. quest("Gold Dust Exchange"), "The Barrens"), kind_of("LFG " .. quest("The Price of Shoes"), "The Barrens") }, { "group", "player" })
	eq(setup().ChatReader.Parse("LFM " .. quest("The Balance of Nature"), 20, "The Barrens").wants, nil)
	eq(kind_of("LFM " .. quest("Scholomance"), "The Barrens"), "group")
end)
test("talk about a quest is not a wish for people", function()
	local out = {}
	for i, text in ipairs({ "need 5 wolf meat for quest", "need 3 more kills for " .. QUEST, "where is " .. QUEST .. " 4/8 done", "looking for the quest giver" }) do out[i] = kind_of(text, "The Barrens") end
	eq(out, { "none", "none", "none", "none" })
	eq({ kind_of("LF group for " .. QUEST, "The Barrens"), kind_of("need healer for " .. QUEST, "The Barrens"), kind_of("lf 2 more " .. QUEST, "The Barrens") }, { "player", "group", "group" })
end)
local function read_in(text, zone, level)
	local ns = setup({ zone = zone })
	local e = ns.ChatReader.Parse(text, level or 20, zone)
	return e and { e.kind, names(ns, e.activities) } or { "none" }
end
test("a call in General without a quest link belongs to the zone too", function()
	eq({ read_in("LFM hogger", "The Barrens"), read_in("lfg bruuz", "The Barrens"), read_in("LFM", "The Barrens"), read_in("LFM need tank", "The Barrens"), read_in("LFM hogger") },
		{ { "group", "The Barrens" }, { "player", "The Barrens" }, { "none" }, { "none" }, { "none" } })
end)
test("groups are recognised without the letters LF", function()
	eq({ read_in("anyone wanna run scholo?", nil, 58), read_in("1 more for " .. QUEST, "The Barrens"), read_in("LF help w " .. QUEST, "The Barrens") },
		{ { "group", "Scholomance" }, { "group", "The Barrens" }, { "group", "The Barrens" } })
	eq({ read_in("anyone want to buy scholo key"), read_in("need 5 more yeti fur for that quest", "The Barrens") }, { { "none" }, { "none" } })
end)
test("an offer comes from a player", function()
	eq(read_in("anyone need a healer for scholo?", nil, 58), { "player", "Scholomance" })
end)
test("misspelled and split names are found", function()
	eq({ read_in("LFM scholomence", nil, 58), read_in("LFM stratholm", nil, 58)[1] }, { { "group", "Scholomance" }, "group" })
end)
test("a role named before the call is the writer's own", function()
	eq(setup().ChatReader.Parse("healer lfm tank scholo", 58).wants, { tank = true, healer = false, dps = false })
end)
test("a graveyard somewhere is not the wing of a dungeon", function()
	eq(read_in("LFM kodo graveyard", "The Barrens"), { "group", "The Barrens" })
end)
test("battlegrounds, craftsmen and talk about LFG are not calls for the zone", function()
	local out = {}
	for i, text in ipairs({ "LFM warsong gulch", "LFM wsg", "LF1 enchanter for +2 weapon", "LFG is broken again lol", "lfg would be nice if it worked", "lfm alchemist for potions" }) do out[i] = read_in(text, "The Barrens")[1] end
	eq(out, { "none", "none", "none", "none", "none", "none" })
end)
test("LF and nothing but quest links is a call", function()
	eq({ read_in("LF " .. QUEST .. QUEST, "The Barrens"), read_in(QUEST .. " lf", "The Barrens"), read_in("lf the giver of " .. QUEST, "The Barrens") },
		{ { "player", "The Barrens" }, { "player", "The Barrens" }, { "none" } })
end)
local function kinds(posts, zone)
	local out = {}
	for i, text in ipairs(posts) do out[i] = kind_of(text, zone) end
	return table.concat(out, " ")
end
test("need and a number: people are a group, however they are described", function()
	eq(kinds({ "need 1 last dps scholo", "scholo need 1 good healer", "need 1 main tank for scholo", "scholo need 1 priest", "need 2 guys for scholo", "need 2 warriors scholo" }), "group group group group group group")
	eq(kinds({ "need 5 more yeti fur for that quest" }, "The Barrens"), "none")
	eq(kinds({ "need 2 more kills in scholo for quest", "need 1 person for scholo" }), "none group")
end)
test("a weapon in one hand is no call for help", function()
	eq(kinds({ "what 2 hand weapon drops in scholo?", "is there a one hand weapon in scholo", "thanks for the help was fun scholo run" }), "none none none")
	eq(kinds({ "can someone give me a hand with scholo", "need help with scholo" }), "group group")
end)
test("a clear call stays one when a question about loot follows", function()
	eq(kinds({ "LF tank and healer scholo, anyone need the hat?", "LF healer scholo, if anyone needs chain come" }), "group group")
end)
test("talk about the LFG tool is not a call", function()
	eq(kinds({ "how does lfg work here", "the lfg tool shows nobody", "Use the lfg channel guys", "LFG level 18 mage", "LFG anyone" }, "The Barrens"), "none none none none none")
end)
test("lf 24m for a raid misses people, lf 40m wants a raid", function()
	eq(kinds({ "LF 24m molten core", "LF 40m molten core", "lf 5m scholo" }), "group player player")
end)
test("Dead Man's Plea is not the Deadmines", function()
	eq(kinds({ "LFM Dead Man's Plea" }), "none")
	eq(read_in("LFM |cffffff00|Hquest:1:0|h[Dead Man's Plea]|h|r", "The Barrens"), { "group", "The Barrens" })
end)
test("a post keeps the quests it links", function()
	local ns = setup({ zone = "The Barrens" })
	local function quests(text) local e = ns.ChatReader.Parse(text, 20, "The Barrens") return e and e.quests or "none" end
	eq(quests("LFM |cffffff00|Hquest:858:16|h[Ignition]|h|r and |cffffff00|Hquest:863:18|h[The Escape]|h|r"), { 858, 863 })
	eq(quests("LFM hogger"), "none")
	eq(quests("LFM |cffffff00|Hquest:99999999999999999999:16|h[Ignition]|h|r"), "none") -- typed by hand, no such number
end)
test("a call for people to an elite in the zone's channel belongs to that zone", function()
	local _, game, o = setup({ zone = "The Barrens" })
	general(game, "elite kodos need 2 ppl pls") general(game, "who wants to group up for the harpy quests") general(game, "need ppl for the elite at the oasis")
	general(game, "that elite killed me twice") general(game, "need 2 kodo hides for the elite quest")
	eq({ #o.chats, o.chats[1].kind, o.chats[1].zone }, { 3, "group", "The Barrens" })
end)
test("English posts are read on a client in another language, and its own names too", function()
	local ns = setup({ names = { [797] = "Некроситет", [799] = "Мертвые копи", [813] = "Забытый Город - восток", [816] = "Стратхольм - главные врата", [828] = "Собор", [839] = "Огненные Недра" } })
	local out = {}
	for i, text in ipairs({ "LFM scholo need tank", "lfm deadmines", "lf1m MC", "LFM Scarlet Monastery - Cathedral", "LFM Некроситет", "lfm strat live" }) do
		local e = ns.ChatReader.Parse(text, 58)
		out[i] = e and table.concat(e.activities, " ") or "nothing"
	end
	eq(out, { "797", "799", "839", "828", "797", "816" })
	eq({ ns.ChatReader.Parse("LF2M DM", 19).activities[1], #ns.ChatReader.Parse("LF2M DM", 58).activities }, { 799, 3 })
end)
test("a name spelled right in the client's language is not turned into its English look-alike", function()
	local ns = setup({ names = { [797] = "Cavernes des hurlements", [799] = "Mortemines", [839] = "Cryptes de Karazhan" } })
	ns.EnglishNames[799] = { "Howling Caverns" }
	ns.EnglishNames[839] = { "Karazhan Crypts" }
	eq({ ns.ChatReader.Parse("LFM Cavernes des hurlements", 58).activities, ns.ChatReader.Parse("LFM howling cavernns", 58).activities, (ns.ChatReader.Parse("LFM karazhan crypts", 58) or {}).activities or "nothing" }, { { 797 }, { 799 }, { 839 } })
end)
-- "group tank healer": what a post is, and the roles it asks for or offers.
local function reads(posts)
	local ns, out = setup(), {}
	for i, text in ipairs(posts) do
		local e = ns.ChatReader.Parse(text, 58)
		local line = e and e.kind or "none"
		local named = e and (e.wants or e.roles) or {}
		for _, role in ipairs({ "tank", "healer", "dps" }) do if named[role] then line = line .. " " .. role end end
		out[i] = line
	end
	return out
end
test("a group that has everyone but a healer wants the healer", function()
	eq(reads({ "LFM scholo have everyone but healer", "LFM scholo, got all but heals", "LF2M scholo have all but tank and healer", "LFM scholo need all but tank", "LFM scholo need all, but no rogues", "have tank lf2m scholo all but healer" }),
		{ "group healer", "group healer", "group tank healer", "group healer dps", "group tank healer dps", "group tank dps" })
end)
test("someone who can tank is asked for, not offered", function()
	eq(reads({ "need someone who can heal scholo", "need someone that can tank strat", "lf someone who can tank scholo", "LF anyone who can tank scholo", "lf scholo can tank" }),
		{ "group healer", "group tank", "group tank", "group tank", "player tank" })
end)
test("who has room for a healer is a group, who asks for room is a player", function()
	eq(reads({ "we have room for a healer scholo", "got room for a healer in scholo", "scholo group has room for a tank", "do you have room for a healer scholo", "any room for a healer scholo?", "is there still room for a tank in scholo", "anyone have room for a mage scholo" }),
		{ "group healer", "group healer", "group tank", "player healer", "player healer", "player tank", "player dps" })
end)
test("take me does not beat a clear LFM", function()
	eq(kinds({ "LFM scholo farm need dps, it will take me 5 mins", "LFM scholo can take me as tank, need heals", "take me to scholo pls, mage", "if anyone is doing scholo pls take me i need the book, hunter", "scholo need dps, will take me 5 mins" }), "group group player player group")
end)
test("what a player misses is no member", function()
	eq(reads({ "LFG scholo missing 1 quest", "LFG scholo only missing 1 piece dps", "LFG scholo, missing tank gear", "lfg scholo, missing all the quests", "scholo missing healer", "LFG scholo missing healer" }),
		{ "player", "player dps", "player tank", "player", "group healer", "group healer" })
end)
test("10 am is a time, and arms cath are two wings", function()
	eq(reads({ "LFM strat 10 am tomorrow tank healer", "LFM sm arms cath need healer", "LFM scholo am tank need healer" }), { "group tank healer", "group healer", "group healer" })
end)
test("gold sellers are left out, also with a trick in the address", function()
	eq(reads({
		"LFM Scholomance x guaranteed items x Trustpilot reviews x visit wvw goldwow net", "LFM Scholo fast start tonight www fastruns com",
		"LFM Stratholme clear, w w w . site . com", "LFM MC tonight 20 USD per run paypal", "LFM Scholo selfplay cheap discount",
		"LFM Scholo need healer, discord.gg/abc", "LFM Scholo, logs on warcraftlogs.com", "LFM Scholo cheap repairs lol need tank",
	}), { "none", "none", "none", "none", "none", "group healer", "group", "group tank" })
end)
test("a chat post remembers its line, for a report", function()
	local ns, game, o = setup()
	game.fire("CHAT_MSG_CHANNEL", "LFM Scholo", "Ann Oak", "", "", "", "", 0, 0, "LookingForGroup", 0, 77, "G-1")
	eq({ #o.chats, o.chats[1].lineID }, { 1, 77 })
end)
test("a class wish, a sign-up page or a single loose word is no sale", function()
	eq(reads({
		"LFM Scholo need tank, have w w w p", "LFM Strat UD need tank vvv", "LFM Scholo need heals WWWWW", "LFM Scholo need tank, sign up www.raid-helper.dev",
		"LFG Scholo dps www.warcraftlogs.com/me", "LFM Scholo need healer, EUR server time 20", "LFM Scholo then vendor for rep discount, need healer",
		"LFM Strat live no selfplay need healer", "LFM MC, powerleveling alts welcome need healer", "LFM MC clear 20 eur", "LFM Scholo piloted, discount",
	}), { "group tank", "group tank", "group healer", "group tank", "player dps", "group healer", "group healer", "group healer", "group healer", "none", "none" })
end)
test("calls without the usual words, and mistyped roles", function()
	eq(reads({
		"LFM sm arms need healer", "LFG sm arms warrior", "LFM scholo need tnak", "lf healr for scholo", "3 of us doing scholo", "have 4 for scholo, last one can be anything",
		"scholo anyone?", "Scholo anyone? have tank, no healer", "scholo anyone know where the key is", "is scholo worth it anyone?", "3 of us died in scholo",
	}), { "group healer", "player dps", "group tank", "group healer", "group", "group", "group", "group healer", "none", "none", "none" })
end)
test("the raids of Mount Hyjal go by short names, the zone and its quests don't", function()
	table.insert(PLACES, { 1987, "Hyjal Summit", "Hyjal Summit", 60, 60, 20, 114 }) table.insert(PLACES, { 1988, "The Barrow Deeps", "The Barrow Deeps", 60, 60, 10, 114 })
	local ns, out = setup(), {}
	table.remove(PLACES) table.remove(PLACES)
	for i, text in ipairs({ "LFM hyjal need 2 healers", "LF3M Barrow Deeps tank and dps", "lfm barrows 8/10 need heals", "LFM Hyjal Summit then barrow deeps need tank", "LFM quests in hyjal", "LFM Mount Hyjal elites", "LFM ban'ethil barrow den quest need tank" }) do
		local e = ns.ChatReader.Parse(text, 60)
		out[i] = e and table.concat(e.activities, " ") or "none"
	end
	eq(out, { "1987", "1988", "1988", "1987 1988", "none", "none", "none" })
end)
test("a seller's word inside a normal call does not drop it", function()
	eq(reads({
		"our guild is short for scholo, need healers", "scholo guild run lf2m dps", "scholo gold farm, split evenly, lf1m healer", "scholo lf1m dps, no boost, normal group",
		"LF tank scholo, got 5g for repairs", "LFM scholo price of runecloth is great, need heals",
		"our guild is recruiting for MC, need healers", "guild LFM raiders MC", "WTS gold farm spot scholo", "LFM scholo boost 5g", "scholo boost price 10g, need healer", "LFM scholo 10g for the run",
	}), { "group healer", "group dps", "group healer", "group dps", "group tank", "group healer", "none", "none", "none", "none", "none", "none" })
end)
test("forming, asking whole groups, and roles that are set", function()
	eq(reads({
		"scholo group forming, all welcome", "any scholo group need a tank?", "need group for scholo, shadow priest", "how many ppl do you need for scholo", "scholo lf mage, tank and healer set", "scholo need offtank and healer",
	}), { "group", "player tank", "player dps", "none", "group dps", "group tank healer" })
end)
test("only a question for people is a call, no other word with any", function()
	eq(reads({ "scholo anyone?", "scholo any1?", "scholo tonight anybody?", "where's scholo anyway?", "that's scholo anyway?", "scholo anymore?", "scholo buff anymore?", "scholo trash anything?" }),
		{ "group", "group", "group", "none", "none", "none", "none", "none" })
end)
test("a call for a role stays, with a web address or cheap words in it", function()
	eq(reads({ "LFM scholo need 2 healers www.guildsite.com", "LFM scholo need tank, guaranteed cheap run", "LFM scholo EUR 25/40 need healer", "scholo selfplay cheap www.goldsite.com", "LFM scholo www.goldsite.com", "LFM scholo cheap cheap repairs" }),
		{ "group healer", "group tank", "group healer", "none", "none", "group" })
end)
test("telling what a full or past group did calls for nobody", function()
	eq(reads({ "3 of us doing scholo", "all 5 of us doing scholo", "5 of us doing scholo", "the 3 of us doing scholo last night was fun" }), { "group", "none", "none", "none" })
end)
test("no healer asks for one only at the end or before yet and for", function()
	eq(reads({ "LFM scholo have tank, no healer", "LFM scholo have tank no healer yet", "LFM scholo got tank and healer no resto druids", "need dps scholo, have heals no tank drama" }),
		{ "group healer", "group healer", "group", "group dps" })
end)
test("a role that is asked for is not one the group has", function()
	eq(reads({
		"LFM scholo need tank and healer ready to go", "LF tank and healer set for scholo", "LFM scholo need healer, set up and ready", "need healer ready now scholo",
		"LFM scholo dps, tank and healer ready", "scholo lf mage, tank and healer set",
	}), { "group tank healer", "group tank healer", "group healer", "group healer", "group dps", "group dps" })
end)
test("asking for a buff, key or drop is no call for a group", function()
	eq(reads({ "scholo buff anyone?", "scholo key anyone?", "scholo summon anyone?", "scholo portal anyone?", "scholo orbs anyone?", "scholo head anyone?", "scholo tonight anyone?" }),
		{ "none", "none", "none", "none", "none", "none", "group" })
end)
test("a clear call may also ask how many are needed", function()
	eq(reads({ "LFM scholo how many healers we need, got 3 need 2 more healers", "60 mage lfg scholo how many you need", "how many ppl do you need for scholo" }), { "group healer", "player dps", "none" })
end)
test("role words do not make a seller's post a group", function()
	eq(reads({
		"Full scholo clear, need dps, discount guaranteed www.goldsite.com", "LFM scholo selfplay need dps", "lf dps for scholo piloted",
		"Our guild is looking for healers for scholo, trial and loot council", "LFM scholo need tank, guaranteed cheap run",
	}), { "none", "none", "none", "none", "group tank" })
end)
test("a group short of members is no player who needs a group", function()
	eq(reads({ "Scholo 4/5 need group healer", "3/5 scholo need group", "we need group members for scholo tank and healer", "need group for scholo, shadow priest" }),
		{ "group healer", "group", "group tank healer", "player dps" })
end)
test("posts in Hyjal Summit are the raid, quests and dailies in the zone are not", function()
	table.insert(PLACES, { 1987, "Hyjal Summit", "Hyjal Summit", 60, 60, 20, 114 })
	local ns, out = setup(), {}
	table.remove(PLACES)
	for i, text in ipairs({ "LFM in hyjal summit raid need healer", "LFG in hyjal summit 60 resto druid", "LFM hyjal need 2 healers", "LFG hyjal dailies", "LFM elite quests hyjal need healer", "LF1M hyjal rep farm", "LFM quests in hyjal" }) do
		local e = ns.ChatReader.Parse(text, 60)
		out[i] = e and table.concat(e.activities, " ") or "none"
	end
	eq(out, { "1987", "1987", "1987", "none", "none", "none", "none" })
end)
test("loot council and trials belong to raids too, only a guild that recruits is dropped", function()
	eq(reads({ "LFM scholo loot council need healer", "LFM scholo trial raid need dps", "LFM scholo, trial tank welcome",
		"Our guild is looking for healers for scholo, loot council", "looking for healers for scholo, trial and loot council" }),
		{ "group healer", "group dps", "group tank", "none", "none" })
end)
test("a Hyjal post with a raid's size or the word raid is the raid, whatever else it says", function()
	table.insert(PLACES, { 1987, "Hyjal Summit", "Hyjal Summit", 60, 60, 20, 114 })
	local ns, out = setup(), {}
	table.remove(PLACES)
	for i, text in ipairs({ "LFM hyjal raid 12/20 need tank, quest item reserved", "LFM hyjal 15/20 need dps, have weekly quest", "LFM hyjal raid in hyjal need healer", "LFM hyjal elites need healer" }) do
		local e = ns.ChatReader.Parse(text, 60)
		out[i] = e and table.concat(e.activities, " ") or "none"
	end
	eq(out, { "1987", "1987", "1987", "none" })
end)
test("a comma after need group leaves the role to the writer", function()
	eq(reads({ "need group, healer 60, scholo", "need group, tank for scholo", "scholo 4/5 need group healer" }), { "player healer", "player tank", "group healer" })
end)
test("advice and questions about roles are no posts", function()
	local ns = setup()
	for _, text in ipairs({ "you need a tank for strat imo", "do i need a healer for scholo?" }) do eq({ text, ns.ChatReader.Parse(text, 58) }, { text, nil }) end
end)
test("a post the board does not keep is not announced", function()
	local ns, game, o = setup({ drops = true })
	local told = 0
	ns.On("CHAT_ADDED", function() told = told + 1 end)
	game.fire("CHAT_MSG_CHANNEL", "LFM scholo need healer", "Ann Oak", "", "", "", "", "", "", "Trade", 0, 1, "G-1") eq({ #o.chats, told }, { 1, 0 })
	o.drops = false
	game.fire("CHAT_MSG_CHANNEL", "LFM scholo need healer", "Ann Oak", "", "", "", "", "", "", "Trade", 0, 1, "G-1") eq(told, 1)
end)

test("an inventory question alone is not an invitation request", function()
	local _, game, o = setup({ leading = true })
	for _, text in ipairs({ "my inventory is packed", "invisible?", "invest in that", "inv?", "invite pls", "can you reinvite me?" }) do
		game.fire("CHAT_MSG_WHISPER", text, "Ann Oak")
	end
	local alone = {}
	for i, pair in ipairs(o.whispers) do alone[i] = pair[2] end
	eq(alone, { false, false, false, true, true, true })
end)

test("an offer to invite for a linked quest needs an actual invitation word", function()
	eq(read_in("Anyone else on " .. QUEST .. "? I can invite", "The Barrens"), { "group", "The Barrens" })
	eq(read_in("I can investigate " .. QUEST, "The Barrens"), { "none" })
	eq(read_in("I can investigate Scholo"), { "none" })
end)

test("a duo or trio invitation for a quest belongs in General", function()
	eq(read_in("Anyone wanna duo " .. QUEST, "The Barrens"), { "group", "The Barrens" })
	eq(read_in("Anyone want to trio " .. QUEST, "The Barrens"), { "group", "The Barrens" })
	eq(read_in("Anyone wanna duo tomorrow?", "The Barrens"), { "none" })
end)

test("a quest request to group up is distinct from a question about a quest", function()
	eq(read_in("Doing the harpy quests? Let's group up!", "The Barrens"), { "group", "The Barrens" })
	eq(read_in("Anyone doing the harpy quests?", "The Barrens"), { "none" })
end)

test("two linked Scarlet wings do not turn a healer into an Arms player", function()
	local ns = setup()
	for _, call in ipairs({ "arms or cath", "cath or arms" }) do
		local e = ns.ChatReader.Parse("healer lfg " .. call, 38)
		eq({ #e.activities, roles(e.roles) }, { 2, "healer" })
	end
	eq(reads({ "arms warrior lfg scholo" }), { "player dps" })
end)

test("a group describing its own classes asks for the missing role", function()
	eq(reads({ "Scholo anyone? We are a mage and rogue, no healer", "LFM Scholo we are looking for a tank" }),
		{ "group healer", "group tank" })
end)

test("a meat shield is a tank, an ordinary shield is not", function()
	eq(reads({ "LFM scholo need a meat shield", "LFM scholo looking for a shield" }), { "group tank", "group" })
end)
