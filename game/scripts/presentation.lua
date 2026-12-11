local M = {}
local atlas = {hero=0, raider=1, archer=2, warden=3, orc=4, hornling=5, imp=6}
local yaw_scale = 180/math.pi
local ember, gold, green = {1,.29,.12}, {1,.74,.35}, {.23,.93,.74}
local pieces = {
    {"torso", 0,1.08,0, -.8,0,-.5}, {"head", 0,2.13,-.10, -.6,0,-.4},
    {"limb", -.82,1.95,0, -.3,-1.05,-.3}, {"limb", .82,1.95,0, -.3,-1.05,-.3},
    {"limb", -.38,1.12,0, -.3,-1.12,-.3}, {"limb", .38,1.12,0, -.3,-1.12,-.3},
}

function M.prepare(w, hero, landscape)
    w.effects, w.effect_index, w.markers = {}, 0, {}
    for i = 1, 10 do
        w.effects[i] = {node=landscape.spawn(w,"combat-effect","box",nil,0,-12,0,1,1,1,ember,false,0,.8), life=0}
    end
    hero.mark = landscape.spawn(w,"hero-ring","ring",nil,0,-10,0,.67,1,.67,green,false,0,.44)
    for i = 1, 2 do
        w.markers[i] = landscape.spawn(w,"objective-ring","ring",nil,0,-10,0,1.28,1,1.28,gold,false,0,.8)
    end
    w.aim_mark = landscape.spawn(w,"aim-mark","ring",nil,0,-10,0,.18,1,.18,green,false,0,.36)
    w.target_mark = landscape.spawn(w,"target-ring","ring",nil,0,-10,0,1,1,1,{.92,.38,.26},false,0,.48)
    w.enemy_ring = landscape.spawn(w,"enemy-windup","ring",nil,0,-10,0,1,1,1,ember,false,0,.55)
end

function M.attach(w, e, landscape)
    if not e.def.voxel or e.root then return end
    local owner = {assets=w.assets,entities={}}
    e.nodes=owner
    local root = landscape.spawn(owner,"voxel-actor",nil,nil,e.x-w.base_x,0,e.z-w.base_z,1,1,1)
    e.root, e.joints = root, {}
    local scale = e.def.size / 3.1
    eng.scene.set_scale(root, scale, scale, scale)
    for i, part in ipairs(pieces) do
        local joint = landscape.spawn(owner,"voxel-joint",nil,nil,part[2],part[3],part[4],1,1,1)
        local mesh = w.assets.vox[e.def.voxel][part[1]]
        local piece = landscape.spawn(owner,"voxel-part",mesh,nil,part[5],part[6],part[7],1,1,1,{1,1,1})
        eng.scene.set_parent(joint, root)
        eng.scene.set_parent(piece, joint)
        e.joints[i] = joint
    end
end

function M.animate(e,w)
    if not e.root then return end
    if w.in_sight and not w.in_sight(e.x,e.z) then
        if not e.hidden then eng.scene.set_pos(e.root,0,-120,0);e.hidden=true end
        return
    end
    e.hidden=false
    local dead, wind = e.hp <= 0, e.phase == "wind"
    local walk = not dead and e.phase == "idle"
    local stride = walk and math.sin(e.elapsed*7.1) or 0
    local lean = wind and -19 or (e.phase == "recover" and 26 or 1)
    local yaw = math.atan2(-e.ax,-e.az) * yaw_scale
    eng.scene.set_pos(e.root, e.x-w.base_x, dead and .17 or math.abs(stride)*.08, e.z-w.base_z)
    eng.scene.set_rot_deg(e.root, dead and -76 or lean*.4, yaw, 0)
    for i, joint in ipairs(e.joints) do
        local arm = i == 3 or i == 4
        local sign = i%2 == 0 and 1 or -1
        local swing = i < 3 and lean or stride*sign*(arm and 25 or 38)
        if arm and wind then swing = -65 end
        eng.scene.set_rot_deg(joint, swing, 0, arm and sign*12 or 0)
    end
end

local spans = {46, 54, 64, 76}

function M.camera(w, p, tier, dt)
    local target = spans[tier]
    local height = p.view_span or target
    p.view_span = height + (target - height) * math.min(1, dt * 2.8)
    eng.camera.orthographic(p.view_span)
    local x, z = p.x-w.base_x+1.3, p.z-w.base_z-p.view_span*.096
    eng.camera.look_at(x-22, 35.8, z+22, x, 1.2, z, 0)
end

