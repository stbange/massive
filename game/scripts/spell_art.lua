local books=eng.mod.include("scripts/grimoires.lua")
local M={}
local figures={tower=0,ice=2,glacier=2,storm=3,pole=3,hedge=4,yew=4,finch=10,hound=11,giant=12,
    regiment=12,gate=6,stone=6,scarecrow=13,double=14,shadeblade=14,likeness=7,procession=0,
    leechlamp=8,bookmark=9,replay=9,standard=5,pallbearer=12,coffin=15}
local function sprite(w,x,y,z,size,tex,color,uv,glow,alpha)
    if w.in_sight(x,z) then eng.render.draw_sprite(x-w.base_x,y,z-w.base_z,size,size,tex,color[1],color[2],color[3],0,glow,uv,nil,alpha or 1) end
end
local function seal(w,x,y,z,size,kind,alpha)
    local u=kind/16
    sprite(w,x,y,z,size,w.assets.tex.grimoires,{1,1,1},{u,.5,u+1/16,1},false,alpha)
end
function M.draw(w,p)
    local state=p.arcane;if not state then return end
    for _,v in ipairs(state.flashes) do
        local t=1-v.life/.46
        local school=books.school(v.id)
        local color=books.schools[school].color
        local count=v.shape=="line" and 8 or 12
        for n=1,count do
            local x,z
            if v.tx then x,z=v.x+(v.tx-v.x)*n/count,v.z+(v.tz-v.z)*n/count
            else local a=n*2*math.pi/count;x,z=v.x+math.cos(a)*v.r*(.28+.72*t),v.z+math.sin(a)*v.r*(.28+.72*t) end
            sprite(w,x,.17+.25*t,z,.47,w.assets.tex.spark,color,nil,true,1-t)
        end
    end
    for _,f in ipairs(state.fields) do
        if f.life>0 and w.in_sight(f.x,f.z) then
            local school=books.school(f.c.id)
            local color=books.schools[school].color
            local figure=figures[f.kind] or school-1
            local size=math.min(4.4,1.1+f.r*.45)
            local alpha=math.min(1,f.life*2)
            if f.barrier or f.kind=="regiment" or f.kind=="harvest" then
                for n=-2,2 do
                    local d=f.r*n*.48
                    seal(w,f.x+f.dz*d,.08,f.z-f.dx*d,size,figure,alpha)
                end
            else
                if f.kind=="giant" or f.kind=="tower" then size=size*1.65 end
                seal(w,f.x,.10+math.abs(math.sin(f.age*5))*(f.group=="servant" and .35 or .1),f.z,size,figure,alpha)
            end
            for n=1,8 do
                local a=n*math.pi*.25+f.age*.16
                sprite(w,f.x+math.cos(a)*f.r,.12,f.z+math.sin(a)*f.r,.4,w.assets.tex.spark,color,nil,true,alpha*.65)
            end
        end
    end
    for _,e in ipairs(w.nearby or {}) do
        if e.hp>0 and e.enchant and w.in_sight(e.x,e.z) then
            local chosen
            for _,m in pairs(e.enchant) do if m.ends>state.time and (not chosen or m.ends>chosen.ends) then chosen=m end end
            if chosen then
                local school=books.school(chosen.c.id)
                seal(w,e.x,(e.def.size or 1.8)+.3,e.z,.78,school-1,.85)
                if e.enchant.heart and e.enchant.heart.ends>state.time and state.time%1.15<.45 then
                    sprite(w,e.x,2,e.z,1.6,w.assets.tex.spark,books.schools[9].color,nil,true,1)
                end
            end
        end
    end
end
return M
