--[[
	Addon: Callboard
	File: UI/FilterMenu.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: The contents of the window's three menus.
]]

local _, ns = ...
local L = ns.L
local Context = ns.Context

local FilterMenu = {}
ns.FilterMenu = FilterMenu

local MENU_HEIGHT = 420
local LEVEL_SPANS = { 2, 5, 10 }
local PLAYSTYLES = 4
local SOURCES = { { false, L.ANYWHERE }, { "listing", L.FROM_LISTINGS }, { "chat", L.FROM_CHAT } }
local SWITCHES = {
	{ "needsMyRole", L.NEEDS_MY_ROLE }, { "hasTank", L.HAS_TANK, "group" }, { "hasHealer", L.HAS_HEALER, "group" },
	{ "noBosses", L.NO_BOSSES, "group" }, { "noMyClass", L.NO_MY_CLASS, "group" }, { "friendsOnly", L.FRIENDS_ONLY },
	{ "welcomesNew", L.WELCOMES_NEW },
}

-- A scrolling menu rebuilt while open draws new lines over the old ones, so it is closed and opened again.
function FilterMenu.Rebuild(dropdown)
	if dropdown:IsMenuOpen() then
		dropdown:CloseMenu()
		dropdown:OpenMenu()
	else
		dropdown:GenerateMenu()
	end
end

-- What to search

function FilterMenu.SetupCategory(dropdown, onPicked)
	dropdown:SetDefaultText(L.CATEGORY)
	dropdown:SetupMenu(function(_, root)
		local problem = ns.Activities.WhyEmpty()
		if problem then
			root:CreateTitle(problem)
		end
		for _, category in ipairs(ns.Activities.Categories()) do
			root:CreateRadio(category.name, function(id)
				return ns.Character("category") == id
			end, function(id)
				Context.SetCategory(id)
				onPicked()
			end, category.id)
		end
	end)
end

local function ActivityText()
	local picks = Context.Picks()
	local first = next(picks)
	if not first then
		return ns.Character("allLevels") and L.ALL_ACTIVITIES or L.ALL_FOR_LEVEL
	elseif next(picks, first) then
		local count = 0
		for _ in pairs(picks) do
			count = count + 1
		end
		return L.PICKED:format(count)
	end
	local info = ns.Activities.Info(first)
	return info and info.name or L.UNKNOWN_ACTIVITY
end

function FilterMenu.SetupActivities(dropdown)
	dropdown:SetDefaultText(L.ALL_ACTIVITIES)
	dropdown:SetSelectionText(ActivityText)
	dropdown:SetupMenu(function(_, root)
		local picks, level = Context.Picks(), UnitLevel("player")
		root:SetScrollMode(MENU_HEIGHT)
		root:CreateCheckbox(L.SHOW_ALL_LEVELS, function()
			return ns.Character("allLevels")
		end, function()
			Context.ToggleAllLevels()
			C_Timer.After(0, function()
				FilterMenu.Rebuild(dropdown)
			end)
		end)
		root:CreateButton(L.CLEAR_PICKS, Context.ClearPicks):SetEnabled(function()
			return next(Context.Picks()) ~= nil
		end)
		root:CreateDivider()
		local ids, hidden = ns.Activities.InCategory(ns.Character("category")), 0
		for _, id in ipairs(ids) do
			if picks[id] or ns.Character("allLevels") or ns.Activities.FitsLevel(id, level) then
				root:CreateCheckbox(ns.Rows.ActivityLabel(ns.Activities.Info(id)), function(pick)
					return Context.Picks()[pick] == true
				end, Context.TogglePick, id)
			else
				hidden = hidden + 1
			end
		end
		if hidden > 0 and hidden == #ids then
			root:CreateTitle(L.EMPTY_LEVELS:format(hidden))
		end
	end)
end

-- What to show of it

local choices = {} -- every line of the open filter menu that gets a number, as Board.Counts takes them
local counts, countedAt

-- The menu sets up its lines again after every click, all within one frame.
local function CountOf(index)
	local now = GetTime()
	if countedAt ~= now then
		for _, choice in ipairs(choices) do
			if choice[1] == "hasClasses" then -- a group needs all that are ticked, so this one counts with them
				choice[2] = CopyTable(ns.Character("filters").hasClasses or {})
				choice[2][choice.class] = true
			end
		end
		counts, countedAt = ns.Board.Counts(Context.Build(now), ns.Character("filters"), choices), now
	end
	return counts[index]
end

ns.On("CONTEXT_CHANGED", function()
	countedAt = nil
end)