function M.aim(w, p, combat, mx, mz)
    local sx, sy = eng.input.aim_axis()
    local wx, wz = eng.camera.mouse_ground(.04)
    if sx * sx + sy * sy >= .075 then
        local ax, az = combat.direction(combat.screen(sx, sy))
        return ax, az, false
    end
    if wx then
        wx,wz=wx+w.base_x,wz+w.base_z
        local ax, az, d = combat.direction(wx-p.x, wz-p.z)
        if d > .45 then return ax, az, true, wx, wz end
    end
    if mx*mx+mz*mz > .01 and not p.last_aim then return combat.direction(mx,mz) end
end

local function sprite_height(kind)
    return kind == "imp" and 1.85 or 2.45
end

function M.pick_enemy(w, px, py, minimum)
    local target, best = nil, 1
    for _, e in ipairs(w.enemies) do
        if e.hp > 0 and (not w.in_sight or w.in_sight(e.x,e.z)) then
            local h = e.def.size or sprite_height(e.def.sprite)
            local x, y, scale = eng.camera.project(e.x-w.base_x, h*.46, e.z-w.base_z)
            if x then
                local rx = math.max(minimum, scale*(e.def.size and h*.48 or 1.08) + 4)
                local ry = math.max(minimum, scale*h*.47 + 4)
                local score = ((px-x)/rx)^2 + ((py-y)/ry)^2
                if score < best then target, best = e, score end
            end
        end
    end
    return target
end

function M.touch_target(w, px, py, forced)
    local target=M.pick_enemy(w,px,py,17)
    if target then return {x=target.x, z=target.z, target=target} end
    if forced then
        local x, z = eng.camera.ground_at(px, py, .04)
        if x then return {x=x+w.base_x, z=z+w.base_z} end
    end
end

local function actor(w, e, kind)
    local hero = kind == "hero"
    local row = 0
    if e.hp <= 0 then row = 10
    elseif e.hurt > 0 then row = 9
    elseif hero and e.evade > 0 then row = 8
    elseif hero and e.attack then row = e.attack.kind == "spell" and 7 or 5
    elseif hero and e.wait > .12 then row = 6
    elseif e.phase == "wind" then row = 5
    elseif e.phase == "recover" then row = 6
    elseif (hero and (e.mx*e.mx+e.mz*e.mz) > .01) or (not hero and e.elapsed > .02) then
        row = 1 + math.floor(e.elapsed*10) % 4
    end
    local index = (atlas[kind] or atlas.raider)*11+row
    local red = e.hurt > 0 and 1.45 or 1
    local cool = e.hurt > 0 and .60 or 1
    local texture,uv=w.assets.tex.actors,{0,index/77,1,(index+1)/77}
    if e.def and e.def.art then
        local art=e.def.art
        local y=(math.floor(art/4)*11+row)/33
        uv={art%4/4,y,(art%4+1)/4,y+1/33}
        texture=w.assets.tex.warbands
    end
    eng.render.draw_sprite(e.x-w.base_x,.035,e.z-w.base_z,2.15,sprite_height(kind),texture,red,cool,cool,0,false,
        uv, math.atan2(-e.ax,-e.az)+math.pi)
end

function M.signal(w, event, p, a)
    local sound = (event == "enemy" or event=="shot_hit") and "impact" or event
    if event=="enemy" and p.heal_x then sound="loot" end
    eng.audio.play(w.assets.audio[sound], p.x-w.base_x, .8, p.z-w.base_z, 0)
    if (a and a.move.spell_id and a.move.spell_id~=1) or event == "dodge" or event=="shot_hit" or (a and a.move.item and a.move.item.speed>0) then return end
    local i = w.effect_index % #w.effects + 1
    w.effect_index = i
    local e = w.effects[i]
    e.burst=nil
    if event=="enemy" and (p.heal_x or p.def.style=="mortar" or p.call_impact or p.def.style=="pulse") then
        e.burst=p.heal_x and "heal" or "blast"
        e.x,e.z=p.heal_x or p.mark_x or p.x,p.heal_z or p.mark_z or p.z
        e.life,e.reach=.37,p.heal_x and 1.4 or (p.def.style=="pulse" and p.def.range or 2.8)
        eng.scene.set_pos(e.node,0,-12,0)
        return
    end
    if a and a.move.item then
        local item=a.move.item
        p.weapon_trace={x=p.x,z=p.z,dx=a.x,dz=a.z,reach=a.move.range,arc=item.arc,kind=item.kind,life=.18}
    end
    local cast = event == "spell"
    local dir_x, dir_z = p.ax, p.az
    local reach = event == "enemy" and p.def.range*.77 or a.move.range*.76
    if event == "enemy" then dir_x, dir_z = p.tx, p.tz end
    if a then dir_x, dir_z = a.x, a.z end
    e.life, e.cast, e.x, e.z = cast and .24 or .15, cast, p.x, p.z
    e.dx, e.dz, e.reach = dir_x, dir_z, reach
    eng.scene.set_mesh(e.node,w.assets.mesh.box,{color=cast and {.52,.87,1} or gold,
        emissive=cast and 1.1 or .8, cast_shadow=false})
    eng.scene.set_pos(e.node,p.x-w.base_x+dir_x*reach*.5,.20,p.z-w.base_z+dir_z*reach*.5)
    eng.scene.set_rot_deg(e.node,0,math.atan2(dir_x,dir_z)*yaw_scale,0)
    eng.scene.set_scale(e.node,cast and .44 or .11,.06,reach)
