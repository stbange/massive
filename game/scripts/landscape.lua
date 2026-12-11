local M = {}
local chunks = eng.mod.include("scripts/chunks.lua")
local pale, timber, slate = {.83,.80,.72}, {.58,.51,.47}, {.58,.63,.74}

function M.assets(content)
    local a = {tex={}, mesh={}, audio={}, vox={}}
    for _, name in ipairs({"moor","fen","quarry","ash","path","straw","tollstone","palisade",
                           "slate","obsidian","timber","roof"}) do
        local path = "assets/materials/" .. name .. ".png"
        a.tex[name] = eng.asset.load_texture(path, false)
        assert(a.tex[name] > 0, "Missing " .. path)
    end
    a.tex.hud = eng.asset.load_texture("assets/ui/hud.png", false)
    a.tex.actors = eng.asset.load_texture("assets/sprites/characters.png", true)
    a.tex.warbands = eng.asset.load_texture("assets/sprites/warbands.png", true)
    a.tex.grimoires = eng.asset.load_texture("assets/sprites/grimoires.png", true)
    a.tex.weapons = eng.asset.load_texture("assets/sprites/weapons.png", true)
    a.tex.spoils = eng.asset.load_texture("assets/sprites/spoils.png", true)
    a.tex.spark = eng.asset.load_texture("assets/sprites/spark.png", false)
    a.mesh.box = eng.asset.box(1, 1, 1)
    a.mesh.disc = eng.asset.cylinder(.5, .5, 1, 18)
    a.mesh.pine = eng.asset.cylinder(.5, .015, 1, 8)
    for _, name in ipairs({"roof", "rock", "ring", "floor"}) do
        local path = "assets/meshes/" .. name .. ".obj"
        a.mesh[name] = eng.asset.load_mesh(path)
        assert(a.mesh[name] > 0, "Missing " .. path)
    end
    for _, name in ipairs({"sword","spell","dodge","impact","checkpoint","ember","loot"}) do
        a.audio[name] = eng.audio.load("assets/audio/" .. name .. ".wav")
    end
    for _, def in pairs(content.enemies) do
        if def.voxel and not a.vox[def.voxel] then
            local parts = {}
            for _, name in ipairs({"torso", "head", "limb"}) do
                local path = "assets/voxels/" .. def.voxel .. "-" .. name .. ".vox"
                parts[name] = eng.asset.load_mesh(path)
                assert(parts[name] > 0, "Missing " .. path)
            end
            a.vox[def.voxel] = parts
        end
    end
    return a
end

