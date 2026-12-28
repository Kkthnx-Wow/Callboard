-- Odd and hard posts by someone who had not seen the reader. Rules were tuned on them afterwards.
-- Check list written without sight of the program.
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

-- groups looking for members
G(nil, 17, "rfc need a tnak and we go", { RFC }, "tank")
G(nil, 23, "got 3/5 for wc, missing healz + 1 more dps", { WC }, "healer dps")
G(nil, 19, "deadmines. have tank. have healer. need dmg", { VC }, "dps")
G(nil, 27, "stocks lf2m pst", { STOCKS })
G(nil, 25, "tank and healer lf dps sfk quick run", { SFK }, "dps")
G(nil, 29, "bfd anyone? we are 2 warriors and a rogue, no healer :(", { BFD }, "healer")
G(nil, 33, "looking for one more for gnomer, preferably somebody who heals", { GNOMER }, "healer")
G(nil, 34, "RFK LF TANK!!!!", { RFK }, "tank")
G(nil, 35, "sm gy and lib back to back need 2", { GY, LIB })
G(nil, 40, "our healer dc'd, anyone can heal armory? we are at herod", { ARM }, "healer")
G(nil, 42, "cath lf1m any role", { CATH })
G(nil, 41, "rfd summons ready just need dps n heals", { RFD }, "healer dps")
G(nil, 45, "ulda for the staff, lfm " .. I(7001, "Shaft of Tsol", "0070dd") .. " run, tank pref", { ULDA }, "tank")
G(nil, 47, "need 1 dps zf have lock can summon", { ZF }, "dps")
G(nil, 50, "mara princess run lf healer and tank then gtg", { MARA }, "tank healer")
G(nil, 53, "ST LFM need everything but tank, i am the tank", { ST }, "healer dps")
G(nil, 54, "brd arena + anger runs, lf 2 dps (mage food provided)", { BRD }, "dps")
G(nil, 57, "lbrs  1 spot open. any dd", { LBRS }, "dps")
G(nil, 60, "UBRS 8/10 need rogue for chests and 1 healer", { UBRS }, "healer dps")
G(nil, 58, "dm east jump run need 1 dps pst", { DME }, "dps")
G(nil, 60, "tribute run!! dm north lf warrior tank", { DMN }, "tank")
G(nil, 60, "DMW lf2m heal/dps", { DMW }, "healer dps")
G(nil, 60, "scholo 4/5 last spot is urs if u can heal", { SCHOLO }, "healer")
G(nil, 60, "baron run 45min, strat ud, lf mage or lock", { UD }, "dps")
G(nil, 60, "LFM ZG tonight 8pm server, need healers and hunters, whisper for inv", { ZG }, "healer dps")
G(nil, 60, "MC pug forming, LF MT + more healz, " .. I(17204, "Eye of Sulfuras", "ff8000") .. " HR", { MC }, "tank healer")
G(nil, 60, "ony in 10 min need 6 more", { ONY })
G(nil, 24, "wsg premade need 2", { WSG })
G(nil, 18, "whos up for ragefire im bored, can invite", { RFC })
G(nil, 21, "1 dps for vc " .. Q(166, "The Defias Brotherhood") .. " share", { VC }, "dps")
G(nil, 22, "wc/sfk whichever fills first, lf tank n healer", { WC, SFK }, "tank healer")
G(nil, 39, "scarlet monastery all wings, grp of 3 lf 2 more", { GY, LIB, ARM, CATH })
G(nil, 44, "WTT nothing just need a healer for RFD lol inv me ur friends", { RFD }, "healer")
G(nil, 28, "Would anyone like to join us in Blackfathom? We could use a priest or druid to heal.", { BFD }, "healer")
G(nil, 56, "tank here got healer too, 3 dps spots brd emp run", { BRD }, "dps")
G(nil, 37, "gnomer then rfk, have 4, last one can be anything", { GNOMER, RFK })
G(nil, 59, "anyone for strat live? pally heals ready, just need a meat shield", { LIVE }, "tank")
G("Westfall", 17, "3 of us doing deadmines, come if u want", { VC })
G("Westfall", 16, "inv for hogger... jk. inv for defias messenger, need hands", { "Westfall" })
G("The Barrens", 18, "lfm kill kolkar leaders", { "The Barrens" })
G("Stranglethorn Vale", 37, "anyone wanna duo/trio " .. Q(208, "Big Game Hunter") .. " bhag is killing me", { "Stranglethorn Vale" })
G("Hillsbrad Foothills", 26, "elite yetis need 2 ppl pls", { "Hillsbrad Foothills" })
G("Stonetalon Mountains", 24, "who wants to group up for the windshear quests", { "Stonetalon Mountains" })
G("Un'Goro Crater", 53, "lf1m devilsaur, bring stuns", { "Un'Goro Crater" })
G("Eastern Plaguelands", 58, "need ppl for the elite in corins crossing", { "Eastern Plaguelands" })
G("Arathi Highlands", 39, "stromgarde elites LF a healer we keep dying", { "Arathi Highlands" }, "healer")
G(nil, 48, "zf gahzrilla. got mallet. need tank n 2 dps", { ZF }, "tank dps")
G(nil, 55, "LF DPS DPS DPS sunken temple atal'alarion", { ST }, "dps")
G(nil, 31, "stockade run, mage lfm, no tank needed just heals", { STOCKS }, "healer")
G(nil, 60, "Bwl raid lf 2 resto shamans check ur attune", { BWL }, "healer")