end

function M.step(w, p, dt, tx, tz)
    if p.weapon_trace then
        p.weapon_trace.life=p.weapon_trace.life-dt
        if p.weapon_trace.life<=0 then p.weapon_trace=nil end
    end
    for _, e in ipairs(w.effects) do
        if e.life > 0 then
            e.life = math.max(0, e.life - dt)
            if e.life == 0 then eng.scene.set_pos(e.node,0,-12,0) end
        end
    end
    eng.scene.set_pos(p.mark,p.x-w.base_x,p.hp > 0 and .081 or -10,p.z-w.base_z)
    local mark = p.view_span * .018
    eng.scene.set_scale(p.mark,mark,1,mark)
    eng.scene.set_pos(w.aim_mark,tx and tx-w.base_x or 0,tx and .09 or -10,tz and tz-w.base_z or 0)
    local target=w.target
    if target and target.hp>0 and p.hp>0 then
        local radius=math.max(.83,target.radius*1.35)
        eng.scene.set_pos(w.target_mark,target.x-w.base_x,.085,target.z-w.base_z)
        eng.scene.set_scale(w.target_mark,radius,1,radius)
    else
        eng.scene.set_pos(w.target_mark,0,-10,0)
    end
    for i, marker in ipairs(w.markers) do
        local exit=w.at_quest and not w.finished and w.map.exits[i]
        eng.scene.set_pos(marker,exit and exit[1]-w.base_x or 0,exit and .11 or -10,exit and exit[2]-w.base_z or 0)
    end
    local cue
    for _, e in ipairs(w.enemies) do
        M.animate(e,w)
        if e.boss and e.hp > 0 and e.phase == "wind" and w.in_sight(e.x,e.z) then cue = e end
    end
    if cue then
        local radius = cue.def.range
        eng.scene.set_pos(w.enemy_ring,cue.x-w.base_x,.075,cue.z-w.base_z)
        eng.scene.set_scale(w.enemy_ring,radius,1,radius)
    else
        eng.scene.set_pos(w.enemy_ring,0,-10,0)
    end
end

