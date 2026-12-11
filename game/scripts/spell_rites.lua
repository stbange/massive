-- Cast handlers are indexed by the stable chapter IDs in spell_catalog.lua.
local world=eng.mod.include("scripts/spell_world.lua")
local R={}
local min,max,sqrt,cos,sin=math.min,math.max,math.sqrt,math.cos,math.sin
local function mark(c,e,key) return world.get(c.p,e,key) end
local function buff(c,key,life) return c:tag(c.p,key,life) end
local function later(c,key,delay,fn)
    local f=c:field(key,c.x,c.z,.45,delay/c.duration,delay,nil)
    f.finish=fn
    return f
end
local function burn(c,e,beats)
    if not e then return end
    local old=mark(c,e,"burn")
    if old and old.field then old.field.life=0 end
    local m=c:tag(e,"burn",beats+1)
    local f=c:field("coal",e.x,e.z,.65,beats+1,.75,function(f)
        if e.hp<=0 or f.beats<=0 then f.life=0;return end
        c:hit(e,.28);f.beats=f.beats-1
    end)
    f.follow,f.beats,m.field=e,beats,f
end
local function ground(c,name,x,z,r,life,pulse,fn)
    return c:field(name,x,z,r,life,pulse,function(f)
        c:each(f.x,f.z,f.r,function(e) fn(e,f) end)
    end)
end
local function barrier(c,name,group,x,z,width,life)
    local f=c:field(name,x,z,width,life,1,nil)
    f.group,f.barrier,f.hp=group,true,3+c.rank
    return f
end
local function trap(c,x,z)
    local f=ground(c,"briar",x,z,1.3,9,.16,function(e,f)
        if f.caught then return end
        c:root(e,2.4);c:hit(e,.36);f.caught=true
        if not f.graft then f.life=0 else f.tick=nil end
    end)
    f.group="plant"
    return f
end
local function circle(c,name,r,life,period,fn)
    return ground(c,name,c.x,c.z,r,life,period,fn)
end
local function servant(c,kind,x,z,size,life,target)
    local f=c:field(kind,x,z,size,life,.26,function(f)
        local e=target and target.hp>0 and target or c:nearest(f.x,f.z,12)
        local flag=f.guard
        if flag and flag.life<=0 then f.guard=nil;flag=nil end
        if flag then e=c:nearest(flag.x,flag.z,flag.r) end
        local dest=e or flag or c.p
        if flag and world.distance(f,flag)>flag.r then dest=flag end
        local dx,dz=dest.x-f.x,dest.z-f.z
        local d=sqrt(dx*dx+dz*dz)
        if d>1 then
            local step=min(d,.26*(kind=="hound" and 7 or 4.8))
            f.x,f.z=c.w.move(f.x,f.z,dx/d*step,dz/d*step,.3)
        end
        if e and world.distance(f,e)<=2.9 and c.w.visible(f.x,f.z,e.x,e.z) then
            if kind~="finch" or e.phase=="wind" then
                c:hit(e,kind=="giant" and .85 or .27)
                if kind=="hound" then c:control(e,.24) end
            end
        end
    end)
    f.group,f.hp,f.max_hp="servant",size*16,size*16
    return f
end
-- Vigil
R[1]=function(c)
    c:line(c.ox,c.oz,c.dx,c.dz,c.range,c.width,function(e)
        c:hit(e,1,true)
        if e.hp>0 and e.phase=="wind" and not e.boss then c:control(e,.25) end
    end)
end
R[2]=function(c)
    local e=c.target
    if not e then return end
    local function ring(v)
        if v.phase=="wind" then c:control(v,c.form==2 and (c.rank==10 and 3 or 1.65) or 1);c:hit(v,.65,true);return true end
    end
    if not ring(e) or c.form~=1 then return end
    local peals=c.rank==10 and 7 or 1
    c:each(e.x,e.z,4*c.span,function(other) if peals>0 and ring(other) then peals=peals-1 end end,e)
end
R[3]=function(c) buff(c,"tallow",8) end
R[4]=function(c)
    circle(c,"watchlamp",5,8,.35,function(e)
        if e.phase=="wind" and (e.def.range or 0)>5 then
            c:flash(e.x,e.z,.3,"line",e.x+(e.tx or 0)*e.def.range,e.z+(e.tz or 0)*e.def.range);c:credit()
        end
    end)
