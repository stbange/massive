-- Run with Lua 5.1 from the repository root.
local marks, saves, presses, held = {}, {}, {}, {}
local sprites, tiles, status = 0, {}, {}
local canvas_width,canvas_height = 1280,720
local pointer_x,pointer_y,paused,new_game,xr,gamepad
local entity_id = 0
local nodes,voxel_count={},0
local axis_x, axis_y, mouse_x, mouse_z, wall_hit, refuse_save
local touch, tap, project_point, ground_point
local function nothing() end
local function entity()
    entity_id = entity_id + 1
    return entity_id
end
local function services(overrides)
    return setmetatable(overrides or {}, {__index = function() return nothing end})
end
local function include(path) return assert(loadfile('game/' .. path))() end
local function derive(seed, key, index)
    local value = seed * 101 + index * 941
    for i = 1, #key do value = (value * 131 + key:byte(i)) % 2147483647 end
    return value
end
local function write(slot, value)
    if refuse_save then return false end
    saves[slot] = value
    return true
end
local function read(slot) return saves[slot] end

eng = {
    mod = {include=include}, gen = {seed_derive=derive}, xr = services({is_active=function() return xr end}),
    asset = services({load_texture=entity, load_mesh=entity, box=entity, cylinder=entity,
        voxel_ascii=function(_,_,_,_,_,slot)
            if slot==0 then voxel_count=voxel_count+1; slot=voxel_count end
            return slot,slot
        end}),
    audio = services({load=entity}),
    scene = services({spawn=entity, despawn=function(id) nodes[id]=nil end,
        set_pos=function(id,x,y,z) nodes[id]={x,y,z} end,
        get_pos=function(id) return unpack(nodes[id]) end}),
    camera = services({size=function() return canvas_width,canvas_height end,width=function() return canvas_width end, mouse_ground=function() return mouse_x,mouse_z end,
        project=function(...) if project_point then return project_point(...) end end,
        ground_at=function(...) if ground_point then return ground_point(...) end end}),
    render = services({add_light=entity, draw_sprite=function() sprites=sprites+1 end,
        hud_tiles=function(_,items) tiles=items end, hud_status=function(...) status={...} end}),
    fx = services({spawn=entity,skies=assert(loadfile('engine/lua/eng/fx.lua'))().skies}), particles = services(),
    physics = {add_body=entity, slide_move=function(_,x,_,z,dx,dz) return x+dx,z+dz end,
        raycast=function() return wall_hit end},
    input = {pointer=function() return pointer_x,pointer_y end,menu_state=function() return paused,new_game,paused end,
        player_has_gamepad=function() return gamepad end,pressed=function(a) return presses[a] == true end,
        down=function(a) return held[a] == true end,
        axis2d=function() return axis_x or 0, axis_y or 0 end,
        attack_tap=function() if tap then return touch, unpack(tap) end return touch end,
        aim_axis=function() return axis_x or 0, axis_y or 0 end},
    save = {write=write,read=read},
}

game = {state={},seed=42}
local function mark(_, line)
    local source = debug.getinfo(2, 'S').source:match('^@(game/scripts/.*%.lua)$')
    if source then
        marks[source] = marks[source] or {}
        marks[source][line] = true
    end
end

debug.sethook(mark, 'l')
local story, rules, definition = include('scripts/campaign.lua'),include('scripts/combat.lua'),include('scripts/content.lua')
local land, visual = include('scripts/landscape.lua'),include('scripts/presentation.lua')

-- Lighting starts from the visible palette even when a player turns back midway.
do
    local w={fires={}}
    land.atmosphere(w,definition.chapters[1],false,true)
    land.atmosphere(w,definition.chapters[4],true)
    land.flicker(w,.75,.75)
    assert(w.weather.stars==.5 and math.abs(w.weather.fog_density-.014)<.00001)
    land.atmosphere(w,definition.chapters[1],false)
    assert(w.weather.stars==.5)
    land.flicker(w,2.25,1.5)
    assert(w.weather.stars==0 and w.weather.fog_density==.012)
end

-- Serializing a checkpoint rejects malformed, impossible and out-of-range data.
local c = story.new()
assert(c.seed==42 and story.new(0).seed==1)
assert(story.decode(story.encode(c)).seed==42)
for _, raw in ipairs({false,'','M2:1:1:1:0:0:0:0:0',string.rep('9',91),'M1:0:1:1:0:0:0:0:0',
        'M1:1:2:1:0:0:0:0:0','M1:1:1:1:0:0:0:1:0','M1:9999999999:1:1:0:0:0:0:0'}) do
    assert(story.decode(raw)==nil)
