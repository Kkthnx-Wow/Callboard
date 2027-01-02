--[[
	Addon: Callboard
	File: UI/Window.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: The main window. It is built when first opened and does nothing while closed.
]]

local _, ns = ...
local L = ns.L
local Rows, Context, Listings, FilterMenu = ns.Rows, ns.Context, ns.Listings, ns.FilterMenu
local Contacts, RowMenu, Prompt = ns.Contacts, ns.RowMenu, ns.Prompt

local Window = {}
ns.Window = Window

local WIDTH, HEIGHT, MIN_WIDTH, MIN_HEIGHT, MAX_WIDTH, MAX_HEIGHT = 458, 535, 440, 360, 800, 1000
local WIDE = 560 -- from here on a row has room for the classes of a group
local TITLE_HEIGHT, LIST_TOP, LIST_BOTTOM = 21, 106, 36
local MARGIN, GAP = 12, 10
local SCROLL_BAR_WIDTH = 16
local TICK = 5
local SEARCH_AGAIN_AFTER = 60
local OLD_AFTER = 180
local GATHER = 0.25
local SETTINGS_ATLAS = "questlog-icon-setting"
local ROLES = { "tank", "healer", "dps" }

local frame
local isBuilt = false
local shown = {} -- what the list holds, top to bottom
local drawQueued, reorder, orderWaits = false, false, false
local selected, scrollWaits -- the row an alert was about

-- Drawing the list

local function SameOrder(items)
	if #items ~= #shown then
		return false
	end
	for i, item in ipairs(items) do
		if item.id ~= shown[i].id then
			return false
		end
	end
	return true
end

local function FillLine(line, item)
	if item.isHeader then
		Rows.FillHeader(line, item)
	else
		Rows.Fill(line, item, GetTime(), selected, frame:GetWidth() >= WIDE and ns.Account("showClasses"))
	end
end

-- Rows never move under the pointer: until it leaves, only their words change.
local function Place(items)
	local same = SameOrder(items)
	local hold = not same and not reorder and #items > 0 and frame.List:IsMouseOver()
	reorder, orderWaits = false, hold
	if not same and not hold then
		shown = items
		frame.List:SetDataProvider(CreateDataProvider(items), ScrollBoxConstants.RetainScrollPosition)
		return
	end
	local current = {}
	for _, item in ipairs(items) do
		current[item.id] = item
	end
	for _, item in ipairs(shown) do
		local new = current[item.id]
		if new and new.seller ~= item.seller then
			new = nil -- or its button would turn from Ask into Report
		end
		item.gone = new == nil
		if new then
			item.entry, item.count, item.collapsed = new.entry, new.count, new.collapsed
		end
	end
	frame.List:ForEachFrame(FillLine)
end

local function UpdateRoles(context)
	local ticked = context.leading and (context.needs or {}) or context.roles
	frame.RoleLabel:SetText(context.leading and L.I_NEED or L.I_AM)
	for _, box in ipairs(frame.RoleBoxes) do
		box:SetChecked(ticked[box.role] or false)
		box.tip = context.leading and L.I_NEED_TIP or L.I_AM_TIP
	end
	frame.Level:SetText(L.MY_LEVEL:format(context.level))
end

local function IsOld()
	local age = Listings.Age(GetTime())
	return age ~= nil and age > OLD_AFTER
end

local function UpdateSearchButton(context)
	local canChoose = ns.Activities.HasCategory(context.category)
	local canSearch = canChoose and Listings.CanSearch()
	frame.Search:SetEnabled(canSearch)
	if canSearch and (Context.IsStale() or IsOld()) then
		frame.Search:LockHighlight()
	else
		frame.Search:UnlockHighlight()
	end
	frame.Activity:SetEnabled(canChoose)
end

local REMEDIES = { levels = L.SHOW_ALL_LEVELS, languages = L.SEARCH_LANGUAGES, filters = L.CLEAR_FILTERS }

