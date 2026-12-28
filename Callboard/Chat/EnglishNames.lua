--[[
	Addon: Callboard
	File: Chat/EnglishNames.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See LICENSE.txt.
	Purpose: The English names of all dungeons and raids by activity ID. English posts are
	written on every client, but the game tells the names only in its own language.
]]

local _, ns = ...

-- From the game files of 1.60.1. The second name is the short one, where it differs.
ns.EnglishNames = {
	[796] = { "Wailing Caverns" },
	[797] = { "Scholomance" },
	[798] = { "Ragefire Chasm" },
	[799] = { "Deadmines" },
	[800] = { "Shadowfang Keep" },
	[801] = { "Blackfathom Deeps" },
	[802] = { "Stormwind Stockades" },
	[803] = { "Gnomeregan" },
	[804] = { "Razorfen Kraul" },
	[805] = { "Scarlet Monastery - Graveyard", "Scarlet Graveyard" },
	[806] = { "Razorfen Downs" },
	[807] = { "Uldaman" },
	[808] = { "Zul'Farrak" },
	[809] = { "Maraudon" },
	[810] = { "Sunken Temple" },
	[811] = { "Blackrock Depths" },
	[812] = { "Lower Blackrock Spire" },
	[813] = { "Dire Maul (East)" },
	[814] = { "Dire Maul (West)" },
	[815] = { "Dire Maul (North)" },
	[816] = { "Stratholme (Main Gate)" },
	[827] = { "Scarlet Monastery - Armory", "Scarlet Armory" },
	[828] = { "Scarlet Monastery - Cathedral", "Scarlet Cathedral" },
	[829] = { "Scarlet Monastery - Library", "Scarlet Library" },
	[836] = { "Zul'Gurub" },
	[837] = { "Upper Blackrock Spire" },
	[838] = { "Onyxia's Lair" },
	[839] = { "Molten Core" },
	[840] = { "Blackwing Lair" },
	[841] = { "Naxxramas" },
	[842] = { "Ahn'Qiraj Ruins" },
	[843] = { "Ahn'Qiraj Temple" },
	[1603] = { "Stratholme (Service Gate)" },
	[1604] = { "Blackfathom Deeps" },
	[1605] = { "Gnomeregan" },
	[1606] = { "Sunken Temple" },
	[1607] = { "Demon Fall Canyon" },
	[1608] = { "Storm Cliffs" },
	[1609] = { "The Tainted Scar" },
	[1610] = { "Nightmare Grove" },
	[1611] = { "The Crystal Vale" },
	[1612] = { "Onyxia's Lair" },
	[1613] = { "Molten Core" },
	[1614] = { "Ahn'Qiraj Temple" },
	[1615] = { "Ahn'Qiraj Ruins" },
	[1693] = { "Karazhan Crypts" },
	[1710] = { "Scarlet Enclave" },
	[1978] = { "The Shaper's Terrace" },
	[1979] = { "Blackmaw Hold" },
	[1980] = { "Alcaz Prison" },
	[1981] = { "Excavation Site: Wetlands" },
	[1982] = { "Ruins of Lordaeron" },
	[1983] = { "City of Dalaran" },
	[1984] = { "Hall of Thanes" },
	[1985] = { "The Drowned City" },
	[1986] = { "Krol'dok Stronghold" },
	[1987] = { "Hyjal Summit" },
	[1988] = { "The Barrow Deeps" },
}
