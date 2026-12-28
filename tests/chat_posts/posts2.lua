-- 2nd labelled list, written as players write in General, Trade and LookingForGroup. Labelled by human meaning before the parser saw it.
-- zone = the zone of the General channel; without it the post stood in Trade or LookingForGroup.
local RFC, VC, WC, SFK = "Ragefire Chasm", "Deadmines", "Wailing Caverns", "Shadowfang Keep"
local BFD, STOCKS, GNOMER, RFK = "Blackfathom Deeps", "The Stockade", "Gnomeregan", "Razorfen Kraul"
local GY, LIB, ARM, CATH = "Scarlet Monastery - Graveyard", "Scarlet Monastery - Library", "Scarlet Monastery - Armory", "Scarlet Monastery - Cathedral"
local RFD, ULDA, ZF, MARA, ST, BRD = "Razorfen Downs", "Uldaman", "Zul'Farrak", "Maraudon", "Sunken Temple", "Blackrock Depths"
local LBRS, UBRS = "Lower Blackrock Spire", "Upper Blackrock Spire"
local DME, DMW, DMN = "Dire Maul (East)", "Dire Maul (West)", "Dire Maul (North)"
local LIVE, UD, SCHOLO = "Stratholme (Main Gate)", "Stratholme (Service Gate)", "Scholomance"
local HOT, WET = "Hall of Thanes", "Excavation Site: Wetlands"

local list = {}
local function add(kind, zone, level, text, activities, roles)
	list[#list + 1] = { text = text, level = level, zone = zone, kind = kind, activities = activities or {},
		wants = kind == "group" and roles or "", roles = kind == "player" and roles or "" }
end
local function G(...) add("group", ...) end
local function P(...) add("player", ...) end
local function X(...) add(false, ...) end
local function Q(id, name) return "|cffffff00|Hquest:" .. id .. ":0|h[" .. name .. "]|h|r" end
local function I(id, name, c) return "|cff" .. (c or "1eff00") .. "|Hitem:" .. id .. "|h[" .. name .. "]|h|r" end

