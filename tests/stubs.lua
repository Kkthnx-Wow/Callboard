--[[
	Addon: Callboard
	File: tests/stubs.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: A small stand-in for the game. Every load_addon call gets its own globals.
]]

local function refuse(what)
	return function() error("a hidden value was " .. what, 2) end
end

SECRET = setmetatable({}, {
	__eq = refuse("compared"), __lt = refuse("compared"), __le = refuse("compared"),
	__concat = refuse("joined"), __index = refuse("indexed"), __add = refuse("added"), __sub = refuse("subtracted"),
})

local function new_frame(env)
	local frame = { events = {}, scripts = {} }
	function frame:RegisterEvent(event) self.events[event] = true end
	function frame:UnregisterEvent(event) self.events[event] = nil end
	function frame:SetScript(name, func) self.scripts[name] = func end
	env.frames[#env.frames + 1] = frame
	return frame
end

function new_game(overrides)
	local env = setmetatable({ frames = {}, timers = {}, now = 1000 }, { __index = _G })
	env._G = env
	env.CreateFrame = function() return new_frame(env) end
	env.canaccessvalue = function(value) return not rawequal(value, SECRET) end
	env.UnitName = function() return "Me", "Myself" end
	env.UnitNameUnmodified = function(unit) return env.UnitName(unit) end
	env.RegionalUniqueNamesEnabled = function() return false end
	env.UnitGUID = function(unit) return unit end
	env.UnitExists = function() return true end
	env.IsInInstance = function() return false, "none" end
	env.GetTime = function() return env.now end
	env.time = function() return 1700000000 + env.now end
	env.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
	env.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
	env.CopyTable = function(t)
		local copy = {}
		for k, v in pairs(t) do copy[k] = type(v) == "table" and env.CopyTable(v) or v end
		return copy
	end
	env.tContains = function(t, value) for _, v in ipairs(t) do if v == value then return true end end return false end
	env.tAppendAll = function(t, added) for _, v in ipairs(added) do t[#t + 1] = v end end
	env.Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = " " } }
	env.GetNumGroupMembers = function() return 0 end
	env.LFG_LIST_NEW_PLAYER_FRIENDLY_HEADER = "New Players Welcome"
	env.SlashCmdList = {}
	env.C_Item = { GetItemCount = function() return 0 end, GetItemNameByID = function() end, RequestLoadItemDataByID = function() end,
		GetItemInfo = function() end, GetDetailedItemLevelInfo = function() end }
	env.GetInventoryItemLink, env.GetInventoryItemID, env.GetInventoryItemTexture = function() end, function() end, function() end
	env.GetAverageItemLevel = function() return 0, 0, 0 end
	env.C_PaperDollInfo = { GetMinItemLevel = function() end }
	env.UnitClass = function() return "Priest", "PRIEST" end
	env.RequestRaidInfo, env.GetNumSavedInstances = function() end, function() return 0 end
	env.debugprofilestop = function() return 0 end
	env.C_Timer = {
		NewTimer = function(seconds, func)
			local timer = { at = env.now + seconds, func = func }
			function timer:Cancel() self.cancelled = true end
			env.timers[#env.timers + 1] = timer
			return timer
		end,
		After = function(seconds, func) env.C_Timer.NewTimer(seconds, func) end,
	}
	env.Enum = {
		ReportType = { Chat = 0, GroupFinderPosting = 4 },
		SendReportResult = { Success = 0 },
		AddOnRestrictionType = { Chat = 5 },
		AddOnRestrictionState = { Inactive = 0, Activating = 1, Active = 2 },
	}
	env.C_RestrictedActions = { GetAddOnRestrictionState = function() return env.restriction or 0 end }
	env.UIErrorsFrame = { AddExternalErrorMessage = function(_, text) env.complaint = text end, AddExternalWarningMessage = function(_, text) env.notice = text end }
	env.TANK, env.HEALER, env.DAMAGER, env.UNKNOWN = "Tank", "Healer", "Damage", "Unknown"
	env.GetCurrentRegionName = function() return "EU" end
	env.errors = {}
	env.securecallfunction = function(func, ...)
		local results = { pcall(func, ...) }
		if not results[1] then
			env.errors[#env.errors + 1] = tostring(results[2])
			if not env.allowErrors then error(results[2], 0) end
		end
		return unpack(results, 2)
	end
	env.C_LFGInfo = { CanPlayerUsePremadeGroup = function() return true, "" end }
	for name, value in pairs(overrides or {}) do env[name] = value end

	function env.fire(event, ...)
		for _, frame in ipairs(env.frames) do
			if frame.events[event] and frame.scripts.OnEvent then
				frame.scripts.OnEvent(frame, event, ...)
			end
		end
	end
	function env.wait(seconds)
		env.now = env.now + seconds
		local due = env.timers
		env.timers = {}
		for _, timer in ipairs(due) do
			if timer.cancelled then -- gone
			elseif timer.at <= env.now then timer.func()
			else env.timers[#env.timers + 1] = timer end
		end
	end
	return env
end

-- Where the .toc says that a file is: "Board" is in Callboard/Groups.
function addon_file(name)
	local toc = assert(io.open("Callboard/Callboard.toc"))
	local path = toc:read("*a"):match("\n(%a+/" .. name:match("%a+$") .. "%.lua)")
	toc:close()
	return "Callboard/" .. assert(path, name .. " is not in the .toc")
end

function load_addon(files, overrides)
	local env, ns = new_game(overrides), {}
	for _, name in ipairs(files) do
		local chunk = assert(loadfile(addon_file(name)))
		setfenv(chunk, env)("Callboard", ns)
	end
	return ns, env
end
