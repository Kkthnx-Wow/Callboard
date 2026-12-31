--[[
	Addon: Callboard
	File: UI/Settings.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: Callboard's page in the game's settings, under AddOns.
]]

local _, ns = ...
local L = ns.L

local MAX_BYTES = 255
local MENU_HEIGHT = 420
local LINKS = {
	{ "Discord", "https://discord.gg/Rc9wcK9cAB", L.DISCORD_TIP },
	{ "PayPal", "https://www.paypal.com/paypalme/kkthnxtv", L.DONATE_TIP },
	{ "Buy Me a Coffee", "https://buymeacoffee.com/kkthnx", L.DONATE_TIP },
	{ "Ko-fi", "https://ko-fi.com/kkthnx", L.DONATE_TIP },
}
local category

local GEAR_CHOICES = { "off", "score", "level", "both" }

local function Register(key, kind, name)
	return Settings.RegisterProxySetting(category, "Callboard_" .. key, kind, name, ns.AccountDefault(key),
		function()
			return ns.Account(key)
		end,
		function(value)
			ns.SetAccount(key, value)
			ns.Fire("SETTING_CHANGED", key)
		end)
end

local function AddCheckbox(key, name, tip)
	return Settings.CreateCheckbox(category, Register(key, "boolean", name), tip)
end

-- Greys out a line while the checkbox it belongs to is off.
local function DependOn(line, parent, key)
	line:SetParentInitializer(parent, function()
		return ns.Account(key)
	end)
end

local function GearChoices()
	local container = Settings.CreateControlTextContainer()
	for _, choice in ipairs(GEAR_CHOICES) do
		container:Add(choice, L.GEAR_CHOICES[choice])
	end
	return container:GetData()
end

-- An empty message means the prepared ones.
local function EditMessage(key, title, kind)
	local function Save(text)
		text = strtrim(text)
		ns.SetAccount(key, text ~= "" and text or nil)
	end
	local function Describe(text)
		if strtrim(text) == "" then
			return L.MESSAGE_EMPTY, true
		end
		local example, length = ns.Messages.Preview(kind, text)
		local note = L.MESSAGE_EXAMPLE:format(length, MAX_BYTES, example)
		if length > MAX_BYTES then
			note = L.MESSAGE_TOO_LONG .. "\n" .. note
		end
		return L.MESSAGE_WORDS .. "\n\n" .. note, example ~= ""
	end
	ns.Prompt.Show(title, ns.Account(key), L.SAVE, Save, Describe)
end

local function HiddenText()
	local count = 0
	for _ in pairs(ns.Account("hiddenPlayers")) do
		count = count + 1
	end
	return count > 0 and L.SHOW_HIDDEN:format(count) or L.NOBODY_HIDDEN
end

local function OpenHidden(button)
	local hidden, names = ns.Account("hiddenPlayers"), {}
	for name in pairs(hidden) do
		names[#names + 1] = name
	end
	if #names == 0 then
		return
	end
	table.sort(names)
	local function Changed()
		ns.Fire("BOARD_CHANGED")
		button:SetText(HiddenText())
	end
	MenuUtil.CreateContextMenu(button, function(_, root)
		root:SetScrollMode(MENU_HEIGHT)
		root:CreateTitle(L.HIDDEN_PLAYERS)
		for _, name in ipairs(names) do
			root:CreateButton(name, function()
				hidden[name] = nil
				Changed()
			end)
		end
		root:CreateDivider()
		root:CreateButton(L.SHOW_ALL_HIDDEN, function()
			wipe(hidden)
			Changed()
		end)
	end)
end

local function Build()
	local layout
	category, layout = Settings.RegisterVerticalLayoutCategory(L.TITLE)
	local function AddHeader(name)
		layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(name))
	end
	local function AddButton(name, text, onClick, tip)
		local line = CreateSettingsButtonInitializer(name, text, onClick, tip, true)
		layout:AddInitializer(line)
		return line
	end

	AddHeader(L.ALERTS)
	local alerts = AddCheckbox("alerts", L.ALERTS_ON, L.ALERTS_TIP)
	DependOn(AddCheckbox("alertSound", L.ALERT_SOUND, L.ALERT_SOUND_TIP), alerts, "alerts")
	DependOn(AddCheckbox("alertFlash", L.ALERT_FLASH, L.ALERT_FLASH_TIP), alerts, "alerts")

	AddHeader(L.MESSAGES)
	AddButton(L.ASK_MESSAGE, L.EDIT, function()
		EditMessage("askMessage", L.ASK_MESSAGE, "group")
	end, L.ASK_MESSAGE_TIP)
	Settings.CreateDropdown(category, Register("gearInWhispers", "string", L.GEAR_WHISPER), GearChoices, L.GEAR_WHISPER_TIP)
	local inviteWhisper = AddCheckbox("inviteWhisper", L.INVITE_WHISPER, L.INVITE_WHISPER_TIP)
	DependOn(AddButton(L.INVITE_MESSAGE, L.EDIT, function()
		EditMessage("inviteMessage", L.INVITE_MESSAGE, "player")
	end, L.INVITE_MESSAGE_TIP), inviteWhisper, "inviteWhisper")

	AddHeader(L.LIST_AND_WINDOW)
	AddCheckbox("readChat", L.READ_CHAT, L.READ_CHAT_TIP)
	AddCheckbox("hideSellers", L.HIDE_SELLERS, L.HIDE_SELLERS_TIP)
	AddCheckbox("showClasses", L.SHOW_CLASSES, L.SHOW_CLASSES_TIP)
	AddButton(L.HIDDEN_PLAYERS, HiddenText, OpenHidden, L.HIDDEN_PLAYERS_TIP)
	AddCheckbox("showMinimap", L.MINIMAP_BUTTON, L.MINIMAP_BUTTON_TIP)
	AddButton(L.WINDOW_PLACE, L.RESET, function()
		ns.Window.ResetPlace()
	end, L.WINDOW_PLACE_TIP)

	-- Addons cannot open a browser, so the links are there to be copied.
	AddHeader(L.SUPPORT)
	for _, link in ipairs(LINKS) do
		AddButton(link[1], L.COPY_LINK, function()
			ns.Prompt.Show(L.COPY_LINK_HINT, link[2])
		end, link[3])
	end
	Settings.RegisterAddOnCategory(category)
end

-- The game refuses this to addons in combat.
function ns.OpenSettings()
	if InCombatLockdown() then
		UIErrorsFrame:AddExternalErrorMessage(L.NOT_IN_COMBAT)
		return
	end
	Settings.OpenToCategory(category:GetID())
end

ns.RegisterEvent("PLAYER_LOGIN", Build)
