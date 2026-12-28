-- Everyday posts by someone who had not seen the reader. First run: all accepted ones real, 92.7% of real ones found.
-- Second check list: an ordinary evening in the channels, written without sight of the program.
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
G(nil, 15, "LFM RFC", { RFC })
G(nil, 16, "LF2M RFC need tank", { RFC }, "tank")
G(nil, 18, "LFM deadmines need healer and dps", { VC }, "healer dps")
G(nil, 20, "LF1M DM tank", { VC }, "tank")
G(nil, 19, "lfm wc", { WC })
G(nil, 21, "LF healer WC then full", { WC }, "healer")
G(nil, 22, "SFK LF2M", { SFK })
G(nil, 26, "lf tank sfk pst", { SFK }, "tank")
G(nil, 27, "LFM BFD need 2 dps", { BFD }, "dps")
G(nil, 28, "LF1M stockades healer", { STOCKS }, "healer")
G(nil, 26, "stocks need 3", { STOCKS })
G(nil, 32, "LFM Gnomer, have tank", { GNOMER })
G(nil, 33, "LF3M RFK", { RFK })
G(nil, 34, "LFM SM GY need healer", { GY }, "healer")
G(nil, 37, "lf2m sm library tank n dps", { LIB }, "tank dps")
G(nil, 40, "LFM SM Armory", { ARM })
G(nil, 42, "LF1M cath healer then go", { CATH }, "healer")
G(nil, 41, "SM Cath/Arms need 1 dps", { CATH, ARM }, "dps")
G(nil, 43, "LFM RFD need tank", { RFD }, "tank")
G(nil, 46, "LF2M Uldaman", { ULDA })
G(nil, 48, "ZF LF healer", { ZF }, "healer")
G(nil, 51, "LFM Mara 3/5 need tank and heals", { MARA }, "tank healer")
G(nil, 54, "LF1M ST dps", { ST }, "dps")
G(nil, 57, "LFM BRD jailbreak, need healer", { BRD }, "healer")
G(nil, 58, "LBRS LF tank", { LBRS }, "tank")
G(nil, 60, "LFM UBRS need 4 more", { UBRS })
G(nil, 60, "LF healer scholo", { SCHOLO }, "healer")
G(nil, 60, "Strat UD LF1M tank", { UD }, "tank")
G(nil, 60, "LFM strat live, need dps x2", { LIVE }, "dps")
G(nil, 60, "LFM ZG need 3 healers", { ZG }, "healer")
G("Westfall", 14, "anyone want to group for defias?", { "Westfall" })
G("The Barrens", 17, "lf2m harpy quests", { "The Barrens" })
G("Redridge Mountains", 23, "LFM redridge elites", { "Redridge Mountains" })
G("Duskwood", 29, "anyone for mor'ladim", { "Duskwood" })
G("Stranglethorn Vale", 41, "LF1M mai'zoth", { "Stranglethorn Vale" })

-- players looking for a group
P(nil, 15, "15 mage LFG RFC", { RFC }, "dps")
P(nil, 18, "LFG deadmines", { VC })
P(nil, 19, "healer lfg wc", { WC }, "healer")
P(nil, 23, "DPS LF SFK", { SFK }, "dps")
P(nil, 25, "tank LFG BFD", { BFD }, "tank")
P(nil, 27, "27 hunter lfg stockades", { STOCKS }, "dps")
P(nil, 31, "lfg gnomer dps", { GNOMER }, "dps")
P(nil, 35, "35 druid lfg sm", { GY, LIB, ARM, CATH })
P(nil, 39, "LFG SM cath, war tank", { CATH }, "tank")
P(nil, 42, "rogue lf rfd", { RFD }, "dps")
P(nil, 45, "LFG Ulda heals", { ULDA }, "healer")
P(nil, 47, "lfg zf", { ZF })
P(nil, 50, "50 warlock LFG mara", { MARA }, "dps")
P(nil, 56, "tank looking for brd", { BRD }, "tank")
P(nil, 60, "60 priest LFG strat/scholo, holy", { LIVE, UD, SCHOLO }, "healer")
P(nil, 60, "dps warrior lf ubrs", { UBRS }, "dps")
P(nil, 60, "LFG any 60 dungeon, mage", {}, "dps")
P("The Barrens", 16, "lfg wailing caverns quests", { WC })
P("Ashenvale", 27, "27 shaman lfg", { "Ashenvale" })
P("Feralas", 46, "LFG ogre quests", { "Feralas" })

-- neither
X(nil, 30, "WTS [Wool Cloth] x40")
X(nil, 60, "WTB arcane crystal pst price")
X(nil, 44, "LF alchemist to transmute, i have mats")
X(nil, 25, "LFW enchanting, your mats")
X(nil, 60, "selling " .. I(12662, "Demonic Rune") .. " 1g each")
X(nil, 18, "anyone have a spare bag")
X(nil, 33, "where do i train 2h swords")
X(nil, 48, "is zf still good xp at 48?")
X(nil, 22, "thanks for the group")
X(nil, 37, "lol")
X(nil, 60, "<Nightwatch> is a new guild looking for friendly players, pst for info")
X(nil, 14, "how do i join the lfg channel")
X(nil, 51, "what level for brd")
X(nil, 60, "anyone know when the next darkmoon faire is")
X(nil, 29, "can a lock summon me to ashenvale")
X(nil, 40, "WTS port to SW / IF")
X(nil, 56, "my healer in scholo was asleep i swear")
X(nil, 16, "Is deadmines hard for a first timer?")
X(nil, 60, "rip my repair bill")
X("Westfall", 12, "where is old blanchy")
X("The Barrens", 19, "chuck norris was here")
X("Duskwood", 25, "anyone seen stitches?")
X("Stranglethorn Vale", 39, "missing page 4 if anyone has extra")
X("Ashenvale", 24, "horde in astranaar!!")
X("Tanaris", 49, "what time does the arena event start")

return list
