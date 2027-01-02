--[[
	Addon: Callboard
	File: tests/test_window.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Tests for UI/Window.lua on stand-in frames. They show that every step runs and calls
	nothing the game's widgets do not have, not how the window looks.
]]

local RESOURCES = "D:/Games/World of Warcraft/_forever_/BlizzardInterfaceResources-71139/Resources/WidgetAPI.lua"
local MIXIN_METHODS = {
	SetTitle = true, SetPortraitToAsset = true, Init = true, SetDataProvider = true, ForEachFrame = true,
	SetElementFactory = true, SetDefaultText = true, SetSelectionText = true, EnableRegenerateOnResponse = true,
	SetupMenu = true, GenerateMenu = true, SetIsDefaultCallback = true, SetDefaultCallback = true, ValidateResetState = true,
}
local known = {} -- stays empty where the game is not installed, then names are only guessed
local file = io.open(RESOURCES)
if file then
	for name in file:read("*a"):gmatch('"(%u%w+)"') do known[name] = true end
	file:close()
end

local function widget(game)
	local w, state = { scripts = {} }, { shown = true, value = {} }
	local own = {
		SetScript = function(self, name, func) self.scripts[name] = func end,
		GetScript = function(self, name) return self.scripts[name] end,
		Show = function(self) if not state.shown then state.shown = true if self.scripts.OnShow then self.scripts.OnShow(self) end end end,
		Hide = function(self) if state.shown then state.shown = false if self.scripts.OnHide then self.scripts.OnHide(self) end end end,
		IsShown = function() return state.shown end, SetShown = function(_, on) assert(type(on) == "boolean") state.shown = on end,
		SetText = function(_, text) state.text = text end, GetText = function() return state.text end,
		SetChecked = function(_, on) state.checked = on end, GetChecked = function() return state.checked end,
		SetEnabled = function(_, on) assert(type(on) == "boolean") state.enabled = on end, IsEnabled = function() return state.enabled end,
		GetStringWidth = function() return 40 end, GetUnboundedStringWidth = function() return 40 end, GetSize = function() return 458, 535 end, GetWidth = function() return 140 end, GetLeft = function(self) return self.left or 10 end, GetRight = function() return 450 end,
		GetTop = function() return 600 end, GetCenter = function() return 5, 5 end, GetEffectiveScale = function() return 1 end,
		IsMouseOver = function(self) return self.pointer or false end,
		SetPoint = function(self, ...) self.place = { ... } end, AdjustPointsOffset = function(self, x, y) self.moved = { x, y } end,
		CreateTexture = function() return widget(game) end, CreateFontString = function() return widget(game) end,
		RegisterEvent = function(self, event) self.events = self.events or {} self.events[event] = true end,
		SetupMenu = function(self, build) self.build = build end,
		EnableRegenerateOnResponse = function() error("Blizzard's scrolling menus break when rebuilt while open") end,
		IsMenuOpen = function() return state.menuOpen or false end,
		OpenMenu = function(self) self.rebuilt = (self.rebuilt or 0) + 1 state.menuOpen = true end, CloseMenu = function() state.menuOpen = false end,
		GenerateMenu = function(self) assert(not state.menuOpen, "rebuilt while open") self.rebuilt = (self.rebuilt or 0) + 1 end,
		SetTitleOffsets = function(self, left, right) self.titleOffsets = { left, right } end,
		SetSelectionText = function(self, func) self.selectionText = func end,
		SetElementFactory = function(self, func) self.factory = func end,
		SetDataProvider = function(self, items)
			self.lines = {}
			for i, item in ipairs(items) do
				local line = widget(game)
				line.Label, line.ExpandIcon, line.CollapseIcon = widget(game), widget(game), widget(game)
				line.Title, line.Size, line.Line, line.Slots = widget(game), widget(game), widget(game), {}
				line.Action, line.Selected, line.New = widget(game), widget(game), widget(game)
				line.New.Label = widget(game)
				line.New.GetScale = function() return 0.8 end
				line.Arrows, line.Classes = {}, {}
				for slot = 1, 5 do line.Arrows[slot], line.Classes[slot] = widget(game), widget(game) end
				for slot = 1, 5 do line.Slots[slot] = widget(game) end
				line.item = item
				self.view.factory(function(_, init) init(line, item) end, item)
				self.lines[i] = line
			end
		end,
		ScrollToElementDataByPredicate = function(self, matches)
			for _, line in ipairs(self.lines or {}) do if matches(line.item) then self.scrolledTo = line.item.id end end
		end,
		ForEachFrame = function(self, func) for _, line in ipairs(self.lines or {}) do func(line, line.item) end end,
	}
	return setmetatable(w, { __index = function(_, name)
		if own[name] then return own[name] end
		if type(name) == "string" and name:match("^%u%l") and (known[name] or MIXIN_METHODS[name] or (not next(known) and (name:match("^[SGCREULI]%l") or name:match("^Highlight%u") or name:match("^Add%u")))) then
			return function() end
		end
	end })
end