-- General: quest groups
G("Elwynn Forest", 10, "LFM hogger", { "Elwynn Forest" })
G("Elwynn Forest", 11, "anyone want to group for " .. Q(176, "WANTED: \"Hogger\"") .. "?", { "Elwynn Forest" })
G("Westfall", 17, "LF2M " .. Q(155, "The Defias Brotherhood") .. " escort", { "Westfall" })
G("Redridge Mountains", 22, "need 2 more for " .. Q(19, "Tharil'zun"), { "Redridge Mountains" })
G("Redridge Mountains", 24, "LFM elite orc quests in stonewatch keep, need healer", { "Redridge Mountains" }, "healer")
G("Duskwood", 28, "anyone up for " .. Q(252, "Morbent Fel") .. "? need a healer", { "Duskwood" }, "healer")
G("Duskwood", 30, "LFM stitches quest", { "Duskwood" })
G("Duskwood", 29, "can someone help me with " .. Q(228, "Mor'Ladim") .. " pls", { "Duskwood" })
G("Stranglethorn Vale", 40, "LF1M " .. Q(208, "Big Game Hunter") .. " have 3", { "Stranglethorn Vale" })
G("Stranglethorn Vale", 42, "need dps for kurzen compound quests, inv me", { "Stranglethorn Vale" }, "dps")
G("The Barrens", 17, "anyone else on " .. Q(97003, "Chol'aruk the Ravener") .. "? i can invite", { "The Barrens" })
G("The Barrens", 18, "LF help w " .. Q(97003, "Chol'aruk the Ravener"), { "The Barrens" })
G("The Barrens", 16, "group forming for " .. Q(92706, "WANTED: Bruuz") .. " 3/5", { "The Barrens" })
G("Hillsbrad Foothills", 30, "LF3M syndicate elite quests in durnholde", { "Hillsbrad Foothills" })
G("Ashenvale", 27, "need tank for " .. Q(1011, "Forsaken Diseases"), { "Ashenvale" }, "tank")
G("Desolace", 38, "anyone wanna do the escort quest at kodo graveyard with me", { "Desolace" })
G("Arathi Highlands", 39, "LFM stromgarde quests need heals", { "Arathi Highlands" }, "healer")
G("Badlands", 44, "need a hand with " .. Q(793, "Broken Alliances") .. " anyone?", { "Badlands" })
G("Tanaris", 49, "LF2M pirate quests southsea, fast kills", { "Tanaris" })
G("Hinterlands", 50, "LFM Jintha'alor elite quests, 3/5 need heal", { "Hinterlands" }, "healer")
G("Searing Gorge", 50, "1 more for " .. Q(3463, "Set Them Ablaze!") .. " then we go", { "Searing Gorge" })
G("Winterspring", 58, "LFM " .. Q(5163, "Are We There, Yeti?") .. " part 3", { "Winterspring" })
G("Eastern Plaguelands", 60, "LFM tyrs hand quests, any class", { "Eastern Plaguelands" })
G("Western Plaguelands", 57, "anyone for araj the summoner? need him for the scholo key quest", { "Western Plaguelands" })
G("Wetlands", 30, "LFM " .. Q(465, "Nek'rosh's Gambit") .. " and the other dragonmaw quests", { "Wetlands" })
G("Loch Modan", 18, "looking for 1 more for ogre quest", { "Loch Modan" })
G("Un'Goro Crater", 55, "LF tank and healer for devilsaur quest", { "Un'Goro Crater" }, "tank healer")
G("Stonetalon Mountains", 26, "anyone doing the windshear quests? lets group up", { "Stonetalon Mountains" })
P("The Barrens", 17, "lfg bruuz", { "The Barrens" })
P("The Barrens", 18, "18 shaman LFG " .. Q(97003, "Chol'aruk the Ravener"), { "The Barrens" })
P("Duskwood", 29, "LFG stiches elite", { "Duskwood" })
P("Redridge Mountains", 23, "LFG " .. Q(180, "WANTED: Lieutenant Fangore") .. " 23 priest", { "Redridge Mountains" }, "healer")
P("Stranglethorn Vale", 43, "any group doing " .. Q(202, "Colonel Kurzen") .. " need one more? hunter", { "Stranglethorn Vale" }, "dps")
P("Hillsbrad Foothills", 33, "lfg elite quests here", { "Hillsbrad Foothills" })
P("Eastern Plaguelands", 60, "60 warr tank LFG " .. Q(5944, "In Dreams"), { "Eastern Plaguelands" }, "tank")

-- General: dungeon posts, partly with quest words
G("Westfall", 19, "lfm deadmines need heal, have all quests to share", { VC }, "healer")
G("Westfall", 20, "LFM DM quests only no full clear", { VC })
G("The Barrens", 20, "LFM WC need healer " .. Q(914, "Leaders of the Fang"), { WC }, "healer")
G("The Barrens", 30, "LF2M RFK 1 dps 1 tank", { RFK }, "tank dps")
G("The Barrens", 21, "anyone wanna run wailing cavern?", { WC })
G("Ashenvale", 26, "bfd anyone? got 3, looking for tank + heals", { BFD }, "tank healer")
G("Duskwood", 27, "LFM stockades in sw, quest run", { STOCKS })
P("Tanaris", 48, "48 druid lfg ZF for quests, can tank or heal", { ZF }, "tank healer")
P("Tirisfal Glades", 36, "36 rogue lfg sm lib or arm", { LIB, ARM }, "dps")
G("Dun Morogh", 32, "LFM gnomer 4/5 need healer, meet at entrance", { GNOMER }, "healer")
G("Silverpine Forest", 23, "sfk lf1m have tank and heal", { SFK })