end
assert(story.load(read)==nil)
assert(story.save(c,write) and c.revision==1)
assert(story.save(c,write) and story.load(read).revision==2)
saves['massive-b']='invalid'
assert(story.load(read).revision==1)
refuse_save=true
assert(not story.save(c,write) and c.revision==2)
refuse_save=false
c.revision=4503599627370495
assert(not story.save(c,write) and c.revision==4503599627370495)
saves={}

-- Authored routes connect every starting point, room and exit over 1,000 seeds.
local motives, room_variants = {}, {}
for seed = 1, 1000 do
    c = story.new(seed)
    for chapter = 1, 4 do
        for area = 1, 2 do
            local m = story.layout(definition,c,derive)
            local repeated = story.layout(definition,c,derive)
            assert(m.crossing == repeated.crossing and m.rooms[2].x == repeated.rooms[2].x)
            assert(m.start[2] > m.rooms[1].z and m.rooms[1].z > m.rooms[2].z and m.rooms[2].z > m.rooms[3].z)
            motives[m.motive.aggressor] = true
            if area==1 then
                assert(math.abs(m.crossing)==6 and #m.exits==1 and m.exits[1][2]<m.rooms[3].z)
            else
                for _, room in ipairs(m.rooms) do
                    assert(math.abs(room.x)+2.9<13.4 and room.count>0)
                    room_variants[room.x]=true
                end
                for _, exit in ipairs(m.exits) do assert(exit[2] < m.rooms[3].z and math.abs(exit[1]) < 13.4) end
                assert(m.rooms[3].boss)
            end
            story.advance(c,seed%2+1)
        end
    end
    assert(c.victory and story.ending(c,definition.motives[seed%3+1]):find('sealed'))
end
assert(motives.robbers and motives.slavers and motives['the levy'])
assert(room_variants[-4] and room_variants[0] and room_variants[4])
for choice=1,2 do
    c=story.new(42)
    c.chapter,c.choice=2,choice
    local m=story.layout(definition,c,derive)
    assert(m.crossing==(choice==1 and -6 or 6))
end

-- Verify mastery bounds, sword arcs, spell lines and a single credit per action.
local function close(a,b) return math.abs(a-b)<.00001 end
local dx,dz,len = rules.direction(3,4)
assert(close(dx,.6) and close(dz,.8) and len==5)
assert(rules.direction(0,0)==0)
local x,z = rules.screen(rules.screen(.6,.8))
assert(close(x,.6) and close(z,.8))
for _, row in ipairs({{0,0},{7,0},{8,1},{25,1},{26,2},{61,2},{62,3}}) do assert(rules.rank(row[1])==row[2]) end
assert(rules.technique('sword',62).damage==13*27 and rules.technique('spell',62).range>12)
local p=rules.hero(0,0,story.new(42))
local a=rules.enemy(1,definition.enemies.raider,0,-1,false)
local b=rules.enemy(2,definition.enemies.orc,0,-2,false)
local g=rules.enemy(3,definition.enemies.brute,0,-4,true)
local t=rules.enemy(4,definition.enemies.raider,0,2,false)
local n=rules.enemy(5,definition.enemies.raider,0,-2,false)
b.az,n.phase=1,'wind'
local sword={kind='sword',move=rules.technique('sword',0),x=0,z=-1}
local spell={kind='spell',move=rules.technique('spell',0),x=0,z=-1}
local function clear() return true end
assert(rules.hit_enemies(p,sword,{a,b,t,n},clear)==3 and p.sword==1)
assert(a.hp==11 and b.hp>38 and t.hp==24 and n.phase=='recover')
g.phase='wind'
assert(rules.hit_enemies(p,spell,{a,g,t},clear)==2 and p.spell==1 and a.hp==0 and g.phase=='wind')
assert(rules.hit_enemies(p,spell,{g},function() return false end)==0 and p.spell==1)
assert(rules.hero_damage(p,8) and not rules.hero_damage(p,8))
p.invuln,p.evade=0,.1
assert(not rules.hero_damage(p,8))
local events={}
local sim={enemies={b},visible=clear,move=function(x,z,dx,dz) return x+dx,z+dz end,
    signal=function(kind) events[#events+1]=kind end}
local function tick(opts,dt)
    opts.mx,opts.mz=opts.mx or 0,opts.mz or 0
    rules.step_hero(p,opts,dt,sim)
end
p.evade,p.focus=0,0
tick({cast=true},.01)
assert(not p.attack)
p.focus=68
tick({cast=true,ax=0,az=-1,direct=true},.21)
assert(events[#events]=='spell' and p.spell==2)
tick({sword=true},.8)
assert(events[#events]=='sword')
tick({dodge=true},.03)
assert(p.dodge>0 and events[#events]=='dodge')
tick({dodge=true,mx=1},1)
p=rules.hero(0,0,story.new(1))
tick({mz=-1},.02)
assert(p.az==-1 and p.z<0)
for _, name in ipairs({'archer','brute','demon'}) do
    local e=rules.enemy(1,definition.enemies[name],0,-2,true)
    rules.step_enemy(e,p,.01,sim)
    assert(e.phase=='wind')
    rules.step_enemy(e,p,.02,sim)
    rules.step_enemy(e,p,1.4,sim)
    assert(e.phase=='recover')
    rules.step_enemy(e,p,2,sim)
    assert(e.phase=='idle')
    e.x,e.z=0,-10
    sim.visible=function() return false end
    local before=e.z
    rules.step_enemy(e,p,.2,sim)
    assert(e.z>before)
    sim.visible=clear
end
rules.step_enemy(a,p,1,sim)

do
    local roamer=rules.enemy(1,definition.enemies.raider,42,0,false)
    roamer.home_chunk,roamer.x={},23
    rules.step_enemy(roamer,p,.5,sim)
    assert(roamer.x>23 and roamer.ax==1 and roamer.phase=='idle')
    rules.step_enemy(roamer,p,20,sim)
    rules.step_enemy(roamer,p,.5,sim)
    assert(roamer.x==roamer.home_x and roamer.z==roamer.home_z)
end

-- Exercise real entry points against deterministic fake platform services.
include('scripts/main.lua')
init()
update(.016)
draw()
assert(#tiles>50 and sprites>0 and status[1]==100 and status[2]==68)
canvas_width=390
draw()
assert(#tiles>30 and status[3]==1 and status[4]==1 and status[10]=="Ashwick Farm")
canvas_width=1280
local S=game.state

-- Empty taps ignore mouse actions. A sword tap tracks its moving target, and
-- an armed spell uses the chosen ground point once while leaving mastery intact.
do
    local w,h=S.world,S.hero
    local e=rules.enemy(1,definition.enemies.raider,h.x+1.6,h.z,false)
    e.room,e.phase,e.timer=1,'recover',60
    w.enemies={e}
    local attacks={}
    w.signal=function(_,_,attack) attacks[#attacks+1]=attack end
    project_point=function(x,_,z) return 80+(x-h.x)*20,90+(z-h.z)*20,10 end
    ground_point=function(x) if x==200 then return h.x-6,h.z end end
    touch,held.fire,tap=true,true,{200,90,false,false}
    update(.02)
    assert(not h.attack and #attacks==0)
    tap={112,90,false,false}
    update(.02)
    assert(h.attack and h.ax>.99)
    e.x,e.z,tap=h.x,h.z-2,nil
    update(.13)
    assert(#attacks==1 and attacks[1].hits==1 and attacks[1].z<-.99 and h.sword==1)
    update(.50)
    assert(#attacks==1 and not h.attack)
    held.fire,tap=false,{199,90,true,true}
    update(.02)
    assert(not h.attack)
    tap={200,90,true,true}
    update(.20)
    assert(#attacks==2 and attacks[2].hits==0 and attacks[2].x<-.99 and h.focus<68 and h.spell==0)
    tap=nil
    update(.80)
    assert(#attacks==2 and not h.attack)
    touch,project_point,ground_point=nil,nil,nil
end

local function open(chapter,area,choice)
    c=story.new(42)
    c.chapter,c.area,c.choice,c.revision=chapter,area,choice,2
    saves={['massive-b']=story.encode(c)}
    init()
    return S.world,S.hero
end
for chapter=1,4 do
    for area=1,2 do
        local w,h=open(chapter,area,chapter>1 and 2 or 0)
        assert(h.view_span>=46)
        axis_x,axis_y=.4,.8
        update(.18)
        axis_x,axis_y=0,0
        mouse_x,mouse_z=h.x+4,h.z-2
        update(.04)
        mouse_x,mouse_z=h.x,h.z
        update(.04)
        mouse_x,mouse_z=nil,nil
        for _, e in ipairs(w.quest) do
            e.phase,e.timer='wind',.3
            if e.boss then
                visual.animate(e,w)
                e.phase,e.timer='recover',.3
                visual.animate(e,w)
                e.phase='idle'
                visual.animate(e,w)
                e.phase='wind'
            end
        end
        visual.signal(w,'sword',h,sword)
        visual.signal(w,'spell',h,spell)
        visual.signal(w,'enemy',w.enemies[1])
        visual.signal(w,'dodge',h)
        visual.step(w,h,.10,1,2)
        draw()
        visual.step(w,h,.3)
        h.hurt=1
        draw()
        h.hurt,h.evade=0,1
        draw()
        h.evade,h.wait=0,.3
        draw()
        h.wait,h.attack=0,{kind='sword'}
        draw()
        h.attack.kind='spell'
        draw()
        h.attack=nil
        for _, e in ipairs(w.quest) do e.phase='recover'; draw(); e.hp=0 end
        update(.02)
        draw()
        assert(w.alive==0)
        if area==2 and chapter==1 then
            h.x,h.z=w.map.exits[2][1],w.map.exits[2][2]
        else
            h.x,h.z=w.map.exits[1][1],w.map.exits[1][2]
        end
        update(.02)
        draw()
        local exit_x,exit_z=h.x,h.z
        if chapter==1 and area==2 then
            -- Use the second tollhouse marker by clicking it, including manual cancellation.
            pointer_x,pointer_y=830,390
            ground_point=function() return exit_x-w.base_x,exit_z-w.base_z end
            presses.point,presses.jump=true,true
            update(.02)
            assert(S.journey.chapter==chapter and not h.order)
            presses.jump=false
            h.evade,h.dodge=0,0
            exit_x,exit_z=h.x,h.z
        else
            presses.interact=true
        end
        update(.02)
        presses.interact,presses.point=false,false
        pointer_x,pointer_y,ground_point=nil,nil,nil
        assert(S.hero==h and S.world==w and h.x==exit_x and h.z==exit_z,
            "Claiming a story marker keeps the hero in the same scene and position")
        if chapter==1 and area==2 then assert(S.journey.chapter==2 and S.journey.choice==2) end
        draw()
        if chapter==4 and area==2 then
            assert(S.journey.victory)
            update(.02)
        end
        land.clear(w)
    end
end
local w,h=open(1,1,0)
h.x,h.z=w.map.exits[1][1],w.map.exits[1][2]
update(.02)
assert(S.exit and S.banner_time>0)
h.hp=0
draw()
presses.interact=true
update(.02)
presses.interact=false
assert(S.hero.hp==100)
presses.restart=true
update(.02)
draw()
assert(S.restart_time>0)
refuse_save=true
update(.02)
assert(S.journey.seed~=42 and S.banner_time>0)
refuse_save=false
presses.restart=false
S.wave=2
S.hero.sword=8
update(1.9)
draw()
S.hero.spell=26
wall_hit=true
local too_close=w.visible(0,0,0,0)
assert(too_close and not w.visible(0,0,1,0))
wall_hit=nil
update(.015)
draw()

-- Cross a distant diagonal, evict a damaged encounter, retry a failed write and restore the checkpoint.
local chunks=include('scripts/chunks.lua')
local stream=include('scripts/stream.lua')
assert(loadfile('tests/world_layout.lua'))()(chunks)
do
    local world,hero=open(1,1,0)
    local function travel(x,z)
        hero.x,hero.z=x*chunks.size,z*chunks.size
        for i=1,9 do update(.02) end
        assert(world.cx==x and world.cz==z)
        return world.chunks[chunks.key(x,z)]
    end
    local ch=travel(-6,4)
    local foe=ch.roamers[1]
    foe.hp=0
    refuse_save=true
    world.signal("sword",hero,{hits=1,move=sword.move,x=1,z=0})
    assert(world.pending[ch.save_key]==1 and not stream.flush(world))
    travel(-55,74)
    assert(world.base_x~=0 and world.base_z~=0)
    refuse_save=false
    update(5.1)
    assert(next(world.pending)==nil and saves[ch.save_key]=='1')
    ch=travel(-6,4)
    assert(ch.roamers[1].hp==0 and ch.roamers[2].hp>0)
    local snapshot=assert(story.load(read))
    assert(snapshot.x==hero.x and snapshot.z==hero.z and snapshot.seed==42)
    hero.hp=0
    presses.interact=true
    update(.02)
    presses.interact=false
    assert(S.hero.hp==100 and S.hero.x==snapshot.x and S.hero.z==snapshot.z)
    assert(S.world.chunks[chunks.key(-6,4)].roamers[1].hp==0)
    assert(not story.decode("M2:42:1:1:0:0:0:0:4:0:0:1099511627776"))
end

-- Exercise mouse orders, UI hit-testing, both map layouts and accessibility values.
assert(loadfile('tests/navigation.lua'))()(include('scripts/navigation.lua'),rules,definition,story.new(42))
do
    assert(rules.practice(4)==.5 and rules.practice(17)==.5 and rules.practice(62)==1)
    local ui=include('scripts/hud.lua')
    local w,p=open(1,1,0)
    p.hp,p.focus,p.sword,p.spell=47,3,8,26
    p.grimoire.practice[1]=14
    p.wait,p.dodge=.24,.56
    update(.01);draw()
    assert(status[1]==47 and status[2]==3 and status[3]==2 and status[4]==5 and status[5]>0 and status[6]>0)
    local function fill_y(source)
        for _,q in ipairs(tiles) do if q[5]==source and q[7]==128 then return q[6] end end
    end
    assert(fill_y(128)>59 and fill_y(256)>95,'Liquids recede from the top of each globe')
    local last=p.elapsed
    paused=true;update(.5);draw();assert(p.elapsed==last and w.guide);paused=false
    pointer_x,pointer_y=1200,300
    ground_point=function() return p.x+6,p.z end
    -- A mouse click can begin and end between game frames. Both bindings see the edge.
    presses.point,presses.fire=true,true
    update(.03);assert(p.order and not p.attack)
    presses.point,presses.fire=false,false
    presses.jump=true;update(.03);presses.jump=false;assert(not p.order)
    local enemy=w.enemies[1];p.evade,p.wait=0,0
    project_point=function(x) if math.abs(x-enemy.x)<.001 then return pointer_x,pointer_y,10 end end
    presses.point=true;held.point=true;update(.03);draw()
    assert(w.target and status[12]:find(w.target.def.name,1,true))
    project_point,ground_point=nil,nil
    presses.point,held.point=false,false
    presses.map=true;update(.02);presses.map=false;draw();assert(status[9])
    assert(ui.hit(1280,720,false,true,640,360)=='map')
    presses.point=true;update(.02);presses.point=false;assert(not w.map_open)
    -- Each visible slot is hit at the same coordinates used to draw its icon.
    draw()
    for _,q in ipairs(tiles) do
        if q[6]==0 and q[7]==64 then
            assert(ui.hit(1280,720,false,false,q[1]+q[3]/2,q[2]+q[4]/2)==(q[5]-512)/64+1)
        end
    end
    pointer_x,pointer_y=nil,nil
    canvas_width,canvas_height,touch=390,788,true;update(.02);draw()
    assert(ui.hit(390,788,true,false,150,785)=='bar' and status[1]==47)
    canvas_width,canvas_height=753,350;draw()
    touch=false;gamepad=true;update(.02);draw();assert(w.gamepad)
    gamepad=false;xr=true;local before=sprites;draw();assert(sprites>=before+4);xr=false
    p.x,p.z=chunks.size*4,chunks.size*4;update(.02);w.map_open=true;canvas_width,canvas_height=1280,720;draw()
    assert(w.chunks[chunks.key(4,4)].rows and status[9])
    w.map_open=false
    p.focus,p.wait,p.evade=rules.max_focus,0,0
    presses.cast=true;update(.01);presses.cast=false
    assert(p.attack and p.attack.kind=='spell' and p.focus<rules.max_focus,'A quick spell tap casts once')
    p.wait=0;presses.fire=true;update(.01);presses.fire=false
    assert(p.attack and p.attack.kind=='sword','A quick sword key tap swings in place')
    new_game=true;update(.02);new_game=false;assert(S.journey.seed~=42 and not S.world.map_open)
end

assert(loadfile("tests/warbands.lua"))()(open,definition,rules,visual)

assert(loadfile("tests/weapons.lua"))()(open,rules,visual)
assert(loadfile("tests/grimoires.lua"))()(open,rules)

debug.sethook()
local output=assert(io.open(arg[1],'w'))
for file, hits in pairs(marks) do
    for line in pairs(hits) do output:write(file, ':',line,'\n') end
end
output:close()
print('Lua unit tests passed')
