--[[
	Addon: Callboard
	File: tests/chat_posts/posts6.lua
	Author: Josh "Kkthnx" Russell
	License: All Rights Reserved. Copyright (c) 2026 Josh "Kkthnx" Russell. See Callboard/LICENSE.txt.
	Purpose: Chat posts by someone who had not seen the reader, with sellers among them.
	First run: 96.1% of the accepted ones real, 81.7% of the real ones found, no seller accepted.
]]
-- zone = the zone of the General channel; without it the post stood in Trade or LookingForGroup.
local RFC, VC, WC, SFK = "Ragefire Chasm", "Deadmines", "Wailing Caverns", "Shadowfang Keep"
local BFD, STOCKS, GNOMER, RFK = "Blackfathom Deeps", "Stormwind Stockades", "Gnomeregan", "Razorfen Kraul"
local GY, LIB, ARM, CATH = "Scarlet Monastery - Graveyard", "Scarlet Monastery - Library", "Scarlet Monastery - Armory", "Scarlet Monastery - Cathedral"
local RFD, ULDA, ZF, MARA, ST, BRD = "Razorfen Downs", "Uldaman", "Zul'Farrak", "Maraudon", "Sunken Temple", "Blackrock Depths"
local LBRS, UBRS = "Lower Blackrock Spire", "Upper Blackrock Spire"
local DME, DMW, DMN = "Dire Maul (East)", "Dire Maul (West)", "Dire Maul (North)"
local LIVE, UD, SCHOLO = "Stratholme (Main Gate)", "Stratholme (Service Gate)", "Scholomance"
local ZG, MC, ONY, BWL = "Zul'Gurub", "Molten Core", "Onyxia's Lair", "Blackwing Lair"
local WSG, AB, AV = "Warsong Gulch", "Arathi Basin", "Alterac Valley"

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

-- Groups looking for members.
G(nil, 18, "LF2M WC need heals and 1 dps, summon ready", { WC }, "healer dps")
G("The Barrens", 17, "anyone for wailing caverns? got 3, missing a tank", { WC }, "tank")
G("Westfall", 19, "vc 4/5 just need a healer then we go", { VC }, "healer")
G("Westfall", 18, "Deadmines group forming at the moonbrook entrance, any class welcome, we are 2", { VC }, "")
G(nil, 20, "lfm dm, have warr and shaman, need 2 deeps", { VC }, "dps")
G(nil, 24, "SFK lf1m tank pls we been waiting 20 min lol", { SFK }, "tank")
G("Orgrimmar", 15, "RFC quick run need 1 more dps inv me", { RFC }, "dps")
G("Stormwind City", 26, "stocks 3/5 all quests, healer + whoever", { STOCKS }, "healer")
G("Ashenvale", 25, "lf healer for bfd, 4 of us already at the instance", { BFD }, "healer")
G(nil, 32, "LFM Gnomeregan full clear, need tank and heals, bring your punch card", { GNOMER }, "tank healer")
G(nil, 29, "RFK need rogue or mage for last spot", { RFK }, "dps")
G(nil, 34, "LF3M SM GY then lib, need tank heals dps", { GY, LIB }, "tank healer dps")
G(nil, 38, "sm cath lfm holy priest, 4/5 at the door", { CATH }, "healer")
G(nil, 37, "need prot warr for arm/cath, rest is full. can summ", { ARM, CATH }, "tank")
G(nil, 36, "LFM SM, all wings if people have time, need a healer", { GY, LIB, ARM, CATH }, "healer")
G(nil, 44, "Ulda LF1M DPS have the staff", { ULDA }, "dps")
G("Tanaris", 47, "LFM ZF, have mallet, need resto shammy and a hunter", { ZF }, "healer dps")
G(nil, 42, "rfd 2/5 lf tank heal n 1 dd", { RFD }, "tank healer dps")
G(nil, 48, "mara princess run lf2m dps, scepter ready", { MARA }, "dps")
G(nil, 53, "LFM Sunken Temple for " .. Q(3528, "The God Hatar") .. " need healer", { ST }, "healer")
G(nil, 56, "brd arena + anger run, lf warlock or mage, tank and healer set", { BRD }, "dps")
G("Burning Steppes", 55, "Need 1 more for BRD jailbreak " .. Q(4322, "Jailbreak!") .. " any role is fine", { BRD }, "")
G(nil, 59, "LF tank LBRS, will be patient, first time tanks ok", { LBRS }, "tank")
G(nil, 60, "ubrs 8/10 need offtank and healer, we have key", { UBRS }, "tank healer")
G(nil, 60, "Strat UD 45 min, LF1M aoe dps", { UD }, "dps")
G(nil, 60, "LFM strat live, need healer. orbs are ffa", { LIVE }, "healer")
G(nil, 60, "scholo lf2m, resto druid and any dps, got a key", { SCHOLO }, "healer dps")
G(nil, 60, "DM north tribute lf healer that knows the way", { DMN }, "healer")
G(nil, 60, "LF1M DM east jump run, mage pref", { DME }, "dps")
G(nil, 60, "ZG tonight 19:30 server, 14/20, need 2 healers and some ranged dps, pst class", { ZG }, "healer dps")
-- Groups whose words could be mistaken for a seller's.
G(nil, 60, "Our guild is 3 short for MC tonight, need healers. discord required, link in whisper", { MC }, "healer")
G(nil, 60, "LFM Ony 31/40 need dps, cheap summon from a lock at the site", { ONY }, "dps")
G(nil, 46, "LF tank ZF, we'll pay your repairs, need 5g for repairs? no problem just come", { ZF }, "tank")
G(nil, 60, "BRD gold farm with friends, split evenly, lf1m healer", { BRD }, "healer")
G(nil, 60, "Selling nothing, just need a tank for scholo lol", { SCHOLO }, "tank")
G(nil, 35, "sm lib lf1m dps, no boost, just a normal group", { LIB }, "dps")
G(nil, 60, "ZG pug LFM all dps, 50g buy in? no way, it is free, everything ms>os", { ZG }, "dps")
G(nil, 58, "LFM strat ud, rolling on everything, price of runecloth is great atm so come farm. need heals", { UD }, "healer")
G("Westfall", 20, "need 1 for deadmines, fast run, heals please, i got 5 silver for ya haha", { VC }, "healer")
G(nil, 60, "BWL guild run has 4 open spots, looking for 2 tanks 2 healers, loot rules on our website", { BWL }, "tank healer")