-- General: nothing to join
X("The Barrens", 16, "where is mankriks wife")
X("The Barrens", 17, "how do i start " .. Q(97003, "Chol'aruk the Ravener") .. "?")
X("The Barrens", 14, "anyone know where the raptor horns quest is? need 2 more horns")
X("The Barrens", 18, "is " .. Q(92706, "WANTED: Bruuz") .. " soloable at 18?")
X("Westfall", 14, "need 3 more okra for the stew quest, anyone selling?")
X("Westfall", 15, "do i need to finish " .. Q(65, "The Defias Brotherhood") .. " before i can enter deadmines")
X("Duskwood", 28, "need help finding abercrombie for a quest, where is he")
X("Duskwood", 30, "stitches is coming to darkshire run")
X("Elwynn Forest", 9, "ty for the hogger group guys")
X("Elwynn Forest", 7, "what lvl do i need to be for the bandana quest")
X("Redridge Mountains", 20, "this quest is so annoying, need 10 more snouts")
X("Stranglethorn Vale", 38, "WTB green hills of stranglethorn page 14 and 21, need for quest")
X("Stranglethorn Vale", 40, "WTS " .. I(2725, "Green Hills of Stranglethorn - Page 1", "ffffff") .. " finish your quest now")
X("Stranglethorn Vale", 39, "alliance group camping nesingwary quest hub careful")
X("Hillsbrad Foothills", 28, "is the quest " .. Q(527, "Battle of Hillsbrad") .. " bugged? npc wont take it")
X("Ashenvale", 24, "horde raid at astranaar need help defending!")
X("Tanaris", 47, "anyone got a link for the gadgetzan water quest")
X("Searing Gorge", 49, "does the quest chain need a group or can i solo it")
X("Winterspring", 57, "need 5 more yeti fur for that quest, drop rate sucks lol")
X("Western Plaguelands", 55, "finally done with " .. Q(5097, "All Along the Watchtowers") .. " that took forever")
X("Loch Modan", 15, "quest reward staff or mace for paladin?")
X("Teldrassil", 6, "can someone help me, how do i get out of this tree")
X("Durotar", 8, "anyone need " .. I(4496, "Small Brown Pouch", "ffffff") .. "? free")
X("Mulgore", 9, "lf a mage for water pls")
X("Felwood", 54, "need cenarion plant salve quest item, how do i get it")
X("Feralas", 46, "no group needed for that quest just do it at 48")

-- LookingForGroup and Trade: dungeon groups
G(nil, 18, "LFM deadmine 3/5 need heal n dps", { VC }, "healer dps")
G(nil, 21, "waling cavern lf1m healer pls we wait 30 min", { WC }, "healer")
G(nil, 25, "lfm shadow fang keep tank", { SFK }, "tank")
G(nil, 32, "LF1M dps gnomergan", { GNOMER }, "dps")
G(nil, 38, "LFM scarlet monestary cathedral 3 dps", { CATH }, "dps")
G(nil, 44, "uldeman lf tank", { ULDA }, "tank")
G(nil, 47, "LFM zulfarak need cc and heals", { ZF }, "healer")
G(nil, 49, "LFM marudon inner, need tank", { MARA }, "tank")
G(nil, 54, "BRD jailbreak + lava boss LF2M dps, no noobs pls", { BRD }, "dps")
G(nil, 56, "LFM BRD emp run need tank, lock summons up", { BRD }, "tank")
G(nil, 58, "LFM lbrs, tank healer needed. pick up quests before", { LBRS }, "tank healer")
G(nil, 60, "UBRS 7/10 need tank and 2 heals, " .. I(12344, "Seal of Ascension", "0070dd") .. " have", { UBRS }, "tank healer")
G(nil, 60, "ubrs rend run lf dps mc attuned not required", { UBRS }, "dps")
G(nil, 60, "Scholo LFM all but tank", { SCHOLO }, "healer dps")
G(nil, 59, "tank and heals ready for strat live, need 3 dps", { LIVE }, "dps")
G(nil, 60, "DM north tribute LFM, need tank who knows it", { DMN }, "tank")
G(nil, 56, "dm east jump runs LFM healer", { DME }, "healer")
G(nil, 26, "we need a healer for stocks, 4/5", { STOCKS }, "healer")
G(nil, 16, "any healers want to come rfc?", { RFC }, "healer")
G(nil, 18, "LFM hall of thane, 1 tank 1 heal", { HOT }, "tank healer")
G(nil, 30, "excavation site lfm dps", { WET }, "dps")
G(nil, 36, "SM lib spam, group stays together, lf healer", { LIB }, "healer")
G(nil, 42, "healer lf tank and dps for rfd", { RFD }, "tank dps")
G(nil, 53, "LFM ST, bring " .. I(10454, "Essence of Eranikus", "0070dd") .. " if u need the quest", { ST })
P(nil, 20, "tank LF dungeon group, dm or wc", { VC, WC }, "tank")
P(nil, 24, "me and a friend lfg sfk, tank + dps", { SFK }, "tank dps")
P(nil, 33, "33 priest looking for group sm gy", { GY }, "healer")
P(nil, 46, "lvl 46 hunter LFG zul farak", { ZF }, "dps")
P(nil, 56, "anyone need a healer for brd?", { BRD }, "healer")
P(nil, 60, "resto druid lf ubrs or scholo", { UBRS, SCHOLO }, "healer")
P(nil, 60, "60 mage free for strat or scholo", { LIVE, UD, SCHOLO }, "dps")
P(nil, 26, "can i join a stockade group? 26 warlock", { STOCKS }, "dps")
P(nil, 60, "lfg dire maul west, have " .. I(18249, "Crescent Key"), { DMW })