end
R[5]=function(c) circle(c,"hush",3.9,6,.22,function(e) if e.def.style=="mend" or e.call_x then c:tag(e,"hush",.55) end end) end
R[6]=function(c) buff(c,"votive",9) end
R[7]=function(c)
    local f=barrier(c,"threshold","light",c.x,c.z,3.8,6)
    f.on_cross=function(e) c:control(e,1);f.hp=f.hp-1 end
end
R[8]=function(c) buff(c,"answer",8) end
R[9]=function(c)
    local f=c:field("procession",c.ox,c.oz,2.6,6,.2,function(f)
        f.x,f.z=c.w.move(f.x,f.z,c.dx*.48,c.dz*.48,.3)
    end)
    f.shields=4
end
R[10]=function(c)
    local f=c:field("tower",c.x,c.z,7,5,1.15,function(f)
        c:flash(f.x,f.z,f.r)
        c:each(f.x,f.z,f.r,function(e)
            if e.phase=="wind" then c:control(e,1.7);buff(c,"tallow",4) end
            c:hit(e,.57)
        end)
        f.beats=f.beats-1;if f.beats==0 then f.life=0 end
    end)
    f.beats=3
end
-- Hearthfire
R[11]=function(c) if c.target then c:hit(c.target,.52,true);burn(c,c.target,4) end end
R[12]=function(c)
    c:each(c.ox,c.oz,5*c.span,function(e)
        local x,z=e.x-c.ox,e.z-c.oz
        if x*c.dx+z*c.dz>=.6*sqrt(x*x+z*z) then
            c:hit(e,.7,true);c:push(e,c.dx,c.dz,1.8)
            if mark(c,e,"burn") then c:blast(e.x,e.z,2,.4) end
        end
    end)
end
R[13]=function(c)
    local e=c.target;if not e then return end
    c:tag(e,"trail",6)
    local f=c:field("trail",e.x,e.z,.6,6,.4,function(f)
        if e.hp<=0 then f.life=0;return end
        if not f.last_x or (e.x-f.last_x)^2+(e.z-f.last_z)^2>.55 then
            ground(c,"embers",e.x,e.z,1,2.1,.65,function(v) c:hit(v,.22) end)
            f.last_x,f.last_z=e.x,e.z
        end
    end)
    f.follow=e
end
R[14]=function(c)
    local f=c:field("hearth",c.x,c.z,1.5,12,.15,function(f)
        if c:nearest(f.x,f.z,f.r) then f.detonate() end
    end)
    f.detonate=function() if f.life>0 then f.life=0;c:blast(f.x,f.z,3,1.55) end end
end
R[15]=function(c) c:tag(c.target,"brand",8) end
R[16]=function(c)
    local e=c.target;local m=mark(c,e,"burn")
    if m and m.field and m.field.life>0 then
        c:hit(e,.55+m.field.beats*.28,true);m.field.life=0;e.enchant.burn=nil
    elseif e then c:hit(e,.45,true) end
end
R[17]=function(c)
    local f=barrier(c,"firebreak","fire",c.x,c.z,4,6)
    f.on_cross=function(e) burn(c,e,3);if e.def.style~="charge" then c:control(e,.4) end end
end
R[18]=function(c)
    c:each(c.x,c.z,4.7*c.span,function(e) c:push(e,c.x-e.x,c.z-e.z,2.2) end)
    later(c,"backdraft",.42,function(f) c:blast(f.x,f.z,3.1,1.65) end)
end
R[19]=function(c)
    local f=c:field("kiln",c.ox,c.oz,1,8,.45,function(f)
        local moved=(c.p.x-f.lx)^2+(c.p.z-f.lz)^2>.19
        f.r=max(1,min(4.8*c.span,f.r+(moved and .5 or -.6)))
        f.lx,f.lz=c.p.x,c.p.z
        c:each(f.x,f.z,f.r,function(e) c:hit(e,.32) end)
    end)
    f.follow,f.lx,f.lz=c.p,c.ox,c.oz