-- Players looking for a group.
P(nil, 22, "22 priest lfg sfk can heal", { SFK }, "healer")
P(nil, 19, "LFG WC, lvl 19 hunter", { WC }, "dps")
P("Westfall", 18, "any deadmines group need a tank? warrior 18", { VC }, "tank")
P(nil, 25, "rogue lf stockades group", { STOCKS }, "dps")
P(nil, 26, "mage 26 lfg bfd or stocks", { BFD, STOCKS }, "dps")
P(nil, 33, "resto druid looking for gnomer, have all quests", { GNOMER }, "healer")
P(nil, 36, "lfg sm lib/arm, 36 fury warr dps only sorry", { LIB, ARM }, "dps")
P("Tirisfal Glades", 40, "Healer LFG cathedral, i can come right now", { CATH }, "healer")
P(nil, 30, "anyone running rfk? i can tank or dps, 30 druid", { RFK }, "tank dps")
P(nil, 45, "45 ret pally lf uldaman gruop, know the fights", { ULDA }, "dps")
P("Tanaris", 47, "LFG zul farrak tank here, have 3 quests to finish", { ZF }, "tank")
P(nil, 50, "holy pally lfg mara, never been there so be nice :)", { MARA }, "healer")
P(nil, 54, "lock 54 lfg st or brd", { ST, BRD }, "dps")
P(nil, 59, "tank LFG lbrs, not reserving anything", { LBRS }, "tank")
P(nil, 60, "60 mage lfg ubrs", { UBRS }, "dps")
P(nil, 60, "LFG strat ud or scholo, healer, no key", { UD, SCHOLO }, "healer")
P(nil, 60, "prot warrior lfg dire maul any side", { DME, DMW, DMN }, "tank")
P(nil, 60, "geared hunter LF MC or ony pug tonight, have fr gear and pots", { MC, ONY }, "dps")
P(nil, 60, "resto sham looking for zg raid, can stay all evening", { ZG }, "healer")
P(nil, 16, "need group for ragefire, im shadow priest dps", { RFC }, "dps")