function M.draw(w, p)
    actor(w,p,"hero")
    if p.arms and p.hp>0 then
        local item=p.arms.items[p.arms.equipped]
        local cell=item.id-1
        local u,v=cell%16/16,math.floor(cell/16)/4
        local offset=p.attack and .72 or .40
        local size=math.min(1.7,.67+item.reach/430)
        eng.render.draw_sprite(p.x-w.base_x+p.ax*offset,.45,p.z-w.base_z+p.az*offset,size,size,
            w.assets.tex.weapons,.90,.86,.75,0,false,{u,v,u+1/16,v+.25})
    end
    local trace=p.weapon_trace
    if trace then
        local spread=trace.arc>0 and math.rad(trace.arc)*.5 or 0
        local phase=1-trace.life/.18
        for n=1,7 do
            local angle=spread*(2*(n/7+phase)*.5-1)
            local dx=trace.dx*math.cos(angle)-trace.dz*math.sin(angle)
            local dz=trace.dz*math.cos(angle)+trace.dx*math.sin(angle)
            local d=trace.reach*(spread>0 and .84 or n/7)
            local x,z=trace.x+dx*d,trace.z+dz*d
            if w.in_sight(x,z) then eng.render.draw_sprite(x-w.base_x,.65,z-w.base_z,.32,.38,w.assets.tex.spark,
                trace.kind==2 and .7 or 1,.79,trace.kind==2 and 1 or .59,0,true,nil,nil,1-phase) end
        end
    end
    for _,shot in ipairs(p.shots or {}) do
        for k=0,3 do
            local d=math.max(0,shot.distance-k*.31)
            local x,z=shot.ox+shot.x*d,shot.oz+shot.z*d
            if w.in_sight(x,z) then eng.render.draw_sprite(x-w.base_x,.85,z-w.base_z,.35,.27,w.assets.tex.spark,1,.83,.5,0,true) end
        end
    end
    local echo=p.weapon_echo
    if echo then
        local t=1-echo.life/.42
        for k=1,20 do
            local d=echo.length*(echo.radial and t or k/20*t)
            local dx,dz=echo.dx,echo.dz
            if echo.radial then dx,dz=math.cos(k*math.pi/10),math.sin(k*math.pi/10) end
            local x,z=echo.x+dx*d,echo.z+dz*d
            if w.in_sight(x,z) then eng.render.draw_sprite(x-w.base_x,.25+math.sin(t*math.pi)*.35,z-w.base_z,.8,1.1,w.assets.tex.spark,.75,.86,1,0,true) end
        end
    end
    for _, e in ipairs(w.enemies) do
        if w.in_sight(e.x,e.z) then
            if not e.root then actor(w,e,e.def.sprite) end
            if e.hp>0 and (e.phase=="wind" or (e.arrival or 0)>0) then
                local style=e.def.style
                if style=="mortar" or e.ally or e.call_x or (e.arrival or 0)>0 then
                    local x,z=e.x,e.z
                    local radius=.9
                    if style=="mortar" and e.phase=="wind" then x,z,radius=e.mark_x or e.x,e.mark_z or e.z,2.8 end
                    if e.call_x then x,z,radius=e.call_x,e.call_z,2.8 end
                    if e.ally then x,z,radius=e.ally.x,e.ally.z,1.15 end
                    for i=1,12 do
                        local a=i*math.pi/6+e.elapsed*.55
                        eng.render.draw_sprite(x-w.base_x+math.cos(a)*radius,.14,z-w.base_z+math.sin(a)*radius,
                            .34,.43,w.assets.tex.spark,e.ally and .46 or 1,e.ally and .94 or .46,.32,0,true)
                    end
                else
                    local reach=math.min(8,e.def.range)
                    for i=1,math.ceil(reach) do
                        eng.render.draw_sprite(e.x-w.base_x+e.tx*i*.86,.085,e.z-w.base_z+e.tz*i*.86,.30,.34,
                            w.assets.tex.spark,1,.24,.08,0,true)
                    end
                end
            end
        end
    end
    for _, e in ipairs(w.effects) do
        if e.life>0 and e.burst and w.in_sight(e.x,e.z) then
            local t=1-e.life/.37
            for i=1,16 do
                local angle=i*math.pi/8
                local radius=e.reach*(e.burst=="heal" and 1-t or .2+.8*t)
                eng.render.draw_sprite(e.x-w.base_x+math.cos(angle)*radius,.14+math.sin(t*math.pi)*.7,e.z-w.base_z+math.sin(angle)*radius,
                    .58,.75,w.assets.tex.spark,e.burst=="heal" and .48 or 1,e.burst=="heal" and 1 or .57,.33,0,true,nil,nil,1-t)
            end
        elseif e.life>0 and not e.burst then
            local color = e.cast and {.38,.72,1} or gold
            local a = math.min(1,e.life*7)
            local step = e.cast and .74 or 1.25
            for i = 1, math.ceil(e.reach/step) do
                eng.render.draw_sprite(e.x-w.base_x+e.dx*i*step,.22,e.z-w.base_z+e.dz*i*step,e.cast and .9 or .39,.8,
                    w.assets.tex.spark,color[1],color[2],color[3],0,true,nil,nil,a)
            end
        end
    end
    if w.finished then return end
    if not w.at_quest then
        local dx,dz=w.map.start[1]-p.x,w.map.start[2]-p.z
        local d=math.max(.01,math.sqrt(dx*dx+dz*dz))
        for i=2,4 do
            eng.render.draw_sprite(p.x-w.base_x+dx*i/d,.12,p.z-w.base_z+dz*i/d,.31,.4,w.assets.tex.spark,1,.76,.35,0,true)
        end
    elseif w.alive == 0 then
        for _,exit in ipairs(w.map.exits) do
            eng.render.draw_sprite(exit[1]-w.base_x,1.30+math.sin(p.elapsed*3)*.17,exit[2]-w.base_z,.70,.70,
                w.assets.tex.spark,1,.8,.42,0,true)
        end
    end
end

-- Keep vital signs beside the hero in the seated diorama, visible to both eyes.
function M.xr_vitals(w,p)
    for i,f in ipairs({p.hp/100,p.focus/68}) do
        eng.render.draw_sprite(p.x-w.base_x,2.7+i*.23,p.z-w.base_z,2.1,.16,w.assets.tex.hud,.12,.1,.09,0,false,{.991,.005,.995,.012})
        if f>0 then
            local offset=(1-f)*.74
            eng.render.draw_sprite(p.x-w.base_x-offset,2.72+i*.23,p.z-w.base_z-offset,2.1*f,.13,w.assets.tex.hud,
                i==1 and .85 or .22,i==1 and .20 or .53,i==1 and .14 or .97,0,false,{.991,.005,.995,.012})
        end
    end
end

return M