local function UpdateNotice(result, state, isEmpty)
	local notice, remedy = Rows.Notice(result, state)
	local problem = isEmpty and ns.Activities.WhyEmpty()
	if problem then
		notice, remedy = problem, nil
	elseif notice == L.EMPTY_NONE and Context.IsStale() then
		notice = L.EMPTY_READY -- what was searched is not what is chosen now
	elseif notice == L.EMPTY_NONE and not Context.HasAllLanguages() then
		notice, remedy = L.EMPTY_LANGUAGE, "languages"
	end
	frame.Empty:SetShown(isEmpty)
	frame.Empty.Text:SetText(notice)
	frame.Empty.remedy = remedy
	frame.Empty.Clear:SetShown(remedy ~= nil)
	frame.Empty.Clear:SetEnabled(remedy ~= "languages" or Listings.CanSearch())
	frame.Empty.Clear:SetText(REMEDIES[remedy or "filters"])
	frame.Empty.Spinner:SetShown(state == "searching")
	local age = result.listingState == "ready" and Listings.Age(GetTime()) -- another category's search says nothing here
	if notice and not isEmpty then
		frame.Status:SetText(notice)
	else
		frame.Status:SetText(age and L.UPDATED:format(Rows.Age(age)) or "")
	end
end

local function CanListYourself()
	if InCombatLockdown() then
		return false, L.NOT_IN_COMBAT
	elseif not LFGParentFrame then
		return false, L.LIST_NOT_READY
	end
	return true
end

-- Waits for a running search, because its answer moves the rows once more.
local function ScrollToSelected(state)
	if scrollWaits and state ~= "searching" then
		scrollWaits = false
		frame.List:ScrollToElementDataByPredicate(function(item)
			return item.id == selected
		end)
	end
end

local function HasRows(items)
	for _, item in ipairs(items) do
		if item.entry then
			return true
		end
	end
	return false
end

-- A post gets another row when a search finds its writer's listing. The mark goes along.
local function FollowSelected(items)
	for _, item in ipairs(items) do
		if item.id == selected then
			return
		end
	end
	for _, item in ipairs(items) do
		if item.entry and item.entry.source == "both" and item.entry.name == selected then
			selected = item.id
			return
		end
	end
end

local function DrawNow()
	local now, state = GetTime(), Listings.State()
	local context = Context.Build(now)
	local isRecentFolded = Rows.IsFolded("recent", ns.Character("collapsed"))
	local result = ns.Board.Build(context, ns.Character("filters"), now, isRecentFolded)
	local items = Rows.Items(result, context.leading, ns.Character("collapsed"))
	if selected then
		FollowSelected(items)
	end
	Place(items)
	UpdateRoles(context)
	UpdateSearchButton(context)
	local isEmpty = #result.groups + #result.players == 0
	UpdateNotice(result, state, isEmpty and not HasRows(items))
	FilterMenu.UpdateFilters(frame.Filters)
	local left, filters = frame.Level:GetLeft(), frame.Filters:GetLeft() -- long words can push them together
	frame.Level:SetShown(not left or not filters or left + frame.Level:GetStringWidth() + 4 <= filters)
	frame.Alerts:SetChecked(ns.Account("alerts"))
	local isIdle = ns.Account("alerts") and not next(Context.AllPicks()) -- ticked, but with nothing to watch
	frame.AlertsLabel:SetFontObject(isIdle and "GameFontDisableSmall" or "GameFontHighlightSmall")
	ScrollToSelected(state)
	return #items
end
local DrawTimed = ns.Timed("list", DrawNow)

local function Draw()
	drawQueued = false
	if frame:IsShown() then
		DrawTimed()
	end
end

-- However often it is called, the window draws once, on the next frame.
-- With newOrder, rows may move even under the pointer: the player asked for it.
function Window.QueueRefresh(newOrder)
	if not Window.IsOpen() then
		return
	end
	reorder = reorder or newOrder or false
	if not drawQueued then
		drawQueued = true
		C_Timer.After(0, Draw)
	end
end

local function QueueNewOrder()
	Window.QueueRefresh(true)
end

-- Building the frame

-- Next to a row or its button a tooltip would cover Search and Filters.
local function BesideWindow(owner)
	if frame:GetCenter() > UIParent:GetWidth() / 2 then
		return "ANCHOR_LEFT", frame:GetLeft() - owner:GetLeft()
	end
	return "ANCHOR_RIGHT", frame:GetRight() - owner:GetRight()
end

local function ShowTip(owner, title, text, anchor, offset)
	GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT", offset or 0)
	GameTooltip_SetTitle(GameTooltip, title)
	GameTooltip_AddNormalLine(GameTooltip, text)
	GameTooltip:Show()
end

local function HideTip()
	GameTooltip:Hide()
end