local whispers, contextMenu
local function open_window(results, units)
	whispers, contextMenu = {}, nil
	local searches = 0
	local ns, game = load_addon({ "Core" })
	local stubs = {
		GetCurrentRegionName = function() return "EU" end, UnitLevel = function() return 58 end, GetRealZoneText = function() return "Durotar" end,
		IsInGroup = function() return false end, IsInRaid = function() return false end,
		InCombatLockdown = function() return false end, UISpecialFrames = {}, PlaySound = function() end,
		GetClassColorObj = function() return nil end, GetCursorPosition = function() return 1, 1 end,
		C_LFGListRoles = { GetRoles = function() return { tank = false, healer = true, dps = false } end },
		SOUNDKIT = {}, UnitClass = function() return "Priest", "PRIEST" end, UnitName = function() return "Me", "Myself" end, GetNumGroupMembers = function() return 0 end,
		C_ChatInfo = { InChatMessagingLockdown = function() return false end, SendChatMessage = function(text, kind, _, target) whispers[#whispers + 1] = kind == "CHANNEL" and { text, target } or text end },
		C_PartyInfo = { InviteUnit = function() end, IsPartyFull = function() return false end }, WHISPER = "Whisper", INVITE = "Invite", LFG_LIST_EDIT = "Edit Listing", LFG_LIST_UNLIST = "Delist", COPY_NAME = "Copy Name", OKAY = "Okay", CANCEL = "Cancel",
		 ERR_DECLINE_GROUP_S = "%s declines", ERR_ALREADY_IN_GROUP_S = "%s grouped", ERR_CHAT_PLAYER_NOT_FOUND_S = "no %s", ERR_BAD_PLAYER_NAME_S = "bad %s",
		MenuUtil = { CreateContextMenu = function(_, build) contextMenu = build end }, ScrollBoxConstants = {}, CreateDataProvider = function(t) return t end, CreateAnchor = function() return {} end,
		GameTooltip_SetTitle = function() end, GameTooltip_AddNormalLine = function() end, GameTooltip_AddHighlightLine = function() end,
		GameTooltip_AddBlankLineToTooltip = function() end, GameTooltip_AddErrorLine = function() end, GameTooltip_AddInstructionLine = function() end,
		CallboardCharDB = { category = 2, allLevels = true }, IsInInstance = function() return false, "none" end,
		Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = " " } },
		GROUP_FINDER_FILTER_PLAYSTYLE = "Playstyle", GROUP_FINDER_GENERAL_PLAYSTYLE1 = "Learning", GROUP_FINDER_GENERAL_PLAYSTYLE2 = "Relaxed",
		GROUP_FINDER_GENERAL_PLAYSTYLE3 = "Competitive", GROUP_FINDER_GENERAL_PLAYSTYLE4 = "Carry Offered",
		CLASS_SORT_ORDER = { "PRIEST", "MAGE" }, LOCALIZED_CLASS_NAMES_MALE = { PRIEST = "Priest", MAGE = "Mage" },
		GetChannelList = function() return 1, "General", false, 2, "Trade", true, 4, "LookingForGroup", false end,
		C_LFGList = {
			GetAvailableCategories = function() return { 2 } end, GetLfgCategoryInfo = function() return { name = "Dungeons" } end,
			GetAvailableActivities = function() return { 7 } end, HasActiveEntryInfo = function() return units == "listed" end, GetActiveEntryInfo = function() end,
			GetActivityInfoTable = function() return { fullName = "Deadmines", shortName = "", minLevelSuggestion = 17, maxLevelSuggestion = 24, maxNumPlayers = 5 } end,
			Search = function() searches = searches + 1 end,
			GetFilteredSearchResults = function() local ids = {} for id in pairs(results) do ids[#ids + 1] = id end return #ids, ids end,
			GetSearchResultInfo = function(id) return results[id] end, GetSearchResultLeaderInfo = function() return {} end,
			GetSearchResultPlayerInfo = function() return nil end, GetSearchResultEncounterInfo = function() return { "Boss" } end,
			GetSearchResultMemberCounts = function() return { TANK = 1, HEALER = 0, DAMAGER = 1, NOROLE = 0 } end,
			GetDefaultLanguageSearchFilter = function() return { enUS = true } end,
			GetAvailableLanguageSearchFilter = function() return { "enUS", "frFR" } end,
		},
	}
	ns, game = load_addon({ "Core", "Text", "Data", "People", "Activities", "Access", "Gear", "Board", "Listings", "Context", "Phrases", "Messages", "Contacts", "EnglishNames", "ChatReader", "Rows", "FilterMenu", "Prompt", "RowMenu" }, stubs)
	local made = {}
	game.CreateFrame = function(_, name)
		local w = widget(game)
		w.CloseButton = name == "CallboardFrame" and widget(game) or nil
		w.TitleContainer = name == "CallboardFrame" and { TitleText = widget(game) } or nil
		made[name or #made + 1] = w
		game.frames[#game.frames + 1] = { events = {}, scripts = {} }
		return w
	end
	game.UIParent, game.GameTooltip, game.Minimap = widget(game), widget(game), widget(game)
	game.CreateScrollBoxListLinearView = function() return widget(game) end
	game.ScrollUtil = { InitScrollBoxListWithScrollBar = function(list, _, view) list.view = view end, AddManagedScrollBarVisibilityBehavior = function() end }
	game.C_Timer.NewTicker = function(seconds, func) game.tick = func return { Cancel = function() game.tick = nil end } end
	for _, name in ipairs({ "Window", "Minimap", "SideTab" }) do setfenv(assert(loadfile(addon_file(name))), game)("Callboard", ns) end
	game.made = made
	game.fire("PLAYER_LOGIN")
	ns.Window.Open()
	game.wait(0)
	return ns, game, made.CallboardFrame, function() return searches end
end
local function found(name, id, members)
	return { leaderName = name, partyGUID = "Party-" .. id, activityIDs = { 7 }, numMembers = members, comment = "hi", age = 5,
		isDelisted = false, hasSelf = false, numBNetFriends = 0, numCharFriends = 0, numGuildMates = 0 }
end
local function menu()
	local m = { items = {} }
	local function add(_, text, isSelected, select, data)
		local child = menu()
		child.text, child.isSelected, child.select, child.data = text, isSelected, select, data
		m.items[#m.items + 1] = child
		return child
	end
	m.CreateCheckbox, m.CreateRadio, m.CreateButton = add, add, add
	m.CreateTitle = add
	m.CreateDivider, m.SetScrollMode = function() end, function() end
	m.SetEnabled = function(self, on) self.enabled = on end
	m.SetTooltip = function() end
	m.SetTitleAndTextTooltip = function(self, title, text) self.tipTitle, self.tip = title, text end
	m.AddInitializer = function(self, func) self.initializer = func end
	return m
end
local function line_ids(frame)
	local ids = {}
	for i, line in ipairs(frame.List.lines or {}) do ids[i] = line.item.id end
	return ids
end

test("opening searches once, and the answer fills the list", function()
	local _, game, frame, searches = open_window({ [1] = found("Ann Oak", 1, 3), [2] = found("Bob Elm", 2, 1) })
	eq({ searches(), frame.Empty.Text:GetText(), frame.Search:IsEnabled() }, { 1, "Searching...", false })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	eq(line_ids(frame), { "groups", "Party-1", "players", "Party-2" })
	eq({ frame.Empty:IsShown(), frame.Search:IsEnabled(), frame.Status:GetText() }, { false, false, "Updated 0s ago" })
	frame.List.lines[2].scripts.OnEnter()
end)
test("opening again within a minute does not search again", function()
	local ns, game, _, searches = open_window({})
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	ns.Window.Toggle() eq(ns.Window.IsOpen(), false)
	ns.Window.Toggle() eq({ ns.Window.IsOpen(), searches() }, { true, 1 })
end)
test("under the pointer rows keep their order, and a gone one fades, until it leaves", function()
	local results = { [1] = found("Ann Oak", 1, 3), [2] = found("Bob Elm", 2, 4) }
	local _, game, frame = open_window(results)
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	eq(line_ids(frame), { "groups", "Party-2", "Party-1", "players" })
	frame.List.pointer = true
	results[2].isDelisted = true game.fire("LFG_LIST_SEARCH_RESULT_UPDATED", 2) game.wait(0.25) game.wait(0)
	eq({ line_ids(frame), frame.List.lines[2].item.gone }, { { "groups", "Party-2", "Party-1", "players" }, true })
	frame.List.pointer = false
	frame.List.lines[2].scripts.OnLeave() game.wait(0)
	eq(line_ids(frame), { "groups", "Party-1", "players" })
end)
test("a click on a header folds its section at once, even under the pointer", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 3) })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	frame.List.pointer = true
	frame.List.lines[1].scripts.OnClick() game.wait(0)
	eq({ line_ids(frame), ns.Character("collapsed") }, { { "groups", "players" }, { groups = true } })
end)
test("a player with a listing is asked who they need, and sees players first", function()
	local _, game, frame = open_window({ [1] = found("Ann Oak", 1, 3) }, "listed")
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	eq({ frame.RoleLabel:GetText(), line_ids(frame)[1] }, { "I need:", "players" })
	eq({ frame.RoleBoxes[1]:GetChecked(), frame.RoleBoxes[2]:GetChecked(), frame.RoleBoxes[3]:GetChecked() }, { true, false, true })
end)
test("all three menus can be built and used", function()
	local ns, game, frame = open_window({})
	local function build(dropdown) local root = menu() dropdown.build(dropdown, root) return root.items end
	eq(build(frame.Category)[1].isSelected(2), true)
	ns.SetCharacter("allLevels", false)
	local activities = build(frame.Activity)
	eq({ #activities, activities[3].text }, { 3, "Nothing at your level. \"Show all levels\" adds 1." }) -- the Deadmines do not fit level 58
	activities[1].select()
	activities = build(frame.Activity)
	eq({ activities[3].text, frame.Activity.selectionText() }, { "Deadmines (17-24)", "All levels" })
	activities[3].select(7)
	eq({ activities[3].isSelected(7), frame.Activity.selectionText() }, { true, "Deadmines" })
	local filters = build(frame.Filters)
	local by = {} for _, item in ipairs(filters) do by[item.text] = item end
	by["Matches my roles"].select("needsMyRole") by["Player level"].items[3].select(5) by["Languages"].items[1].select("frFR")
	by["Player class"].items[2].select("MAGE") by["Show posts from"].items[3].select("chat") by["Groups without my class"].select("noMyClass")
	by["Playstyle"].items[2].select(2) by["Group has these classes"].items[2].select("PRIEST")
	eq({ #by["Playstyle"].items, by["Playstyle"].items[2].text, by["Playstyle"].items[2].isSelected(2), by["Playstyle"].items[4].isSelected(4) }, { 4, "Relaxed", true, false })
	eq(ns.Character("filters"), { needsMyRole = true, levelSpan = 5, languages = { frFR = true }, classes = { MAGE = true }, hasClasses = { PRIEST = true }, source = "chat", noMyClass = true, playstyles = { [2] = true } })
	game.wait(0)
	eq(frame.Filters:GetText(), "Filters (8)")
end)
test("without anything to choose the menu and the list say why, and opening asks the game for it", function()
	local ns, game, frame = open_window({})
	local asked = 0
	local real = game.C_LFGList.GetAvailableCategories
	game.C_LFGList.GetAvailableCategories = function() return {} end
	game.C_LFGList.RequestAvailableActivities = function() asked = asked + 1 end
	game.C_LFGInfo.CanPlayerUsePremadeGroup = function() return false, "Requires level 10" end
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.fire("LFG_LIST_AVAILABILITY_UPDATE")
	ns.Window.Toggle() ns.Window.Open() game.wait(0)
	local root = menu() frame.Category.build(frame.Category, root)
	eq({ asked, #root.items, root.items[1].text, frame.Empty.Text:GetText() }, { 1, 1, "Requires level 10", "Requires level 10" })
	eq({ frame.Activity:IsEnabled(), frame.Search:IsEnabled() }, { false, false })
	game.C_LFGList.GetAvailableCategories = real
	game.fire("LFG_LIST_AVAILABILITY_UPDATE") game.wait(0)
	root = menu() frame.Category.build(frame.Category, root)
	eq({ root.items[1].text, frame.Activity:IsEnabled() }, { "Dungeons", true })
end)
test("a window that could not be finished is built anew, not shown half empty", function()
	local ns, game, frame = open_window({})
	game.made.CallboardFrame = nil
	setfenv(assert(loadfile(addon_file("Window"))), game)("Callboard", ns)
	local real = game.ScrollUtil.InitScrollBoxListWithScrollBar
	game.ScrollUtil.InitScrollBoxListWithScrollBar = function() error("broken") end
	eq((pcall(ns.Window.Open)), false)
	eq({ (pcall(ns.Window.Open)), ns.Window.IsOpen() }, { false, false })
	game.ScrollUtil.InitScrollBoxListWithScrollBar = real
	ns.Window.Open() game.wait(0)
	eq({ ns.Window.IsOpen(), game.made.CallboardFrame.Status ~= nil }, { true, true })
end)
test("closing stops the ticker, and nothing draws while closed", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 3) })
	eq(game.tick ~= nil, true)
	ns.Window.Toggle()
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	eq({ game.tick, #line_ids(frame) }, { nil, 0 })
end)
test("show all levels rebuilds the open menu only after closing it, and opens it again", function()
	local _, game, frame = open_window({})
	frame.Activity:OpenMenu()
	local root = menu() frame.Activity.build(frame.Activity, root)
	root.items[1].select()
	game.wait(0)
	eq({ frame.Activity.rebuilt, frame.Activity:IsMenuOpen() }, { 2, true })
	game.fire("LFG_LIST_AVAILABILITY_UPDATE") game.wait(0)
	eq({ frame.Activity.rebuilt, frame.Activity:IsMenuOpen(), frame.Category:IsMenuOpen() }, { 3, true, false })
end)
test("a click on Ask whispers, and the button changes in place", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 3) })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	local button = frame.List.lines[2].Action
	eq({ button:GetText(), button:IsEnabled() }, { "Ask", true })
	frame.List.pointer = true
	ns.SetAccount("askMessage", "Hi! {level} {class}, {role}. Room for {activity}?")
	button.scripts.OnClick() game.wait(0)
	eq({ whispers, button:GetText() }, { { "Hi! 58 Priest, healer. Room for Deadmines?" }, "Asked 0s" })
end)
test("a right click offers every action, and greys what is not possible", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 3), [2] = found(nil, 2, 3) })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	local function entries(line)
		line.scripts.OnClick(line, "RightButton")
		local root = menu() contextMenu(nil, root)
		local out = {}
		for i, item in ipairs(root.items) do out[i] = item.text .. (item.enabled == false and " (off)" or "") end
		return out, root.items
	end
	local named = frame.List.lines[2].item.entry.name and 2 or 3
	local texts, items = entries(frame.List.lines[named])
	eq(texts, { "Ann Oak", "Ask with other words", "Quick whisper", "Whisper", "Invite (off)", "Copy Name", "Good player", "Write a note", "Hide this player", "Report advert", "Report for something else" })
	eq((entries(frame.List.lines[5 - named])), { "Unknown leader", "Ask with other words (off)", "Quick whisper (off)", "Whisper (off)", "Invite (off)", "Copy Name (off)", "Good player (off)", "Write a note (off)", "Hide this player (off)", "Report advert", "Report for something else" })
	eq({ items[5].tipTitle, items[5].tip, items[4].tip }, { "Invite", "Already in a group.", nil })
	eq(select(2, entries(frame.List.lines[5 - named]))[4].tip, "The game has not told us the name yet.")
	items[4].isSelected() items[6].isSelected() -- a button's second argument is its click
	items[9].isSelected() game.wait(0)
	eq({ #line_ids(frame), ns.Account("hiddenPlayers"), game.notice }, { 3, { ["Ann Oak"] = true }, "Hid Ann Oak. Settings can bring them back." })
end)
test("the minimap button follows its setting at once, and a right click opens the settings", function()
	local ns, game = open_window({})
	local opened = 0
	ns.OpenSettings = function() opened = opened + 1 end
	local button = game.made.CallboardMinimapButton
	ns.SetAccount("showMinimap", false) ns.Fire("SETTING_CHANGED", "showMinimap")
	eq(button:IsShown(), false)
	ns.SetAccount("showMinimap", true) ns.Fire("SETTING_CHANGED", "showMinimap")
	eq(button:IsShown(), true)
	button.scripts.OnClick(button, "RightButton") game.Callboard_OnCompartmentClick("Callboard", "RightButton")
	eq({ opened, ns.Window.IsOpen() }, { 2, true })
	button.scripts.OnClick(button, "LeftButton")
	eq({ opened, ns.Window.IsOpen() }, { 2, false })
end)
test("resetting the window forgets its place", function()
	local ns, _, frame = open_window({})
	frame.scripts.OnDragStop(frame)
	eq(ns.Account("window").left, 10)
	ns.Window.ResetPlace()
	eq(ns.Account("window"), {})
end)
test("the text box describes what is typed, and keeps a bad text from being saved", function()
	local ns, game = open_window({})
	local saved
	ns.Prompt.Show("Title", "good", "Save", function(text) saved = text end, function(text) return "note: " .. text, text ~= "bad" end)
	local box = game.made.CallboardPrompt
	eq({ box.Note:GetText(), box.Note:IsShown(), box.Accept:IsEnabled() }, { "note: good", true, true })
	box.Edit:SetText("bad") box.Edit.scripts.OnTextChanged(box.Edit)
	eq({ box.Note:GetText(), box.Accept:IsEnabled() }, { "note: bad", false })
	box.Edit.scripts.OnEnterPressed(box.Edit)
	eq({ saved, box:IsShown() }, { nil, true })
	box.Edit:SetText("fine") box.Edit.scripts.OnTextChanged(box.Edit) box.Edit.scripts.OnEnterPressed(box.Edit)
	eq({ saved, box:IsShown() }, { "fine", false })
	ns.Prompt.Show("Copy", "Ann Oak")
	eq({ box.Note:IsShown(), box.Accept:IsEnabled() }, { false, true })
end)
test("opening for one row unfolds, marks and shows it, and closing forgets it", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 3), [2] = found("Bob Elm", 2, 3) })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	ns.Character("collapsed").groups = true
	ns.Window.Open("Party-2", "groups") game.wait(0)
	local marked = {}
	for _, line in ipairs(frame.List.lines) do
		if not line.item.isHeader then marked[line.item.id] = line.Selected:IsShown() end
	end
	eq({ marked, frame.List.scrolledTo }, { { ["Party-1"] = false, ["Party-2"] = true }, "Party-2" })
	ns.Window.Toggle() ns.Window.Open() game.wait(0)
	for _, line in ipairs(frame.List.lines) do
		if not line.item.isHeader then eq(line.Selected:IsShown(), false) end
	end
