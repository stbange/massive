local include = eng.mod.include
local content = include("scripts/content.lua")
local campaign = include("scripts/campaign.lua")
local combat = include("scripts/combat.lua")
local landscape = include("scripts/landscape.lua")
local presentation = include("scripts/presentation.lua")
local S = game.state
local derive = eng.gen.seed_derive

local function distance2(x,z,u,v)
    return (x-u)^2+(z-v)^2
end

local function visible(x,z,tx,tz)
    local dx,dz,d = combat.direction(tx-x,tz-z)
    if d < .10 then return true end
    return not eng.physics.raycast(0,x,.88,z,dx,0,dz,d-.08)
end

local function move(x,z,dx,dz,radius)
    return eng.physics.slide_move(0,x,.84,z,dx,dz,radius)
end

local function populate(w, m, c)
    w.enemies = {}
    local n = 0
    for room_id, room in ipairs(m.rooms) do
        for i = 1, room.count do
            local name = m.chapter.small[1+(i-1)%#m.chapter.small]
            local side = i%2 == 0 and 1 or -1
            local jitter = (derive(c.seed,"enemy" .. c.chapter .. c.area, n+1)%11-5)*.11
            local cols = math.floor((i-1)/2)
            local dx = side * (1.45 + cols%3*1.83 + jitter)
            local dz = -.7 - math.floor(cols/3)*1.95 + (room_id==1 and 1.5 or 0)
            n = n+1
            local e = combat.enemy(n,assert(content.enemies[name]),room.x+dx,room.z+dz,false)
            e.room, w.enemies[n] = room_id, e
        end
        if room.boss then
            n = n+1
            local boss = combat.enemy(n,assert(content.enemies[room.boss]),room.x,room.z-3.4,true)
            boss.room, w.enemies[n] = room_id, boss
            presentation.attach(w,boss,landscape)
        end
    end
    w.alive = n
end

local function load_area(c)
    local w = S.world
    local m = campaign.layout(content,c,derive)
    w.map = m
    landscape.build(w,m,c,derive)
    S.journey, S.hero = c, combat.hero(m.start[1],m.start[2],c)
    S.banner, S.banner_time = nil, 0
    S.restart_time, S.clock, S.ambient, S.wave = 0, 0, 0, 1
    S.was_near, S.last_xp, S.last_spell = false, combat.rank(c.sword), combat.rank(c.spell)
    populate(w,m,c)
    presentation.prepare(w,S.hero,landscape)
    presentation.camera(S.hero,math.max(c.chapter,S.last_xp+1,S.last_spell+1),0)
end

local function store()
    if not campaign.save(S.journey,eng.save.write) then
        S.banner, S.banner_time = "Checkpoint could not be written. Keep this session open.", 7
    end
end

local function newest_seed()
    return derive(S.journey.seed,"new-campaign",1)%2147483646+1
end

function init()
    local w = {assets=landscape.assets(content), lights={}, emitters={}, entities={}}
    w.visible, w.move = visible, move
    w.signal = function(...) presentation.signal(w,...) end
    S.world = w
    eng.xr.set_mode("diorama")
    local saved = campaign.load(eng.save.read)
    load_area(saved or campaign.new(game.seed))
    if not saved then store() end
end

local function restart()
    local c = campaign.new(newest_seed())
    c.revision = S.journey.revision
    load_area(c)
    store()
end

local function checkpoint()
    local c, p, w = S.journey, S.hero, S.world
    c.sword, c.spell = p.sword, p.spell
    eng.audio.play(w.assets.audio.checkpoint,p.x,.5,p.z,0)
    campaign.advance(c,S.exit)
    if not c.victory then load_area(c) end
    store()
end

local function evaluate(w,p)
    local alive, active = 0, 0
    for _, e in ipairs(w.enemies) do
        if e.hp > 0 then
            alive = alive+1
            if e.room == S.wave then active = active+1 end
        end
    end
    if active == 0 and w.alive > 0 then
        S.wave = math.min(#w.map.rooms,S.wave+1)
        p.hp, p.focus = math.min(100,p.hp+35),68
        S.banner, S.banner_time = "Encounter cleared. Health recovered.", 2
    end
    w.alive = alive
    S.exit = nil
    for i, exit in ipairs(w.map.exits) do
        if distance2(p.x,p.z,exit[1],exit[2]) < 3.7^2 then S.exit = i end
    end
    if S.exit and alive > 0 and not S.was_near then
        S.banner, S.banner_time = "Secure the road before leaving.", 3
    end
    S.was_near = S.exit ~= nil
end

function update(dt)
    local p, w, c = S.hero, S.world, S.journey
    S.clock = S.clock + dt
    S.banner_time = math.max(0,S.banner_time-dt)
    S.restart_time = math.max(0,S.restart_time-dt)
    local interact = eng.input.pressed("interact")
    if eng.input.pressed("restart") then
        if S.restart_time > 0 or c.victory then restart(); return end
        S.restart_time = 3.5
    end
    if c.victory then return end
    if p.hp <= 0 then
        if interact then load_area(c) end
        return
    end
    local mx, my = eng.input.axis2d("left","right","down","up")
    local dx,dz = combat.screen(mx,my)
    local input = {mx=dx,mz=dz,dodge=eng.input.pressed("jump")}
    local tx, tz
    local touch, px, py, spell, forced = eng.input.attack_tap()
    if touch then
        p.last_aim = false
        if px then
            input.tap = presentation.touch_target(w,px,py,forced)
            if input.tap then input.cast, input.sword = spell, not spell end
        end
    else
        input.ax,input.az,input.direct,tx,tz = presentation.aim(p,combat,dx,dz)
        input.cast,input.sword = eng.input.down("cast"),eng.input.down("fire")
    end
    combat.step_hero(p,input,dt,w)
    for _, e in ipairs(w.enemies) do
        if e.room <= S.wave or distance2(e.x,e.z,p.x,p.z) < 49 then combat.step_enemy(e,p,dt,w) end
    end
    local r, s = combat.rank(p.sword), combat.rank(p.spell)
    if r > S.last_xp or s > S.last_spell then
        S.banner = r > S.last_xp and "Sword mastery increased. Your strikes reach farther."
            or "Spell mastery increased. Your fire strikes a wider line."
        S.banner_time, S.last_xp, S.last_spell = 3.5, r, s
    end
    evaluate(w,p)
    presentation.camera(p,math.max(c.chapter,r+1,s+1),dt)
    presentation.step(w,p,dt,tx,tz)
    if S.clock - S.ambient >= 1.8 then
        S.ambient = S.clock
        for _, f in ipairs(w.fires) do eng.audio.play(w.assets.audio.ember,f.x,f.y,f.z,0) end
    end
    landscape.flicker(w,S.clock)
    if p.hp > 0 and S.exit and w.alive == 0 and interact then checkpoint() end
end

function draw()
    local p, w, c = S.hero, S.world, S.journey
    local line, note = w.map.objective
    if S.banner_time > 0 then note = S.banner end
    if S.restart_time > 0 then note = "Press New seed again to replace this campaign." end
    if c.victory then
        line, note = campaign.ending(c,w.map.motive), "Campaign complete. Press New seed to begin again."
    elseif p.hp <= 0 then
        line, note = "You fell. Interact to return to the checkpoint.", "The road and your saved mastery will be restored."
    elseif S.exit and w.alive == 0 then
        line = "Interact  /  " .. w.map.exits[S.exit][3]
    elseif w.alive == 0 then
        if #w.map.exits == 2 then line = "The captain fell. Choose a left or right marker."
        else line = "The road is clear. Follow the gold marker." end
    elseif S.wave > 1 then
        line = w.map.objective .. string.format("  [%d left]",w.alive)
    end
    presentation.draw(w,p)
    presentation.hud(w,p,c,combat,line,note)
end
