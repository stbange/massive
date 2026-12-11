local include = eng.mod.include
local content = include("scripts/content.lua")
local campaign = include("scripts/campaign.lua")
local combat = include("scripts/combat.lua")
local landscape = include("scripts/landscape.lua")
local presentation = include("scripts/presentation.lua")
local stream = include("scripts/stream.lua")
local hud = include("scripts/hud.lua")
local navigation = include("scripts/navigation.lua")
local sight=include("scripts/sight.lua")
local spoils=include("scripts/spoils.lua")
local encounters=include("scripts/encounters.lua")
local magic=include("scripts/spell_combat.lua")
local books=include("scripts/grimoires.lua")
local library=include("scripts/grimoire_ui.lua")
local spell_art=include("scripts/spell_art.lua")
local armory=include("scripts/armory.lua")
local S = game.state
local derive = eng.gen.seed_derive

local function distance2(x,z,u,v)
    return (x-u)^2+(z-v)^2
end

local function populate(m,c)
    local enemies={}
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
            e.story,e.room,enemies[n]=true,room_id,e
        end
        if room.boss then
            n = n+1
            local boss = combat.enemy(n,assert(content.enemies[room.boss]),room.x,room.z-3.4,true)
            boss.story,boss.room,enemies[n]=true,room_id,boss
        end
    end
    return enemies
end

local function activate(c)
    local w=S.world
    local m=campaign.world_layout(content,c,derive)
    local quest=c.victory and {} or populate(m,c)
    local cleared=c.cleared or 0
    S.wave,w.alive=#m.rooms,0
    for i,e in ipairs(quest) do
        if math.floor(cleared/2^(i-1))%2==1 then e.hp=0
        else
            w.alive=w.alive+1
            S.wave=math.min(S.wave,e.room)
        end
    end
    S.was_near,S.exit=false,nil
    stream.set_quest(w,m,quest,c.victory)
    return m
end

local function load_area(c)
    local w=S.world
    stream.clear(w)
    S.journey=c
    w.seed,w.bag=c.seed,spoils.bag(c.seed,c.sword,c.spell,game.directory=="/games/massive-library")
    w.sight={wait=0}
    w.director={quiet=0,check=0,sequence=0,pack={}}
    w.at_coffer=false
    w.loot_wait,w.pickup_time,w.loot_error,w.survey_time=0,0,false,0
    w.target,w.recent,w.map_open,w.target_time,w.can_use=nil,nil,false,0,false
    local m=activate(c)
    local p=combat.hero(c.x or m.start[1],c.z or m.start[2],c)
    p.blade,p.ward,p.sigil=w.bag.blade,w.bag.ward,w.bag.sigil
    p.arms,p.grimoire=w.bag.arms,w.bag.grimoire
    p.spell=math.max(p.spell,p.grimoire.total)
    magic.start(p)
    w.book_open,w.book_dirty,w.book_unsaved,w.new_school,w.book_index=false,true,false,nil,p.grimoire.equipped
    local practice=0
    for _,xp in ipairs(p.arms.xp) do practice=practice+math.floor(xp/430) end
    p.sword=math.max(p.sword,practice)
    armory.milestone(p.arms,math.max(c.chapter-1,combat.rank(p.sword),combat.rank(p.spell)))
    w.arm_open,w.arm_dirty,w.last_weapon,w.review,w.arm_index,w.arm_unsaved=false,true,nil,nil,nil,false
    S.hero,S.banner,S.banner_time=p,nil,0
    S.restart_time,S.clock,S.ambient,S.retry_at=0,0,0,0
    S.last_xp,S.last_spell=combat.rank(c.sword),combat.rank(c.spell)
    stream.sync(w,p,c,true)
    sight.update(w,p,0,true)
    spoils.settle(w)
    presentation.prepare(w,p,landscape)
    presentation.camera(w,p,math.max(c.chapter,S.last_xp+1,S.last_spell+1),0)
    presentation.step(w,p,0)
end

local function save_warning()
    S.banner,S.banner_time="Checkpoint could not be written. Keep this session open.",7
end