local function SavePlace()
	frame:StopMovingOrSizing()
	frame:SetUserPlaced(false)
	local place = ns.Account("window")
	place.left, place.top = frame:GetLeft(), frame:GetTop()
	place.width, place.height = frame:GetSize()
end

local function RestorePlace()
	local place = ns.Account("window")
	frame:SetSize(math.max(place.width or WIDTH, MIN_WIDTH), place.height or HEIGHT)
	frame:ClearAllPoints()
	if place.left and place.top then
		frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", place.left, place.top)
	else
		frame:SetPoint("CENTER")
	end
end

function Window.ResetPlace()
	wipe(ns.Account("window"))
	if frame then
		RestorePlace()
	end
end

local function BuildArt()
	local stone = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
	stone:SetAtlas("groupfinder-Stat-StoneBG")
	stone:SetPoint("TOPLEFT", 2, -TITLE_HEIGHT)
	stone:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -2, -LIST_TOP)

	local inset = CreateFrame("Frame", nil, frame)
	inset:SetPoint("TOPLEFT", 4, -LIST_TOP)
	inset:SetPoint("BOTTOMRIGHT", -4, LIST_BOTTOM)
	local back = inset:CreateTexture(nil, "BACKGROUND")
	back:SetAtlas("groupfinder-background")
	back:SetPoint("TOPLEFT", 3, -3)
	back:SetPoint("BOTTOMRIGHT", -3, 3)
	local border = inset:CreateTexture(nil, "BORDER")
	border:SetAtlas("common-insideframe")
	border:SetAllPoints()
	frame.Inset = inset
end

-- The frame's border lies above plain children, so the button stands as high as the close button.
local function BuildSettingsButton()
	local button = CreateFrame("Button", nil, frame)
	button:SetSize(16, 16)
	button:SetPoint("RIGHT", frame.CloseButton, "LEFT", -2, 0)
	button:SetFrameLevel(frame.CloseButton:GetFrameLevel())
	button:SetNormalAtlas(SETTINGS_ATLAS)
	button:SetHighlightAtlas(SETTINGS_ATLAS, "ADD")
	button:SetScript("OnClick", function()
		HideTip()
		ns.OpenSettings()
	end)
	button:SetScript("OnEnter", function()
		GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
		GameTooltip_SetTitle(GameTooltip, L.SETTINGS)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", HideTip)
	frame.Settings = button
end

local SEARCH_TIPS = { searching = L.EMPTY_SEARCHING, locked = L.EMPTY_LOCKED }

local function BuildSearchRow()
	frame.Search = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.Search:SetSize(84, 24)
	frame.Search:SetPoint("TOPRIGHT", -MARGIN, -34)
	frame.Search:SetText(L.SEARCH)
	frame.Search:SetMotionScriptsWhileDisabled(true)
	frame.Search:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		HideTip()
		Context.Search()
	end)
	frame.Search:SetScript("OnEnter", function(button)
		if not ns.Character("category") then
			ShowTip(button, L.SEARCH, L.SEARCH_CHOOSE_TIP)
		elseif not Listings.CanSearch() then
			ShowTip(button, L.SEARCH, SEARCH_TIPS[Listings.State()] or L.SEARCH_WAIT_TIP)
		elseif not Listings.Age(GetTime()) then
			return
		elseif Context.IsStale() then
			ShowTip(button, L.SEARCH, L.SEARCH_STALE_TIP)
		elseif IsOld() then
			ShowTip(button, L.SEARCH, L.SEARCH_OLD_TIP:format(Rows.Age(Listings.Age(GetTime()))))
		end
	end)
	frame.Search:SetScript("OnLeave", HideTip)

	frame.Category = CreateFrame("DropdownButton", nil, frame, "WowStyle1DropdownTemplate")
	frame.Category:SetPoint("TOPLEFT", 68, -34)
	frame.Activity = CreateFrame("DropdownButton", nil, frame, "WowStyle1DropdownTemplate")
	frame.Activity:SetPoint("LEFT", frame.Category, "RIGHT", GAP, 0)
	frame.Activity:SetPoint("RIGHT", frame.Search, "LEFT", -GAP, 0)
	FilterMenu.SetupCategory(frame.Category, function()
		FilterMenu.Rebuild(frame.Activity)
	end)
	FilterMenu.SetupActivities(frame.Activity)
end

