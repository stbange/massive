local books=eng.mod.include("scripts/grimoires.lua")
local W=eng.mod.include("scripts/spell_world.lua")
local rites=eng.mod.include("scripts/spell_rites.lua")
local M={start=W.start,modify=W.modify,after=W.after,update=W.update}
local min,max,sqrt,abs=math.min,math.max,math.sqrt,math.abs
local personal={[3]=true,[6]=true,[8]=true,[19]=true,[26]=true,[35]=true,[37]=true,
    [47]=true,[52]=true,[75]=true,[82]=true,[84]=true,[87]=true,[89]=true,[92]=true,[95]=true,[99]=true}
local function attack_style(e)
    local s=e and e.def.style
    return s=="mortar" or s=="ranged" or s=="kite" or s=="pulse" or (e and e.call_x~=nil)
end
local function signature(c)
    if c.id==2 then return end -- Peal and Knell resolve inside the interrupt itself.
    local sigils={"counter","brand","chill","static","burr","fracture","sunder","counter","thread","ballast"}
    local key=sigils[books.school(c.id)]
    local target=c.target and c.target.hp>0 and c.target or c:nearest(c.x,c.z,5)
    if c.form==1 then
        c:each(c.x,c.z,4.2,function(e) c:tag(e,key,2.4) end)
        c:flash(c.x,c.z,4.2)
    elseif target then c:tag(target,key,5);c:control(target,1.1);c:flash(target.x,target.z,1.6) end