local function store()
    local c,p,w=S.journey,S.hero,S.world
    c.x,c.z,c.sword,c.spell=p.x,p.z,p.sword,p.spell
    c.cleared=0
    for i,e in ipairs(w.quest) do
        if e.hp<=0 then c.cleared=c.cleared+2^(i-1) end
    end
    local equipment_saved=spoils.save_bag(w,w.bag)
    if not campaign.save(c,eng.save.write) or not equipment_saved then save_warning() end
end

local function newest_seed()
    return derive(S.journey.seed,"new-campaign",1)%2147483646+1
end

function init()
    local w={assets=landscape.assets(content), lights={}, emitters={}, fires={}, entities={},
             chunks={}, free_slots={}, pending={}, base_x=0, base_z=0}
    w.visible=function(x,z,tx,tz)
        local dx,dz,d=combat.direction(tx-x,tz-z)
        return d<.10 or not eng.physics.raycast(0,x-w.base_x,.88,z-w.base_z,dx,0,dz,d-.08)
    end
    w.in_sight=function(x,z) return sight.visible(w,x,z) end
    w.move=function(x,z,dx,dz,radius)
        local nx,nz=eng.physics.slide_move(0,x-w.base_x,.84,z-w.base_z,dx,dz,radius)
        return nx+w.base_x,nz+w.base_z
    end
    w.spell_impact=function(e,killed)
        w.director.quiet,w.recent,w.target_time=0,e,2.5
        if killed then
            magic.fallen(S.hero,e)
            local dropped=spoils.fallen(w,e)
            if not stream.record(w) or dropped==false then save_warning() end
        end
    end
    w.signal=function(event,p,a)
        presentation.signal(w,event,p,a)
        if a and a.hits>0 then
            w.director.quiet=0
            if a.move.item and not spoils.save_bag(w,w.bag) then w.arm_unsaved=true;save_warning() end
        end
        if a and a.victim then w.recent,w.target_time=a.victim,2.5 end
        if a and a.kills then
            for _,e in ipairs(a.kills) do
                magic.fallen(p,e)
                if spoils.fallen(w,e)==false then save_warning() end
            end
        end
        if a and a.hits>0 and not stream.record(w) then save_warning() end
    end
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
    eng.audio.play(w.assets.audio.checkpoint,p.x-w.base_x,.5,p.z-w.base_z,0)
    if c.area==2 then
        local g,found=books.grant(p.grimoire,2+derive(w.seed,"chapter-grimoire",c.chapter)%9)
        if found then
            p.grimoire,w.bag.grimoire,w.new_school=g,g,found
            w.pickup_note,w.pickup_time,w.book_dirty="Recovered "..books.schools[found].book,4,true
        end
    end
    campaign.advance(c,S.exit)
    activate(c)
    p.hp,p.focus=combat.max_life,combat.max_focus
    store()
end

