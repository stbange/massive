local S = game.state
local campaign = eng.mod.include("scripts/campaign.lua")
local combat = eng.mod.include("scripts/combat.lua")
local choice = game.seed % 2 + 1
local sword_only, spell_only = game.seed==44, game.seed==45
local returned, dodge_seen, reached = false, false, 1
local first_move = true
local victory_z
local used_spell, used_sword, last_area, last_alive, updated = false, false, 0, 0, 0

local function steer(p,x,z)
    local dx,dz,d = combat.direction(x-p.x,z-p.z)
    if d < .24 then return end
    local mx,my = combat.screen(dx,dz)
    eng.input.inject_axis("move_x",mx)
    eng.input.inject_axis("move_y",my)
end

local function route(p,x,z,w,journey)
    if journey.area == 1 then
        local cross,origin = w.map.crossing,w.map.center_z
        if p.z>origin-1.05 and z<origin-1.3 and math.abs(p.x-cross)>.34 then
            return cross,origin-.78
        end
        if p.z<origin-1.05 and p.z>origin-8.97 and z<origin-8.97 then return cross,origin-9.6 end
    else
        for i = 1, #w.map.rooms do
            local room = w.map.rooms[i]
            local wall = room.z+4
            if p.z > wall+1.18 and z < wall-.55 and math.abs(p.x-room.x) > .45 then
                return room.x,wall+1.65
            end
            if p.z > wall-1.10 and p.z <= wall+1.25 and z < wall-.55 then return room.x,wall-1.45 end
        end
    end
    return x,z
end

function playtest_frame(f)
    local p,w,c = S.hero,S.world,S.journey
    eng.input.inject("fire",false)
    eng.input.inject("cast",false)
    eng.input.inject("interact",false)
    eng.input.inject("jump",false)
    if c.victory then
        victory_z = victory_z or p.z
        steer(p,p.x,victory_z+3.5)
        if p.z-victory_z > 2 then S.playtest_done = true end
        return
    end
    if not returned then
        if p.hp <= 0 then
            eng.input.inject("interact",true)
            returned = true
        else
            steer(p,0,6.8)
        end
        return
    end
    if p.hp <= 0 then error("Hero fell after checkpoint in chapter " .. c.chapter .. ", area " .. c.area) end
    if p.sword > 0 then used_sword = true end
    if p.spell > 0 then used_spell = true end
    reached = c.chapter
    if first_move then
        assert(p.hp==100 and p.x==w.map.start[1] and p.z==w.map.start[2],"Death restores checkpoint")
        first_move = false
    end
    if p.evade > 0 then dodge_seen = true end
    if not w.at_quest then
        updated=f
        local nearest,best=nil,11
        for _,e in ipairs(w.enemies) do
            local dx,dz,d=combat.direction(e.x-p.x,e.z-p.z)
            if e.hp>0 and d<best and w.in_sight(e.x,e.z) then nearest,best=e,d end
        end
        if nearest then
            local ax,az=combat.direction(nearest.x-p.x,nearest.z-p.z)
            local ix,iy=combat.screen(ax,az)
            eng.input.inject_axis("aim_x",ix)
            eng.input.inject_axis("aim_y",iy)
            eng.input.inject("fire",not spell_only and best<4)
            eng.input.inject("cast",not sword_only and best<10)
        end
        if math.abs(p.x)>.3 then steer(p,0,p.z) else steer(p,0,w.map.start[2]) end
        return
    end
    local area = (c.chapter-1)*2+c.area
    if area ~= last_area or w.alive ~= last_alive then updated=f; last_area=area; last_alive=w.alive end
    assert(f-updated < 2700, string.format("Stall in chapter %d area %d (%d enemies) at %.2f %.2f",c.chapter,c.area,w.alive,p.x,p.z))
    local target, best, dodge
    for _, e in ipairs(w.enemies) do
        if e.hp > 0 and e.room <= S.wave then
            local _,_,d = combat.direction(e.x-p.x,e.z-p.z)
            local threat=not e.home_chunk or (d<=6 and w.in_sight(e.x,e.z))
            if threat and (not best or d<best) then target,best=e,d end
            if d <= e.def.range+.5 and e.phase=="wind" and e.timer < .17 then dodge=true end
        end
    end
    if target then
        local ax,az = combat.direction(target.x-p.x,target.z-p.z)
        local ix,iy = combat.screen(ax,az)
        eng.input.inject_axis("aim_x",ix)
        eng.input.inject_axis("aim_y",iy)
        local visible = w.visible(p.x,p.z,target.x,target.z)
        local sword_range = combat.technique("sword",p.sword).range + target.radius
        local spell_range = combat.technique("spell",p.spell).range + target.radius
        local prefer_sword = sword_only or (not spell_only and (not used_sword or (p.sword < 9 and c.chapter == 1)))
        if best <= sword_range and visible then
            eng.input.inject("fire",prefer_sword or (not spell_only and p.focus < 13))
            eng.input.inject("cast",not prefer_sword and p.focus >= 13)
        elseif best <= spell_range and visible and not prefer_sword then
            eng.input.inject("cast",true)
        end
        if dodge and p.dodge == 0 then
            steer(p,p.x-az*3,p.z+ax*3)
            eng.input.inject("jump",true)
        elseif best > (prefer_sword and 2.6 or 5.2) or not visible then
            steer(p,route(p,target.x,target.z,w,c))
        end
    elseif w.alive == 0 then
        local select_exit = #w.map.exits == 2 and choice or 1
        local exit = w.map.exits[select_exit]
        if S.exit == select_exit and f%2 == 0 then eng.input.inject("interact",true)
        else steer(p,route(p,exit[1],exit[2],w,c)) end
    end
end

function playtest_verify()
    local saved = campaign.load(eng.save.read)
    assert(returned and dodge_seen, "Defeat, checkpoint return and dodge were exercised")
    assert((spell_only or used_sword) and (sword_only or used_spell), "The campaign used the intended skills")
    assert(reached == 4 and S.journey.victory, "Completed every chapter")
    assert(victory_z and S.hero.z-victory_z > 2, "Continued exploring after the ending")
    assert(saved and saved.victory and saved.choice == choice, "Saved the selected branch and ending")
    assert((spell_only or saved.sword >= (sword_only and 26 or 1)) and (sword_only or saved.spell >= 26),
        "Saved skill advancement through multiple tiers")
end