-- Sellers of gold, runs, accounts and levels, in different disguises. All site names are made up.
X(nil, 60, "Cheap g0ld on goldmoose dot example, 100g = 4 usd, 5 min delivery")
X(nil, 60, "WWW . QUICKCOINZZ . EXAMPLE >>> best price all servers >>> 24/7 online support")
X(nil, 60, "need gold for your epic mount? my friend uses murlocmoney (dot) example, safe and fast delivery")
X(nil, 60, "WTS power leveling 1-60 in 9 days, hand made no bot, paypal ok, w me for discord")
X(nil, 60, "selling lvl 60 mage account, full t1, epic mount, 180 eur, original email included")
X(nil, 60, "{star} MC carry {star} choose your loot {star} real money or gold {star} details at raidwagon,example")
X(nil, 60, "WTS SM cath boost 5 runs 12g, mage 60, you just stand at door")
X(nil, 60, "ZF boosts by 60 mage, 8g per run, 2 spots left, exp is crazy")
X(nil, 40, "Mara boost going now, 10g each, pay before the pull, 1 spot open")
X(nil, 60, "Strat live boosts, need 2 more customers, 15g a run")
X("Orgrimmar", 60, "hello friend you want cheap gold ? whisper me , i have 5000 in stock , no ban")
X(nil, 60, "1000g only $29 today + 10% bonus for new customers, visit oreo-gold d0t example")
X(nil, 60, "Rank 14 service, our pilots play your char in AV and WSG, prices on kobold-services point example")
X(nil, 60, "Buying gold, paying 3 euro per 100, any amount, trusted buyer")
X(nil, 60, "Onyxia head + bag guaranteed, gdkp style carry, 400g, have 30 geared people")
X(nil, 20, "RFC/WC/SFK boosts all day long, cheapest on server, group discount, pst")
X("Stormwind City", 60, "Swap your tbc gold for forever gold, good rate, middleman available")
-- Trade and professions.
X(nil, 60, "WTS " .. I(12344, "Seal of Ascension", "0070dd") .. " just kidding its bound, WTS 3 stacks runecloth 1g each")
X(nil, 40, "WTB " .. I(7146, "The Scarlet Key", "ffffff") .. " haha can someone tell me where it drops")
X(nil, 60, "WTS " .. I(10328, "Scarlet Chestpiece", "1eff00") .. " 6g or offer")
X(nil, 20, "WTS " .. I(5193, "Cape of the Brotherhood", "0070dd") .. " and " .. I(2041, "Tunic of Westfall", "0070dd") .. " wait those are soulbound nvm")
X(nil, 60, "LF enchanter with crusader, have mats, 5g tip")
X(nil, 60, "tailor lfw, can make bags, your mats, tips appreciated")
X("Ironforge", 60, "any blacksmith who can do " .. I(12640, "Lionheart Helm", "0070dd") .. "? i have the bars")
X(nil, 30, "free lockpicking at the bank, rogue 30, tips welcome")
-- Guild recruiting.
X(nil, 60, "<Late Shift> recruits tanks and healers for MC/BWL, raids wed and sun 20:00, dkp, apply on discord")
X(nil, 25, "New levelling guild looking for members of all levels, we do dungeons every weekend, whisper for inv")
X(nil, 60, "holy priest 60 looking for a raiding guild, evenings only")
-- Questions, complaints and jokes.
X("Westfall", 17, "where is the entrance to deadmines? running in circles in moonbrook")
X(nil, 40, "what level should i be for ulda?")
X(nil, 60, "does the brd key still come from the ghost guy?")
X(nil, 30, "gnomer is the worst dungeon ever made, change my mind")
X(nil, 60, "healer left our strat group after first boss with the blue, name is on my ignore now")
X("The Barrens", 14, "tank died in wc because he jumped at the wrong place, i am crying")
X(nil, 60, "our tank says he needs 5 minutes. that was in 2005")
X(nil, 60, "how many ppl do you need for ubrs, 10 or 15?")
X(nil, 60, "grats on the ony kill guys!! buff in 5 min")
-- Battlegrounds and fighting in the open world, no search for members.
X("Hillsbrad Foothills", 32, "3 horde rogues camping southshore flight master, watch out")
X("Ashenvale", 24, "ally raid at splintertree, need help defending!!")
X(nil, 60, "av queue is 40 minutes again, and we lose every time")

return list
