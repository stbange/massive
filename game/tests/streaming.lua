local S=game.state
local chunks=eng.mod.include("scripts/chunks.lua")
local campaign=eng.mod.include("scripts/campaign.lua")
local stream=eng.mod.include("scripts/stream.lua")
local combat=eng.mod.include("scripts/combat.lua")
-- Each crossing also traverses a floating-origin boundary.
local cases={{31,5,1,0},{-32,-7,-1,0},{4,31,0,1},{-6,-32,0,-1}}
local leg,phase,trip=1,"place",0
local wx,wz,dx,dz,edge_x,edge_z,first_chunk,neighbor,origin_x,origin_z
local hero,world,last_x,last_z,initial_mask

local function check_dense_scene(w)
    local props={}
    for i=1,520 do
        props[i]=eng.scene.spawn("stream-density-test")
        eng.scene.set_mesh(props[i],w.assets.mesh.box)
    end
    local actor=props[#props]
    eng.procgen.person(actor,42)
    assert(eng.anim.bone_pos(actor,0),"Actors in a dense landmark keep their visuals")
    for _,node in ipairs(props) do assert(eng.scene.despawn(node)) end
end

local function steer(x,z)
    local ax,ay=combat.screen(x,z)
    eng.input.inject_axis("move_x",ax)
    eng.input.inject_axis("move_y",ay)
end

local function check_slots(w)
    local slots,count={},0
    for _,ch in pairs(w.chunks) do
        count=count+1
        if ch.voxel then
            assert(ch.voxel<=9 and not slots[ch.voxel],"Unique bounded terrain slots")
            slots[ch.voxel]=true
        end
    end
    assert(count<=9,"Resident terrain window stays bounded")
end

local function check_wall(w,seed)
    local layout=chunks.layout(seed,wx,wz)
    for z=3,30 do
        local x=layout.rows[z]:find(".#",2,true)
        if x then
            local px=wx*chunks.size+chunks.meters(x)
            local pz=wz*chunks.size+chunks.meters(z)
            assert(not w.visible(px,pz,px+chunks.tile,pz),"Voxel masonry blocks attacks")
            local nx=w.move(px,pz,chunks.tile,0,.36)
            assert(nx<px+chunks.tile-.5,"The visual wall also blocks walking")
            return
        end
    end
    error("Expected a wall in this chunk")
end

function playtest_frame(frame)
    local p,w,c=S.hero,S.world,S.journey
    if not hero then
        hero,world=p,w
        check_dense_scene(w)
    end
    assert(p==hero and w==world,"A crossing retained the hero and scene")
    check_slots(w)
    steer(0,0)
    if phase=="place" then
        wx,wz,dx,dz=unpack(cases[leg])
        local gates=chunks.gates(c.seed,wx,wz)
        edge_x=wx*chunks.size+(dx==0 and chunks.meters(dz>0 and gates.south or gates.north) or dx*chunks.size/2)
        edge_z=wz*chunks.size+(dz==0 and chunks.meters(dx>0 and gates.east or gates.west) or dz*chunks.size/2)
        p.x,p.z=edge_x-dx*3,edge_z-dz*3
        phase="ready"
    elseif phase=="ready" then
        if w.cx~=wx or w.cz~=wz or #w.todo>0 then return end
        first_chunk=w.chunks[chunks.key(wx,wz)]
        neighbor=assert(w.chunks[chunks.key(wx+dx,wz+dz)],"Neighbor is ready before arrival")
        origin_x,origin_z=w.base_x,w.base_z
        check_wall(w,c.seed)
        phase="out"
    elseif phase=="out" or phase=="back" then
        assert(math.abs(p.x-last_x)<.5 and math.abs(p.z-last_z)<.5,"Movement stayed continuous")
        assert(w.chunks[first_chunk.key]==first_chunk and w.chunks[neighbor.key]==neighbor,"Overlapping chunks kept their entities")
        local along=(p.x-edge_x)*dx+(p.z-edge_z)*dz
        if phase=="out" and along>2 then
            assert(w.cx==wx+dx and w.cz==wz+dz and (w.base_x~=origin_x or w.base_z~=origin_z))
            phase="back"
        elseif phase=="back" and along< -2 then
            assert(w.cx==wx and w.cz==wz and w.base_x==origin_x and w.base_z==origin_z)
            leg=leg+1
            phase=leg<=#cases and "place" or "travel"
        end
        local sign=phase=="out" and 1 or -1
        steer(dx*sign,dz*sign)
    elseif phase=="travel" then
        -- Sample distant neighborhoods quickly, after exercising real walking above.
        if trip==0 or trip==51 then wx,wz=4,4
        else wx,wz=10000007+trip*3,-10000009-trip end
        p.x,p.z=wx*chunks.size,wz*chunks.size
        phase="settle"
    elseif w.cx==wx and w.cz==wz and #w.todo==0 then
        local ch=w.chunks[chunks.key(wx,wz)]
        if trip==0 then
            ch.roamers[1].hp=0
            assert(stream.record(w))
            initial_mask=ch.mask
        elseif trip==51 then
            assert(ch.mask==initial_mask and ch.roamers[1].hp==0,"Evicted encounters restore their defeated enemies")
            local saved=assert(campaign.load(eng.save.read))
            assert(saved.seed==c.seed and math.abs(saved.x-p.x)<.1 and math.abs(saved.z-p.z)<.1)
            S.playtest_done=true
        end
        trip,phase=trip+1,"travel"
    end
    last_x,last_z=p.x,p.z
    assert(frame<2700,"Stream traversal stalled")
end

function playtest_verify()
    assert(leg==5 and trip==52,"Walked both ways across all four seams and recycled 52 neighborhoods")
end
