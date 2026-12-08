local M = {size=144, tiles=32, tile=4.5, spacing=3}
local N = M.tiles

function M.index(position)
    return math.floor(position/M.size + .5)
end

function M.key(x,z)
    return string.format("%.0f_%.0f",x+0,z+0)
end

function M.site_z(chapter,area)
    return -((chapter-1)*2 + area-1)*M.spacing
end

function M.site(x,z)
    if x == 0 and z <= 0 and z >= -7*M.spacing and z%M.spacing == 0 then
        local i = -z/M.spacing
        return math.floor(i/2)+1, i%2+1
    end
end

local function seed_at(seed, domain, x, z)
    return eng.gen.seed_derive(seed, domain .. M.key(x,z), 0)
end

function M.region(seed,x,z)
    if math.abs(x) <= 1 and z <= 1 and z >= -7*M.spacing-1 then
        return math.min(4,math.max(1,1+math.floor((-z+1)/(2*M.spacing))))
    end
    local distance = math.max(math.abs(x),math.abs(z))
    local count = math.min(4,1+math.floor(distance/3))
    return 1 + seed_at(seed,"province",math.floor((x+1)/3),math.floor((z+1)/3))%count
end

-- The two owners of a border hash the same edge, even west or south of zero.
function M.gates(seed,x,z)
    local function side(axis,u,v)
        if axis == "ns" and u == 0 and v <= 1 and v >= -7*M.spacing then return 16 end
        local gate=5+seed_at(seed,axis,u,v)%23
        local _,area=M.site(0,v)
        if axis=="ew" and (u==0 or u==1) and area==1 and gate>=13 and gate<=17 then gate=gate+7 end
        return gate
    end
    return {west=side("ew",x,z), east=side("ew",x+1,z),
            north=side("ns",x,z), south=side("ns",x,z+1)}
end

function M.meters(tile)
    return (tile-.5)*M.tile - M.size/2
end

function M.layout(seed,cx,cz)
    local chunk_seed = seed_at(seed,"rooms",cx,cz)
    local sequence = 0
    local function roll(n)
        sequence = sequence+1
        return eng.gen.seed_derive(chunk_seed,"layout",sequence)%n
    end
    local rows, rooms = {}, {}
    for z=1,N do rows[z]=string.rep("#",N) end
    local function carve(x1,z1,x2,z2)
        x1,x2=math.max(1,x1),math.min(N,x2)
        local gap = string.rep(".",x2-x1+1)
        for z=math.max(1,z1),math.min(N,z2) do
            rows[z]=rows[z]:sub(1,x1-1) .. gap .. rows[z]:sub(x2+1)
        end
    end
    local function join(x,z,u,v)
        if roll(2)==1 then x,z,u,v=u,v,x,z end
        carve(math.min(x,u),z-1,math.max(x,u),z+1)
        carve(u-1,math.min(z,v),u+1,math.max(z,v))
    end
    local region=M.region(seed,cx,cz)
    for row=0,2 do
        for col=0,2 do
            local i = row*3+col+1
            local x,z = 6+col*10+roll(3)-1,6+row*10+roll(3)-1
            local rx,rz=2+roll(3),2+roll(3)
            local x1,z1,x2,z2=math.max(2,x-rx),math.max(2,z-rz),math.min(N-1,x+rx),math.min(N-1,z+rz)
            if roll(4)<(region>=3 and 3 or 1) then
                carve(x1+1,z1,x2-1,z2)
                carve(x1,z1+1,x2,z2-1)
            else
                carve(x1,z1,x2,z2)
            end
            rooms[i]={x=x,z=z,rx=rx,rz=rz,detail=roll(6),tall=roll(4),pack=roll(4)}
            -- Every new room connects to the existing tree. Extra links form loops.
            if i>1 then
                local left=col>0 and (row==0 or roll(2)==0)
                local prev=rooms[left and i-1 or i-3]
                join(x,z,prev.x,prev.z)
                if row>0 and col>0 and roll(3)==0 then
                    prev=rooms[left and i-3 or i-1]
                    join(x,z,prev.x,prev.z)
                end
            end
        end
    end
    local gates=M.gates(seed,cx,cz)
    local function lane(t) return math.min(2,math.floor((t-1)/11)) end
    local function portal(t, horizontal, far)
        local n=far and 2 or 0
        local r=rooms[horizontal and (3*lane(t)+n+1) or (3*n+lane(t)+1)]
        local edge=far and N or 1
        -- Turn inside the chunk so only the shared three-cell opening meets the border.
        if horizontal then
            carve(math.min(edge,r.x),t-1,math.max(edge,r.x),t+1)
            carve(r.x-1,math.min(t,r.z),r.x+1,math.max(t,r.z))
        else
            carve(t-1,math.min(edge,r.z),t+1,math.max(edge,r.z))
            carve(math.min(t,r.x),r.z-1,math.max(t,r.x),r.z+1)
        end
    end
    portal(gates.west,true,false)
    portal(gates.east,true,true)
    portal(gates.north,false,false)
    portal(gates.south,false,true)
    if cx==0 and cz<=0 and cz>=-7*M.spacing then carve(15,1,17,N) end
    return {rows=rows,rooms=rooms,gates=gates,region=region}
end

return M
