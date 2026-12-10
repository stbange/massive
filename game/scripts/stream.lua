local include=eng.mod.include
local chunks=include("scripts/chunks.lua")
local campaign=include("scripts/campaign.lua")
local combat=include("scripts/combat.lua")
local landscape=include("scripts/landscape.lua")
local view=include("scripts/presentation.lua")
local content=include("scripts/content.lua")
local sight=include("scripts/sight.lua")
local spoils=include("scripts/spoils.lua")
local M={}
local region_names={"The Barrow Roads","The Drowned Cloisters","The Undervaults","The Cinder Warrens"}

local function detach(e)
    if e.nodes then
        landscape.clear(e.nodes)
        e.nodes,e.root,e.joints=nil,nil,nil
    end
end

function M.flush(w)
    local ok=true
    for slot,mask in pairs(w.pending) do
        if eng.save.write(slot,type(mask)=="number" and string.format("%.0f",mask) or mask) then w.pending[slot]=nil else ok=false end
    end
    return ok
end

function M.record(w)
    for _,e in ipairs(w.enemies) do
        local ch=e.home_chunk
        if ch and not e.patrol and e.hp<=0 and not e.recorded then
            e.recorded=true
            ch.mask=ch.mask+2^(e.id-1)
            w.pending[ch.save_key]=ch.mask
        end
    end
    return M.flush(w)
end

