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

-- Each role has a readable silhouette and a counter. Atlas numbers address the external variant sheet.
local function variant(key,name,art,style,hp,hit,speed,range,wind,recover)
    M.enemies[key]={name=name,art=art,sprite=key,style=style,hp=hp,hit=hit,speed=speed,
                    range=range,wind=wind,recover=recover}
end
variant("runner","Greyroad Knifeman",0,"flank",17,5,3.8,1.9,.45,.85)
variant("slinger","Tallow Slinger",1,"mortar",18,9,2.1,10,1.14,1.55)
variant("pavise","Toll Pavise",2,"guard",32,7,2.25,2.4,.63,1.04)
variant("stalker","Reed Stalker",3,"kite",33,8,2.9,8,.72,1.10)
variant("hexer","Fen Bonecaller",4,"mend",33,8,2.4,6,.86,1.40)
variant("pike","Stockade Pikeman",5,"lance",48,13,2.8,4.2,.82,1.05)
variant("outrider","Horned Outrider",6,"flank",68,13,4.0,2.2,.46,.88)
variant("cantor","Vault Cantor",7,"mend",66,13,2.6,7,.94,1.38)
variant("sapper","Quarry Sapper",8,"mortar",78,19,2.4,11,1.15,1.45)
variant("harrier","Ashwing Harrier",9,"flank",112,14,4.2,2.5,.43,.70)
variant("oracle","Glass Oracle",10,"mortar",110,21,2.7,12,1.10,1.26)
variant("lancer","Cinder Lancer",11,"lance",153,22,3.3,4.8,.78,.95)
M.enemies.bell_ogre={name="Barrow Bell Ogre",voxel="bell_ogre",size=4.7,style="mend",hp=228,hit=18,speed=2.1,range=6,wind=1.1,recover=1.65}
M.enemies.glasshorn={name="Glasshorn Colossus",voxel="glasshorn",size=6.4,style="mortar",hp=395,hit=25,speed=2.2,range=12,wind=1.35,recover=1.68}

-- Frontline, pressure and support are chosen independently for each formation.
M.chapters[1].packs={{"raider","pavise"},{"runner","archer"},{"slinger","runner"}}
M.chapters[2].packs={{"orc","pike"},{"stalker","pike"},{"hexer","stalker"}}
M.chapters[3].packs={{"hornling","orc"},{"outrider","sapper"},{"cantor","sapper"}}
M.chapters[4].packs={{"imp","lancer"},{"harrier","imp"},{"oracle","harrier"}}
M.chapters[3].champion="bell_ogre"
M.chapters[4].champion="glasshorn"

function M.pack_member(chapter,roll,slot)
    local roles=chapter.packs
    local role=1+(slot-1)%#roles
    local choices=roles[role]
    for i=1,role-1 do roll=math.floor(roll/#roles[i]) end
    local reinforcement=math.floor((slot-1)/#roles)
    return choices[1+(roll+reinforcement)%#choices]
end

return M