local function BuildRoleBox(role, left)
	local box = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
	box.role = role
	box:SetSize(24, 24)
	box:SetPoint("LEFT", left, "RIGHT", left == frame.RoleLabel and 4 or 26, 0)
	box:SetHitRectInsets(0, -20, 0, 0)
	local icon = box:CreateTexture(nil, "ARTWORK")
	icon:SetAtlas(Rows.ROLE_ATLASES[role])
	icon:SetSize(18, 18)
	icon:SetPoint("LEFT", box, "RIGHT", 1, 0)
	box:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		Context.ToggleRole(role)
	end)
	box:SetScript("OnEnter", function()
		ShowTip(box, L.ROLE_NAMES[role], box.tip)
	end)
	box:SetScript("OnLeave", HideTip)
	return box
end

local function BuildRoleRow()
	frame.RoleLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	frame.RoleLabel:SetPoint("LEFT", frame, "TOPLEFT", MARGIN + 10, -84)
	frame.RoleBoxes = {}
	local left = frame.RoleLabel
	for i, role in ipairs(ROLES) do
		left = BuildRoleBox(role, left)
		frame.RoleBoxes[i] = left
	end
	frame.Level = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	frame.Level:SetPoint("LEFT", left, "RIGHT", 34, 0) -- further than the next box, or it reads as the icon's label

	frame.Filters = CreateFrame("DropdownButton", nil, frame, "WowStyle1FilterDropdownTemplate")
	frame.Filters:SetPoint("RIGHT", frame, "TOPRIGHT", -MARGIN - 4, -84)
	FilterMenu.SetupFilters(frame.Filters)
end

local function OnLineLeave()
	HideTip()
	if orderWaits then
		Window.QueueRefresh()
	end
end

local function InitHeader(header, item)
	header:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		local collapsed = ns.Character("collapsed")
		collapsed[item.id] = not collapsed[item.id] or nil
		QueueNewOrder()
	end)
	header:SetScript("OnLeave", OnLineLeave)
	FillLine(header, item)
end

local function ShowActionTip(button, item)
	local entry = item.entry
	local function Show(title, text)
		ShowTip(button, title, text, BesideWindow(button))
	end
	local action = Contacts.Action(entry, time())
	local problem = item.gone and L.GONE or action.problem
	if problem then
		Show(button:GetText(), problem)
	elseif action.reports then
		Show(L.REPORT_ADVERT, L.REPORT_ADVERT_TIP)
	elseif action.answers then
		Show(button:GetText(), L.WHISPER_TO:format(entry.name))
	elseif entry.kind == "group" then
		Show(L.WILL_WHISPER:format(entry.name), ns.Messages.Message(entry))
	elseif Contacts.WhispersToo(entry) then
		Show(L.ALSO_WHISPERS:format(entry.name), ns.Messages.Message(entry))
	end
end

local function InitAction(button, item)
	button:SetMotionScriptsWhileDisabled(true)
	button:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		local action = Contacts.Action(item.entry, time())
		if item.gone or not action.enabled then
			return
		end
		if action.reports then
			RowMenu.ReportAdvert(item.entry)
		elseif action.answers then
			RowMenu.Whisper(item.entry.name)
		elseif item.entry.kind == "player" then
			Contacts.Invite(item.entry)
		else
			Contacts.Ask(item.entry)
		end
	end)
	button:SetScript("OnEnter", function()
		ShowActionTip(button, item)
	end)
	button:SetScript("OnLeave", OnLineLeave)
end

local function InitRow(row, item)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:SetScript("OnClick", function(_, button)
		if button == "RightButton" then
			HideTip()
			RowMenu.Open(row, item.entry)
		elseif IsShiftKeyDown() and item.entry.name then
			HideTip()
			RowMenu.Hide(item.entry.name)
		end
	end)
	InitAction(row.Action, item)
	row:SetScript("OnEnter", function()
		Rows.ShowTooltip(row, item, BesideWindow(row))
	end)
	row:SetScript("OnLeave", OnLineLeave)
	FillLine(row, item)
end

