--[[
	Addon: Callboard
	File: tests/test_locales.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Tests for the languages, the load order and the header of every file.
]]

local LOCALES = { "deDE", "esES", "esMX", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }
-- Names, chat shorthand every client reads, and what holds no words.
local SAME = { COUNTED = true, TITLE = true, COSTS = true, LF_MORE = true, LF_ANY = true, LF_GROUP = true, SEPARATOR = true, MORE = true, LEVELS = true, LEVELS_UP = true, ROLE_NAMES = true, ADVERT_SELF = true }
-- The most letters a narrow place has room for. Korean and Chinese letters are twice as wide.
local ROOM = { SEARCH = 10, ASK = 13, ASK_AGAIN = 16, INVITE_AGAIN = 18, LIST_YOURSELF = 18, CLEAR_FILTERS = 22, SHOW_ALL_LEVELS = 24, SEARCH_LANGUAGES = 26, FILTERS = 11, ALERTS = 14, I_AM = 14, I_NEED = 14, YOUR_QUEST = 30, ALREADY_THERE = 16,
	OTHER_SEARCH = 66, EMPTY_REFUSED = 66, EMPTY_LOCKED = 66, -- two lines at the bottom
	IN_MY_GROUP = 16, ["STATES.asked"] = 12, ["STATES.invitesent"] = 12, -- the time stands behind these two
	["STATES.replied"] = 16, ["STATES.invitedyou"] = 16, ["STATES.joined"] = 16, ["STATES.declined"] = 16, ["STATES.ingroup"] = 16, ["STATES.offline"] = 16 }
local GAME = { INVITE = "INVITE", WHISPER = "WHISPER", COPY_NAME = "COPY_NAME", CANCEL = "CANCEL", CLOSE = "CLOSE", EDIT = "EDIT", SAVE = "SAVE", RESET = "RESET", LFG_LIST_EDIT = "EDIT_LISTING", LFG_LIST_UNLIST = "REMOVE_LISTING", LFG_LIST_NEW_PLAYER_FRIENDLY_HEADER = "WELCOMES_NEW" }

-- Where the game's own text is wrong or English (looked up in its files, build 71139), Callboard brings its own.
local OWN = {
	esES = { COPY_NAME = true, EDIT_LISTING = true, REMOVE_LISTING = true }, esMX = { COPY_NAME = true },
	frFR = { COPY_NAME = true }, ptBR = { COPY_NAME = true, INVITE = true }, itIT = {},
}
for _, key in pairs(GAME) do OWN.itIT[key] = true end

local function load_locale(locale)
	local overrides = { GetLocale = function() return locale end }
	for name in pairs(GAME) do overrides[name] = "game:" .. name end
	local files = { "Core", "Text", "Phrases" }
	if locale ~= "enUS" then table.insert(files, 3, "Locales/" .. locale) end
	return (load_addon(files, overrides))