local function evaluate(w,p)
    local alive, active = 0, 0
    for _, e in ipairs(w.quest) do
        if e.hp > 0 then
            alive = alive+1
            if e.room == S.wave then active = active+1 end
        end
    end
    if active == 0 and w.alive > 0 then
        S.wave = math.min(#w.map.rooms,S.wave+1)
        p.hp, p.focus = math.min(combat.max_life,p.hp+35),combat.max_focus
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
    local paused,new_game,guide=eng.input.menu_state()
    S.world.guide=guide
    if new_game then restart();return end
    if paused then return end
    local p, w, c = S.hero, S.world, S.journey
    if p.hp>0 and not w.arm_open and library.input(w,p,hud.book_hit) then return end
    if p.hp>0 and armory.input(w,p,hud.arm_hit) then return end
    S.clock = S.clock + dt
    S.banner_time = math.max(0,S.banner_time-dt)
    S.restart_time = math.max(0,S.restart_time-dt)
    local interact = eng.input.pressed("interact")
    if eng.input.pressed("restart") then
        if S.restart_time > 0 or c.victory then restart(); return end
        S.restart_time = 3.5
    end
    local touch, tap_x, tap_y, spell, forced = eng.input.attack_tap()
    local px,py=eng.input.pointer()
    local width,height=eng.camera.size()
    local point=not touch and eng.input.pressed("point")
    local hx,hy=touch and tap_x or px,touch and tap_y or py
    local ui=hx and hud.hit(width,height,touch,w.map_open,hx,hy)
    local clicked=point or tap_x~=nil
    if eng.input.pressed("map") or (clicked and (ui=="map" or w.map_open)) then
        w.map_open=not w.map_open
        if clicked then ui="bar" end
    end
    w.touch=touch
    local sx,sy=eng.input.aim_axis()
    if eng.input.player_has_gamepad(1) and (not px or sx*sx+sy*sy>.075) then w.gamepad=true end
    if touch or point or (px and (px~=w.mouse_x or py~=w.mouse_y)) then w.gamepad=false end
    w.mouse_x,w.mouse_y=px,py
    if point and ui==4 then interact=true end
    if p.hp <= 0 then
        if interact then load_area(campaign.load(eng.save.read) or c) end
        return
    end
    local mx, my = eng.input.axis2d("left","right","down","up")
    local dx,dz = combat.screen(mx,my)
    local input = {mx=dx,mz=dz,dodge=eng.input.pressed("jump") or (point and ui==3)}
    local tx,tz,hover
    w.target_time=math.max(0,w.target_time-dt)
    if touch then
        p.last_aim,p.order=false,nil
        if tap_x and not ui and not w.map_open then
            input.tap=presentation.touch_target(w,tap_x,tap_y,forced)
            if input.tap then
                input.cast,input.sword=spell,not spell
                w.recent,w.target_time=input.tap.target,2.5
            end
        end
    else
        if not ui then input.ax,input.az,input.direct,tx,tz=presentation.aim(w,p,combat,dx,dz) end
        input.hold=eng.input.down("point")
        input.cast=eng.input.down("cast") or eng.input.pressed("cast") or (point and ui==2)
        input.sword=((eng.input.down("fire") or eng.input.pressed("fire")) and not (point or input.hold))
            or (point and ui==1)
        if px and not ui and not w.map_open and not w.gamepad then hover=presentation.pick_enemy(w,px,py,9) end
        if point and px and not ui and not w.map_open then
            local x,z=eng.camera.ground_at(px,py,.04)
            if hover then p.order={target=hover,x=hover.x,z=hover.z}
            elseif x then
                x,z=x+w.base_x,z+w.base_z
                p.order={x=x,z=z}
                if w.at_quest and w.alive==0 then
                    for i,exit in ipairs(w.map.exits) do
                        if distance2(x,z,exit[1],exit[2])<3.7^2 then p.order.use=i end
                    end
                end
            end
        end
        if p.order and p.order.use and p.order.use==S.exit and mx==0 and my==0
                and not (input.dodge or input.sword or input.cast) then
            interact,p.order=true,nil
        end
        if p.order and p.order.target and not w.in_sight(p.order.target.x,p.order.target.z) then p.order=nil end
        local notice=navigation.step(w,p,input,dt,combat)
        if notice then S.banner,S.banner_time=notice,1.3 end
        if p.order then tx,tz=p.order.x,p.order.z end
    end
    w.target=hover or (p.order and p.order.target) or (w.target_time>0 and w.recent) or nil
    if input.cast and not touch and tx and tz then input.spot={x=tx,z=tz,target=hover} end
    local old_x,old_z=p.x,p.z
    combat.step_hero(p,input,dt,w)
    local crossed=stream.sync(w,p,c)
    sight.update(w,p,dt)
    w.wave=S.wave
    encounters.step(w,p,old_x,old_z,dt)
    spoils.step(w,p,dt)
    if w.loot_error then save_warning();w.loot_error=false end
    w.attack_slots=2+(c.chapter>=3 and 1 or 0)
    local nearby=w.nearby or {}
    local count=0
    for _,e in ipairs(w.enemies) do
        local d=distance2(e.x,e.z,p.x,p.z)
        if e.hp>0 and d<32^2 and (e.room<=S.wave or d<49) then
            count=count+1
            nearby[count]=e
            if e.phase=="wind" and not e.ally and d<16^2 then w.attack_slots=w.attack_slots-1 end
        end
    end
    for i=#nearby,count+1,-1 do nearby[i]=nil end
    w.nearby=nearby
    for _,e in ipairs(nearby) do combat.step_enemy(e,p,dt,w) end
    local r, s = combat.rank(p.sword), combat.rank(p.spell)
    if armory.milestone(p.arms,math.max(r,s,c.chapter-1)) then
        w.arm_unsaved,w.arm_dirty=true,true
    end
    if (w.arm_unsaved or w.book_unsaved) and S.clock>=S.retry_at then
        if spoils.save_bag(w,w.bag) then w.arm_unsaved,w.book_unsaved=false,false else S.retry_at=S.clock+2;save_warning() end
    end
    if r > S.last_xp or s > S.last_spell then
        S.banner = r > S.last_xp and "Weapon mastery increased. Your strikes reach farther."
            or "Spell mastery increased. Your spells reach farther."
        S.banner_time, S.last_xp, S.last_spell = 3.5, r, s
    end
    if not c.victory then evaluate(w,p) end
    presentation.camera(w,p,math.max(c.chapter,r+1,s+1),dt)
    w.can_restock=w.at_coffer and w.bag.coins>=12 and (p.hp<100 or p.focus<68)
    w.can_use=(S.exit~=nil and w.alive==0 and not c.victory) or w.can_restock
    if not w.target then
        for _,e in ipairs(w.enemies) do
            if e.boss and e.hp>0 and distance2(p.x,p.z,e.x,e.z)<18^2 and w.in_sight(e.x,e.z) then w.target=e;break end
        end
    end
    if w.target and not w.in_sight(w.target.x,w.target.z) then w.target=nil end
    presentation.step(w,p,dt,tx,tz)
    if S.clock - S.ambient >= 1.8 then
        S.ambient = S.clock
        for _, f in ipairs(w.fires) do eng.audio.play(w.assets.audio.ember,f.x,f.y,f.z,0) end
    end
    landscape.flicker(w,S.clock,dt)
    if crossed or S.clock>=w.survey_time then
        for _,ch in pairs(w.chunks) do sight.queue(w,ch) end
        w.survey_time=S.clock+2
    end
    if next(w.pending) and S.clock>=S.retry_at then
        if not stream.flush(w) then S.retry_at=S.clock+2;save_warning() end
    end
    if p.hp>0 then
        if not c.victory and S.exit and w.alive==0 and interact then checkpoint()
        elseif interact and w.can_restock then spoils.restock(w,p)
        elseif crossed then store() end
    end
end

function draw()
    local p, w, c = S.hero, S.world, S.journey
    local line, note = w.map.objective
    if S.banner_time > 0 then note = S.banner end
    if S.restart_time > 0 then note = "Press New seed again to replace this campaign." end
    if p.hp <= 0 then
        line, note = "Return to the last checkpoint.", nil
    elseif c.victory then
        line=campaign.ending(c,w.map.motive)
        note=note or "The roads beyond the gate are open."
    elseif not w.at_quest then
        local d=math.sqrt(distance2(p.x,p.z,w.map.start[1],w.map.start[2]))
        line=string.format("Follow the gold trail to %s  /  %.0f m",w.map.chapter.areas[c.area],d)
    elseif S.exit and w.alive == 0 then
        line = "Interact  /  " .. w.map.exits[S.exit][3]
    elseif w.alive == 0 then
        if #w.map.exits == 2 then line = "The captain fell. Choose a left or right marker."
        else line = "The road is clear. Follow the gold marker." end
    elseif S.wave > 1 then
        line = w.map.objective .. string.format("  [%d left]",w.alive)
    end
    if p.hp>0 and w.can_restock and not note and w.pickup_time<=0 then note="Use supplies  /  Refill for 12 crowns" end
    spoils.draw(w,p)
    presentation.draw(w,p)
    spell_art.draw(w,p)
    library.publish(w,p)
    if w.arm_dirty then
        w.review=armory.card(w,p)
        local weapon=p.arms.items[p.arms.equipped]
        w.web_arm=eng.render.armory_card(w.arm_open,weapon.id,table.concat(w.review.lines,"\n"),w.review.id,w.review.rarity,w.review.flags)
        w.arm_dirty=false
    end
    if eng.xr.is_active() then
        presentation.xr_vitals(w,p)
        if w.arm_open or w.book_open then hud.xr_armory(w,p) end
    else hud.draw(w,p,c,combat,line,note) end
end
