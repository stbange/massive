local M = {cell=6, side=24, radius=21}
local chunks=eng.mod.include("scripts/chunks.lua")
local floor, min, max = math.floor, math.min, math.max
local function marked(row,col) return floor(row/2^col)%2==1 end

function M.load(w,ch,seed)
    ch.survey_key="sight-"..seed.."-"..ch.key
    local raw=w.pending[ch.survey_key] or eng.save.read(ch.survey_key)
    ch.survey={}
    if type(raw)=="string" and #raw==144 and not raw:find("[^0-9a-f]") then
        for i=1,24 do ch.survey[i]=tonumber(raw:sub(i*6-5,i*6),16) end
    end
end

function M.queue(w,ch)
    if not ch.survey_dirty then return end
    local rows={}
    for i=1,24 do rows[i]=string.format("%06x",ch.survey[i] or 0) end
    w.pending[ch.survey_key]=table.concat(rows)
    ch.survey_dirty=false
end

function M.explored(ch,x,z)
    return ch.survey and marked(ch.survey[z+1] or 0,x)
end

function M.update(w,p,dt,initial)
    local s=w.sight
    s.wait=s.wait-dt
    local jump=s.px and ((p.x-s.px)^2+(p.z-s.pz)^2>8^2 or w.base_x~=s.base_x or w.base_z~=s.base_z)
    if not initial and not jump and s.wait>0 then return end
    local elapsed=initial and 1 or max(.01,.14-s.wait)
    s.wait=.14
    if not initial and s.px==p.x and s.pz==p.z and not s.fading and s.loaded==#w.todo then return end
    local left,top=floor(p.x/6)-16,floor(p.z/6)-16
    local grid,seen,bytes={},{},{}
    s.fading=false
    -- Reuse the last opacity at the same world cell when the texture window scrolls.
    for j=0,31 do
        local gz=top+j
        local cz=floor((gz+12)/24)
        local lz=(gz+12)%24
        local last_cx,ch
        for i=0,31 do
            local gx=left+i
            local cx=floor((gx+12)/24)
            if cx~=last_cx then ch=w.chunks[chunks.key(cx,cz)];last_cx=cx end
            local lx=(gx+12)%24
            local x,z=(gx+.5)*6,(gz+.5)*6
            local d=(x-p.x)^2+(z-p.z)^2
            local index=j*32+i+1
            local sight=ch and d<=M.radius^2 and (d<=4.4^2 or w.visible(p.x,p.z,x,z))
            local known=ch and M.explored(ch,lx,lz)
            if sight and not known then
                ch.survey[lz+1]=(ch.survey[lz+1] or 0)+2^lx
                ch.survey_dirty=true
            end
            seen[index]=sight
            local goal=sight and 0 or (known and 139 or 255)
            local old=known and 139 or 255
            if s.grid then
                local ox,oz=gx-s.left,gz-s.top
                if ox>=0 and ox<32 and oz>=0 and oz<32 then old=s.grid[oz*32+ox+1] end
            end
            local step=max(1,math.ceil(elapsed*320))
            local value=initial and goal or max(old-step,min(old+step,goal))
            grid[index],bytes[index]=value,string.char(initial and value or old,value)
            if value~=goal then s.fading=true end
        end
    end
    s.left,s.top,s.grid,s.now,s.px,s.pz,s.loaded=left,top,grid,seen,p.x,p.z,#w.todo
    s.base_x,s.base_z=w.base_x,w.base_z
    eng.render.sight(left*6-w.base_x,top*6-w.base_z,6,table.concat(bytes))
end

function M.visible(w,x,z)
    local s=w.sight
    if not s or not s.now then return true end
    local i,j=floor(x/6)-s.left,floor(z/6)-s.top
    if i<0 or j<0 or i>=32 or j>=32 or (x-s.px)^2+(z-s.pz)^2>M.radius^2 then return false end
    return (s.now[j*32+i+1] or (x-s.px)^2+(z-s.pz)^2<9^2) and w.visible(s.px,s.pz,x,z)
end

return M