-- kind: the filter is about groups or about players only, so only they are counted.
-- A player's class counts alone, also while others are ticked.
local function AddCount(line, text, key, value, kind, class)
	local index = #choices + 1
	choices[index] = { key, value, kind, class = class }
	line:AddInitializer(function(button)
		local count = CountOf(index)
		if count then
			button.fontString:SetTextToFit(L.COUNTED:format(text, count))
		end
	end)
end

local function AddLevels(root)
	local menu = root:CreateButton(L.LEVEL_RANGE)
	local function IsSelected(span)
		return (ns.Character("filters").levelSpan or false) == span
	end
	local function Select(span)
		Context.SetFilter("levelSpan", span)
	end
	AddCount(menu:CreateRadio(L.ANY_LEVEL, IsSelected, Select, false), L.ANY_LEVEL, "levelSpan", false, "player")
	for _, span in ipairs(LEVEL_SPANS) do
		local text = L.WITHIN:format(span)
		AddCount(menu:CreateRadio(text, IsSelected, Select, span), text, "levelSpan", span, "player")
	end
end

-- key: "classes" for players, "hasClasses" for who is in a group.
local function AddClasses(root, name, key, onToggle, kind)
	local menu = root:CreateButton(name)
	if key == "hasClasses" then
		menu:CreateTitle(L.GROUP_CLASSES_NOTE)
	end
	for _, class in ipairs(CLASS_SORT_ORDER) do
		local text = ns.Rows.WithClass(LOCALIZED_CLASS_NAMES_MALE[class] or class, class)
		local line = menu:CreateCheckbox(text, function(ticked)
			local classes = ns.Character("filters")[key]
			return classes ~= nil and classes[ticked] == true
		end, onToggle, class)
		AddCount(line, text, key, { [class] = true }, kind, class)
	end
end

local function AddPlaystyles(root)
	local menu = root:CreateButton(GROUP_FINDER_FILTER_PLAYSTYLE)
	for playstyle = 1, PLAYSTYLES do
		local text = ns.Rows.Playstyle(playstyle)
		local line = menu:CreateCheckbox(text, function(key)
			local playstyles = ns.Character("filters").playstyles
			return playstyles ~= nil and playstyles[key] == true
		end, Context.TogglePlaystyle, playstyle)
		AddCount(line, text, "playstyles", { [playstyle] = true })
	end
end

local function AddSources(root)
	local menu = root:CreateButton(L.SOURCE)
	for _, source in ipairs(SOURCES) do
		local line = menu:CreateRadio(source[2], function(key)
			return (ns.Character("filters").source or false) == key
		end, function(key)
			Context.SetFilter("source", key)
		end, source[1])
		AddCount(line, source[2], "source", source[1])
	end
end

-- The player's own languages are always on. Without others to add there is nothing to choose.
local function AddLanguages(root)
	local others = Context.OtherLanguages()
	local menu
	for _, language in ipairs(C_LFGList.GetAvailableLanguageSearchFilter() or {}) do
		if others[language] then
			if not menu then
				menu = root:CreateButton(L.LANGUAGES)
				menu:CreateCheckbox(L.ALL_LANGUAGES, Context.HasAllLanguages, Context.ToggleAllLanguages)
			end
			menu:CreateCheckbox(_G["LFG_LIST_LANGUAGE_" .. language:upper()] or language, function(key)
				local extra = ns.Character("filters").languages
				return extra ~= nil and extra[key] == true
			end, Context.ToggleLanguage, language)
		end
	end
end

function FilterMenu.SetupFilters(dropdown)
	dropdown:SetIsDefaultCallback(function()
		return ns.Board.ActiveFilters(ns.Character("filters")) == 0
	end)
	dropdown:SetDefaultCallback(Context.ClearFilters)
	dropdown:SetupMenu(function(_, root)
		choices, countedAt = {}, nil
		for _, switch in ipairs(SWITCHES) do
			local line = root:CreateCheckbox(switch[2], function(key)
				return ns.Character("filters")[key] == true
			end, function(key)
				Context.SetFilter(key, not ns.Character("filters")[key])
			end, switch[1])
			AddCount(line, switch[2], switch[1], true, switch[3])
		end
		root:CreateDivider()
		AddLevels(root)
		AddClasses(root, L.PLAYER_CLASS, "classes", Context.ToggleClass, "player")
		AddClasses(root, L.GROUP_CLASSES, "hasClasses", Context.ToggleGroupClass, "group")
		AddPlaystyles(root)
		AddSources(root)
		AddLanguages(root)
	end)
end

function FilterMenu.UpdateFilters(dropdown)
	local count = ns.Board.ActiveFilters(ns.Character("filters"))
	dropdown:SetText(count > 0 and L.FILTERS_ON:format(count) or L.FILTERS)
	dropdown:ValidateResetState()
end