-- players looking for a group
P(nil, 16, "16 rogue lf rfc", { RFC }, "dps")
P(nil, 20, "can heal wc if anyone needs", { WC }, "healer")
P(nil, 22, "hunter with pet looking for deadmines grp ty", { VC }, "dps")
P(nil, 26, "prot warrior LFG stocks / bfd", { STOCKS, BFD }, "tank")
P(nil, 25, "lf sfk group, im a lock", { SFK }, "dps")
P(nil, 30, "warrior lfg gnomer", { GNOMER })
P(nil, 32, "priest 32 looking for rfk", { RFK })
P(nil, 36, "holy priest here, sm lib anyone taking?", { LIB }, "healer")
P(nil, 38, "any1 got room 4 a mage in arms or cath", { ARM, CATH }, "dps")
P(nil, 34, "LFG sm gy (tank)", { GY }, "tank")
P(nil, 43, "feral druid willing to tank or dps RFD/Ulda", { RFD, ULDA }, "tank dps")
P(nil, 46, "46 pally lfg zf heals or tank", { ZF }, "tank healer")
P(nil, 49, "shammy lf mara", { MARA })
P(nil, 52, "dps lfg st been waiting forever lol", { ST }, "dps")
P(nil, 55, "55 mage can port u after, lf brd", { BRD }, "dps")
P(nil, 58, "Healer available for LBRS or UBRS, have key", { LBRS, UBRS }, "healer")
P(nil, 60, "rogue LF scholo/strat live/strat ud anything for dkp lol", { SCHOLO, LIVE, UD }, "dps")
P(nil, 60, "resto druid lf raid, mc or zg", { MC, ZG }, "healer")
P(nil, 60, "fury war looking to get into ony tonight", { ONY }, "dps")
P(nil, 57, "if anyone is doing dm west pls take me i need the book, hunter", { DMW }, "dps")
P(nil, 19, "deadmines? i tank", { VC }, "tank")
P(nil, 23, "would love to do wailing caverns or shadowfang, i am a healer, whisper me", { WC, SFK }, "healer")
P(nil, 29, "invite me to a bfd run pretty please", { BFD })
P(nil, 45, "uldaman any groups? dps war", { ULDA }, "dps")
P(nil, 60, "tank lfg", {}, "tank")
P(nil, 24, "boomkin lf stockades, can off heal", { STOCKS }, "healer dps")
P("Ashenvale", 24, "hunter lf grp for satyr quests", { "Ashenvale" }, "dps")
P("Desolace", 36, "36 warlock looking for ppl doing centaur quests", { "Desolace" }, "dps")
P("Tanaris", 44, "LFG wastewander", { "Tanaris" })
P("Western Plaguelands", 54, "any cauldron group taking one more? ret pally", { "Western Plaguelands" }, "dps")

-- neither
X(nil, 22, "WTS " .. I(5191, "Cruel Barb", "0070dd") .. " 2g obo")
X(nil, 35, "<Iron Wolves> is recruiting all levels! we run sm, rfd and more. /w for invite")
X(nil, 19, "where is the deadmines entrance? been running around westfall for 20 min")
X(nil, 40, "is sm lib worth it for a mage or should i just quest")
X(nil, 26, "ty for the sfk run guys, great tank")
X(nil, 31, "gz")
X(nil, 48, "lost my group in zf lol they just kicked me")
X(nil, 60, "WTB " .. I(18562, "Elementium Ore", "a335ee") .. " paying well")
X(nil, 24, "LF enchanter for +3 stats chest, have mats")
X(nil, 38, "lfw blacksmith 250, tips appreciated")
X(nil, 60, "selling summons to brm / dm 2g, lock in place")
X(nil, 45, "mage selling water and food, port to if 50s")
X(nil, 60, "rend is up in 2 min, get to org for the buff")
X(nil, 14, "what does st mean, someone keeps saying it")
X(nil, 60, "3/5 dreadmist and still no robe drop, scholo hates me")
X(nil, 27, "a warrior walks into wailing caverns. thats it. he never finds the way out")
X(nil, 52, "anyone know the drop rate on the baron mount?")
X(nil, 60, "whoever ninjad the " .. I(13335, "Deathcharger's Reins", "0070dd") .. " in strat last night, shame on you")
X(nil, 33, "did they nerf gnomeregan or did we just get good")
X(nil, 20, "found a fishing pole outside rfc, whos is it")
X(nil, 16, "how do i get to wc from orgrimmar")
X(nil, 60, "mc was a disaster, 6 wipes on lucifron")
X(nil, 41, "lf 10g loan will pay back i swear")
X(nil, 29, "Selling BFD boosts 1g per run, 5 runs for 4g")
X(nil, 60, "<Casual Dads> raiding MC/Ony tue thu, need healers and tanks, apply on discord")
X(nil, 50, "my sm is so bad today, internet keeps dropping")
X(nil, 18, "do hunters get to tame anything cool in the barrens?")
X(nil, 55, "st is the worst dungeon in the game change my mind")
X(nil, 60, "can a mage make me a stack of water pls")
X(nil, 30, "lock can u summon me to sw, will tip")
X(nil, 23, "lol this priest in our deadmines group pulled everything")
X(nil, 60, "how much is a full strat ud run boost these days")
X(nil, 36, "anyone have the " .. I(7686, "Ironaya's Bracers") .. " from ulda? what are its stats")
X(nil, 13, "can someone give me directions to thunder bluff")
X("Westfall", 17, "vancleef letter quest is bugged for anyone else?")
X("Duskwood", 27, "stitches just killed half of darkshire rip")
X("The Barrens", 21, "mankrik's wife is south of the crossroads, stop asking")
X("Stranglethorn Vale", 42, "gankers at nesingwary camp, watch out")
X("Redridge Mountains", 22, "i need 2 more of those orc axes and im done with this zone forever")
X(nil, 60, "good night all, raid tomorrow dont forget flasks")

return list