end
R[20]=function(c)
    circle(c,"ashfall",6.4,4,.85,function(e)
        c:hit(e,.72);if mark(c,e,"brand") or mark(c,e,"burn") then c:blast(e.x,e.z,1.6,.33) end
    end)
    for _,f in ipairs(c.p.arcane.fields) do
        if f.life>0 and (f.kind=="embers" or f.kind=="hearth") and world.distance(c,f)<8 then c:blast(f.x,f.z,2.4,1) end
    end
end
-- Rime
R[21]=function(c) if c.target then c:hit(c.target,.82,true);c:tag(c.target,"chill",3.5) end end
R[22]=function(c) circle(c,"ice",3.2,6,.45,function(e)
    if e.phase~="idle" or e.boss or (e.def.size or 0)>=3 then return end
    local dx,dz=e.ax or 0,e.az or 1
    c:push(e,dx,dz,1.2);c:tag(e,"chill",.8)
end) end
R[23]=function(c) if c.target then c:hit(c.target,.64,true);if mark(c,c.target,"chill") then c:root(c.target,2.7) end end end
R[24]=function(c)
    local e=c.target
    if e and mark(c,e,"chill") then
        e.enchant.chill=nil;c:hit(e,1.2,true)
        c:each(e.x,e.z,3.2*c.span,function(v) c:hit(v,.68);c:tag(v,"chill",3) end,e)
    elseif e then c:hit(e,.45,true) end
end
R[25]=function(c)
    local d=world.distance(c,c.p)
    for i=0,3 do
        local f=ground(c,"ford",c.ox+c.dx*d*i/3,c.oz+c.dz*d*i/3,1.5,7,.35,function(e) c:tag(e,"chill",.8) end)
        f.road=true
    end
end
R[26]=function(c) buff(c,"coat",8) end
R[27]=function(c)
    local e=c.target;local other=e and c:nearest(e.x,e.z,6*c.span,e)
    if not other then return end
    c:tag(e,"chain",5).other=other;c:tag(other,"chain",5).other=e
end
R[28]=function(c)
    local f=c:field("hail",c.x,c.z,3.2,6,.4,function(f)
        local angle=f.beat*math.pi/4
        c:blast(f.x+cos(angle)*f.r,f.z+sin(angle)*f.r,1.6,.72)
        f.beat=f.beat+1
    end)
    f.beat=0
end
R[29]=function(c)
    c:field("glacier",c.ox,c.oz,2.4,3,.18,function(f)
        f.x,f.z=c.w.move(f.x,f.z,c.dx*.9,c.dz*.9,.4)
        c:each(f.x,f.z,f.r,function(e) c:hit(e,.37);c:push(e,c.dx,c.dz,1.2);c:tag(e,"chill",1.3) end)
    end)
end
R[30]=function(c)
    circle(c,"lake",6,6,.6,function(e,f)
        if not f.broken then c:root(e,1);c:tag(e,"lake",1.3).field=f end
    end)
end
-- Tempest
local function charge(c,e) return c:tag(e,"static",6) end
local function lightning(c,e,factor)
    if not e then return end
    local charged=mark(c,e,"static")
    if charged then e.enchant.static=nil end
    c:hit(e,factor+(charged and .45 or 0),true)
    return charged~=nil
end
R[31]=function(c) if c.target then lightning(c,c.target,.7);charge(c,c.target) end end
R[32]=function(c)
    c:line(c.ox,c.oz,c.dx,c.dz,c.range,1.8*c.span,function(e) c:push(e,-c.dz,c.dx,2.5);c:tag(e,"crosswind",2) end)
end
R[33]=function(c)
    local e,left,seen=c.target,2,{}
    while e and left>0 do
        seen[e]=true
        if lightning(c,e,.88) then left=left+1 end
        left=left-1
        local next_enemy
        c:each(e.x,e.z,4*c.span,function(v) if not seen[v] and not next_enemy then next_enemy=v end end)
        if next_enemy then c:flash(e.x,e.z,.5,"line",next_enemy.x,next_enemy.z) end
        e=next_enemy
    end
end
R[34]=function(c) c:field("rod",c.x,c.z,1.2,12,1,nil) end
R[35]=function(c)
    c:flash(c.ox,c.oz,4*c.span)
    c:each(c.ox,c.oz,4*c.span,function(e)
        local charged=lightning(c,e,.74);c:control(e,charged and 1.7 or .7)
    end)
