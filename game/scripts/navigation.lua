local M = {}
local stride = 2
local neighbors = {{0,-1},{1,0},{0,1},{-1,0}}

-- Cast on both shoulders so a route through an arch fits the hero's collision radius.
local function clear(w,x,z,tx,tz)
    local dx,dz=tx-x,tz-z
    local d=math.sqrt(dx*dx+dz*dz)
    if d<.08 then return true end
    local ox,oz=-dz*.38/d,dx*.38/d
    return w.visible(x,z,tx,tz) and w.visible(x+ox,z+oz,tx+ox,tz+oz)
        and w.visible(x-ox,z-oz,tx-ox,tz-oz)
end

local function score(x,z,tx,tz)
    return math.abs(tx-x)+math.abs(tz-z)
end

local function search(w,p,o)
    if not o.open then
        local root={i=0,j=0,x=p.x,z=p.z,g=0,f=0}
        o.open,o.best,o.count={root},{[0]=0},0
        o.planned_x,o.planned_z=o.x,o.z
    end
    -- Spread the search over frames while the rest of the world keeps moving.
    for _=1,18 do
        if #o.open==0 or o.count>=1000 then return false end
        local idx=1
        for i=2,#o.open do if o.open[i].f<o.open[idx].f then idx=i end end
        local n=o.open[idx]
        o.open[idx]=o.open[#o.open]; o.open[#o.open]=nil
        o.count=o.count+1
        if clear(w,n.x,n.z,o.x,o.z) then
            o.path={{x=o.x,z=o.z}}
            while n.parent do o.path[#o.path+1]=n; n=n.parent end
            o.open,o.best=nil,nil
            return true
        end
        for _,delta in ipairs(neighbors) do
            local i,j=n.i+delta[1],n.j+delta[2]
            local key=i*512+j
            local g=n.g+stride
            if math.abs(i)<=80 and math.abs(j)<=80 and (not o.best[key] or g<o.best[key]) then
                local x,z=n.x+delta[1]*stride,n.z+delta[2]*stride
                if clear(w,n.x,n.z,x,z) then
                    o.best[key]=g
                    o.open[#o.open+1]={i=i,j=j,x=x,z=z,g=g,f=g+score(x,z,o.x,o.z),parent=n}
                end
            end
        end
    end
end

function M.step(w,p,input,dt,combat)
    local o=p.order
    if not o then return end
    if input.mx~=0 or input.mz~=0 or input.dodge or input.sword or input.cast
            or (o.target and o.target.hp<=0) or (o.struck and not input.hold) then
        p.order=nil
        return
    end
    local e=o.target
    if e then
        if o.planned_x and (e.x-o.planned_x)^2+(e.z-o.planned_z)^2>4 then o.open,o.path,o.planned_x=nil,nil,nil end
        o.x,o.z=e.x,e.z
    end
    local dx,dz,d=combat.direction(o.x-p.x,o.z-p.z)
    if e and d<=combat.technique('sword',p.sword).range+e.radius and w.visible(p.x,p.z,e.x,e.z) then
        input.ax,input.az=dx,dz
        if p.wait<=dt and p.evade<=dt then
            o.struck=true
            input.sword,input.tap=true,o
            if not input.hold then p.order=nil end
        end
        return
    end
    if d<.20 then p.order=nil; return end
    if not o.path and not o.open and clear(w,p.x,p.z,o.x,o.z) then
        o.path={{x=o.x,z=o.z}}
        o.planned_x,o.planned_z=o.x,o.z
    end
    if not o.path then
        if search(w,p,o)==false then p.order=nil; return 'Path blocked.' end
        if not o.path then return end
    end
    local dest=o.path[#o.path]
    if #o.path==1 and e then dest.x,dest.z=e.x,e.z end
    dx,dz,d=combat.direction(dest.x-p.x,dest.z-p.z)
    if d<.22 then
        o.path[#o.path]=nil
        if #o.path==0 then o.path=nil end
        return
    end
    local pace=math.min(1,d/math.max(.001,5.3*dt))
    input.mx,input.mz=dx*pace,dz*pace
    input.ax,input.az,input.direct=dx,dz,false
    -- A moving foe or an obstacle grazing the hero can invalidate the last segment.
    if o.last_x and (p.x-o.last_x)^2+(p.z-o.last_z)^2<.000001 then
        o.stuck=(o.stuck or 0)+dt
        if o.stuck>.4 then p.order=nil; return 'Path blocked.' end
    else o.stuck=0 end
    o.last_x,o.last_z=p.x,p.z
end

return M