function M.spawn(w, name, mesh, material, x, y, z, sx, sy, sz, color, solid, yaw, emissive)
    if w.features and (solid or name=="bridge-deck" or name=="riverbed") then
        w.features[#w.features+1]={x=x,z=z,w=sx,h=sz,water=name=="river-collision" or name=="riverbed",bridge=name=="bridge-deck"}
    end
    local e = eng.scene.spawn(name)
    w.entities[#w.entities + 1] = e
    eng.scene.set_pos(e, x+(w.offset_x or 0), y, z+(w.offset_z or 0))
    eng.scene.set_scale(e, sx, sy, sz)
    if yaw then eng.scene.set_rot_deg(e, 0, yaw, 0) end
    if mesh then
        eng.scene.set_mesh(e, w.assets.mesh[mesh] or mesh, {
            tex=w.assets.tex[material], color=color, cast_shadow=mesh ~= "ring" and not emissive,
            roughness=.86, emissive=emissive, occluder=false,
        })
    end
    if solid then
        eng.physics.add_body(e, {shape="aabb", motion="static", half_extents={sx/2, sy/2, sz/2}})
    end
    return e
end

local function box(w, name, tex, x, y, z, sx, sy, sz, color, solid, yaw)
    return M.spawn(w, name, "box", tex, x, y, z, sx, sy, sz, color, solid, yaw)
end

local function strip(w, tex, x1, z1, x2, z2, width, tint, elevation)
    local dx, dz = x2 - x1, z2 - z1
    if w.features then
        w.features[#w.features+1]={path=true,x=x1,z=z1,dx=dx,dz=dz,w=width}
    end
    box(w, tex, tex, (x1+x2)/2, elevation, (z1+z2)/2, width, .06,
        math.sqrt(dx*dx + dz*dz), tint, false, math.atan2(dx, dz) * 180 / math.pi)
end

local function cabin(w, name, x, z, sx, sz, burnt)
    box(w, name, "timber", x, 1.05, z, sx, 2.4, sz, burnt and {.50,.42,.34} or pale, true)
    box(w, "rubble-foundation", "tollstone", x, .18, z, sx+.15, .55, sz+.15, pale)
    if not burnt then
        M.spawn(w, "tiled-roof", "roof", "roof", x, 2.26, z, sx+.65, 1.93, sz+.75, pale)
    else
        M.spawn(w, "collapsed-roof", "roof", "roof", x-.65, 1.48, z-.3, sx*.56, 1.3, sz, timber)
    end
    for _, sign in ipairs({-1, 1}) do
        box(w, "corner-beam", "timber", x+sign*(sx/2-.15), 1.23, z+sz/2+.03, .22, 2.56, .22, timber)
        M.spawn(w, "lit-window", "box", nil, x+sign*(sx*.24), 1.42, z+sz/2+.034, .72, .80, .055,
            {1,.58,.21}, false, nil, .34)
    end
    box(w, "door", "timber", x, .82, z+sz/2+.055, .92, 1.68, .10, {.36,.30,.24})
end

local function tree(w, x, z, h, color)
    M.spawn(w, "trunk", "disc", "timber", x, h*.23, z, h*.11, h*.46, h*.11, timber)
    for i = 1, 3 do
        local width = h * (.64 - .11*i)
        M.spawn(w, "canopy", "pine", "moor", x, h*(.39 + .15*i), z,
                width, h*.49, width, {color[1]*i*.16+.28, color[2]*i*.16+.32, color[3]*i*.16+.27}, false, 31*i)
    end
end

local function pillar(w, tex, x, z, h, color, solid)
    box(w, "column", tex, x, h/2, z, 1.08, h, 1.08, color, solid)
    box(w, "plinth", tex, x, .11, z, 1.48, .23, 1.48, color)
    box(w, "capital", tex, x, h-.04, z, 1.35, .29, 1.35, color)
end

local function light(w, i, x, y, z, color)
    local opts = {type="point", pos={x,y,z}, color=color, range=12, pocket=0}
    if not w.lights[i] then w.lights[i] = eng.render.add_light(opts)
    else eng.render.set_light(w.lights[i], opts) end
end

local function fire(w, i, x, y, z, rate, color)
    x,z=x+w.offset_x,z+w.offset_z
    w=w.world
    w.fires[i] = {x=x, y=y, z=z, color=color}
    if not w.emitters[i] then
        w.emitters[i] = eng.fx.spawn(eng, "fire", x, y, z, 0,
            {rate=rate, cap=150, life=1.25, size_start=.46, size_end=.93, wind={1.6,.1,-.4}})
    else
        eng.particles.set_pos(w.emitters[i], x, y, z, 0)
        eng.particles.set_rate(w.emitters[i], rate)
    end
    light(w, i, x, y + 1.1, z, color)
end

function M.clear(w)
    for i = #w.entities, 1, -1 do eng.scene.despawn(w.entities[i]) end
    w.entities = {}
end

function M.clear_landmark(w)
    w.fires = {}
    eng.render.set_water(false)
    for _, e in ipairs(w.emitters) do eng.particles.set_rate(e, 0) end
    if w.smoke then eng.particles.set_rate(w.smoke,0) end
    for i in ipairs(w.lights) do light(w, i, 0, -30, 0, {0,0,0}) end
end

local function outside(w, map, chapter_no, derive, seed)
    local chapter, cx = map.chapter, map.crossing
    local ground = chapter.ground
    local half=chunks.size/2
    M.spawn(w,"near-bank","floor",ground,0,0,(half-1.6)/2,chunks.size,1,half+1.6,pale)
    M.spawn(w,"far-bank","floor",ground,0,0,-(half+8.4)/2,chunks.size,1,half-8.4,pale)
    box(w,"riverbed",chapter.masonry,0,-1.30,-5,chunks.size,.44,7.6,{.45,.49,.59})
    eng.fx.water(eng, chapter_no < 3 and "alpine_river" or "murky_swamp", {
        level=-.42, size_x=chunks.size, size_z=7.1, center_x=w.offset_x, center_z=w.offset_z-5, follow_camera=false,
        wave_amp=.12, wave_freq=.82, foam_width=.27, wind_dir={1,.12}, flow={1.3,0},
        scatter=chapter_no == 4 and {.53,.12,.045} or {.074,.131,.148},
    })
    for i = -4, 4 do
        box(w, "bridge-deck", "timber", cx, -.14, -5+i*.86, 5.25, .40, .82, pale)
    end
    for _, side in ipairs({-1, 1}) do
        local x = cx + side*2.50
        for j = -3, 3, 2 do
            box(w, "bridge-post", "timber", x, .48, -5+j, .19, 1.48, .21, pale)
        end
        box(w, "bridge-rail", "timber", x, .93, -5, .14, .16, 7.7, pale)
        local edge = side*half
        local inner = cx + side*2.48
        M.spawn(w, "river-collision", nil, nil, (edge+inner)/2, .75, -5,
                math.abs(edge-inner), 1.5, 6.7, nil, true)
    end
    strip(w, "path", 0, 19, 0, 8, 3.8, pale, .015)
    strip(w, "path", 0, 8, cx, -1.35, 3.6, pale, .025)
    strip(w, "path", cx, -8.9, 0, -22, 3.9, pale, .015)
    strip(w, "path", 0, -22, 0, -38, 4.6, pale, .025)

    if chapter_no == 1 then
        cabin(w, "burning-barn", -8, 6, 6.6, 4.0, true)
        cabin(w, "farmhouse", -10, 15, 5.1, 4.2, false)
        cabin(w, "mill", cx-7.3, -13.6, 4.1, 5, false)
        box(w,"wagon-bed","timber",-3.8,.85,.7,1.58,.42,2.4,pale)
        for _, x in ipairs({-4.64,-2.96}) do
            for _, z in ipairs({-.10,1.46}) do
                local wheel=M.spawn(w,"ironbound-wheel","disc","timber",x,.55,z,1.08,.18,1.08,timber)
                eng.scene.set_rot_deg(wheel,0,0,90)
            end
        end
        for i = 1, 6 do
            local x,z = -12.4-i%3*1.3, -10.4-math.floor(i/3)*1.5
            box(w,"weathered-marker","tollstone",x,.43,z,.47,.86,.27,slate,false,11*i)
            M.spawn(w,"marker-crown","roof","tollstone",x,.86,z,.47,.29,.27,slate,false,11*i)
        end
        box(w, "field", "straw", 8.5, .02, 10.1, 8.4, .08, 12, pale)
        for i = 1, 8 do
            local x = i * .88 + 4.3
            box(w, "crop-row", "straw", x, .065, 10.1, .47, .12, 11.5, {.93,.84,.69})
        end
        for i = 1, 8 do
            box(w, "fence-post", "timber", 4.0+i*1.35, .47, 3.8, .19, .98, .21, pale)
            box(w, "fence-rail", "timber", 4.0+i*1.35, .60, 3.8, 1.35, .14, .14, pale)
        end
        for i = 1, 7 do
            M.spawn(w, "hay-bale", "disc", "straw", -5.0-i%3*.55, .28, 1.8+i*.45,
                    .78, .50, .78, pale)
        end
        fire(w, 1, -7.5, 2.3, 6.65, 48, {19,7.0,2.1})
        fire(w, 2, -9.0, 1.72, 5.4, 29, {15,4.7,1.1})
        fire(w, 3, cx+3.0, .35, -11.9, 15, {6,2.2,.60})
        local world=w.world
        if world.smoke then
            eng.particles.set_pos(world.smoke,w.offset_x-8,3.8,w.offset_z+6.1,0)
            eng.particles.set_rate(world.smoke,23)
        else
            world.smoke = eng.fx.spawn(eng,"smoke",w.offset_x-8,3.8,w.offset_z+6.1,0,
                {rate=23, cap=130, life=3.1, size_start=.73, size_end=2.45,
                 color_start={.24,.23,.22,.59}, color_end={.21,.21,.23,0}, wind={1.5,.1,-.38}})
        end
        for i = 1, 14 do
            local x = -26 + derive(seed,"grove",i) % 17
            local z = 5 + derive(seed,"grove-depth",i) % 25
            tree(w,x,z,2.9 + (i*37%24)*.10,{.63,.93,.59})
        end
    elseif chapter_no == 2 then
        for i = 1, 8 do
            pillar(w, "palisade", i*2.1-9.5, -24.2, 1.72, pale, false)
        end
        cabin(w, "millrace", cx-6.5, -12, 4.4, 4, false)
        fire(w, 1, 5.8, .6, -26, 34, {12,4,1})
    else
        for i = 1, 8 do
            local x = (i%2==0 and 1 or -1)*(5+i%3*3)
            local h = chapter_no == 3 and 3.2+i*.34 or 5.0+i*.49
            M.spawn(w, "ridge-spire", "rock", chapter.masonry, x, -.3, -12-i*2.4,
                    2.8, h, 3.4, slate, false, i*39)
        end
        fire(w, 1, -8.2, .65, -18.3, 39, chapter_no == 4 and {15,2.7,3.5} or {7,4.2,1.2})
        fire(w, 2, 7.9, .65, -24.3, 28, {14,5,1.7})
    end
    for i = 1, 34 do
        local side = i%2==0 and 1 or -1
        local x = side * (13 + derive(seed, "tree-x", i) % 29)
        local z = -45 + derive(seed, "tree-z", i) % 72
        local h = 2.5 + derive(seed, "tree-height", i) % 37 / 10
        if z > -1 or z < -9 then
            if chapter_no < 3 then tree(w, x, z, h, chapter.tint)
            else M.spawn(w, "boulder", "rock", chapter.masonry, x, -.5, z, h, h*1.5, h, slate, false, 17*i) end
        end
    end
    for i = 1, 24 do
        local x = (i%2 == 0 and -1 or 1) * (4 + derive(seed,"river-stone",i) % 32)
        local z = i%3 == 0 and -1.35 or -8.8
        if math.abs(x-cx) > 3.1 then
            local h = .32 + derive(seed,"river-stone-size",i) % 9 * .07
            M.spawn(w,"river-stone","rock","tollstone",x,-.21,z,1.3*h,h,h,slate,false,31*i)
        end
    end
    for _, x in ipairs({-2.8, 2.8}) do pillar(w, chapter.masonry, x, -31.8, 3.4, pale, true) end
    for _, x in ipairs({-1.42,1.42}) do
        local arch = box(w,"pointed-arch",chapter.masonry,x,4.52,-31.8,3.8,.60,1.46,pale)
        eng.scene.set_rot_deg(arch,0,0,x<0 and 41 or -41)
    end
    for _, x in ipairs({-4.9,4.9}) do
        box(w,"gate-tower",chapter.masonry,x,2.05,-33.1,2.2,4.1,2.45,slate)
        M.spawn(w,"tower-peak","roof","roof",x,4.08,-33.1,2.68,2.55,2.91,slate)
    end
end

local function inside(w, map, chapter_no)
    local tex = map.chapter.masonry
    M.spawn(w,"flagstone","floor",tex,0,0,0,chunks.size,1,chunks.size,pale)
    for _, x in ipairs({-14, 14}) do
        box(w, "side-wall", tex, x, 1.50, -25, 1.3, 3.0, 28, slate, true)
        box(w, "side-wall", tex, x, 1.50, 5, 1.3, 3.0, 20, slate, true)
        for _, z in ipairs({8, 1, -7, -15, -23, -31}) do pillar(w, tex, x, z, 3.4, pale, true) end
    end
    for i, room in ipairs(map.rooms) do
        local z = room.z+4.0
        for _, side in ipairs({-1, 1}) do
            local gap = room.x+side*2.9
            local edge = side*13.4
            box(w, "arch-wall", tex, (gap+edge)/2, .89, z, math.abs(edge-gap), 1.78, 1.25, slate, true)
            pillar(w, tex, gap, z, 2.55, pale, true)
        end
        local xx = room.x < 0 and 10.8 or -10.8
        local color = chapter_no == 4 and {12,2,4.5} or {13,4.6,1.5}
        local pillar_x = i == 3 and xx or -xx
        pillar(w, tex, pillar_x, room.z-2.8, 1.22, pale, true)
        fire(w, i, pillar_x, 1.32, room.z-2.8, 16, color)
    end
    for _, x in ipairs({-9,9}) do box(w,"far-wall",tex,x,1.52,-38,11,3.05,1.5,slate,true) end
    for _, x in ipairs({-7, 7}) do pillar(w, tex, x, -36.7, 4.5, pale, true) end
    if chapter_no == 4 then
        box(w, "gate", tex, 0, 3, -37, 9.5, 6, 1.2, {.60,.42,.57})
        M.spawn(w, "rift", "box", nil, 0, 2.8, -36.31, .75, 4.6, .13, {1,.15,.25}, false, 0, 2.4)
    end
end

local function blend_weather(w, dt)
    local target = w.target_weather
    if not target then return end
    if dt >= w.blend_time then
        w.weather,w.target_weather = target,nil
    else
        local t, mixed = dt/w.blend_time, {}
        for name,value in pairs(target) do
            local prev = w.weather[name]
            if type(value) == "table" then
                local rgb = {}
                for i=1,3 do rgb[i] = prev[i]+(value[i]-prev[i])*t end
                mixed[name] = rgb
            else
                mixed[name] = prev+(value-prev)*t
            end
        end
        w.weather,w.blend_time = mixed,w.blend_time-dt
    end
    eng.render.set_sky_fx(w.weather)
    eng.render.set_retro(w.weather)
    eng.render.set_light(w.sun,{color=w.weather.light})
end

function M.atmosphere(w, chapter, indoor, immediate)
    if w.palette == chapter and w.indoor == indoor and not immediate then return end
    w.palette,w.indoor = chapter,indoor
    if not w.sun then
        local dir = {-.56,-.68,.37}
        eng.fx.sky(eng,"overcast_forest",{sun_dir=dir,star_scale=180})
        eng.render.set_retro({preset="lowres_realism", pixel_height=360, fog_height=5.1,
            ssao=.52, bloom=.25, sharp_upscale="sharp"})
        w.sun = eng.render.add_light({type="directional",dir=dir,color={1,1,1}})
    end
    local k = indoor and .74 or .96
    local sky = eng.fx.skies[chapter.sky] or eng.fx.skies.alpine_day
    w.target_weather = {sun_color=chapter.tint, zenith=sky.zenith, horizon=sky.horizon, ground=sky.ground,
        sun_glow=sky.sun_glow or 0, sun_size=sky.sun_size or 0, stars=sky.stars or 0, clouds=sky.clouds or 0,
        fog_color=chapter.fog, fog_density=indoor and .016 or .012, volumetric_fog=indoor and .32 or .26,
        light={chapter.tint[1]*k,chapter.tint[2]*k,chapter.tint[3]*k}}
    w.blend_time = 1.5
    if immediate or not w.weather then blend_weather(w,w.blend_time) end
end

function M.landmark(chunk,map,chapter,area,seed)
    if area == 2 then inside(chunk,map,chapter)
    else outside(chunk,map,chapter,eng.gen.seed_derive,seed) end
    local half=chunks.size/2
    local gates=chunks.gates(seed,chunk.cx,chunk.cz)
    strip(chunk,"path",0,19,chunks.meters(gates.south),half,4.2,pale,.013)
    strip(chunk,"path",0,-38,chunks.meters(gates.north),-half,4.2,pale,.013)
    for _,side in ipairs({-1,1}) do
        local z=chunks.meters(side<0 and gates.west or gates.east)
        strip(chunk,"path",side*half,z,side*18,z,3.8,slate,.012)
        pillar(chunk,map.chapter.masonry,side*(half-6),z+3.4,2.1,pale,true)
    end
end

function M.dungeon(chunk,plan,chapter,slot)
    local n,tile,size = chunks.tiles,chunks.tile,chunks.size
    local walls = table.concat(plan.rows,"\n"):gsub("#","7")
    local crest={}
    for z=1,n do crest[z]=string.rep(".",n) end
    for _,r in ipairs(plan.rooms) do
        local z=r.z+r.rz+1
        for x=r.x-r.rx,r.x-r.rx+r.tall do
            if plan.rows[z]:sub(x,x)=="#" then crest[z]=crest[z]:sub(1,x-1).."7"..crest[z]:sub(x+1) end
        end
    end
    local mesh,voxel=eng.asset.voxel_ascii({walls,table.concat(crest,"\n")},n,2,n,tile,slot or 0)
    assert(mesh>0 and voxel>0,"Could not build streamed terrain")
    local ground = plan.region<3 and chapter.ground or chapter.masonry
    M.spawn(chunk,"dungeon-floor","floor",ground,0,0,0,size,1,size,pale)
    local base = (plan.region<3 and 1.7 or 2.45)-tile
    local wall = M.spawn(chunk,"dungeon-walls",mesh,chapter.masonry,-size/2,base,-size/2,1,1,1,slate)
    assert(eng.physics.add_body(wall,{shape="voxel",motion="static",voxel_id=voxel})>0)
    for _,room in ipairs(plan.rooms) do
        local x=chunks.meters(room.x-room.rx+1)
        local z=chunks.meters(room.z-room.rz+1)
        local height=1.6+room.tall*.67
        if room.detail==0 and plan.region<3 then
            tree(chunk,x,z,height+1.6,chapter.tint)
        elseif room.detail==1 then
            pillar(chunk,chapter.masonry,x,z,height,pale,true)
        elseif room.detail==2 then
            box(chunk,"stone-tomb",chapter.masonry,x,.43,z,1.24,.86,2.1,slate,true)
            M.spawn(chunk,"tomb-lid","roof",chapter.masonry,x,.86,z,1.42,.4,2.29,pale)
        elseif room.detail==3 then
            M.spawn(chunk,"standing-stone","rock",chapter.masonry,x,0,z,1.8,height+1.1,1.9,slate,false,room.x*17)
        elseif room.detail==4 then
            box(chunk,"shrine",chapter.masonry,x,.58,z,1.12,1.16,1.12,slate,true)
            M.spawn(chunk,"votive-flame","pine",nil,x,1.42,z,.37,.62,.37,{1,.62,.19},false,0,1.4)
        end
    end
    return voxel
end

function M.flicker(w, t, dt)
    blend_weather(w,dt)
    for i, f in ipairs(w.fires) do
        local s = .87+.13*math.sin(t*11.4+i)+.09*math.sin(t*23.17-i)
        light(w, i, f.x, f.y + 1.1, f.z, {f.color[1]*s, f.color[2]*s, f.color[3]*s})
    end
end

return M