end
R[36]=function(c)
    c:walk(c.x,c.z,c.range);local d=sqrt((c.p.x-c.ox)^2+(c.p.z-c.oz)^2)
    c:line(c.ox,c.oz,c.dx,c.dz,d,1,function(e) charge(c,e) end)
end
R[37]=function(c)
    local f=c:field("corona",c.ox,c.oz,2.1,7,.32,function(f)
        local x,z=f.x+cos(f.age*4)*f.r,f.z+sin(f.age*4)*f.r
        local e=c:nearest(x,z,1.45);if e then lightning(c,e,.38) end
    end);f.follow=c.p
end
R[38]=function(c)
    c:field("orb",c.ox,c.oz,2,5,.25,function(f)
        local rod=c:find("rod",f.x,f.z,2.8)
        if rod then f.x,f.z=rod.x,rod.z else f.x,f.z=c.w.move(f.x,f.z,c.dx*.75,c.dz*.75,.25) end
        local e=c:nearest(f.x,f.z,f.r);if e then lightning(c,e,.38) end
    end)
end
R[39]=function(c)
    local r=3.7*c.span
    for i=1,3 do
        local a,b=i*math.pi*2/3,(i+1)*math.pi*2/3
        local x,z=c.x+cos(a)*r,c.z+sin(a)*r
        local dx,dz=cos(b)*r+c.x-x,sin(b)*r+c.z-z
        local d=sqrt(dx*dx+dz*dz)
        if c.w.visible(c.x,c.z,x,z) then
            local previous={}
            c:field("pole",x,z,.5,6,.3,function()
                local touching={}
                c:line(x,z,dx/d,dz/d,d,.48,function(e)
                    touching[e]=true
                    if not previous[e] then lightning(c,e,.52) end
                end)
                previous=touching
            end)
        end
    end