end)
test("the alerts tick follows its setting both ways", function()
	local ns, game, frame = open_window({})
	eq(frame.Alerts:GetChecked(), false)
	frame.Alerts.scripts.OnClick(frame.Alerts) game.wait(0)
	eq({ ns.Account("alerts"), frame.Alerts:GetChecked() }, { true, true })
	ns.SetAccount("alerts", false) ns.Fire("SETTING_CHANGED", "alerts") game.wait(0)
	eq(frame.Alerts:GetChecked(), false)
end)
test("a change in the group or in what the game offers does not move rows under the pointer, a pick does", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 3), [2] = found("Bob Elm", 2, 4) })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	local leading = false
	game.IsInGroup, game.UnitIsGroupLeader = function() return leading end, function() return true end
	game.UnitExists, game.UnitGroupRolesAssigned = function(unit) return unit == "player" end, function() return "TANK" end
	frame.List.pointer, leading = true, true
	game.fire("GROUP_ROSTER_UPDATE") game.wait(0)
	eq(line_ids(frame)[1], "groups")
	game.fire("LFG_LIST_AVAILABILITY_UPDATE") game.wait(0)
	eq(line_ids(frame)[1], "groups")
	ns.Context.TogglePick(7) game.wait(0)
	eq(line_ids(frame)[1], "players")
