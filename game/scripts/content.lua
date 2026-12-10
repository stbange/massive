local M = {}

M.motives = {
    {
        faction = "The Grey Company", aggressor = "robbers", loss = "the seed grain",
        raid = "Robbers took the winter grain. Follow their wagon tracks.",
        secure = "Recover the grain", pursuit = "Follow the buyer", delayed = "the stolen grain",
    },
    {
        faction = "The Chain Market", aggressor = "slavers", loss = "your family",
        raid = "Slavers took your family. Their camp lies across the river.",
        secure = "Free your family", pursuit = "Follow the slavers' courier", delayed = "your family",
    },
    {
        faction = "The King's Levy", aggressor = "the levy", loss = "your brother",
        raid = "The king's levy took your brother. Take the road to their tollhouse.",
        secure = "Free your brother", pursuit = "Intercept the levy dispatch", delayed = "your brother",
    },
}

M.chapters = {
    {
        title = "The Toll Road", areas = {"Ashwick Farm", "The Tollhouse"},
        ground = "moor", masonry = "tollstone", tint = {.81, .86, .96}, fog = {.20, .22, .245},
        sky = "overcast_forest", small = {"raider", "archer"}, boss = "warden",
        field = "Break the raiders at the ford. Follow the road to the tollhouse.",
        keep = "Defeat the tollhouse captain and choose who to follow.",
    },
    {
        title = "The Orc Crossing", areas = {"Fenwater Crossing", "The Black Stockade"},
        ground = "fen", masonry = "palisade", tint = {.72, .78, .77}, fog = {.15, .20, .20},
        sky = "overcast_forest", small = {"orc", "archer", "orc"}, boss = "brute",
        field = "Cross the fen and break the warband guarding the stockade.",
        keep = "Break the warchief's shield line. Find the gateworks ledger.",
    },
    {
        title = "The Horn Vaults", areas = {"Oxhorn Quarry", "The Gateworks"},
        ground = "quarry", masonry = "slate", tint = {.67, .74, .91}, fog = {.19, .22, .28},
        sky = "overcast_forest", small = {"orc", "hornling", "hornling"}, boss = "minotaur", elite = "minotaur_guard",
        field = "Follow the iron road into the mountain. Use the quarry piers as cover.",
        keep = "Defeat the horn keeper before the gate opens.",
    },
    {
        title = "The Breach", areas = {"The Glass Causeway", "The Open Gate"},
        ground = "ash", masonry = "obsidian", tint = {.93, .69, .62}, fog = {.21, .15, .18},
        sky = "starry_night", small = {"imp", "hornling", "imp"}, boss = "demon", elite = "demon_guard",
        field = "Burn a path through the host and reach the gate.",
        keep = "Break the gate guardian and seal the breach.",
    },
}

M.enemies = {
    raider   = {hp=24, hit=8,  speed=3.0, range=2.2, wind=.45, recover=.64, sprite="raider"},
    archer   = {hp=18, hit=7,  speed=2.1, range=8.0, wind=.72, recover=1.0, sprite="archer", style="ranged"},
    warden   = {hp=100,hit=16, speed=2.7, range=3.0, wind=.64, recover=.92, sprite="warden", style="guard"},
    orc      = {hp=47, hit=11, speed=2.8, range=2.4, wind=.47, recover=.69, sprite="orc", style="guard"},
    brute    = {hp=180,hit=19, speed=2.5, range=4.2, wind=.78, recover=1.1, size=3.8, voxel="brute", style="charge"},
    hornling = {hp=88, hit=16, speed=3.5, range=2.4, wind=.50, recover=.75, sprite="hornling"},
    minotaur = {hp=320,hit=24, speed=2.7, range=5.0, wind=.85, recover=1.2, size=5.5, voxel="minotaur", style="charge"},
    imp      = {hp=150,hit=17, speed=3.8, range=4.5, wind=.44, recover=.58, sprite="imp", style="ranged"},
    minotaur_guard = {hp=187,hit=18, speed=2.8, range=4.2, wind=.73, recover=.99, size=4.1, voxel="minotaur", style="charge"},
    demon_guard = {hp=426,hit=21, speed=2.8, range=5.1, wind=.78, recover=1.16, size=5.9, voxel="demon", style="pulse"},
    demon    = {hp=810,hit=30, speed=2.4, range=6.1, wind=1.05,recover=1.2, size=8.2, voxel="demon", style="pulse"},
}

local names={raider="Greyroad Raider",archer="Bowman",warden="Toll Captain",orc="Orc Reaver",
    brute="Stockade Warchief",hornling="Hornling",minotaur="Horn Keeper",imp="Cinder Imp",
    minotaur_guard="Vault Sentinel",demon_guard="Ashbound Sentinel",demon="Gate Guardian"}
for kind,name in pairs(names) do M.enemies[kind].name=name end

return M
