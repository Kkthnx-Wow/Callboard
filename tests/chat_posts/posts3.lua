-- Check list: written after reading the parser but before any rule was changed, never used for tuning.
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

G("Westfall", 15, "lfm van cleef", { VC })
G("Darkshore", 16, "LFM murkdeep", { "Darkshore" })
P("Darkshore", 17, "lfg murkdeep", { "Darkshore" })
G("Redridge Mountains", 21, "LF2M gath'ilzogg", { "Redridge Mountains" })
G("Duskwood", 30, "lf3m worgen elites", { "Duskwood" })
P("Hillsbrad Foothills", 30, "30 warlock lfg quests", { "Hillsbrad Foothills" }, "dps")
G("Ashenvale", 25, "anyone want to do " .. Q(1, "King of the Foulweald") .. "?", { "Ashenvale" })
G("The Barrens", 20, "anybody up for some quests at the raptor camp?", { "The Barrens" })
G("Tanaris", 47, "someone help me with " .. Q(2, "The Dunemaul Compound"), { "Tanaris" })
G("Westfall", 14, "need help with the harvest watcher quest", { "Westfall" })
X("Westfall", 14, "need 4 more goretusk livers for this quest omg")
X("Darkshore", 15, "need 1 more moonstalker pelt then quest is done")
X("The Barrens", 13, "anyone know if the kolkar quest gives a good weapon?")
X("The Barrens", 15, "someone help, my quest log is full what do i drop")
X("Ashenvale", 23, "anyone want free " .. I(3, "Linen Bag", "ffffff") .. "?")
X("Tanaris", 45, "does anyone want to buy a quest item, mallet of zf")
X("Duskwood", 26, "need 6 more skeleton fingers for a quest")
X("Westfall", 19, "need more ppl like you in this game lol, great deadmines run")
G(nil, 21, "LFM WC or DM, need heals", { WC, VC }, "healer")
P(nil, 19, "lfg wc or dm", { WC, VC })
P(nil, 18, "LFG DM or RFC, 18 mage", { VC, RFC }, "dps")
G(nil, 22, "LF1M tank for dm, pst or dm me", { VC }, "tank")
G(nil, 38, "lf2m scarlet monestery lib", { LIB })
G(nil, 25, "LFM shadow fang need healer", { SFK }, "healer")
G(nil, 43, "ulduman lfm tank", { ULDA }, "tank")
G(nil, 49, "maruadon lf1m dps", { MARA }, "dps")
G(nil, 48, "Zul Farak LFM heals", { ZF }, "healer")
G(nil, 31, "LFM gnomregan", { GNOMER })
G(nil, 20, "LF2M wailling caverns", { WC })
G(nil, 52, "blackrock dephts lfm healer", { BRD }, "healer")
G(nil, 60, "anyone wanna run strat ud? got tank and healer", { UD })
G(nil, 24, "anyone up for sfk? need a tank", { SFK }, "tank")
P(nil, 60, "anyone need a tank for scholo?", { SCHOLO }, "tank")
P(nil, 40, "any group need dps for sm cath", { CATH }, "dps")
P(nil, 20, "anyone running deadmines? 19 hunter", { VC }, "dps")
G(nil, 18, "2 more for rfc then go", { RFC })
G(nil, 60, "3 dps lf tank and healer for ubrs", { UBRS }, "tank healer")
G(nil, 57, "mage and lock here LFM BRD need tank", { BRD }, "tank")
G(nil, 60, "LFM scholo, " .. I(4, "Bracers of the Hunter", "0070dd") .. " reserved, need heals", { SCHOLO }, "healer")
X(nil, 60, "waiting on a healer in brd for an hour, this sucks")
X(nil, 60, "anyone want to buy brd key " .. I(5, "Shadowforge Key"))
X(nil, 60, "anyone up? strat was fun yesterday")
X(nil, 50, "willing to trade enchants for mats, need large shards")
X(nil, 60, "need 2 more dark runes from scholo then i can craft it")
X(nil, 60, "need 3 more essence of undeath, strat drops them right?")
X(nil, 35, "can someone help me with my macro, sm is too hectic")
X(nil, 60, "anyone else lagging in mc?")
X(nil, 60, "does anyone need mc attunement still? just asking")
G(nil, 60, "need 2 more dps for strat live", { LIVE }, "dps")
G(nil, 26, "need 2 more bfd", { BFD })
return list
