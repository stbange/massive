local combat=eng.mod.include("scripts/combat.lua")
local chunks=eng.mod.include("scripts/chunks.lua")
local content=eng.mod.include("scripts/content.lua")
local M={threshold=6.4}
local angles={0,.58,-.58,1.22,-1.22,2.1,-2.1,math.pi}

-- First try the route ahead. Near a wall, try the sides and the route the player just walked.
local function landing(w,p,dx,dz,distance,turn)
    for k=0,#angles-1 do
        local a=angles[1+(k+turn)%#angles]
        local ax,az=dx*math.cos(a)-dz*math.sin(a),dz*math.cos(a)+dx*math.sin(a)
        local tx,tz=p.x+ax*distance,p.z+az*distance
        if w.visible(p.x,p.z,tx,tz) and w.visible(p.x-az*.5,p.z+ax*.5,tx-az*.5,tz+ax*.5)
                and w.visible(p.x+az*.5,p.z-ax*.5,tx+az*.5,tz-ax*.5) then return tx,tz end
    end
end

function M.contact(w,p)
    for _,e in ipairs(w.enemies) do
        local distance2=(p.x-e.x)^2+(p.z-e.z)^2
        local incoming=e.phase=="wind" and not e.ally and (e.call_x or distance2<=e.def.range^2)
        if e.hp>0 and (e.room<=w.wave or distance2<49) and (distance2<=9^2 or incoming)
                and w.in_sight(e.x,e.z) then return true end
    end
    return false
end

function M.step(w,p,old_x,old_z,dt)
    local dx,dz,d=combat.direction(p.x-old_x,p.z-old_z)
    if d<.0001 or d>math.max(2,dt*16) then return end
    local director=w.director
    director.check=director.check-dt
    if director.check<=0 then
        director.contact=M.contact(w,p)
        director.check=.12
    end
    if director.contact then director.quiet=0;return end
    director.quiet=director.quiet+dt
    if director.quiet<M.threshold then return end
    local ch=w.chunks[chunks.key(w.cx,w.cz)]
    local chapter=content.chapters[ch.region]
    local x,z=landing(w,p,dx,dz,6.6,0)
    if not x then x,z=landing(w,p,dx,dz,3.8,0) end
    if not x then x,z=landing(w,p,dx,dz,1.8,0) end
    -- In a tight turn the last actual footstep is a reachable place for one telegraphed ambusher.
    if not x then x,z=old_x,old_z end
    director.pack={}
    for i=#w.enemies,1,-1 do
        local e=w.enemies[i]
        if e.patrol then
            if e.hp<=0 or not w.in_sight(e.x,e.z) then table.remove(w.enemies,i)
            else director.pack[#director.pack+1]=e end
        end
    end
    director.sequence=director.sequence+1
    local roll=eng.gen.seed_derive(w.seed,"intercept"..ch.key,director.sequence)%97
    local count=math.min(3+roll%3,14-#director.pack)
    if count<=0 then
        -- All retained foes are visible. One ranged attacker can challenge the hero from this distance.
        local caller=director.pack[1]
        caller.call_x,caller.call_z,caller.ally=p.x,p.z,nil
        caller.phase,caller.timer="wind",.82
        director.quiet=0
        return
    end
    for i=1,count do
        local ex,ez=x,z
        if i>1 then ex,ez=landing(w,p,dx,dz,5.2+i*.45,i-1) end
        if ex then
            local kind=content.pack_member(chapter,roll,i)
            local e=combat.enemy(i,content.enemies[kind],ex,ez,false)
            e.room,e.patrol,e.home_chunk=0,true,ch
            e.phase,e.timer,e.arrival="recover",.64,.64
            director.pack[#director.pack+1]=e
            w.enemies[#w.enemies+1]=e
        end
    end
    director.quiet,director.check=0,0
end
return M
