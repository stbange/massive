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

function M.touch_target(w, px, py, forced)
    local target, best = nil, 1
    for _, e in ipairs(w.enemies) do
        if e.hp > 0 then
            local h = e.def.size or sprite_height(e.def.sprite)
            local x, y, scale = eng.camera.project(e.x-w.base_x, h*.46, e.z-w.base_z)
            if x then
                local rx = math.max(17, scale*(e.def.size and h*.48 or 1.08) + 4)
                local ry = math.max(17, scale*h*.47 + 4)
                local score = ((px-x)/rx)^2 + ((py-y)/ry)^2
                if score < best then target, best = e, score end
            end
        end
    end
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
    eng.render.draw_sprite(e.x-w.base_x,.035,e.z-w.base_z,2.15,sprite_height(kind),w.assets.tex.actors,red,cool,cool,0,false,
        {0,index/77,1,(index+1)/77}, math.atan2(-e.ax,-e.az)+math.pi)
end

function M.signal(w, event, p, a)
    local sound = event == "enemy" and "impact" or event
    eng.audio.play(w.assets.audio[sound], p.x-w.base_x, .8, p.z-w.base_z, 0)
    if event == "dodge" then return end
    local i = w.effect_index % #w.effects + 1
    w.effect_index = i
    local e = w.effects[i]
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
    for i, marker in ipairs(w.markers) do
        local exit=w.at_quest and not w.finished and w.map.exits[i]
        eng.scene.set_pos(marker,exit and exit[1]-w.base_x or 0,exit and .11 or -10,exit and exit[2]-w.base_z or 0)
    end
    local cue
    for _, e in ipairs(w.enemies) do
        M.animate(e,w)
        if e.boss and e.hp > 0 and e.phase == "wind" then cue = e end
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
    for _, e in ipairs(w.enemies) do
        if not e.root then actor(w,e,e.def.sprite) end
        if e.hp > 0 and e.phase == "wind" then
            local reach = math.min(7,e.def.range)
            for i = 1, math.ceil(reach) do
                eng.render.draw_sprite(e.x-w.base_x+e.tx*i*.86,.085,e.z-w.base_z+e.tz*i*.86,.30,.34,
                    w.assets.tex.spark,1,.24,.08,0,true)
            end
        end
    end
    for _, e in ipairs(w.effects) do
        if e.life > 0 then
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

function M.hud(w, p, journey, combat, line, note)
    local m = w.map
    local width = eng.camera.width()
    local max_chars = math.max(24, math.min(88, math.floor((width-34)/8)))
    local y = 16
    local function label(text)
        while #text > max_chars do
            local cut = text:sub(1,max_chars+1):match("^.*() ") or max_chars+1
            eng.render.draw_text(text:sub(1,cut-1),18,y)
            text = text:sub(cut):gsub("^ +", "")
            y = y+28
        end
        eng.render.draw_text(text,18,y)
        y = y+28
    end
    label(w.region_name:upper() .. "  /  " .. string.format("%02d",journey.chapter))
    label(line)
    local health = math.ceil(p.hp)
    local focus = math.floor(p.focus)
    local sword, spell = combat.rank(p.sword)+1, combat.rank(p.spell)+1
    if width < 600 then
        label(string.format("HP %d  FOCUS %02d  SWORD %d  SPELL %d",health,focus,sword,spell))
    else
        local hearts = string.rep("=",math.ceil(health/10)) .. string.rep("-",10-math.ceil(health/10))
        label(string.format("HP [%s] %d   FOCUS %02d   SWORD %d   SPELL %d",hearts,health,focus,sword,spell))
    end
    if note then label(note) end
end

return M