end)
test("after a reply the button opens the whisper box instead of asking again", function()
	local _, game, frame = open_window({ [1] = found("Ann Oak", 1, 3) })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	local button = frame.List.lines[2].Action
	button.scripts.OnClick() game.wait(5)
	game.fire("CHAT_MSG_WHISPER", "sure", "Ann Oak") game.wait(0)
	button.scripts.OnClick()
	eq({ #whispers, game.made.CallboardPrompt.Title:GetText() }, { 1, "Whisper to Ann Oak" })
end)
test("the button of a listing that is gone says so", function()
	local results = { [1] = found("Ann Oak", 1, 3) }
	local _, game, frame = open_window(results)
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	local tip
	game.GameTooltip_AddNormalLine = function(_, text) tip = text end
	results[2] = found("Bob Elm", 2, 3)
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	frame.List.pointer = true
	local gone = frame.List.lines[2].item.entry.resultID
	results[gone].isDelisted = true
	game.fire("LFG_LIST_SEARCH_RESULT_UPDATED", gone) game.wait(0.25) game.wait(0)
	frame.List.lines[2].Action.scripts.OnEnter()
	eq({ tip, frame.List.lines[2].Action:GetText() }, { "This listing is gone.", "Gone" })
end)
test("opening from an alert also refreshes the two menus", function()
	local ns, _, frame = open_window({})
	local before = { frame.Category.rebuilt or 0, frame.Activity.rebuilt or 0 }
	ns.Window.Open("Party-1", "groups")
	eq({ frame.Category.rebuilt, frame.Activity.rebuilt }, { before[1] + 1, before[2] + 1 })
	ns.Window.Open() -- a toast for several matches names no row
	eq({ frame.Category.rebuilt, frame.Activity.rebuilt }, { before[1] + 2, before[2] + 2 })
end)
test("switching alerts on without picks says what is missing", function()
	local ns, game, frame = open_window({})
	frame.Alerts.scripts.OnClick(frame.Alerts)
	eq(game.complaint, "Pick at least one activity first. Alerts follow your picks.")
	game.complaint = nil
	frame.Alerts.scripts.OnClick(frame.Alerts) ns.Context.TogglePick(7) frame.Alerts.scripts.OnClick(frame.Alerts)
	eq(game.complaint, nil)
end)
test("the title gets the room that icons and size do not use", function()
	local _, game, frame = open_window({ [1] = found("Ann Oak", 1, 3), [2] = found("Bob Elm", 2, 1) })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	eq({ frame.List.lines[2].Size.place, frame.List.lines[4].Size.place }, { { "TOPRIGHT", -210, -9 }, { "TOPRIGHT", -114, -9 } })
end)
test("a lone button of the text box stands in the middle", function()
	local ns, game = open_window({})
	ns.Prompt.Show("Copy", "Ann Oak")
	local accept = game.made.CallboardPrompt.Accept
	eq(accept.place[1], "BOTTOM")
	ns.Prompt.Show("Title", "good", "Save", function() end)
	eq(accept.place[1], "BOTTOMRIGHT")
end)
local function click_menu(button)
	button.scripts.OnClick(button)
	local root = menu() contextMenu(nil, root)
	return root.items
end
test("the listing button offers Blizzard's window and the joined channels", function()
	local ns, game, frame = open_window({})
	local opened
	game.LFGVanilla_ShowFrame = function() error("this would taint Blizzard's listing page") end
	game.LFGParentFrame, game.LFGListingFrame = widget(game), widget(game)
	game.ShowUIPanel = function(panel) opened = panel == game.LFGParentFrame end
	local items = click_menu(frame.ListYourself)
	eq({ items[1].text, items[2].text, items[3].text, items[4].text }, { "List in the group finder", "Post in chat", "General", "LookingForGroup" })
	items[1].isSelected()
	eq({ opened, game.notice }, { true, nil })
	game.LFGListingFrame:Hide() -- it opens on the tab used last
	items[1].isSelected()
	eq(game.notice, "Click the top tab at the side to make your listing.")
	ns.Context.TogglePick(7)
	click_menu(frame.ListYourself)[4].isSelected()
	local box = game.made.CallboardPrompt
	eq({ box.Edit:GetText(), box.Note:GetText():find("LookingForGroup", 1, true) ~= nil, #whispers }, { "LFG Deadmines, 58 Priest healer", true, 0 })
	box.Edit.scripts.OnEnterPressed(box.Edit)
	eq(whispers, { { "LFG Deadmines, 58 Priest healer", 4 } })
	items = click_menu(frame.ListYourself)
	eq({ items[4].enabled, items[2].text }, { false, "Post in chat (wait 30 s)" })
	game.wait(30)
	eq(click_menu(frame.ListYourself)[4].enabled, true)
end)
test("people I grouped with fold out under the list, and can be invited", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 3) })
	ns.Account("people")["Bob Elm"] = { groups = 2, at = game.time() - 7200, class = "MAGE", place = "Deadmines" }
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	eq(line_ids(frame), { "groups", "Party-1", "players", "recent" })
	frame.List.lines[4].scripts.OnClick() game.wait(0)
	eq(line_ids(frame), { "groups", "Party-1", "players", "recent", "recent/Bob Elm" })
	eq({ frame.List.lines[5].Title:GetText(), frame.List.lines[5].Action:GetText() }, { "Deadmines", "Invite" })
	frame.List.lines[5].scripts.OnEnter()
end)
test("folded recent people do not hide what an empty list has to say", function()
	local ns, game, frame = open_window({})
	ns.Account("people")["Bob Elm"] = { groups = 2, at = game.time() }
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	eq({ frame.Empty:IsShown(), line_ids(frame) }, { true, { "recent" } })
	frame.List.lines[1].scripts.OnClick() game.wait(0)
	eq({ frame.Empty:IsShown(), frame.Status:GetText() }, { false, "No groups or players found in your language." })
end)
test("the tab on Blizzard's window opens Callboard in its place", function()
	local ns, game, frame = open_window({})
	ns.Window.Toggle()
	local hidden
	game.LFGParentFrame = widget(game)
	game.LFGParentFrame.WhoListingTab = widget(game)
	local search, searchedFirst = ns.Context.Search
	ns.Context.Search = function() searchedFirst = hidden == nil return search() end
	game.HideUIPanel = function(f) hidden = f end
	game.fire("ADDON_LOADED", "Something") eq(game.made.CallboardSideTab, nil)
	game.SidePanel = true
	local create = game.CreateFrame
	game.CreateFrame = function(kind, name, ...)
		local w = create(kind, name, ...)
		if name == "CallboardSideTab" then
			w.Icon = widget(game) w.SetChecked = function(self) assert(self.fillToInterior) end w.kind = kind
		end
		return w
	end
	game.fire("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle")
	local tab = game.made.CallboardSideTab
	eq({ tab.tooltipText, tab.place[2] == game.LFGParentFrame.WhoListingTab }, { "Callboard", true })
	eq(tab.kind, "Button") -- the game takes a search only from a real click
	tab.scripts.OnClick() eq(searchedFirst, true)
	eq({ ns.Window.IsOpen(), hidden == game.LFGParentFrame, frame.place }, { true, true, { "TOPLEFT", game.UIParent, "BOTTOMLEFT", 10, 600 } })
	ns.Window.Toggle()
	eq(frame.place[1], "CENTER")
	hidden = nil game.InCombatLockdown = function() return true end
	tab.scripts.OnClick()
	eq({ ns.Window.IsOpen(), hidden, frame.place[1] }, { true, nil, "CENTER" })
end)
test("after a refused search, opening does not search by itself again", function()
	local ns, game, frame, searches = open_window({})
	game.fire("ADDON_ACTION_BLOCKED", "Callboard", "Search()") game.wait(0)
	eq({ frame.Empty.Text:GetText(), frame.Search:IsEnabled() }, { "The game blocked the search. Click Search to try again.", true })
	ns.Window.Toggle() ns.Window.Toggle()
	eq(searches(), 1)
	frame.Search.scripts.OnClick()
	eq(searches(), 2)
end)
test("Search lights up when the results are old", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 3) })
	local lit
	frame.Search.LockHighlight = function() lit = true end frame.Search.UnlockHighlight = function() lit = false end
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0) eq(lit, false)
	game.wait(181) game.tick() game.wait(0) eq(lit, true)
end)
test("a changed post is offered again as long as the facts are the same", function()
	local ns, game, frame = open_window({})
	local function open() click_menu(frame.ListYourself)[4].isSelected() return game.made.CallboardPrompt.Edit end
	local edit = open() edit:SetText("LFG anything fun") edit.scripts.OnEnterPressed(edit)
	game.wait(30) eq(open():GetText(), "LFG anything fun")
	ns.Context.TogglePick(7) eq(open():GetText(), "LFG Deadmines, 58 Priest healer")
end)
test("the minimap button says how many are on the board", function()
	local _, game = open_window({ [1] = found("Ann Oak", 1, 3), [2] = found("Bob Elm", 2, 1) })
	local lines = {}
	game.GameTooltip_AddHighlightLine = function(_, text) lines[#lines + 1] = text end
	local button = game.made.CallboardMinimapButton
	button.scripts.OnEnter() eq(lines, {})
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	button.scripts.OnEnter() eq(lines, { "Groups: 1, players: 1" })
end)
test("the Search button rests after a search and comes back by itself", function()
	local _, game, frame, searches = open_window({ [1] = found("Ann Oak", 1, 3) })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	eq(frame.Search:IsEnabled(), false)
	game.wait(3) game.wait(0)
	eq({ frame.Search:IsEnabled(), searches() }, { true, 1 })
end)
test("many result updates in a row make one redraw, a click still draws at once", function()
	local results = {}
	for id = 1, 5 do results[id] = found("Ann Oak" .. id, id, 3) end
	local ns, game = open_window(results)
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	local draws, build = 0, ns.Board.Build
	ns.Board.Build = function(...) draws = draws + 1 return build(...) end
	for id = 1, 5 do game.fire("LFG_LIST_SEARCH_RESULT_UPDATED", id) game.wait(0.01) end
	eq(draws, 0)
	game.wait(0.25) game.wait(0) eq(draws, 1)
	game.fire("LFG_LIST_SEARCH_RESULT_UPDATED", 1) ns.Context.TogglePick(7) game.wait(0)
	eq(draws, 2)
end)
test("posts that got too old while the window was closed are gone when it opens", function()
	local ns, game, frame = open_window({})
	local function post() ns.Board.AddChat({ key = "Bob Elm", name = "Bob Elm", kind = "group", source = "chat", activities = { 7 }, chatText = "LFM", at = game.now }) end
	post() ns.Window.Toggle() game.wait(700)
	local lines = {}
	game.GameTooltip_AddHighlightLine = function(_, text) lines[#lines + 1] = text end
	game.made.CallboardMinimapButton.scripts.OnEnter() eq(lines, {})
	post() game.wait(700)
	ns.Window.Toggle() game.wait(0) eq(line_ids(frame), {})
end)
test("typed words stay in the box when the game takes no messages", function()
	local ns, game = open_window({})
	ns.RowMenu.Whisper("Ann Oak")
	local box, locked = game.made.CallboardPrompt, true
	game.C_ChatInfo.InChatMessagingLockdown = function() return locked end
	box.Edit:SetText("hello") box.Edit.scripts.OnEnterPressed(box.Edit)
	eq({ box:IsShown(), box.Edit:GetText(), #whispers }, { true, "hello", 0 })
	locked = false box.Edit.scripts.OnEnterPressed(box.Edit)
	eq({ box:IsShown(), whispers }, { false, { "hello" } })
end)
local function tips(game)
	local lines = {}
	for _, name in ipairs({ "GameTooltip_SetTitle", "GameTooltip_AddNormalLine", "GameTooltip_AddHighlightLine", "GameTooltip_AddInstructionLine" }) do
		game[name] = function(_, text) lines[#lines + 1] = text end
	end
	game.GameTooltip_AddBlankLineToTooltip = function() lines[#lines + 1] = "" end
	return lines
end
test("a greyed Search says why, and a click takes the tooltip away", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 3) })
	local lines, hidden = tips(game), false
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	eq(frame.Search:IsEnabled(), false)
	frame.Search.scripts.OnEnter(frame.Search)
	eq(lines, { "Search", "Wait a few seconds between searches." })
	game.wait(3) game.wait(0)
	local hide = game.GameTooltip.Hide
	game.GameTooltip.Hide = function() hidden = true end
	frame.Search.scripts.OnClick(frame.Search)
	game.GameTooltip.Hide = hide
	eq(hidden, true)
end)
test("the button under an empty list shows all levels when only the level is in the way", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 3) })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	ns.Context.ToggleAllLevels() game.wait(0)
	eq({ frame.Empty:IsShown(), frame.Empty.Clear:IsShown(), frame.Empty.Clear:GetText() }, { true, true, "Show all levels" })
	frame.Empty.Clear.scripts.OnClick() game.wait(0)
	eq({ ns.Character("allLevels"), frame.Empty:IsShown() }, { true, false })
	ns.Context.SetFilter("noBosses", true) game.wait(0)
	eq(frame.Empty.Clear:GetText(), "Clear filters")
	frame.Empty.Clear.scripts.OnClick() game.wait(0)
	eq(frame.Empty:IsShown(), false)
end)
test("Invite says which whisper goes with it, when one does", function()
	local ns, game, frame = open_window({ [1] = found("Bob Elm", 1, 1) })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	local lines, row = tips(game), frame.List.lines[#frame.List.lines]
	row.Action.scripts.OnEnter()
	eq(#lines, 0)
	ns.SetAccount("inviteWhisper", true)
	row.Action.scripts.OnEnter()
	eq({ #lines, lines[1] }, { 2, "Also sends Bob Elm this whisper:" })
	game.C_PartyInfo.IsPartyFull = function() return true end
	row.Action.scripts.OnEnter()
	eq(#lines, 2) -- with a full party nothing is whispered
end)
test("the tooltip names the activities first, three at most, and whose level it is", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 3) })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	local entry = frame.List.lines[2].item.entry
	entry.activities, entry.level, entry.zone, entry.rank.first = { 1, 2, 3, 4, 5 }, 24, "Westfall", 3
	ns.Activities.Info = function(id) return { name = "Place " .. id, minLevel = 17, maxLevel = 24 } end
	local lines = tips(game)
	frame.List.lines[2].scripts.OnEnter()
	eq({ lines[2], lines[3], lines[4], lines[5] }, { "Place 3 (17-24)", "Place 1 (17-24)", "Place 2 (17-24)", "+2 more" })
	local text = table.concat(lines, "\n")
	eq({ text:find("Leader: level 24, Westfall", 1, true) ~= nil, text:find("\n\n1 tank, 0 healer, 1 damage", 1, true) ~= nil }, { true, true })
end)
test("with a listing of your own the menu edits it or takes it down", function()
	local _, game, frame = open_window({}, "listed")
	local removed, shown, can = 0, nil, true
	game.C_LFGList.RemoveListing = function() removed = removed + 1 end
	game.LFGParentFrame, game.LFGListingFrame = widget(game), widget(game)
	game.ShowUIPanel = function() shown = 1 end
	game.LFGListingUtil_CanEditListing = function() return can end
	local function items()
		frame.ListYourself.scripts.OnClick()
		local root, by = menu(), {} contextMenu(nil, root)
		for _, item in ipairs(root.items) do by[item.text] = item end
		return by
	end
	local by = items()
	eq({ by["List in the group finder"], by["Edit Listing"] ~= nil }, { nil, true })
	by["Edit Listing"].isSelected() by["Delist"].isSelected()
	eq({ shown, removed }, { 1, 1 })
	can = false
	eq({ items()["Delist"].enabled, items()["Edit Listing"].enabled }, { false, false })
end)
test("Shift and a click hide a row, a click alone does nothing", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 3) })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	local row, shift = frame.List.lines[2], false
	game.IsShiftKeyDown = function() return shift end
	row.scripts.OnClick(row, "LeftButton")
	eq(next(ns.Account("hiddenPlayers")), nil)
	shift = true
	row.scripts.OnClick(row, "LeftButton") game.wait(0)
	eq({ ns.Account("hiddenPlayers"), frame.List.lines[2] == nil or frame.List.lines[2].item.entry == nil }, { { ["Ann Oak"] = true }, true })
