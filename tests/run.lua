--[[
	Addon: Callboard
	File: tests/run.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Runs every test: luajit tests/run.lua
]]

dofile("tests/stubs.lua")
local passed, failed = 0, 0

local function show(v)
	if rawequal(v, SECRET) then return "SECRET" end
	if type(v) ~= "table" then return type(v) == "string" and ("%q"):format(v) or tostring(v) end
	local keys, out = {}, {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. show(v[k]) end
	return "{" .. table.concat(out, ", ") .. "}"
end

function eq(actual, expected)
	if show(actual) ~= show(expected) then
		error("expected " .. show(expected) .. ", got " .. show(actual), 2)
	end
end

function test(name, func)
	local ok, problem = pcall(func)
	if ok then passed = passed + 1
	else failed = failed + 1 print("FAIL  " .. name .. "\n      " .. tostring(problem)) end
end

for _, name in ipairs({ "data", "locales", "activities", "chat", "people", "rank", "board", "access", "gear", "listings", "context", "contacts", "rows", "alerts", "settings", "window" }) do
	dofile("tests/test_" .. name .. ".lua")
end
print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
