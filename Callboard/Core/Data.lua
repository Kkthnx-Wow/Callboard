--[[
	Addon: Callboard
	File: Core/Data.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: Everything Callboard saves, for the account and for each character.
]]

local _, ns = ...

-- Everything Callboard saves: key = { type, default }. No default means unset.
-- An empty message means one of the prepared lines in Phrases.lua.
local ACCOUNT = {
	askMessage = { "string", "" },
	gearInWhispers = { "string", "off" }, -- or "score", "level", "both"
	inviteWhisper = { "boolean", false },
	inviteMessage = { "string", "" },
	alerts = { "boolean", false },
	alertSound = { "boolean", true },
	alertFlash = { "boolean", false },
	hiddenPlayers = { "table", {} },
	people = { "table", {} },
	readChat = { "boolean", true },
	hideSellers = { "boolean", true },
	showClasses = { "boolean", true },
	showMinimap = { "boolean", true },
	minimapAngle = { "number", 200 },
	window = { "table", {} },
}
local CHARACTER = {
	category = { "number" },
	picks = { "table", {} },
	roles = { "table" },
	filters = { "table", {} },
	contacts = { "table", {} },
	collapsed = { "table", {} },
	allLevels = { "boolean", false },
}

local function Rule(rules, key)
	return rules[key] or error("Callboard saves nothing called " .. tostring(key), 3)
end

local function Saved(globalName)
	if type(_G[globalName]) ~= "table" then
		_G[globalName] = {}
	end
	return _G[globalName]
end

local function Read(globalName, rules, key)
	local kind, default = unpack(Rule(rules, key))
	local saved = Saved(globalName)
	if type(saved[key]) == kind then
		return saved[key]
	end
	if type(default) == "table" then
		saved[key] = {} -- handed out to be changed in place
		return saved[key]
	end
	return default
end

function ns.Account(key) return Read("CallboardDB", ACCOUNT, key) end
function ns.AccountDefault(key) return Rule(ACCOUNT, key)[2] end
function ns.Character(key) return Read("CallboardCharDB", CHARACTER, key) end

function ns.SetAccount(key, value)
	Rule(ACCOUNT, key)
	Saved("CallboardDB")[key] = value
end

function ns.SetCharacter(key, value)
	Rule(CHARACTER, key)
	Saved("CallboardCharDB")[key] = value
end
