--[[
	Addon: Callboard
	File: tests/measure_chat.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Counts how well the chat reader does on a labeled list of posts.
	luajit tests/measure_chat.lua <list> <activities.csv> [odd|even] [show]
]]

dofile("tests/stubs.lua")
local list, half, show = dofile(arg[1]), arg[3], arg[4]
local infos, ids = {}, { [2] = {}, [114] = {}, [116] = {} }
for line in io.lines(arg[2]) do
	local id, category, full, short, min, max, size = line:match("^(%d+)\t(%d+)\t(.-)\t(.-)\t(%d+)\t(%d+)\t(%d+)")
	id, category = tonumber(id), tonumber(category)
	if ids[category] then
		infos[id] = { fullName = full, shortName = short, minLevelSuggestion = tonumber(min), maxLevelSuggestion = tonumber(max), maxNumPlayers = tonumber(size) }
		table.insert(ids[category], id)
	end
end
local ns = load_addon({ "Core", "Text", "Data", "Activities", "Gear", "EnglishNames", "ChatReader" }, { C_Map = { GetAreaInfo = function() end, GetMapInfo = function() end }, C_LFGList = {
	GetAvailableCategories = function() return { 2, 114, 116 } end, GetLfgCategoryInfo = function() return { name = "C" } end,
	GetAvailableActivities = function(c) return ids[c] end, GetActivityInfoTable = function(id) return infos[id] end } })
ns.Activities.Refresh()
local function roles(set) local o = {} for _, r in ipairs({ "tank", "healer", "dps" }) do if set and set[r] then o[#o + 1] = r end end return table.concat(o, " ") end
local function sorted(t) table.sort(t) return table.concat(t, ", ") end
local real, accepted, right, exact, rolesRight, n = 0, 0, 0, 0, 0, 0
for i, case in ipairs(list) do
	if not half or half == "all" or (i % 2 == 1) == (half == "odd") then
		n = n + 1
		local e = ns.ChatReader.Parse(case.text, case.level, case.zone)
		local want, got = {}, {}
		for _, name in ipairs(case.activities or {}) do want[#want + 1] = name == "The Stockade" and "Stormwind Stockades" or name end
		local seen = {}
		for _, id in ipairs(e and e.activities or {}) do local name = infos[id].fullName if not seen[name] then seen[name] = true got[#got + 1] = name end end
		if case.kind then real = real + 1 end
		if e then accepted = accepted + 1 end
		local ok = e and case.kind == e.kind and sorted(want) == sorted(got)
		if e and case.kind == e.kind then right = right + 1 end
		if ok then exact = exact + 1 end
		local wanted = case.wants or "" if case.kind == "player" then wanted = case.roles or case.wants or "" end
		local r = e and roles(e.wants or e.roles) or ""
		if ok and r == wanted then rolesRight = rolesRight + 1 end
		if show and ((case.kind and true or false) ~= (e ~= nil) or (e and (not ok or r ~= wanted))) then
			print(("%s [%d]\n   want %s | %s | %s\n   got  %s | %s | %s"):format(case.text, case.level, tostring(case.kind), sorted(want), wanted, e and e.kind or "nil", sorted(got), r))
		end
	end
end
print(("%d posts, %d real: %.1f%% of accepted are real, %.1f%% of real found; of the real ones right place %.1f%%, place and roles %.1f%%"):format(
	n, real, 100 * right / accepted, 100 * right / real, 100 * exact / real, 100 * rolesRight / real))