end
local function cast(p,w,move,x,z,dx,dz,target,parent,record)
    local c=W.context(p,w,move,x,z,dx,dz,target,parent~=nil)
    c.parent,c.signature=parent,signature
    if record then c.ox,c.oz=record.ox,record.oz
    elseif c.id~=82 then c.price=W.take_price(p) end
    if personal[c.id] then c.x,c.z,c.target=c.ox,c.oz,nil end
    local school=books.school(c.id)
    if school==4 and c.id~=34 then
        local rod=c:find("rod",x,z,1.8)
        if rod then
            local v=c:nearest(rod.x,rod.z,7)
            if v then rod.c:credit();c:hit(v,.5);c:flash(rod.x,rod.z,.6,"line",v.x,v.z);c.target=v end
        end
    end
    c.replay=function(h)
        if not w.visible(h.ox,h.oz,h.x,h.z) or (w.in_sight and not w.in_sight(h.x,h.z)) then return false end
        local t=c:nearest(h.x,h.z,1.6)
        local replay=cast(p,w,h.move,h.x,h.z,h.dx,h.dz,t,c,h)
        return replay.hits>0
    end
    c:flash(c.x,c.z,min(3,1+books.chapter(c.id)*.12)*c.span)
    rites[c.id](c)
    if not parent and c.id~=100 then
        local history=p.arcane.history
        history[#history+1]={move=move,x=x,z=z,dx=dx,dz=dz,ox=c.ox,oz=c.oz}
        if #history>3 then table.remove(history,1) end
    end
    return c
end
function M.release(p,a,w)
    local move,spot=a.move,a.tap or a.spot
    local x,z,dx,dz=p.x,p.z,a.x,a.z
    local distance=move.range
    local t=spot and spot.target
    if spot then
        local tx,tz=spot.x,spot.z
        if t and t.hp>0 then tx,tz=t.x,t.z end
        local u,v=tx-x,tz-z
        distance=sqrt(u*u+v*v)
        if distance>.01 then dx,dz=u/distance,v/distance end
        distance=min(distance,move.range)
    end
    while distance>.01 and (not w.visible(x,z,x+dx*distance,z+dz*distance)
            or (w.in_sight and not w.in_sight(x+dx*distance,z+dz*distance))) do distance=max(0,distance-.66) end
    local tx,tz=x+dx*distance,z+dz*distance
    if t and (t.hp<=0 or (t.x-tx)^2+(t.z-tz)^2>(1+t.radius)^2) then t=nil end
    if not t then
        local best=math.huge
        for _,e in ipairs(w.enemies) do
            local u,v=e.x-x,e.z-z
            local along,side=u*dx+v*dz,abs(u*dz-v*dx)
            local d=(e.x-tx)^2+(e.z-tz)^2
            local valid=spot and d<=(1+e.radius)^2 or (not spot and along>=0 and along<=distance+e.radius and side<1.1+e.radius)
            local score=spot and d or along
            if e.hp>0 and valid and score<best and w.visible(x,z,e.x,e.z) and (not w.in_sight or w.in_sight(e.x,e.z)) then t,best=e,score end
        end
    end
    if t and not spot then tx,tz=t.x,t.z end
    local c=cast(p,w,move,tx,tz,dx,dz,t)
    a.x,a.z,a.hits,a.victim=dx,dz,c.hits,c.victim
end
function M.tempo(p,move)
    if not p.arcane then return end
    local q=W.get(p,p,"quick")
    if q and move.spell_id~=92 then move.total=move.total*.66;p.enchant.quick=nil;q.c:credit() end
    local b=W.get(p,p,"tomorrow")
    if b and move.spell_id and move.spell_id~=99 then
        b.charges=b.charges-1;move.wind=move.wind*.5;move.total=move.total*.55;b.c:credit()
        if b.charges==0 then move.total=move.total+.85;p.enchant.tomorrow=nil end
    end
end
function M.weapon(p,a,w,repeat_attack)
    if not p.arcane then return end
    a.price=W.take_price(p)
    for _,f in ipairs(p.arcane.fields) do
        if f.shake and f.life>0 and W.distance(p,f)<a.move.range then f.shake() end
    end
    local m=W.get(p,p,"second")
    if m then
        p.enchant.second=nil
        local snap={move=a.move,x=a.x,z=a.z,ox=p.x,oz=p.z,kind="sword",ghost=true,credit=m.c}
        local f=m.c:field("second",p.x,p.z,1,.48/m.c.duration,1,nil)
        f.finish=function()
            snap.accelerator=f.accelerator
            repeat_attack(snap,w)
        end
    end
end
local function between(f,x,z,tx,tz)
    local dx,dz=tx-x,tz-z
    local a,b=(x-f.x)*f.dx+(z-f.z)*f.dz,dx*f.dx+dz*f.dz
    if abs(b)<.00001 then return false end
    local t=-a/b
    return t>=0 and t<=1 and abs((x+dx*t-f.x)*f.dz-(z+dz*t-f.z)*f.dx)<=f.r
end
local function caught(f)
    f.caught=true
    if f.graft then
        local berry=f.graft:field("berry",f.x,f.z,1.35,7,.2,function(b)
            if W.distance(b.c.p,b)<b.r and b.c.p.hp<100 then b.c:heal(16);b.life=0 end
        end)
        berry.group="fruit";f.graft=nil
    end
end
function M.enemy_move(p,e,w,dx,dz)
    if not p.arcane then return w.move(e.x,e.z,dx,dz,e.radius) end
    if W.get(p,e,"root") then return e.x,e.z end
    local slow=W.get(p,e,"chill") or W.get(p,e,"burr")
    local chain=W.get(p,e,"chain")
    if slow or (chain and chain.other.hp>0 and W.distance(e,chain.other)>2) then dx,dz=dx*.47,dz*.47 end
    for _,f in ipairs(p.arcane.fields) do
        if f.barrier and f.life>0 and between(f,e.x,e.z,e.x+dx*1.25,e.z+dz*1.25) then
            if (e.barrier_time or 0)<=p.arcane.time then
                f.c:credit();caught(f)
                if f.on_cross then f.on_cross(e) else f.hp=f.hp-1 end
                if f.hp<=0 then f.life=0 end
                e.barrier_time=p.arcane.time+.6
            end
            if f.kind~="firebreak" or e.def.style~="charge" then
                local side=(e.x-f.x)*f.dz-(e.z-f.z)*f.dx>=0 and 1 or -1
                local d=sqrt(dx*dx+dz*dz)
                dx,dz=f.dz*side*d,-f.dx*side*d
            end
        end
    end
    return w.move(e.x,e.z,dx,dz,e.radius)
end
function M.hero_speed(p)
    if p.arcane then
        for _,f in ipairs(p.arcane.fields) do if f.road and f.life>0 and W.distance(p,f)<f.r then
            if f.c:nearest(p.x,p.z,8) then f.c:credit() end
            return 1.48
        end end
    end
    return 1
end
function M.enemy(p,e,dt,w)
    if not p.arcane then return end
    local time=p.arcane.time
    if time>=(e.stride_at or 0) then
        e.last_stride=e.next_stride or {x=e.x,z=e.z}
        e.next_stride,e.stride_at={x=e.x,z=e.z},time+.65
    end
    if e.phase=="wind" and e.timer<=dt then
        local m=W.get(p,e,"arrears")
        if m then m.beads=m.beads+1;if m.beads==3 then m.c:hit(e,2.4);e.enchant.arrears=nil end end
        local ballast=W.get(p,e,"ballast")
        if ballast and (e.def.style=="charge" or e.def.style=="lance") then ballast.c:control(e,2) end
        if e.hp<=0 then return true end
    end
    local hush=W.get(p,e,"hush")
    if hush and (e.ally or e.call_x) then e.ally,e.call_x,e.call_z=nil,nil,nil;hush.c:control(e,1) end
    for _,f in ipairs(p.arcane.fields) do
        if f.caught and f.graft then caught(f) end
        if f.life>0 and f.follow~=e and (f.lure or f.group=="servant") and W.distance(e,f)<(f.lure and f.r or 2.4)
                and w.visible(e.x,e.z,f.x,f.z) then
            if e.boss or (e.def.size or 0)>=3 then
                if (f.lure_at or 0)<=time then f.c:control(e,.6);f.lure_at=time+1.3 end
                return
            end
            local dx,dz,d=f.x-e.x,f.z-e.z,W.distance(e,f)
            if d>.01 then e.ax,e.az=dx/d,dz/d end
            if f.lure then f.c:credit() end
            if e.phase=="recover" then e.timer=e.timer-dt;if e.timer<=0 then e.phase="idle" end
            elseif e.phase=="wind" then
                e.timer=e.timer-dt
                if e.timer<=0 then
                    e.phase,e.timer,e.ally,e.call_x="recover",e.def.recover,nil,nil
                    caught(f);f.c:credit()
                    if f.kind=="likeness" then f.c:hit(f.follow,.8) end
                    if f.kind=="double" then f.c:tag(e,"counter",4) end
                    if f.hp then f.hp=f.hp-e.def.hit;if f.hp<=0 then f.life=0 end end
                end
            elseif d<=e.def.range then e.phase,e.timer,e.tx,e.tz="wind",e.def.wind,e.ax,e.az
            else e.x,e.z=M.enemy_move(p,e,w,e.ax*e.def.speed*dt,e.az*e.def.speed*dt) end
            return true
        end
    end
end
function M.silenced(p,e) return p.arcane and W.get(p,e,"hush") end
function M.fallen(p,e)
    if not p or not p.arcane then return end
    for _,f in ipairs(p.arcane.fields) do
        if f.group=="servant" and f.life>0 and W.distance(e,f)<12 then
            f.c:field("fragment",e.x,e.z,.55,8,1,nil)
            return
        end
    end
end
function M.defend(p,e,damage,w,delayed)
    if not p.arcane or not e then return damage end
    local function take(key) local v=W.get(p,p,key);if v then p.enchant[key]=nil end;return v end
    local missile=attack_style(e)
    if missile then
        local thief=W.get(p,e,"thief")
        if thief then thief.c:raw(e,damage);e.enchant.thief=nil end
        local gust=W.get(p,e,"crosswind")
        if gust then gust.c:credit();return 0 end
    end
    for _,f in ipairs(p.arcane.fields) do
        if f.life>0 then
            if missile and f.barrier and between(f,e.x,e.z,p.x,p.z) then
                f.hp=f.hp-1;if f.hp<=0 then f.life=0 end;f.c:credit();caught(f);return 0
            end
            local d=W.distance(p,f)
            if missile and d<f.r and (f.kind=="yew" or f.kind=="shade") then
                if f.kind=="yew" then f.missiles=f.missiles+1 end;f.c:credit();return 0
            end
            if not delayed and missile and f.kind=="stillair" then
                local dx,dz=p.x-e.x,p.z-e.z;local len=dx*dx+dz*dz
                local t=len>0 and max(0,min(1,((f.x-e.x)*dx+(f.z-e.z)*dz)/len)) or 0
                if (e.x+dx*t-f.x)^2+(e.z+dz*t-f.z)^2<f.r^2 then
                    local now=p.arcane.time
                    if not f.release_at or f.release_at<=now then f.release_at=now+1.2 end
                    local shot=f.c:field("missile",p.x,p.z,.8,(f.release_at-now)/f.c.duration,1,nil)
                    shot.finish=function(s) if W.distance(p,s)<1.5 and p.evade<=0 and p.invuln<=0 then
                        local n=M.defend(p,e,damage,w,true);if n>0 then p.hp=max(0,p.hp-max(1,n-(p.ward or 0)));M.after_wound(p) end
                    end end
                    f.c:credit();return 0
                end
            end
            if f.shields and d<f.r and f.shields>0 then f.shields=f.shields-1;f.c:credit();return 0 end
        end
    end
    local ward=missile and take("answer")
    if ward then ward.c:raw(e,damage*1.4);return 0 end
    ward=not missile and take("coat")
    if ward then ward.c:each(p.x,p.z,3,function(v) ward.c:tag(v,"chill",3) end);ward.c:credit();return damage*.35 end
    local front=(e.x-p.x)*p.ax+(e.z-p.z)*p.az
    ward=front>=0 and take("tallow")
    if not ward and front<=.4 then
        ward=take("ribs")
        if ward then ward.c:field("fragment",p.x,p.z,.55,8,1,nil) end
    end
    if ward then
        ward.c:credit()
        return damage*.18
    end
    ward=W.get(p,p,"surety")
    if ward then
        local absorbed=min(damage,ward.left);ward.left=ward.left-absorbed;damage=damage-absorbed;ward.c:credit()
        if ward.left<=0 then p.enchant.surety=nil;ward.c:focus(ward.paid) end
    end
    ward=take("staunch")
    if ward and damage>0 then
        local suspended=damage*.55;damage=damage-suspended
        local f=ward.c:field("wound",p.x,p.z,.6,1.7/ward.c.duration,1,nil)
        f.finish=function(f) if not f.erased then p.hp=max(0,p.hp-suspended);M.after_wound(p) end end
        ward.c:credit()
    end
    return damage
end
function M.after_wound(p)
    if not p.arcane or p.hp>0 then return end
    local m=W.get(p,p,"reserve")
    if m then
        p.enchant.reserve=nil;p.hp=1;p.invuln=.9
        local f=m.c:field("lastbeat",p.x,p.z,1,1.1/m.c.duration,1,nil)
        f.on_hit=function(f) f.saved=true;f.on_hit=nil;m.c:heal(17) end
        f.finish=function(f) if not f.saved then p.hp=0 end end
        m.c:credit()
    end
end
function M.dodged(p)
    if p.arcane then for _,f in ipairs(p.arcane.fields) do
        if f.kind=="wound" and f.life>0 then f.erased=true;f.life=0;f.c:credit() end
    end end
end
return M