local function unload(w,ch)
    sight.queue(w,ch)
    if ch.landmark then landscape.clear_landmark(w) end
    for _,e in ipairs(ch.roamers) do detach(e) end
    landscape.clear(ch)
    if ch.voxel then w.free_slots[#w.free_slots+1]=ch.voxel end
    w.chunks[ch.key]=nil
end

function M.clear(w)
    for _,e in ipairs(w.quest or {}) do detach(e) end
    for _,ch in pairs(w.chunks) do unload(w,ch) end
    landscape.clear(w)
    w.cx,w.cz,w.todo=nil,nil,{}
end

local function populate(ch,plan,chapter)
    local wx,wz=ch.cx*chunks.size,ch.cz*chunks.size
    local counts={}
    local function add(i,j,legacy)
        local room=plan.rooms[i]
        local id=#ch.roamers+1
        local kind=content.pack_member(chapter,room.pack+i,j)
        if legacy and j==3 and i==7 and room.tall==3 and chapter.elite then kind=chapter.elite end
        if not legacy and i==9 and j==4 and room.tall%2==0 and chapter.champion then kind=chapter.champion end
        local x=wx+chunks.meters(room.x)+(legacy and 1.4*(j-2) or (j%3-1)*1.8)
        local z=wz+chunks.meters(room.z)+(legacy and j%2 or 2.4-math.floor(j/3)*3.1)
        local e=combat.enemy(id,content.enemies[kind],x,z,false)
        e.room,e.home_chunk=0,ch
        if math.floor(ch.mask/2^(id-1))%2==1 then e.hp,e.recorded=0,true end
        ch.roamers[id]=e
        counts[i]=j
    end
    -- Preserve the original defeated-enemy bit positions in existing saves.
    for _,i in ipairs({1,6,7}) do
        for j=1,2+plan.rooms[i].pack%2 do add(i,j,true) end
    end
    for i,room in ipairs(plan.rooms) do
        for j=(counts[i] or 0)+1,4+room.pack%2 do add(i,j,false) end
    end
end

local function load(w,c,x,z)
    local key=chunks.key(x,z)
    local ch={cx=x,cz=z,key=key,world=w,assets=w.assets,entities={},roamers={},
              offset_x=x*chunks.size-w.base_x,offset_z=z*chunks.size-w.base_z}
    sight.load(w,ch,c.seed)
    ch.save_key="roam-"..c.seed.."-"..key
    local mask=tonumber(w.pending[ch.save_key] or eng.save.read(ch.save_key))
    ch.mask=mask and mask>=0 and mask<2^46 and mask==math.floor(mask) and mask or 0
    local chapter,area=chunks.site(x,z)
    if chapter then
        ch.landmark,ch.region,ch.indoor=true,chapter,area==2
        local site={seed=c.seed,chapter=chapter,area=area,choice=c.choice}
        local map=campaign.layout(content,site,eng.gen.seed_derive)
        ch.name=map.chapter.areas[area]
        ch.features={}
        landscape.landmark(ch,map,chapter,area,c.seed)
        spoils.load_chunk(w,ch,nil,map)
        local sites={{4,6},{-4,-23},{2,36},{-2,-51}}
        if ch.indoor then sites[1],sites[2]={map.rooms[1].x+2,map.rooms[1].z-2},{map.rooms[3].x-2,map.rooms[3].z-2} end
        for g,site in ipairs(sites) do
            for j=1,4 do
                local id=#ch.roamers+1
                local kind=content.pack_member(map.chapter,(g+c.seed)%7,j)
                local px=x*144+site[1]+(j%2)*1.6
                local pz=z*144+site[2]+math.floor((j-1)/2)*1.9
                local e=combat.enemy(id,content.enemies[kind],px,pz,false)
                e.room,e.home_chunk=0,ch
                if math.floor(ch.mask/2^(id-1))%2==1 then e.hp,e.recorded=0,true end
                ch.roamers[id]=e
            end
        end
    else
        local plan=chunks.layout(c.seed,x,z)
        ch.rows=plan.rows
        ch.region,ch.indoor=plan.region,plan.region>=3
        ch.name=region_names[ch.region]
        local biome=content.chapters[ch.region]
        ch.voxel=landscape.dungeon(ch,plan,biome,table.remove(w.free_slots))
        spoils.load_chunk(w,ch,plan)
        populate(ch,plan,biome)
    end
    w.chunks[key]=ch
end

function M.actors(w)
    local enemies={}
    local site=w.chunks[chunks.key(0,w.map.cz)]
    for _,e in ipairs(w.quest) do
        if site then
            view.attach(w,e,landscape)
            enemies[#enemies+1]=e
        else
            detach(e)
        end
    end
    for z=w.cz-1,w.cz+1 do
        for x=w.cx-1,w.cx+1 do
            local ch=w.chunks[chunks.key(x,z)]
            if ch then
                for _,e in ipairs(ch.roamers) do
                    view.attach(w,e,landscape)
                    enemies[#enemies+1]=e
                end
            end
        end
    end
    for _,e in ipairs(w.director.pack) do
        if e.hp>0 and w.chunks[e.home_chunk.key]==e.home_chunk then enemies[#enemies+1]=e end
    end
    w.enemies=enemies
end

function M.set_quest(w,map,quest,finished)
    for _,e in ipairs(w.quest or {}) do detach(e) end
    w.map,w.quest,w.finished=map,quest,finished
    if w.cx then
        w.at_quest=w.cx==0 and w.cz==map.cz
        M.actors(w)
    end
end

local function shift_nodes(owner,dx,dz)
    for _,node in ipairs(owner.entities) do
        local x,y,z=eng.scene.get_pos(node)
        eng.scene.set_pos(node,x+dx,y,z+dz)
    end
end

local function rebase(w,cx,cz)
    -- Keep native floats near zero. All eight authored landmarks fit in the central region.
    local bx,bz=math.floor((cx+32)/64)*64*chunks.size,math.floor((cz+32)/64)*64*chunks.size
    if bx==w.base_x and bz==w.base_z then return end
    local dx,dz=w.base_x-bx,w.base_z-bz
    for _,ch in pairs(w.chunks) do
        shift_nodes(ch,dx,dz)
        ch.offset_x,ch.offset_z=ch.offset_x+dx,ch.offset_z+dz
    end
    shift_nodes(w,dx,dz)
    w.base_x,w.base_z=bx,bz
end

function M.sync(w,p,c,bootstrap)
    local cx,cz=chunks.index(p.x),chunks.index(p.z)
    local moved=cx~=w.cx or cz~=w.cz
    if moved then
        for _,ch in pairs(w.chunks) do
            if math.abs(ch.cx-cx)>1 or math.abs(ch.cz-cz)>1 then unload(w,ch) end
        end
        rebase(w,cx,cz)
        w.cx,w.cz,w.todo=cx,cz,{}
        for z=cz-1,cz+1 do
            for x=cx-1,cx+1 do
                if not w.chunks[chunks.key(x,z)] then
                    local d=(p.x/chunks.size-x)^2+(p.z/chunks.size-z)^2
                    w.todo[#w.todo+1]={x=x,z=z,d=(x==cx and z==cz) and -1 or d}
                end
            end
        end
        table.sort(w.todo,function(a,b) return a.d>b.d end)
    end
    local added=#w.todo>0
    local budget=bootstrap and #w.todo or math.min(1,#w.todo)
    for _=1,budget do
        local next_chunk=table.remove(w.todo)
        load(w,c,next_chunk.x,next_chunk.z)
    end
    if moved or added then
        M.actors(w)
        local center=w.chunks[chunks.key(cx,cz)]
        w.region_name,w.at_quest=center.name,cx==0 and cz==w.map.cz
        landscape.atmosphere(w,content.chapters[center.region],center.indoor,bootstrap)
    end
    return moved
end

return M