-- Trade: trades, services
X(nil, 60, "LF lockpicking, have " .. I(5760, "Eternium Lockbox") .. " tip 1g")
X(nil, 60, "need someone to craft " .. I(12640, "Lionheart Helm", "0070dd") .. " have mats, tipping 20g")
X(nil, 40, "LF leatherworker for " .. I(8174, "Comfortable Leather Hat") .. " my mats")
X(nil, 60, "Enchanter LFW, have crusader and +22 int, in org")
X(nil, 30, "LF tailor pst")
X(nil, 60, "WTS " .. I(11815, "Hand of Justice", "0070dd") .. " runs brd 60g reserved")
X(nil, 60, "WTB " .. I(12811, "Righteous Orb") .. " x2 need for enchant, paying 30g")
X(nil, 25, "WTS " .. I(5195, "Gold-flecked Gloves") .. " from deadmines 1g")
X(nil, 60, "alch 300 LF work, transmute arcanite ready")
X(nil, 60, "mage portals 1g IF SW darn, need tip up front")
X(nil, 20, "need a few silver for my mount quest pls")
X(nil, 45, "paying 5g for ZF mallet run")
X(nil, 60, "selling lockouts UBRS rend head 100g")

-- Guild adverts
X(nil, 60, "<Ashen Oath> LF healers and 1 tank for MC/BWL, raid tue thu 20:00")
X(nil, 30, "<Beer Goggles> is a chill leveling guild, we do dungeons and group quests, whisper for inv")
X("The Barrens", 15, "new guild looking for members, all lvls, help with quests and dungeons")
X(nil, 60, "Need 1 more to sign my guild charter, 1g")
X(nil, 60, "LF raiding guild, 60 resto druid, scholo and strat geared")

-- Questions and chatter
X(nil, 20, "is dm west of sentinel hill or south")
X(nil, 60, "need a new group, this scholo tank left us lmao")
X(nil, 58, "how many ppl do you need for lbrs")
X(nil, 60, "anyone know a good group addon like the one for scholo")
X(nil, 40, "LF a girlfriend must have epic mount")
X(nil, 60, "healer went afk in brd, 2 hours wasted")
X(nil, 24, "which quests should i pick up for sfk?")
X(nil, 60, "strat is dead at this hour")
X(nil, 45, "group disbanded sorry, zf is full anyway")
X(nil, 35, "sm lib full ty all")

return list