local function BuildList()
	local list = CreateFrame("Frame", nil, frame.Inset, "WowScrollBoxList")
	local bar = CreateFrame("EventFrame", nil, frame.Inset, "MinimalScrollBar")
	bar:SetPoint("TOPLEFT", list, "TOPRIGHT", 4, -4)
	bar:SetPoint("BOTTOMLEFT", list, "BOTTOMRIGHT", 4, 4)
	local view = CreateScrollBoxListLinearView()
	view:SetElementFactory(function(factory, item)
		if item.isHeader then
			factory("CallboardHeaderTemplate", InitHeader)
		else
			factory("CallboardRowTemplate", InitRow)
		end
	end)
	ScrollUtil.InitScrollBoxListWithScrollBar(list, bar, view)
	local topLeft = CreateAnchor("TOPLEFT", 4, -5)
	ScrollUtil.AddManagedScrollBarVisibilityBehavior(list, bar,
		{ topLeft, CreateAnchor("BOTTOMRIGHT", -8 - SCROLL_BAR_WIDTH, 5) },
		{ topLeft, CreateAnchor("BOTTOMRIGHT", -4, 5) })
	frame.List = list
end

local function BuildEmpty()
	local empty = CreateFrame("Frame", nil, frame.Inset)
	empty:SetAllPoints()
	empty.Text = empty:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	empty.Text:SetPoint("CENTER", 0, 20)
	empty.Text:SetWidth(300)
	empty.Clear = CreateFrame("Button", nil, empty, "UIPanelButtonTemplate")
	empty.Clear:SetSize(160, 24)
	empty.Clear:SetPoint("TOP", empty.Text, "BOTTOM", 0, -GAP)
	empty.Clear:SetScript("OnClick", function()
		if empty.remedy == "levels" then
			Context.ToggleAllLevels()
			FilterMenu.Rebuild(frame.Activity) -- its text names the levels
		elseif empty.remedy == "languages" then
			Context.ToggleAllLanguages()
			Context.Search()
		else
			Context.ClearFilters()
		end
	end)
	empty.Spinner = CreateFrame("Frame", nil, empty, "LoadingSpinnerTemplate")
	empty.Spinner:SetPoint("BOTTOM", empty.Text, "TOP", 0, GAP)
	frame.Empty = empty
end

local function BuildAlertsBox()
	local box = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
	box:SetSize(24, 24)
	box:SetPoint("BOTTOMLEFT", 8, 7)
	local label = box:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	label:SetPoint("LEFT", box, "RIGHT", 1, 0)
	label:SetText(L.ALERTS)
	box:SetHitRectInsets(0, -label:GetStringWidth(), 0, 0)
	box:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		ns.SetAccount("alerts", not ns.Account("alerts"))
		ns.Fire("SETTING_CHANGED", "alerts")
		if ns.Account("alerts") and not next(Context.AllPicks()) then
			UIErrorsFrame:AddExternalErrorMessage(L.ALERTS_NEED_PICKS)
		end
	end)
	box:SetScript("OnEnter", function()
		ShowTip(box, L.ALERTS, next(Context.AllPicks()) and L.ALERTS_TIP or L.ALERTS_NEED_PICKS)
	end)
	box:SetScript("OnLeave", HideTip)
	frame.Alerts, frame.AlertsLabel = box, label
	return label
end

local POST_NOTE_HEIGHT = 32 -- two lines
local posted = {} -- the player's last post and the facts it was written for
-- Changing zones can give a channel's number to another one while the prompt is open.
local function IsSameChannel(channelID, channelName)
	local channels = { GetChannelList() }
	for i = 1, #channels, 3 do
		if channels[i] == channelID then
			return channels[i + 1] == channelName and not channels[i + 2]
		end
	end
	return false
end

local function PostIn(channelID, channelName)
	local advert = ns.Messages.Advert(Context.Build(GetTime()))
	Prompt.Show(L.POST_IN:format(channelName), posted.advert == advert and posted.text or advert, L.POST, function(text)
		if not IsSameChannel(channelID, channelName) then
			UIErrorsFrame:AddExternalErrorMessage(L.CHANNEL_CHANGED)
			return false
		end
		posted.advert, posted.text = advert, text
		return Contacts.Post(channelID, text)
	end, function(text)
		return L.POST_NOTE:format(channelName), strtrim(text) ~= ""
	end, POST_NOTE_HEIGHT)
end

-- Only opens the window, which Blizzard's own code then does. Choosing its tab for the player would run
-- the listing page as ours, and the game would block Update there afterwards.
local function OpenListing()
	if not CanListYourself() then
		return
	end
	ShowUIPanel(LFGParentFrame)
	if not LFGListingFrame:IsShown() then
		UIErrorsFrame:AddExternalWarningMessage(L.CHOOSE_LISTING_TAB)
	end