end)
test("/cb perf says in one line what chat, the list and memory cost, /cb alone opens the window", function()
	local ns, game = open_window({ [1] = found("Ann Oak", 1, 3) })
	local clock, said, asked = 0, {}, nil
	game.debugprofilestop = function() clock = clock + 2 return clock end
	game.print = function(text) said[#said + 1] = text end
	game.UpdateAddOnMemoryUsage = function() asked = true end
	game.GetAddOnMemoryUsage = function(name) return asked and name == "Callboard" and 2560 or 0 end
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	game.fire("CHAT_MSG_CHANNEL", "hello", "Bob Elm") game.fire("CHAT_MSG_CHANNEL", "hello", "Bob Elm")
	game.SlashCmdList.CALLBOARD(" Perf ")
	eq({ #said, ns.Window.IsOpen() }, { 1, true })
	eq(said[1]:find("Chat: 2 messages, 2.00 ms each, 2.0 ms at most.", 1, true) ~= nil, true)
	eq(said[1]:find("last one 2.0 ms for 3 lines", 1, true) ~= nil, true)
	eq(said[1]:find("Memory: 2.5 MB.", 1, true) ~= nil, true)
	game.SlashCmdList.CALLBOARD("")
	eq({ #said, ns.Window.IsOpen() }, { 1, false })
end)
test("a greyed Search tells a running search and a boss fight apart from the pause", function()
	local ns, game, frame = open_window({})
	local lines, state = tips(game), "searching"
	ns.Listings.State = function() return state end
	frame.Search.scripts.OnEnter(frame.Search) state = "locked" frame.Search.scripts.OnEnter(frame.Search)
	eq(lines, { "Search", "Searching...", "Search", "The game hides groups during boss fights." })
end)
test("the title has as much room left as right of it, so it stands in the middle", function()
	local _, _, frame = open_window({})
	local offsets = frame.titleOffsets or { 58, -24 } -- the template's own
	eq(offsets[1], -offsets[2])
	eq(frame.TitleContainer.TitleText.moved, { 0, 2 }) -- the template's -5 sits two pixels too low in the bar
end)
test("a wide window shows the class under each filled role, a narrow one keeps the room for words", function()
	local members = { { classFilename = "WARRIOR", assignedRole = "TANK" }, { classFilename = "MAGE", assignedRole = "DAMAGER" } }
	local _, game, frame = open_window({ [1] = found("Ann Oak", 1, 2) })
	game.C_LFGList.GetSearchResultMemberCounts = function() return { TANK = 1, HEALER = 0, DAMAGER = 1, NOROLE = 0 } end
	game.C_LFGList.GetSearchResultPlayerInfo = function(_, i) return members[i] end
	local function draw(width)
		frame.GetWidth = function() return width end
		game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
		local row, shown = frame.List.lines[2], {}
		for slot = 1, 5 do shown[slot] = row.Classes[slot]:IsShown() and row.Arrows[slot]:IsShown() end
		return { shown, row.Line.place }
	end
	eq(draw(700), { { true, false, true, false, false }, { "BOTTOMRIGHT", -210, 8 } })
	eq(draw(458), { { false, false, false, false, false }, { "BOTTOMRIGHT", -114, 8 } })
end)
test("taking or dropping a quest draws the list again", function()
	local ns, game = open_window({ [1] = found("Ann Oak", 1, 3) })
	game.wait(0)
	local draws, build = 0, ns.Board.Build
	ns.Board.Build = function(...) draws = draws + 1 return build(...) end
	game.fire("QUEST_ACCEPTED", 858) game.wait(0)
	game.fire("QUEST_REMOVED", 858) game.wait(0)
	eq(draws, 2)
end)
test("a player's role stands beside the button, a group's leaves room below it", function()
	local _, game, frame = open_window({ [1] = found("Ann Oak", 1, 1), [2] = found("Bob Elm", 1, 3) })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	local seen = {}
	for _, line in ipairs(frame.List.lines) do
		if line.item.entry then seen[line.item.entry.kind] = line.Slots[5].place end
	end
	eq(seen, { player = { "TOPRIGHT", -114, -18 }, group = { "TOPRIGHT", -114, -8 } })
end)
test("the line of a player ends before the lowered role icons", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 1) })
	game.C_LFGList.GetSearchResultPlayerInfo = function() return { classFilename = "MAGE", level = 20, lfgRoles = { tank = false, healer = true, dps = true } } end
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	for _, line in ipairs(frame.List.lines) do
		if line.item.entry then eq(line.Line.place, { "BOTTOMRIGHT", -156, 8 }) end
	end
end)
test("an empty search offers the other languages and searches them", function()
	local ns, game, frame, searches = open_window({})
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(3) game.wait(0)
	local before = searches()
	eq({ frame.Empty.Text:GetText(), frame.Empty.Clear:IsShown(), frame.Empty.Clear:GetText() }, { "No groups or players found in your language.", true, "Search all languages" })
	frame.Empty.Clear.scripts.OnClick()
	eq({ ns.Character("filters").languages, searches() - before }, { { frFR = true }, 1 })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	eq({ frame.Empty.Text:GetText(), frame.Empty.Clear:IsShown() }, { "No groups or players found.", false })
end)
test("the language offer waits for the pause, and nothing is claimed before it was searched", function()
	local ns, game, frame, searches = open_window({})
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	eq({ frame.Empty.Clear:IsShown(), frame.Empty.Clear:IsEnabled() }, { true, false })
	game.wait(3) game.wait(0)
	eq(frame.Empty.Clear:IsEnabled(), true)
	ns.Context.ToggleAllLanguages() game.wait(0) -- in the menu
	eq({ frame.Empty.Text:GetText(), searches() }, { "Click Search to look for groups.", 1 })
end)
test("with people from earlier groups in the list, the status speaks of the language", function()
	local ns, game, frame = open_window({})
	ns.People.Recent = function() return { { name = "Bob Elm", person = { groups = 1, at = 0 } } } end
	ns.Character("collapsed").recent = true -- unfolded
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(3) game.wait(0)
	eq({ frame.Empty:IsShown(), frame.Status:GetText() }, { false, "No groups or players found in your language." })
end)
test("the minimap button says what Callboard is for", function()
	local _, game = open_window({})
	local lines = tips(game)
	game.made.CallboardMinimapButton.scripts.OnEnter(game.made.CallboardMinimapButton)
	eq({ lines[1], lines[2] }, { "Callboard", "The right group first, and why." })
end)
test("the key binding has its name from the texts", function()
	local ns, game = open_window({})
	eq({ game.BINDING_NAME_CALLBOARD_TOGGLE, game.BINDING_NAME_CALLBOARD_SEARCH }, { ns.L.BINDING, "Search in Callboard" })
	assert(ns.L.BINDING ~= nil)
end)
local function labels(frame)
	local shown = {}
	for _, line in ipairs(frame.List.lines or {}) do if line.item.entry and line.New:IsShown() then shown[#shown + 1] = line.item.entry.name end end
	table.sort(shown)
	return shown
end
test("a group new since the last search carries the game's label for five seconds, once", function()
	local results = { [1] = found("Ann Oak", 1, 3) }
	local ns, game, frame = open_window(results)
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	eq(labels(frame), {})
	game.wait(4) results[2] = found("Bob Elm", 2, 3)
	frame.Search.scripts.OnClick() game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	eq(labels(frame), { "Bob Elm" })
	for _, line in ipairs(frame.List.lines) do
		if line.item.entry and line.New:IsShown() then eq({ line.New.place[4], line.Title.place[4] }, { (40 + 6) / 0.8 - 20, -6 - 40 * 0.8 - 6 }) end -- title, gap, and the glow before the word, in the label's own size
	end
	game.wait(4) ns.Window.QueueRefresh() game.wait(0)
	eq(labels(frame), { "Bob Elm" })
	game.wait(1) game.wait(0) -- nothing but the label's own time draws again
	eq(labels(frame), {})
	ns.Window.QueueRefresh() game.wait(0)
	eq(labels(frame), {})
end)
test("a post that comes in while I look is labeled, one from before or said again is not", function()
	local ns, game, frame = open_window({})
	local function post(name, at) ns.Board.AddChat({ key = name, kind = "group", source = "chat", name = name, at = at, activities = { 7 }, chatText = "LFM" }) end
	post("Ann Oak", game.now - 60) game.wait(0)
	eq(#frame.List.lines, 3) -- two headings and the row
	eq(labels(frame), {})
	post("Bob Elm", game.now) ns.Window.QueueRefresh() game.wait(0)
	eq(labels(frame), { "Bob Elm" })
	game.wait(5) game.wait(0)
	post("Ann Oak", game.now) post("Bob Elm", game.now) ns.Window.QueueRefresh() game.wait(0)
	eq(labels(frame), {})
end)
test("the own level gives way when the filter button needs its place", function()
	local ns, game, frame = open_window({})
	frame.Level.left, frame.Filters.left = 200, 260
	ns.Window.QueueRefresh() game.wait(0)
	eq(frame.Level:IsShown(), true)
	frame.Filters.left = 243
	ns.Window.QueueRefresh() game.wait(0)
	eq(frame.Level:IsShown(), false)
end)
test("picks can only be cleared when there are some", function()
	local ns, _, frame = open_window({})
	local root = menu() frame.Activity.build(frame.Activity, root)
	eq({ root.items[2].text, root.items[2].enabled() }, { "Clear picks", false })
	ns.Context.TogglePick(7)
	eq(root.items[2].enabled(), true)
end)
test("the row menu offers no invite to someone who is in a group already", function()
	local ns, game = open_window({})
	local function canInvite(kind, members, whisper)
		local enabled
		game.MenuUtil.CreateContextMenu = function(_, build)
			local root = menu() build(nil, root)
			for _, item in ipairs(root.items) do if item.text == "Invite" then enabled = item.enabled end end
		end
		ns.RowMenu.Open({}, { name = "Ann Oak", kind = kind, numMembers = members, whisper = whisper, activities = {} })
		return enabled
	end
	eq({ canInvite("group", 2), canInvite("group", nil), canInvite("player", 1) }, { false, true, true })
	eq(canInvite("group", 4, "group broke up, inv me pls"), true) -- they wrote to the player since
end)
test("folded recent people are only counted, and unfolding shows them", function()
	local ns, game, frame = open_window({})
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	ns.Account("people")["Bob Elm"] = { groups = 2, at = 1700000000 }
	ns.Window.QueueRefresh() game.wait(0)
	local build, last = ns.Board.Build, nil
	ns.Board.Build = function(...) last = build(...) return last end
	ns.Window.QueueRefresh() game.wait(0)
	eq({ #last.recent, last.recent[1].rank == nil, line_ids(frame) }, { 1, true, { "recent" } })
	ns.Character("collapsed").recent = true
	ns.Window.QueueRefresh() game.wait(0)
	eq({ #last.recent, last.recent[1].rank ~= nil, #line_ids(frame) }, { 1, true, 2 })
end)
test("the Search key searches, opens the window for it, and says why it cannot", function()
	local ns, game, _, searches = open_window({})
	local errors = {}
	game.UIErrorsFrame = { AddExternalErrorMessage = function(_, text) errors[#errors + 1] = text end }
	game.Callboard_Search() -- the search from opening still runs
	eq({ searches(), #errors }, { 1, 0 })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	game.Callboard_Search()
	eq({ searches(), errors }, { 1, { "Wait a few seconds between searches." } })
	game.wait(10)
	game.Callboard_Search()
	eq({ searches(), #errors }, { 2, 1 })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(10)
	ns.Window.Toggle()
	game.Callboard_Search()
	eq({ ns.Window.IsOpen(), searches() }, { true, 3 })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(100)
	ns.Window.Toggle()
	game.Callboard_Search() -- opening searches an old list by itself, so once is enough
	eq({ searches(), #errors }, { 4, 1 })
end)
test("the Search key without a category only opens the window", function()
	local ns, game, _, searches = open_window({})
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(10)
	ns.SetCharacter("category", nil)
	ns.Window.Toggle()
	game.Callboard_Search()
	eq({ ns.Window.IsOpen(), searches() }, { true, 1 })
end)
test("the filter menu says how many rows each choice leaves, and counts again after a click", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 3), [2] = found("Bob Elm", 2, 1) })
	local function texts()
		local root, out = menu(), {}
		frame.Filters.build(frame.Filters, root)
		local function read(items)
			for _, item in ipairs(items) do
				if item.initializer then item.initializer({ fontString = { SetTextToFit = function(_, text) out[item.text] = text end } }) end
				read(item.items)
			end
		end
		read(root.items)
		return out, root, read
	end
	eq(texts(), {}) -- nothing found yet, so there is nothing to count
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	local out, root, read = texts()
	eq({ out["Has a tank"], out["Has a healer"], out["Friends, guild and good players only"], out["Chat"], out["Anywhere"], out["Any level"] },
		{ "Has a tank (1)", "Has a healer (0)", "Friends, guild and good players only (0)", "Chat (0)", "Anywhere (2)", "Any level (1)" })
	root.items[3].select("hasHealer") game.wait(1)
	read(root.items)
	eq({ out["Has a tank"], out["Anywhere"] }, { "Has a tank (0)", "Anywhere (1)" })
end)
test("a class a group must have is counted together with those already ticked", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 2), [2] = found("Bob Elm", 2, 2) })
	local classes = { { "PRIEST", "MAGE" }, { "PRIEST", "WARRIOR" } }
	game.C_LFGList.GetSearchResultPlayerInfo = function(id, i) return { classFilename = classes[id][i] } end
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	ns.Context.ToggleGroupClass("MAGE") game.wait(1)
	local root, text = menu(), nil
	frame.Filters.build(frame.Filters, root)
	for _, item in ipairs(root.items) do
		if item.text == "Group has these classes" then item.items[2].initializer({ fontString = { SetTextToFit = function(_, counted) text = counted end } }) end
	end
	eq(text, "Priest (1)") -- two have a priest, one of them a mage as well
end)
local function posted(name, activity)
	return { kind = "group", key = name, name = name, source = "chat", at = 1000, activities = { activity or 7 }, chatText = "LFM", wants = { healer = true, tank = false, dps = false } }
end
test("the mark of an alert goes along when a search finds the writer's listing", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 3) })
	ns.Window.Toggle()
	game.wait(20) game.fire("LFG_LIST_SEARCH_FAILED")
	ns.Board.AddChat(posted("Ann Oak"))
	game.wait(5)
	ns.Window.Open("Ann Oak", "groups") game.wait(0)
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	eq({ line_ids(frame), frame.List.lines[2].Selected:IsShown(), frame.List.scrolledTo }, { { "groups", "Party-1", "players" }, true, "Party-1" })
end)
test("a category that was not searched has no age, and opening on it searches", function()
	local ns, game, frame, searches = open_window({ [1] = found("Ann Oak", 1, 3) })
	game.C_LFGList.GetAvailableCategories = function() return { 2, 114 } end
	game.C_LFGList.GetAvailableActivities = function(category) return category == 2 and { 7 } or { 70 } end
	game.fire("LFG_LIST_AVAILABILITY_UPDATE")
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(5)
	eq(frame.Status:GetText(), "Updated 5s ago")
	ns.Context.SetCategory(114)
	ns.Board.AddChat(posted("Bob Elm", 70)) game.wait(0)
	eq({ frame.Status:GetText(), line_ids(frame) }, { "", { "groups", "Bob Elm", "players" } })
	ns.Window.Toggle() ns.Window.Open()
	eq(searches(), 2)
end)
test("the button beside the close button opens the settings, and so does /cb options", function()
	local ns, game, frame = open_window({})
	local opened = 0
	ns.OpenSettings = function() opened = opened + 1 end
	frame.Settings.scripts.OnClick()
	for _, words in ipairs({ "options", " Settings " }) do game.SlashCmdList.CALLBOARD(words) end
	eq({ opened, ns.Window.IsOpen() }, { 3, true })
end)
test("a size saved when the window could be narrower is widened", function()
	local ns, _, frame = open_window({})
	local width
	frame.SetSize = function(_, w) width = w end
	ns.Account("window").width = 420
	ns.Window.Toggle()
	eq(width, 440)
end)
test("showing all levels from the empty list also updates what the activity box says", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 3) })
	ns.SetCharacter("allLevels", false)
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(3) game.wait(0)
	local before = frame.Activity.rebuilt or 0
	frame.Empty.Clear.scripts.OnClick() game.wait(0)
	eq({ ns.Character("allLevels"), frame.Activity.rebuilt, frame.Activity.selectionText() }, { true, before + 1, "All levels" })
end)
test("the tooltip says how many members it does not name", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 30) })
	game.C_LFGList.GetSearchResultPlayerInfo = function(_, i) return { name = "P" .. i, classFilename = "MAGE", level = 60 } end
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	local lines = tips(game)
	frame.List.lines[2].scripts.OnEnter()
	eq({ (table.concat(lines, "/"):find("Members (30/5):", 1, true)) ~= nil, (table.concat(lines, "/"):find("+20 more", 1, true)) ~= nil }, { true, true })
end)
local function seller_window()
	local ns, game, frame = open_window({ [1] = found("Low Seller", 1, 2), [2] = found("Ann Oak", 2, 3) })
	game.C_LFGList.GetSearchResultLeaderInfo = function(id) return { classFilename = "MAGE", level = id == 1 and 2 or 20 } end
	local said, sent, reports = {}, {}, {}
	game.UIErrorsFrame.AddExternalWarningMessage = function(_, line) said[#said + 1] = line end
	game.C_LFGList.ReportGroupAsAdvertisement = function(id) sent[#sent + 1] = id end
	game.Enum.ReportType = { Chat = 0, GroupFinderPosting = 4 }
	game.ReportInfo = { CreateReportInfoFromType = function(_, kind) return { kind = kind, SetGroupFinderSearchResultID = function(self, id) self.id = id end } end }
	game.PlayerLocation = { CreateFromChatLineID = function(_, line) return { line = line } end }
	game.C_ChatInfo.IsValidChatLine = function(line) return line ~= 88 end
	game.C_ReportSystem = { CanReportPlayer = function() return true end }
	game.ReportFrame = { ThankYouText = { IsShown = function() return false end }, IsShown = function() return false end, InitiateReport = function(_, info, name, place) reports[#reports + 1] = { info.kind, info.id or false, name, place and place.line or false } end }
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	return ns, game, frame, said, sent, reports
end
test("likely sellers wait folded at the bottom, and one click there reports and hides", function()
	local ns, game, frame, said, sent = seller_window()
	eq(line_ids(frame), { "groups", "Party-2", "players", "sellers" })
	frame.List.lines[4].scripts.OnClick() game.wait(0)
	eq(line_ids(frame), { "groups", "Party-2", "players", "sellers", "Party-1" })
	local row = frame.List.lines[5]
	eq(row.Action:GetText(), "Report")
	row.Action.scripts.OnEnter()
	row.Action.scripts.OnClick() game.wait(0)
	eq({ sent, said, ns.Account("hiddenPlayers"), line_ids(frame) },
		{ { 1 }, { "Reported Low Seller. You won't see them again." }, { ["Low Seller"] = true }, { "groups", "Party-2", "players" } })
	eq(#whispers, 0)
end)
test("when the game refuses the quick report, its report window opens and nobody is hidden", function()
	local ns, game, frame, said, _, reports = seller_window()
	game.C_LFGList.ReportGroupAsAdvertisement = function() game.fire("ADDON_ACTION_BLOCKED", "Callboard", "ReportGroupAsAdvertisement()") end
	frame.List.lines[4].scripts.OnClick() game.wait(0)
	frame.List.lines[5].Action.scripts.OnClick() game.wait(0)
	eq({ reports, said, ns.Account("hiddenPlayers") }, { { { 4, 1, "Low Seller", false } }, {}, {} })
end)
test("the row menu reports a listing as an advert or for another reason, and a chat post by its line", function()
	local ns, game, _, _, sent, reports = seller_window()
	local function items(entry)
		local root, by = menu(), {}
		game.MenuUtil.CreateContextMenu = function(_, build) build(nil, root) end
		ns.RowMenu.Open({}, entry)
		for _, item in ipairs(root.items) do if item.text then by[item.text] = item end end
		return by
	end
	local listed = items(ns.Listings.Read(2))
	listed["Report for something else"].isSelected()
	eq({ reports[1], #sent }, { { 4, 2, "Ann Oak", false }, 0 })
	listed["Report advert"].isSelected()
	eq({ sent, ns.Account("hiddenPlayers") }, { { 2 }, { ["Ann Oak"] = true } })
	local posted = items({ kind = "group", name = "Bob Elm", lineID = 77, activities = {} })
	eq({ posted["Report advert"] }, {})
	posted["Report"].isSelected()
	eq(reports[2], { 0, false, "Bob Elm", 77 })
	local recent = items({ kind = "player", name = "Cid Fir", activities = {} })
	eq({ recent["Report"], recent["Report advert"], recent["Report for something else"] }, {})
end)
test("one press of the Search key never asks a game that refuses twice", function()
	local ns, game = open_window({})
	local calls = 0
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(100)
	ns.Window.Toggle()
	game.C_LFGList.Search = function() calls = calls + 1 game.fire("ADDON_ACTION_BLOCKED", "Callboard", "Search()") end
	game.Callboard_Search()
	eq(calls, 1)
	game.Callboard_Search()
	eq(calls, 2)
end)
test("a second click after a report hits nobody else", function()
	local ns, game, frame, _, sent = seller_window()
	game.C_LFGList.GetSearchResultLeaderInfo = function() return { classFilename = "MAGE", level = 2 } end
	game.fire("LFG_LIST_SEARCH_RESULT_UPDATED", 2) game.wait(0.25) game.wait(0)
	eq(line_ids(frame), { "sellers" })
	frame.List.lines[1].scripts.OnClick() game.wait(0)
	frame.List.IsMouseOver = function() return true end
	local first = frame.List.lines[2].item.id
	frame.List.lines[2].Action.scripts.OnClick() game.wait(0)
	eq({ #sent, frame.List.lines[2].item.id == first, frame.List.lines[2].Action:IsEnabled() }, { 1, true, false })
end)
test("Ask never turns into Report under the pointer", function()
	local ns, game, frame = seller_window()
	frame.List.lines[4].scripts.OnClick() game.wait(0)
	frame.List.IsMouseOver = function() return true end
	game.C_LFGList.GetSearchResultLeaderInfo = function() return { classFilename = "MAGE", level = 2 } end
	game.fire("LFG_LIST_SEARCH_RESULT_UPDATED", 2) game.wait(0.25) game.wait(0)
	local row = frame.List.lines[2]
	eq({ row.item.id, row.Action:GetText() ~= "Report", row.Action:IsEnabled() }, { "Party-2", true, false })
end)
test("the report window opens only for the listing that was clicked, or a chat line the game still has", function()
	local ns, game, _, _, _, reports = seller_window()
	local entry = ns.Listings.Read(2)
	entry.partyGUID = "Party-Other"
	ns.RowMenu.Report(entry)
	ns.RowMenu.Report({ kind = "group", name = "Bob Elm", lineID = 88, activities = {} })
	eq({ #reports, game.complaint }, { 0, "This listing is gone." })
end)
test("a listing without a name is reported once and leaves the list", function()
	local ns, game, frame, said, sent = seller_window()
	local entry = ns.Listings.Read(1)
	entry.name = nil
	ns.RowMenu.ReportAdvert(entry) game.wait(0)
	eq({ #sent, #said, line_ids(frame), (ns.Listings.Read(1)) }, { 1, 1, { "groups", "Party-2", "players" } })
end)
test("a report Blizzard turns down is not passed off as sent", function()
	local ns, game, _, said = seller_window()
	ns.RowMenu.ReportAdvert(ns.Listings.Read(1))
	game.fire("REPORT_PLAYER_RESULT", 0, 4)
	eq({ #said, game.complaint }, { 1 })
	ns.RowMenu.ReportAdvert(ns.Listings.Read(2))
	game.fire("REPORT_PLAYER_RESULT", 2, 4)
	eq(game.complaint, "Blizzard didn't take the report.")
	game.complaint = nil
	game.fire("REPORT_PLAYER_RESULT", 2, 4)
	eq(game.complaint, nil)
end)
test("the Search key still searches with one press after an earlier refusal", function()
	local ns, game = open_window({})
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(100)
	local works = game.C_LFGList.Search
	game.C_LFGList.Search = function() game.fire("ADDON_ACTION_BLOCKED", "Callboard", "Search()") end
	game.Callboard_Search()
	ns.Window.Toggle()
	local calls = 0
	game.C_LFGList.Search = function() calls = calls + 1 end
	game.Callboard_Search()
	eq(calls, 1)
end)
test("a report turned down inside the click hides nobody and says only that", function()
	local ns, game, _, said = seller_window()
	game.C_LFGList.ReportGroupAsAdvertisement = function() game.fire("REPORT_PLAYER_RESULT", 2, 4) end
	ns.RowMenu.ReportAdvert(ns.Listings.Read(1))
	eq({ #said, game.complaint, ns.Account("hiddenPlayers") }, { 0, "Blizzard didn't take the report.", {} })
	game.complaint = nil
	game.C_LFGList.ReportGroupAsAdvertisement = function() game.fire("REPORT_PLAYER_RESULT", 0, 4) end
	ns.RowMenu.ReportAdvert(ns.Listings.Read(1))
	eq({ #said, ns.Account("hiddenPlayers"), game.complaint }, { 1, { ["Low Seller"] = true } })
end)
test("Ask never turns into Report under the pointer when only the mark changes", function()
	local ns, game, frame = seller_window()
	ns.SetAccount("hideSellers", false) game.wait(0.25) game.wait(0)
	frame.List.lines[1].scripts.OnClick() game.wait(0) frame.List.lines[1].scripts.OnClick() game.wait(0)
	ns.SetCharacter("collapsed", { sellers = true })
	local row for _, line in ipairs(frame.List.lines) do if line.item.id == "Party-1" then row = line end end
	eq(row.Action:GetText() ~= "Report", true)
	frame.List.IsMouseOver = function() return true end
	ns.SetAccount("hideSellers", true)
	ns.Window.QueueRefresh() game.wait(0.25) game.wait(0)
	eq({ row.item.id, row.Action:IsEnabled() }, { "Party-1", false })
end)
test("a listing that was taken down or changed its leader is not reported", function()
	local ns, game, _, said, sent = seller_window()
	local entry, info = ns.Listings.Read(1), game.C_LFGList.GetSearchResultInfo(1)
	game.C_LFGList.GetSearchResultInfo = function() return info end
	info.isDelisted = true
	ns.RowMenu.ReportAdvert(entry)
	info.isDelisted, info.leaderName = false, "New Leader"
	ns.RowMenu.ReportAdvert(entry)
	eq({ #sent, #said, ns.Account("hiddenPlayers") }, { 0, 0, {} })
	info.leaderName, entry.name = "Low Seller", nil -- the name came late
	ns.RowMenu.ReportAdvert(entry)
	eq(#sent, 1)
end)
test("a quick report leaves no open report window thanking for another one", function()
	local ns, game, _, said, sent, reports = seller_window()
	local told = {}
	game.ReportFrame.IsShown = function() return true end
	game.UIErrorsFrame.AddExternalErrorMessage = function(_, text) told[#told + 1] = text end
	ns.RowMenu.ReportAdvert(ns.Listings.Read(1))
	ns.RowMenu.Report(ns.Listings.Read(1)) -- a comment written about somebody else would go along
	eq({ #sent, #said, reports, told }, { 0, 0, {}, { ns.L.REPORT_OPEN, ns.L.REPORT_OPEN } })
	game.ReportFrame.ThankYouText.IsShown = function() return true end -- sent, but its comment is still there
	ns.RowMenu.Report(ns.Listings.Read(1))
	ns.RowMenu.ReportAdvert(ns.Listings.Read(1))
	eq({ #sent, #reports, #told }, { 1, 0, 3 })
end)
test("a report that went through counts, whatever else is blocked during it", function()
	local ns, game, _, said = seller_window()
	game.C_LFGList.ReportGroupAsAdvertisement = function() game.fire("REPORT_PLAYER_RESULT", 0, 4) game.fire("ADDON_ACTION_FORBIDDEN", "Callboard", "Other()") end
	ns.RowMenu.ReportAdvert(ns.Listings.Read(1))
	eq(#said, 1)
end)
test("a row's tooltip stands beside the window, on the side with more room", function()
	local _, game, frame = open_window({ [1] = found("Ann Oak", 1, 3) })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	local row, placed = frame.List.lines[2], nil
	game.GameTooltip.SetOwner = function(_, _, anchor, x) placed = { anchor, x } end
	game.UIParent.GetWidth = function() return 1000 end
	frame.GetLeft, frame.GetRight, row.GetLeft, row.GetRight = function() return 100 end, function() return 560 end, function() return 110 end, function() return 530 end
	frame.GetCenter = function() return 330, 5 end
	row.scripts.OnEnter()
	eq(placed, { "ANCHOR_RIGHT", 30 })
	frame.GetCenter = function() return 700, 5 end
	row.scripts.OnEnter()
	eq(placed, { "ANCHOR_LEFT", -10 })
end)
test("a tooltip names the leader and the roles once, and says how full the group is", function()
	local _, game, frame = open_window({ [1] = found("Ann Oak", 1, 2) })
	local roles = { "DAMAGER", "DAMAGER" }
	game.C_LFGList.GetSearchResultLeaderInfo = function() return { classFilename = "MAGE", level = 24, areaName = "Westfall" } end
	game.C_LFGList.GetSearchResultPlayerInfo = function(_, i) return { name = i == 1 and "Ann Oak" or "Bob Elm", classFilename = "MAGE", level = 24, assignedRole = roles[i], areaName = "Westfall" } end
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	local lines = tips(game)
	frame.List.lines[2].scripts.OnEnter()
	local text = table.concat(lines, "/")
	eq({ text:find("Leader:", 1, true) or "no", text:find("0 healer", 1, true) or "no", text:find("Members (2/5):", 1, true) ~= nil, text:find("5s ago", 1, true) ~= nil, text:find('"hi"', 1, true) ~= nil }, { "no", "no", true, true, true })
	roles[2] = "NONE"
	for i = #lines, 1, -1 do lines[i] = nil end
	frame.List.lines[2].scripts.OnEnter()
	eq(table.concat(lines, "/"):find("0 healer", 1, true) ~= nil, true)
end)
test("the tooltip of a button stands beside the window as well", function()
	local _, game, frame = open_window({ [1] = found("Ann Oak", 1, 3) })
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	local button, placed = frame.List.lines[2].Action, nil
	game.GameTooltip.SetOwner = function(_, _, anchor, x) placed = { anchor, x } end
	game.UIParent.GetWidth = function() return 1000 end
	frame.GetLeft, frame.GetRight, button.GetLeft, button.GetRight = function() return 100 end, function() return 560 end, function() return 430 end, function() return 526 end
	frame.GetCenter = function() return 330, 5 end
	button.scripts.OnEnter()
	eq(placed, { "ANCHOR_RIGHT", 34 })
	frame.GetCenter = function() return 700, 5 end
	button.scripts.OnEnter()
	eq(placed, { "ANCHOR_LEFT", -330 })
end)
test("the tooltip says how long the player is saved to a raid", function()
	local ns, game, frame = open_window({ [1] = found("Ann Oak", 1, 3) })
	ns.Access.Lock = function() return { done = 1, total = 3, ends = game.now + 90000 } end
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") game.wait(0)
	local lines = tips(game)
	frame.List.lines[2].scripts.OnEnter()
	eq(table.concat(lines, "/"):find("Deadmines: saved for 1d, 1 of 3 bosses down.", 1, true) ~= nil, true)
end)

test("the channel must still be the one in the post prompt when Enter is pressed", function()
	for _, change in ipairs({ { 4, "Trade", false }, { 5, "LookingForGroup", false }, { 4, "LookingForGroup", true }, {} }) do
		local ns, game, frame = open_window({})
		click_menu(frame.ListYourself)[4].isSelected()
		local box = game.made.CallboardPrompt
		local original = game.GetChannelList
		game.GetChannelList = function() return unpack(change) end
		box.Edit:SetText("LFM Scholo")
		box.Edit.scripts.OnEnterPressed(box.Edit)
		eq({ #whispers, ns.Contacts.PostWait(), box:IsShown(), box.Edit:GetText() }, { 0, 0, true, "LFM Scholo" })
		assert(game.complaint and game.complaint == ns.L.CHANNEL_CHANGED)
		game.GetChannelList = original
		box.Edit.scripts.OnEnterPressed(box.Edit)
		eq(whispers, { { "LFM Scholo", 4 } })
	end
end)

test("a stale Ask button cannot send after the party, leader or listing changes", function()
	for _, change in ipairs({ "leader", "party", "gone", "unknown" }) do
		local results = { [1] = found("Ann Oak", 1, 3) }
		local _, game, frame = open_window(results)
		game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
		game.wait(0)
		local button = frame.List.lines[2].Action
		if change == "leader" then results[1].leaderName = "Ann Ash"
		elseif change == "party" then results[1].partyGUID = "Party-2"
		elseif change == "gone" then results[1].isDelisted = true
		else results[1].leaderName = SECRET end
		button.scripts.OnClick()
		eq({ #whispers, game.complaint }, { 0, "This listing is gone." })
	end
end)

test("an old Invite action cannot target someone who is no longer listed", function()
	local results = { [1] = found("Ann Oak", 1, 1) }
	local ns, game = open_window(results)
	game.fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	local entry = ns.Listings.Read(1)
	local invited = 0
	game.C_PartyInfo.InviteUnit = function() invited = invited + 1 end
	results[1] = nil
	eq({ ns.Contacts.Invite(entry, true), invited }, { false, 0 })
end)
