--[[
	Addon: Callboard
	File: tests/test_settings.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Tests for UI/Settings.lua, on a stand-in for Blizzard's settings.
]]

-- The page is built on a stand-in for Blizzard's settings, with the names and orders of its own functions.
local function setup(options)
	local o = options or {}
	local page = { settings = {}, buttons = {}, errors = {} }
	local function depend(line, parent, isOn) line.parent, line.isOn = parent.variable, isOn end
	local ns, game = load_addon({ "Core", "Text", "Data", "Settings" }, {
		CallboardDB = o.account,
		InCombatLockdown = function() return o.combat or false end,
		UIErrorsFrame = { AddExternalErrorMessage = function(_, text) page.errors[#page.errors + 1] = text end },
		MenuUtil = { CreateContextMenu = function(_, build) page.menu = build end },
		CreateSettingsListSectionHeaderInitializer = function(name) return { header = name } end,
		CreateSettingsButtonInitializer = function(name, text, click, tip, searchable)
			assert(searchable ~= nil)
			return { name = name, text = text, click = click, tip = tip, SetParentInitializer = depend }
		end,
		Settings = {
			RegisterVerticalLayoutCategory = function(name)
				page.name = name
				return { GetID = function() return 77 end }, { AddInitializer = function(_, item)
					if item.click then page.buttons[#page.buttons + 1] = item end
				end }
			end,
			RegisterProxySetting = function(_, variable, kind, name, default, get, set)
				assert(type(default) == kind and type(name) == "string")
				return { variable = variable, default = default, get = get, set = set }
			end,
			CreateCheckbox = function(_, setting)
				page.settings[#page.settings + 1] = setting
				setting.SetParentInitializer = depend
				return setting
			end,
			CreateControlTextContainer = function()
				local data = {}
				return { Add = function(_, value, label) data[#data + 1] = { value = value, label = label } end, GetData = function() return data end }
			end,
			CreateDropdown = function(_, setting, options) page.dropdown = { setting = setting, options = options() } end,
			RegisterAddOnCategory = function() page.registered = true end,
			OpenToCategory = function(id) page.opened = id end,
		},
	})
	ns.Messages = { Preview = function(kind, text) return kind .. ":" .. text, #text end }
	ns.Prompt = { Show = function(title, text, accept, onAccept, describe)
		page.prompt = { title = title, text = text, onAccept = onAccept, describe = describe }
	end }
	ns.Window = { ResetPlace = function() page.reset = true end }
	game.fire("PLAYER_LOGIN")
	return page, ns, game
end
local function pressed()
	return { SetText = function(self, text) self.text = text end }
end

test("every setting on the page names a key in Data, and keeps what is set", function()
	local page, ns = setup()
	eq({ page.registered, #page.settings > 0 }, { true, true })
	for _, setting in ipairs(page.settings) do
		local key = setting.variable:match("^Callboard_(.+)$")
		eq({ setting.get(), setting.default }, { ns.Account(key), ns.Account(key) })
		setting.set(not setting.default)
		eq({ setting.get(), ns.Account(key) }, { not setting.default, not setting.default })
	end
end)
test("what needs another setting is greyed while that one is off", function()
	local page, ns = setup()
	local found = {}
	for _, list in ipairs({ page.settings, page.buttons }) do
		for _, line in ipairs(list) do if line.parent then found[line.variable or line.name] = line end end
	end
	eq({ found.Callboard_alertSound.parent, found.Callboard_alertFlash.parent, found["Message when you invite"].parent }, { "Callboard_alerts", "Callboard_alerts", "Callboard_inviteWhisper" })
	ns.SetAccount("alerts", false) eq(found.Callboard_alertSound.isOn(), false)
	ns.SetAccount("alerts", true) eq(found.Callboard_alertSound.isOn(), true)
end)
test("a changed setting is announced", function()
	local page, ns = setup()
	local told = {}
	ns.On("SETTING_CHANGED", function(key) told[#told + 1] = key end)
	for _, setting in ipairs(page.settings) do setting.set(false) end
	eq({ #told > 0, #told }, { true, #page.settings })
end)
test("the messages open with the saved text and are kept, and an empty one is the default again", function()
	local page, ns = setup({ account = { askMessage = "Room?" } })
	page.buttons[1].click(pressed())
	eq(page.prompt.text, "Room?")
	page.prompt.onAccept("  Hello {class}  ")
	eq(ns.Account("askMessage"), "Hello {class}")
	page.prompt.onAccept("  ")
	eq(ns.Account("askMessage"), "")
	page.buttons[2].click(pressed())
	page.prompt.onAccept("Join?")
	eq(ns.Account("inviteMessage"), "Join?")
end)
test("the message box shows an example, its length, and when it is too long", function()
	local page = setup()
	page.buttons[1].click(pressed())
	local note, valid = page.prompt.describe("Hello")
	eq({ note:find("5 of 255", 1, true) ~= nil, note:find("group:Hello", 1, true) ~= nil, valid }, { true, true, true })
	eq(note:find("Too long", 1, true), nil)
	eq(page.prompt.describe(("a"):rep(256)):find("Too long", 1, true) ~= nil, true)
	page.buttons[2].click(pressed())
	eq(page.prompt.describe("Hello"):find("player:Hello", 1, true) ~= nil, true)
end)
test("hidden players are counted and come back", function()
	local page, ns = setup({ account = { hiddenPlayers = { ["Ann Oak"] = true, ["Bob Elm"] = true } } })
	local told, button = false, pressed()
	ns.On("BOARD_CHANGED", function() told = true end)
	eq(page.buttons[3].text(), "Show again (2)")
	page.buttons[3].click(button)
	local items = {}
	local function item(_, name, click) items[#items + 1] = { name = name, click = click } end
	page.menu(nil, { CreateTitle = function() end, SetScrollMode = function() end, CreateDivider = function() end, CreateButton = item })
	items[1].click()
	eq({ items[1].name, items[3].name, ns.Account("hiddenPlayers"), button.text }, { "Ann Oak", "Show all again", { ["Bob Elm"] = true }, "Show again (1)" })
	items[3].click()
	eq({ ns.Account("hiddenPlayers"), told, button.text }, { {}, true, "Nobody hidden" })
end)
test("the window can be put back", function()
	local page = setup()
	page.buttons[4].click(pressed())
	eq(page.reset, true)
end)
test("the page opens outside combat only, and says why not", function()
	local page, ns = setup()
	ns.OpenSettings()
	eq({ page.opened, #page.errors }, { 77, 0 })
	page, ns = setup({ combat = true })
	ns.OpenSettings()
	eq({ page.opened, page.errors }, { nil, { "Not possible in combat." } })
end)
test("the alert, seller and class settings are on the page", function()
	local page = setup()
	local names = {}
	for _, setting in ipairs(page.settings) do names[setting.variable] = true end
	eq({ names.Callboard_alerts, names.Callboard_alertSound, names.Callboard_alertFlash, names.Callboard_hideSellers, names.Callboard_showClasses }, { true, true, true, true, true })
end)
test("gear in whispers is off, and can be chosen", function()
	local page, ns = setup()
	local texts = {}
	for i, option in ipairs(page.dropdown.options) do texts[i] = option.value .. "=" .. option.label end
	eq(texts, { "off=Off", "score=GearScore", "level=Item level", "both=Both" })
	eq(page.dropdown.setting.get(), "off")
	page.dropdown.setting.set("both")
	eq(ns.Account("gearInWhispers"), "both")
end)
test("reading chat can be switched off on the page", function()
	local page, ns = setup()
	for _, setting in ipairs(page.settings) do if setting.variable == "Callboard_readChat" then setting.set(false) end end
	eq(ns.Account("readChat"), false)
end)
test("the page ends with the author's links, each in a box to copy it from", function()
	local page = setup()
	local seen = {}
	for i = #page.buttons - 3, #page.buttons do
		local button = page.buttons[i]
		button.click(pressed())
		seen[#seen + 1] = { button.name, button.text, page.prompt.title, page.prompt.text, page.prompt.onAccept == nil }
	end
	local copy, hint = "Copy link", "Press Ctrl+C to copy the link."
	eq(seen, {
		{ "Discord", copy, hint, "https://discord.gg/Rc9wcK9cAB", true },
		{ "PayPal", copy, hint, "https://www.paypal.com/paypalme/kkthnxtv", true },
		{ "Buy Me a Coffee", copy, hint, "https://buymeacoffee.com/kkthnx", true },
		{ "Ko-fi", copy, hint, "https://ko-fi.com/kkthnx", true },
	})
end)