end

local function AddListing(root)
	local canList = CanListYourself()
	if not C_LFGList.HasActiveEntryInfo() then
		root:CreateButton(L.LIST_IN_FINDER, OpenListing):SetEnabled(canList)
		return
	end
	local mayEdit = LFGListingUtil_CanEditListing ~= nil and LFGListingUtil_CanEditListing()
	root:CreateButton(L.EDIT_LISTING, OpenListing):SetEnabled(canList and mayEdit)
	-- The game accepts this only from a click.
	root:CreateButton(L.REMOVE_LISTING, function()
		C_LFGList.RemoveListing()
	end):SetEnabled(mayEdit)
end

local function OpenListMenu(button)
	MenuUtil.CreateContextMenu(button, function(_, root)
		AddListing(root)
		local wait = Contacts.PostWait()
		root:CreateTitle(wait > 0 and L.POST_IN_CHAT_WAIT:format(wait) or L.POST_IN_CHAT)
		local channels = { GetChannelList() } -- number, name and whether it is off, for each
		for i = 1, #channels, 3 do
			if not channels[i + 2] then
				root:CreateButton(channels[i + 1], function()
					PostIn(channels[i], channels[i + 1])
				end):SetEnabled(Contacts.CanPost())
			end
		end
	end)
end

local function BuildBottomRow()
	local alertsLabel = BuildAlertsBox()
	local list = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	list:SetSize(120, 22)
	list:SetPoint("LEFT", alertsLabel, "RIGHT", GAP, 0)
	list:SetText(L.LIST_YOURSELF)
	list:SetScript("OnClick", function()
		HideTip()
		OpenListMenu(list)
	end)
	list:SetScript("OnEnter", function()
		local canList, problem = CanListYourself()
		ShowTip(list, L.LIST_YOURSELF, canList and L.LIST_YOURSELF_TIP or L.LIST_YOURSELF_TIP .. "\n\n" .. problem)
	end)
	list:SetScript("OnLeave", HideTip)
	frame.ListYourself = list

	frame.Status = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	frame.Status:SetJustifyH("RIGHT")
	frame.Status:SetWordWrap(true)
	frame.Status:SetMaxLines(2)
	frame.Status:SetPoint("TOPLEFT", list, "TOPRIGHT", GAP, 7) -- room for two lines of Chinese
	frame.Status:SetPoint("BOTTOMRIGHT", -26, 1)

	local grip = CreateFrame("Button", nil, frame, "PanelResizeButtonTemplate")
	grip:SetPoint("BOTTOMRIGHT", -4, 4)
	grip:Init(frame, MIN_WIDTH, MIN_HEIGHT, MAX_WIDTH, MAX_HEIGHT)
	grip.resizeStoppedCallback = function()
		SavePlace()
		Window.QueueRefresh()
	end
end

local ticker

local function OnShow()
	ns.Board.Expire(GetTime())
	PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
	ticker = C_Timer.NewTicker(TICK, function()
		ns.Board.Expire(GetTime())
		Window.QueueRefresh()
	end)
	QueueNewOrder()
end

local function OnHide()
	PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
	ticker:Cancel()
	frame:StopMovingOrSizing()
	selected, scrollWaits = nil, false
	RestorePlace() -- it may have stood in for Blizzard's window
end

local function Build()
	frame = CreateFrame("Frame", "CallboardFrame", UIParent, "PortraitFrameTemplate")
	_G.CallboardFrame = frame -- so Escape closes this one, also after a failed first try
	frame:Hide()
	frame:SetFrameStrata("MEDIUM")
	frame:SetToplevel(true)
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:SetResizable(true)
	frame:SetClampedToScreen(true)
	frame:SetTitle(L.TITLE)
	frame:SetTitleOffsets(58, -58) -- the template leaves room for the portrait on one side only
	frame.TitleContainer.TitleText:AdjustPointsOffset(0, 2) -- it sits two pixels too low in the bar
	frame:SetPortraitToAsset(ns.ICON)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", SavePlace)
	frame.CloseButton:SetScript("OnClick", function()
		frame:Hide()
	end)
	RestorePlace()
	BuildArt()
	BuildSettingsButton()
	BuildSearchRow()
	BuildRoleRow()
	BuildList()
	BuildEmpty()
	BuildBottomRow()
	frame:SetScript("OnShow", OnShow)
	frame:SetScript("OnHide", OnHide)
	table.insert(UISpecialFrames, "CallboardFrame") -- closes with Escape
	isBuilt = true