end
R[40]=function(c)
    local f=c:field("storm",c.x,c.z,5.5,6,.75,function(f)
        local targets={};c:each(f.x,f.z,f.r,function(e) targets[#targets+1]=e end)
        if #targets==0 then return end
        for i=1,4 do
            local e=targets[1+(i-1)%#targets];lightning(c,e,.42);c:flash(f.x,f.z,.4,"line",e.x,e.z)
        end
    end)
    f.follow=c.target
end
-- Hedgerow
R[41]=function(c) trap(c,c.x,c.z) end
R[42]=function(c)
    local e=c.target;if not e then return end
    c:tag(e,"burr",5)
    local f=ground(c,"burr",e.x,e.z,1.3,5,.3,function(v,f)
        if v~=e and not mark(c,v,"burr") and f.burs>0 then c:tag(v,"burr",4);f.burs=f.burs-1 end
    end)
    f.follow,f.burs=e,4
end
R[43]=function(c) barrier(c,"hedge","plant",c.x,c.z,3,9) end
R[44]=function(c)
    local f=c:field("scarecrow",c.x,c.z,5.5,8,1,nil);f.group,f.lure,f.hp="plant",true,1
end
R[45]=function(c)
    local e=c.target;if not e then return end
    local f=c:find("plant",e.x,e.z,8) or c.p;c:push(e,f.x-e.x,f.z-e.z,3);c:hit(e,.55,true)
end
R[46]=function(c)
    local plant=c:find("plant",c.x,c.z,4)
    if plant then plant.graft=c;plant.life=max(plant.life,6) end
end
R[47]=function(c)
    local f=c:field("sower",c.ox,c.oz,.5,7,.25,function(f)
        if (c.p.x-f.lx)^2+(c.p.z-f.lz)^2>=1.8 then
            trap(c,c.p.x,c.p.z);f.lx,f.lz=c.p.x,c.p.z;f.seeds=f.seeds-1
            if f.seeds==0 then f.life=0 end
        end
    end)
    f.lx,f.lz,f.seeds=c.ox,c.oz,6
end
R[48]=function(c)
    local f=c:find("hedge",c.x,c.z,4);if not f then return end
    f.life=0
    for side=-1,1,2 do
        local x,z=f.x-side*f.dz*2,f.z+side*f.dx*2
        if c.w.visible(f.x,f.z,x,z) then
            barrier(c,"hedge","plant",x,z,2.4,6)
            c:each(x,z,2.4,function(e) c:push(e,-side*f.dz,side*f.dx,1.8) end)
        end
    end
end
R[49]=function(c)
    local f=c:field("yew",c.x,c.z,3.8,9,1,nil);f.group,f.missiles="plant",0
    f.shake=function()
        if f.missiles>0 then c:blast(f.x,f.z,f.r,.55*f.missiles);f.missiles=0 end
    end
end
R[50]=function(c)
    local f=c:field("harvest",c.x,c.z,5,8,1,nil);f.reaped={}
    f.on_hit=function(f,e)
        local u,v=e.x-f.x,e.z-f.z
        local across=u*c.dz-v*c.dx
        if math.abs(across)>f.r or math.abs(u*c.dx+v*c.dz)>f.r then return end
        local row=math.floor(across/1.7+.5)
        if f.reaped[row] then return end
        f.reaped[row]=true
        c:line(f.x+c.dz*row*1.7-c.dx*f.r,f.z-c.dx*row*1.7-c.dz*f.r,c.dx,c.dz,f.r*2,.87,function(victim) c:hit(victim,1.15) end)
    end
end
-- Ossuary
R[51]=function(c) servant(c,"finch",c.ox,c.oz,1,9,c.target) end
R[52]=function(c) buff(c,"ribs",9) end
R[53]=function(c)
    circle(c,"hand",1.3,8,.2,function(e,f)
        if f.life>0 then c:root(e,2.4);c:hit(e,.4);f.life=0 end
    end)
end
R[54]=function(c) servant(c,"hound",c.ox,c.oz,1.65,10,c.target) end
R[55]=function(c)
    local fragments=0
    for _,f in ipairs(c.p.arcane.fields) do
        if f.kind=="fragment" and f.life>0 and world.distance(c,f)<8 then f.life=0;fragments=fragments+1 end
    end
    if c.target and fragments==0 then fragments=1 end
    for _,f in ipairs(c.p.arcane.fields) do
        if f.group=="servant" and f.life>0 and fragments>0 and f.hp<f.max_hp then f.hp=min(f.max_hp,f.hp+fragments*12);c:credit() end
    end
end
R[56]=function(c)
    local flag=c:field("standard",c.x,c.z,3.2,8,1,nil)
    for _,f in ipairs(c.p.arcane.fields) do
        if f.group=="servant" and f.life>0 then f.guard=flag;if c:nearest(flag.x,flag.z,8) then c:credit() end end
    end
end
R[57]=function(c)
    local f=c:find("servant",c.x,c.z,c.range);if not f then return end
    local dx,dz=c.x-f.x,c.z-f.z;local d=sqrt(dx*dx+dz*dz)
    if d<.1 then dx,dz,d=c.dx,c.dz,1 end
    f.life=0;c:line(f.x,f.z,dx/d,dz/d,c.range,1.9*c.span,function(e) c:hit(e,1.35,true) end)
end
R[58]=function(c)
    local f=barrier(c,"coffin","bone",c.ox,c.oz,2.2,9)
    f.interval=.25;f.tick=function(f)
        local dx,dz=c.x-f.x,c.z-f.z;local d=sqrt(dx*dx+dz*dz)
        if d>.4 then f.x,f.z=c.w.move(f.x,f.z,dx/d*.55,dz/d*.55,.5) end
    end
end
R[59]=function(c)
    local count=0
    for _,f in ipairs(c.p.arcane.fields) do if f.group=="servant" and f.life>0 then f.life=0;count=count+1 end end
    local giant=servant(c,"giant",c.ox,c.oz,2.4+min(4,count)*.35,7+min(4,count),c.target)
    giant.hp,giant.max_hp=giant.hp+10*count,giant.max_hp+10*count
end
R[60]=function(c)
    local f=c:field("regiment",c.ox,c.oz,4.6,4,.34,function(f)
        if world.distance(c,f)>.75 then f.x,f.z=c.w.move(f.x,f.z,c.dx*.75,c.dz*.75,.6) end
        c:each(f.x,f.z,f.r,function(e) c:hit(e,.32);c:control(e,.24) end)
    end)
    f.finish=function(f) c:line(f.x,f.z,c.dx,c.dz,c.range,3*c.span,function(e) c:hit(e,1.3) end) end
end
-- Gatewrights
R[61]=function(c) if c.target then c:hit(c.target,.48,true);c:tag(c.target,"fracture",6) end end
R[62]=function(c) barrier(c,"stone","masonry",c.x,c.z,2.35,8) end
R[63]=function(c)
    c:each(c.x,c.z,3.5*c.span,function(e)
        local side=(e.x-c.x)*c.dz-(e.z-c.z)*c.dx>=0 and 1 or -1
        c:push(e,c.dz*side,-c.dx*side,2.5);c:hit(e,.55)
    end)
end
R[64]=function(c)
    local stone=c:find("masonry",c.x,c.z,4)
    local x,z=c.x,c.z
    if stone then x,z=stone.x,stone.z end
    for i=0,7 do
        local dx,dz=cos(i*math.pi/4),sin(i*math.pi/4)
        if stone or not c.w.visible(x,z,x+dx*3,z+dz*3) then
            c:line(x-dz*3,z+dx*3,dz,-dx,6,1.7,function(e) c:hit(e,.8,true) end)
            return
        end
    end
    c:blast(x,z,1.2,.35)
end
R[65]=function(c) c:tag(c.target,"ballast",7) end
R[66]=function(c)
    circle(c,"lintel",1.8,9,.2,function(e,f)
        if f.life>0 then f.life=0;c:hit(e,1.1);c:line(f.x,f.z,c.dx,c.dz,4,1.6,function(v) c:hit(v,.72) end) end
    end)
end
R[67]=function(c)
    c:field("ramstone",c.ox,c.oz,1.5,3,.18,function(f)
        f.x,f.z=c.w.move(f.x,f.z,c.dx*1.1,c.dz*1.1,.6)
        c:each(f.x,f.z,f.r,function(e) local pinned=c:push(e,c.dx,c.dz,1.4);c:hit(e,pinned and 1.4 or .45) end)
    end)
end
R[68]=function(c)
    for _,f in ipairs(c.p.arcane.fields) do
        if f.group=="masonry" and f.life>0 and world.distance(c,f)<7*c.span then f.life=0;c:blast(f.x,f.z,3.2,1.45) end
    end
end
R[69]=function(c)
    c:line(c.x-c.dz*4,c.z+c.dx*4,c.dz,-c.dx,8,1.4,function(e) c:hit(e,.7);c:tag(e,"fracture",4) end)
    later(c,"fault",.55,function() c:line(c.x-c.dx*4,c.z-c.dz*4,c.dx,c.dz,8,1.4,function(e) c:hit(e,1.15,true) end) end)
end
R[70]=function(c)
    barrier(c,"gate","masonry",c.x,c.z,5.5,7)
    c:line(c.x-c.dz*5,c.z+c.dx*5,c.dz,-c.dx,10,1.75,function(e) c:hit(e,1.6);c:tag(e,"sunder",7);c:control(e,1.2) end)
end
-- Veil
R[71]=function(c)
    local f=c:field("footfall",c.x,c.z,4.5,2.2,1,nil);f.lure=true
end
R[72]=function(c)
    if c.target then c:hit(c.target,c.target.def.style=="guard" and 1.55 or .95,true) end
end
R[73]=function(c) c:field("shade",c.x,c.z,2.8,6,1,nil) end
R[74]=function(c)
    local e=c.target
    local x,z=c.x,c.z
    if e then x,z=e.x-(e.ax or 0)*1.5,e.z-(e.az or 1)*1.5 end
    c:walk(x,z,c.range)
end
R[75]=function(c)
    local f=c:field("double",c.ox,c.oz,6,9,1,nil);f.lure,f.hp=true,1
end
R[76]=function(c) if c.target then c:root(c.target,4) end end
R[77]=function(c)
    local e=c.target;if not e then return end
    local f=c:field("likeness",e.x,e.z,6,5,1,nil);f.follow,f.lure,f.hp=e,true,1
end
R[78]=function(c)
    local f=c:find("double",c.x,c.z,c.range)
    if f and c.w.visible(c.ox,c.oz,f.x,f.z) then
        local x,z=c.p.x,c.p.z;c:walk(f.x,f.z,c.range);f.x,f.z=x,z
    end
end
R[79]=function(c) c:tag(c.target,"thief",8) end
R[80]=function(c)
    c:each(c.x,c.z,6*c.span,function(e)
        c:hit(e,.85,true);c:tag(e,"counter",3)
        local f=c:field("shadeblade",e.x,e.z,1.3,3,.72,function(f)
            if e.hp>0 then c:hit(e,.65) else f.life=0 end
        end);f.follow=e
    end)
end
-- Bloodscript
R[81]=function(c) c:tag(c.target,"thread",7) end
R[82]=function(c) if c:charge(6)>0 then buff(c,"price",8) end end
R[83]=function(c)
    local e=c.target;local other=e and c:nearest(e.x,e.z,7*c.span,e)
    if other then c:tag(e,"twin",6).other=other;c:tag(other,"twin",6).other=e end
end
R[84]=function(c) buff(c,"staunch",7) end
R[85]=function(c)
    local f=c:field("leechlamp",c.x,c.z,3,7,.6,function(f)
        c:each(f.x,f.z,f.r,function(e) c:hit(e,.23);f.stored=min(28,f.stored+3) end)
        if world.distance(c.p,f)<f.r and c.p.hp<100 then c:heal(f.stored);f.stored=0 end
    end);f.stored=0
end
R[86]=function(c) if c.target then c:tag(c.target,"arrears",12).beads=0 end end
R[87]=function(c)
    local paid=c:charge(9);if paid>0 then local m=buff(c,"surety",8);m.paid,m.left=paid,paid*2 end
end
R[88]=function(c) c:tag(c.target,"heart",8) end
R[89]=function(c) if c:charge(8)>0 then buff(c,"reserve",6) end end
R[90]=function(c)
    local audit=buff(c,"audit",5);audit.paid=0
    local marks={}
    c:each(c.x,c.z,6*c.span,function(e) local m=c:tag(e,"debt",6);marks[#marks+1]={enemy=e,mark=m} end)
    later(c,"ledger",5,function()
        local debt,living=audit.paid,0
        for _,v in ipairs(marks) do debt=debt+(v.mark.damage or 0)*.5;if v.enemy.hp>0 then living=living+1 end end
        for _,v in ipairs(marks) do if living>0 then c:raw(v.enemy,c.damage*.45+debt/living) end end
        if #marks>0 then c:heal(audit.paid*.6) end
    end)
end
-- Horology
R[91]=function(c)
    local e=c.target
    if e and e.phase=="wind" then e.timer=e.timer+min(1.35,.55*c.duration);c:credit() end
end
R[92]=function(c) buff(c,"quick",8) end
R[93]=function(c)
    local f=c:find("bookmark",c.ox,c.oz,22)
    if f then c:walk(f.x,f.z,22);f.life=0 else c:field("bookmark",c.ox,c.oz,1,10,1,nil) end
end
R[94]=function(c) c:field("stillair",c.x,c.z,3.2,6,1,nil) end
R[95]=function(c) buff(c,"second",9) end
R[96]=function(c)
    local e=c.target;if not e then return end
    if e.boss or (e.def.size or 0)>=3 then c:control(e,1.5)
    else local old=e.last_stride or {x=e.home_x,z=e.home_z};c:push(e,old.x-e.x,old.z-e.z,min(4,world.distance(e,old))) end
end
R[97]=function(c)
    for _,f in ipairs(c.p.arcane.fields) do
        if f.life>0 and (f.detonate or f.kind=="hail" or f.kind=="second") then
            if f.kind=="second" then f.accelerator=c;f.life=0
            else
                f.c.accelerator=c
                if f.detonate then f.detonate() else f.wait=f.interval;f.tick(f,f.c) end
                f.c.accelerator=nil
            end
            return
        end
    end
end
R[98]=function(c) if c.target then c:tag(c.target,"sunder",7);c:tag(c.target,"fracture",7);c:hit(c.target,.52,true) end end
R[99]=function(c)
    if c.p.dodge>0 then c:credit() end
    c.p.dodge=0;buff(c,"tomorrow",9).charges=2
end
R[100]=function(c)
    local history=c.p.arcane.history
    for i,h in ipairs(history) do
        local f=later(c,"replay",i*.32,function() if c.replay(h) then c:credit() end end)
        f.x,f.z=h.x,h.z
    end
end
return R
