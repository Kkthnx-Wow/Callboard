local Z="The Barrens"
local function N(t) return {text=t,level=20,zone=Z} end
local function G(t,a) return {text=t,level=20,zone=Z,kind="group",activities={a or Z}} end
local function P(t,a) return {text=t,level=20,zone=Z,kind="player",activities={a or Z}} end
return {
N"anyone know where mankrik's wife is", N"how do I get to Ratchet from here", N"lfm for our friendly guild all levels", N"LFG is broken again lol", N"is anyone running late for the raid too",
N"any warrior tips? need help with rage", N"need help with my bags they are full lol", N"can someone make me a wand? need more mana", N"LFM warsong gulch", N"lf enchanter pst", N"lf blacksmith for bronze axe", N"LF1 enchanter for +2 weapon",
N"looking for a lost pet", N"does anyone need these boots", N"anyone need a port to org? 50s", N"wtb wool cloth need 3 more stacks", N"need 2 more silver for my mount", N"any1 up for a duel at crossroads", N"horde is attacking crossroads need help", N"lfg would be nice if it worked",
G"LFM echeyakee", G"lf2m for verog the dervish", G"anyone want to group for the kolkar quests?", G("LFM wailling caverns need heals","Wailing Caverns"), G("wc lf1m tank and go","Wailing Caverns"), G("anyone up for deadmines","Deadmines"),
P"lfg kolkar leaders", P("20 hunter lfg wc or rfk","Wailing Caverns"), P("dps lfg shadowfang","Shadowfang Keep"), G("need 1 more dps rfc","Ragefire Chasm"),
}