end

-- Opening and closing

function Window.IsOpen()
	return frame ~= nil and frame:IsShown()
end

-- Always called from a click or key press, so an old list may be searched again at once.
-- With an id, that row is marked and scrolled to, and its section ("groups" or "players") unfolded.
function Window.Open(id, section)
	if not isBuilt then -- or an error stopped the last try halfway
		Build()
	end
	ns.Activities.Request()
	if frame:IsShown() then -- opened by an alert, which may have changed the category
		FilterMenu.Rebuild(frame.Category)
		FilterMenu.Rebuild(frame.Activity)
	end
	frame:Show()
	if id then
		selected, scrollWaits = id, true
		if Rows.IsFolded(section, ns.Character("collapsed")) then
			ns.Character("collapsed")[section] = section == "recent" or nil
		end
		QueueNewOrder()
	end
	local age = Listings.Age(GetTime())
	local isOld = not age or age > SEARCH_AGAIN_AFTER or not ns.Board.IsSearched(ns.Character("category"))
	if isOld and not Listings.WasRefused() then
		Context.Search()
	end
end

-- Opens in the place of another window, this once.
function Window.OpenAt(left, top)
	Window.Open()
	if left and top then
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
	end
end

function Window.Toggle()
	if Window.IsOpen() then
		frame:Hide()
	else
		Window.Open()
	end
end

-- For a key of its own, so it must stay a direct answer to the press. The list opens to show what comes.
function Window.Search()
	local hasAsked = false
	if not Window.IsOpen() then
		local wasRefused = Listings.WasRefused()
		Window.Open()
		hasAsked = not wasRefused and Listings.WasRefused()
	end
	local state = Listings.State()
	if state == "searching" or hasAsked or not ns.Character("category") then
		return
	elseif Listings.CanSearch() then
		Context.Search()
	else
		UIErrorsFrame:AddExternalErrorMessage(SEARCH_TIPS[state] or L.SEARCH_WAIT_TIP)
	end
end

-- Here, because the languages load after Text.lua.
BINDING_NAME_CALLBOARD_TOGGLE = L.BINDING
BINDING_NAME_CALLBOARD_SEARCH = L.BINDING_SEARCH

function Callboard_Toggle()
	Window.Toggle()
end

function Callboard_Search()
	Window.Search()
end

-- The minimap button and the entry in the AddOns menu do the same.
function Window.OnIconClick(mouseButton)
	if mouseButton == "RightButton" then
		ns.OpenSettings()
	else
		Window.Toggle()
	end
end

function Callboard_OnCompartmentClick(_, mouseButton)
	Window.OnIconClick(mouseButton)
end

-- After a search the game sends news about many listings within a second. One redraw takes them in.
local drawsLater = false
ns.On("BOARD_CHANGED", function(byGame)
	if not byGame then
		Window.QueueRefresh()
	elseif not drawsLater and Window.IsOpen() then
		drawsLater = true
		C_Timer.After(GATHER, function()
			drawsLater = false
			Window.QueueRefresh()
		end)
	end
end)
ns.On("SETTING_CHANGED", function() Window.QueueRefresh() end)
ns.On("PEOPLE_CHANGED", function() Window.QueueRefresh() end)
ns.On("CONTACTS_CHANGED", function() Window.QueueRefresh() end)
ns.On("LISTINGS_STATE", QueueNewOrder)
ns.On("SEARCH_READY", function() Window.QueueRefresh() end)
ns.On("CONTEXT_CHANGED", function(byGame) Window.QueueRefresh(not byGame) end)
ns.On("ACTIVITIES_CHANGED", function()
	if Window.IsOpen() then
		FilterMenu.Rebuild(frame.Category)
		FilterMenu.Rebuild(frame.Activity)
		Window.QueueRefresh()
	end
end)
ns.RegisterEvent("QUEST_ACCEPTED", function() Window.QueueRefresh() end)
ns.RegisterEvent("QUEST_REMOVED", function() Window.QueueRefresh() end)
ns.RegisterEvent("PLAYER_REGEN_DISABLED", function() Window.QueueRefresh() end)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", function() Window.QueueRefresh() end)