end
local function pattern_of(text, what)
	local found = {}
	for part in text:gmatch(what) do found[#found + 1] = part end
	return table.concat(found, " ")
end
local function width(text)
	local wide = 0
	for letter in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do wide = wide + (letter:byte() >= 227 and 2 or 1) end
	return wide
end
local function is_utf8(text)
	return (text:gsub("[%z\1-\127]", ""):gsub("[\194-\223][\128-\191]", ""):gsub("[\224-\239][\128-\191][\128-\191]", ""):gsub("[\240-\244][\128-\191][\128-\191][\128-\191]", "")) == ""
end
local function compare(english, own, path)
	for key, text in pairs(english) do
		local name = path .. tostring(key)
		if type(text) == "table" then
			assert(type(own[key]) == "table", name .. " is no table")
			compare(text, own[key], name .. ".")
		else
			local mine = own[key]
			assert(type(mine) == "string" and mine ~= "", name .. " is missing")
			eq({ name, pattern_of(mine, "%%[%d%.]*%a") }, { name, pattern_of(text, "%%[%d%.]*%a") })
			eq({ name, pattern_of(mine, "{%a+}") }, { name, pattern_of(text, "{%a+}") })
			assert(is_utf8(mine), name .. " has broken letters")
			assert(not mine:find("\226\128\148", 1, true), name .. " has a long dash")
			assert(width(mine) <= (ROOM[name] or 1000), name .. " is too long: " .. mine)
		end
	end
	for key in pairs(own) do assert(english[key] ~= nil, path .. tostring(key) .. " does not exist") end
end

for _, locale in ipairs(LOCALES) do
	test("texts in " .. locale, function()
		local english, ns = load_locale("enUS").L, load_locale(locale)
		compare(english, ns.L, "")
		for key, text in pairs(english) do
			local isGame = type(text) == "string" and text:find("^game:")
			if isGame then eq({ key, ns.L[key] == text }, { key, not (OWN[locale] and OWN[locale][key]) })
			elseif type(text) == "string" and #text > 12 and not SAME[key] then assert(ns.L[key] ~= text, key .. " is still English") end
		end
	end)
	test("whispers in " .. locale, function()
		local english, own = load_locale("enUS").Phrases, load_locale(locale).Phrases
		assert(own.ask.any[1] ~= english.ask.any[1], "still English")
		local known, seen = { level = "60", class = "Priest", role = "tank/healer", activity = ("x"):rep(60) }, {}
		local function check(lines, least, hasWords, name)
			assert(type(lines) == "table" and #lines >= least, name .. " has too few lines")
			for _, line in ipairs(lines) do
				assert(not seen[line], "twice: " .. line) seen[line] = true
				assert(is_utf8(line) and not line:find("[|%%]") and not line:find("\226\128\148", 1, true), line)
				local text = line:gsub("{(.-)}", function(word) assert(hasWords and known[word], line) return known[word] end)
				assert(#text <= 255, line)
			end
		end
		for _, kind in ipairs({ "ask", "invite" }) do
			for set in pairs(english[kind]) do check(own[kind][set], set == "any" and 8 or 4, true, kind .. "." .. set) end
		end
		check(own.quickGroup, 5, false, "quickGroup") check(own.quickPlayer, 5, false, "quickPlayer")
	end)
end
test("an English client keeps the English texts", function()
	for _, locale in ipairs(LOCALES) do
		local ns = load_addon({ "Core", "Text", "Locales/" .. locale, "Phrases" }, { GetLocale = function() return "enUS" end })
		eq({ ns.L.SEARCH, ns.Phrases.ask.any[1]:sub(1, 3) }, { "Search", "hi," })
	end
end)
test("every language is loaded right after the texts", function()
	local file = assert(io.open("Callboard/Callboard.toc")) local toc = file:read("*a"):gsub("\r", "") file:close()
	for _, locale in ipairs(LOCALES) do
		assert(toc:find("\nLocales/" .. locale .. ".lua\n", 1, true), locale .. " is not in the .toc")
		assert(toc:find("## Notes-" .. locale .. ": ", 1, true), locale .. " has no notes")
	end
	assert(toc:find("Text.lua\nLocales/deDE.lua\n", 1, true) and toc:find("Locales/zhTW.lua\nLocales/Phrases.lua\n", 1, true))
end)
test("every file lies in a folder", function()
	for line in io.lines("Callboard/Callboard.toc") do
		line = line:gsub("%s+$", "")
		assert(line == "" or line:find("^#") or line:find("^%a+/%a+%.%a+$"), line)
	end
end)
test("every file says what it is, who wrote it and whose it is", function()
	local files = { "Callboard.toc", "Bindings.xml", ".luacheckrc" }
	for line in io.lines("Callboard/Callboard.toc") do
		files[#files + 1] = line:match("^%a+/%a+%.%a+")
	end
	assert(#files > 30)
	for _, name in ipairs(files) do
		local file = assert(io.open("Callboard/" .. name))
		local top = file:read("*a")
		if name == "Callboard.toc" then -- the game reads its ## lines first
			top = top:match("\n\n(# .*)")
		end
		file:close()
		assert(top:find("^[%-#<!%[ ]*\n?[#%s]*Addon: Callboard\n"), name .. " has no header")
		for _, part in ipairs({ "File: " .. name, 'Author: Josh "Kkthnx" Russell', "License: All Rights Reserved.", "Purpose: " }) do
			assert(top:find(part, 1, true), name .. " does not say " .. part)
		end
	end
end)
test("the addon list keeps Callboard with the author's other addons", function()
	local file = assert(io.open("Callboard/Callboard.toc")) local toc = file:read("*a") file:close()
	assert(toc:find("\n## Category: Kkthnx's AddOns\r?\n"))
end)
