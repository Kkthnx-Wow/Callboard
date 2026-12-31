--[[
	Addon: Callboard
	File: Core/Core.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: The base every other file builds on: messages between modules, game events,
	reading values the game may hide, time measurement and the /cb command.
]]

local ADDON_NAME, ns = ...

ns.ICON = "Interface\\AddOns\\Callboard\\Media\\Icon"

-- The game can hide values from listings and chat. Comparing or joining a hidden value is an error,
-- so all of them pass through here first.
function ns.Readable(value, fallback)
	if canaccessvalue(value) and value ~= nil then
		return value
	end
	return fallback
end

local function Add(lists, name, func)
	lists[name] = lists[name] or {}
	table.insert(lists[name], func)
end

-- An error in one module is reported, and the others still get the message.
local function Run(list, ...)
	for _, func in ipairs(list or {}) do
		securecallfunction(func, ...)
	end
end

local listeners, handlers = {}, {}

function ns.On(message, func)
	Add(listeners, message, func)
end

function ns.Fire(message, ...)
	Run(listeners[message], ...)
end

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, ...)
	Run(handlers[event], ...)
end)

function ns.RegisterEvent(event, func)
	if not handlers[event] then
		frame:RegisterEvent(event)
	end
	Add(handlers, event, func)
end

-- Milliseconds spent on reading chat and drawing the list since the last reload, for "/cb perf".
local costs = {}
function ns.Timed(name, func)
	local cost = { count = 0, total = 0, last = 0, most = 0 }
	costs[name] = cost
	return function(...)
		local start = debugprofilestop()
		cost.result = func(...)
		cost.last = debugprofilestop() - start
		cost.count, cost.total, cost.most = cost.count + 1, cost.total + cost.last, math.max(cost.most, cost.last)
	end
end

local function PrintCosts()
	local chat, list = costs.chat, costs.list
	UpdateAddOnMemoryUsage()
	print(ns.L.COSTS:format(chat.count, chat.total / math.max(chat.count, 1), chat.most,
		list.count, list.last, list.result or 0, list.most, GetAddOnMemoryUsage(ADDON_NAME) / 1024))
end

SLASH_CALLBOARD1, SLASH_CALLBOARD2 = "/cb", "/callboard"
SlashCmdList.CALLBOARD = function(words)
	words = strtrim(words or ""):lower()
	if words == "perf" then
		PrintCosts()
	elseif words == "options" or words == "settings" then
		ns.OpenSettings()
	else
		ns.Window.Toggle()
	end
end
