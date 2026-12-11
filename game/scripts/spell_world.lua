local books=eng.mod.include("scripts/grimoires.lua")
local M={}
local C={}
local min,max,sqrt,abs=math.min,math.max,math.sqrt,math.abs
function M.start(p)
    p.arcane={time=0,fields={},flashes={},history={}}
end
function M.distance(a,b) return sqrt((a.x-b.x)^2+(a.z-b.z)^2) end
function M.get(p,owner,key)
    local mark=owner and owner.enchant and owner.enchant[key]
    if mark and mark.ends>p.arcane.time then return mark end
end
function C:credit()
    if self.accelerator then self.accelerator:credit() end
    if self.credited then return end
    if self.echo then self.credited=true;if self.parent then self.parent:credit() end;return end
    self.credited=true
    local p=self.p
    local notice=books.train(p.grimoire,self.id)
    p.spell=min(1000000,max(p.spell+1,p.grimoire.total))
    p.grimoire.total=p.spell
    self.w.book_dirty,self.w.book_unsaved=true,true
    if self.rank==10 and self.form>0 and self.signature then self.signature(self) end
    if notice then self.w.pickup_note,self.w.pickup_time=notice,3 end
end
function C:flash(x,z,size,shape,tx,tz)
    local list=self.p.arcane.flashes
    if #list>=48 then table.remove(list,1) end
    list[#list+1]={id=self.id,x=x,z=z,r=size,shape=shape or "ring",tx=tx,tz=tz,life=.46}
end
function C:each(x,z,radius,fn,omit)
    local hits=0
    for _,e in ipairs(self.w.enemies) do
        if e~=omit and e.hp>0 and (e.x-x)^2+(e.z-z)^2<=(radius+(e.radius or .4))^2
                and self.w.visible(x,z,e.x,e.z) and (not self.w.in_sight or self.w.in_sight(e.x,e.z)) then
            fn(e);hits=hits+1
        end
    end
    return hits
end
function C:nearest(x,z,radius,omit)
    local best,distance=nil,math.huge
    self:each(x,z,radius,function(e)
        local d=(e.x-x)^2+(e.z-z)^2
        if d<distance then best,distance=e,d end
    end,omit)
    return best
end
function C:line(x,z,dx,dz,length,width,fn)
    self:flash(x,z,width,"line",x+dx*length,z+dz*length)
    self:each(x,z,length,function(e)
        local u,v=e.x-x,e.z-z
        if u*dx+v*dz>=-e.radius and abs(u*dz-v*dx)<=width+e.radius then fn(e) end
    end)
end
function C:tag(owner,key,seconds)
    if not owner then return end
    owner.enchant=owner.enchant or {}
    local mark={c=self,ends=self.p.arcane.time+seconds*self.duration}
    owner.enchant[key]=mark
    if owner~=self.p then self:credit() end
    return mark
end
function M.interrupted(p)
    local votive=p.arcane and M.get(p,p,"votive")
    if votive then p.enchant.votive=nil;votive.c:heal(16) end
end
function C:control(e,strength)
    if not e or e.hp<=0 then return end
    self:credit()
    if e.boss or (e.def.size or 0)>=3 then
        e.stagger=(e.stagger or 0)+strength*self.stagger*(self.form==2 and 1.5 or 1)
        if e.stagger<3 then return end
        e.stagger=0
    end
    if e.phase=="wind" then M.interrupted(self.p) end
    e.phase,e.timer,e.ally,e.call_x,e.call_z="recover",min(2.4,.4+strength*.38)*self.duration,nil,nil,nil
end
function C:root(e,seconds)
    if e.boss or (e.def.size or 0)>=3 then self:control(e,1) else self:tag(e,"root",seconds) end
end
function C:push(e,dx,dz,metres)
    if metres<.01 then return false end
    if e.boss or (e.def.size or 0)>=3 then self:control(e,.8);return false end
    local n=sqrt(dx*dx+dz*dz)
    if n<.01 then dx,dz,n=self.dx,self.dz,1 end
    local x,z=self.w.move(e.x,e.z,dx/n*metres,dz/n*metres,e.radius)
    local blocked=(x-e.x)^2+(z-e.z)^2<metres*metres*.5
    e.x,e.z=x,z;self:credit()
    return blocked
end
function C:heal(n)
    local old=self.p.hp
    if old>0 then self.p.hp=min(100,old+n) end
    if self.p.hp>old then self:credit() end
end
function C:focus(n)
    local old=self.p.focus
    self.p.focus=min(68,old+n)
    if self.p.focus>old then self:credit() end
end
function C:charge(n)
    local cost=min(n,max(0,self.p.hp-1))
    self.p.hp=self.p.hp-cost
    local audit=M.get(self.p,self.p,"audit")
    if audit then audit.paid=(audit.paid or 0)+cost end
    return cost
end
function C:field(kind,x,z,r,life,interval,tick)
    local state=self.p.arcane
    local fields=state.pending or state.fields
    if #fields>=48 then table.remove(fields,1).life=0 end
    local f={kind=kind,c=self,x=x,z=z,r=r*self.span,life=life*self.duration,interval=interval,wait=0,tick=tick,age=0,dx=self.dx,dz=self.dz}
    fields[#fields+1]=f
    return f
end
function C:find(group,x,z,range)
    local nearest,distance=nil,(range or 20)^2
    for _,f in ipairs(self.p.arcane.fields) do
        local d=(f.x-x)^2+(f.z-z)^2
        if f.life>0 and (f.group==group or f.kind==group) and d<=distance and self.w.visible(x,z,f.x,f.z) then nearest,distance=f,d end
    end
    return nearest
end
function C:raw(e,damage)
    if not e or e.hp<=0 or damage<=0 then return end
    if e.home_chunk and self.w.chunks and self.w.chunks[e.home_chunk.key]~=e.home_chunk then return end
    if self.w.in_sight and not self.w.in_sight(e.x,e.z) then return end
    if self.price then damage=damage*1.65;self.price.c:credit();self.price=nil end
    e.hp=max(0,e.hp-damage);e.hurt=.19
    self:credit()
    self.hits=self.hits+1
    self.victim=e
    if self.w.spell_impact then self.w.spell_impact(e,e.hp==0) end
end
function C:hit(e,factor,direct)
    if not e or e.hp<=0 then return end
    local amount=self.damage*factor
    if direct then amount=M.modify(self.p,e,amount,false) end
    local old=e.hp
    self:raw(e,amount)
    if direct then M.after(self.p,e,old-e.hp,false) end
end
function C:blast(x,z,r,factor)
    self:flash(x,z,r*self.span)
    return self:each(x,z,r*self.span,function(e) self:hit(e,factor) end)
end
function C:walk(x,z,distance)
    local p=self.p
    local dx,dz=x-p.x,z-p.z
    local d=sqrt(dx*dx+dz*dz)
    if d<.01 or not self.w.visible(p.x,p.z,x,z) then return end
    local scale=min(1,distance/d)
    local ox,oz=p.x,p.z
    p.x,p.z=self.w.move(ox,oz,dx*scale,dz*scale,.36)
    if (p.x-ox)^2+(p.z-oz)^2>.01 and self:nearest(p.x,p.z,10) then self:credit() end
end
function M.take_price(p)
    if not p.arcane then return end
    local price=M.get(p,p,"price")
    if price then p.enchant.price=nil end
    return price
end
function M.modify(p,e,damage,weapon,attack)
    if not p.arcane then return damage end
    local key=weapon and M.get(p,e,"fracture")
    if key then damage=damage*1.65;e.enchant.fracture=nil;key.c:credit() end
    local counter=M.get(p,e,"counter")
    if counter then damage=damage*1.5;e.enchant.counter=nil;counter.c:credit() end
    if attack and attack.price then damage=damage*1.65;attack.price.c:credit();attack.price=nil end
    return damage
end
function M.after(p,e,damage,weapon)
    if not p.arcane or damage<=0 then return end
    local function mark(key) return M.get(p,e,key) end
    local m=mark("thread")
    if m then m.c:heal(8);e.enchant.thread=nil end
    m=mark("twin")
    if m and m.other and m.other.hp>0 then m.c:raw(m.other,damage*.38);m.c:flash(e.x,e.z,.4,"line",m.other.x,m.other.z) end
    m=mark("heart")
    if m and p.arcane.time%1.15<.45 then m.c:focus(8) end
    m=mark("debt")
    if m then m.damage=(m.damage or 0)+damage end
    m=weapon and mark("brand")
    if m then m.c:line(e.x,e.z,m.c.dx,m.c.dz,4,1,function(other) if other~=e then m.c:hit(other,.36) end end) end
    m=mark("lake")
    if m and m.field and m.field.life>0 and not m.field.broken then
        m.field.broken=true
        m.c:blast(m.field.x,m.field.z,m.field.r,1.8)
    end
    for _,f in ipairs(p.arcane.fields) do
        if f.life>0 and f.on_hit then f.on_hit(f,e,weapon) end
    end
end
function M.context(p,w,move,x,z,dx,dz,target,echo)
    local c={p=p,w=w,id=move.spell_id,damage=move.damage,range=move.range,span=move.span,
        duration=move.duration,rank=move.mastery,form=move.form,width=move.width,ox=p.x,oz=p.z,
        stagger=1+.12*(move.tier-1)+.018*(move.mastery-1),
        dx=dx,dz=dz,x=x,z=z,target=target,echo=echo,hits=0}
    for key,method in pairs(C) do c[key]=method end
    return c
end
function M.update(p,dt)
    local s=p.arcane
    if not s then return end
    s.time=s.time+dt
    for i=#s.flashes,1,-1 do
        local v=s.flashes[i];v.life=v.life-dt
        if v.life<=0 then table.remove(s.flashes,i) end
    end
    if #s.fields==0 then return end
    s.pending={}
    for i=#s.fields,1,-1 do
        local f=s.fields[i]
        f.age,f.wait=f.age+dt,f.wait-dt
        if f.life>0 and f.follow then f.x,f.z=f.follow.x,f.follow.z end
        if f.life>0 and f.tick and f.wait<=0 then f.wait=f.interval;f.tick(f,f.c) end
        f.life=f.life-dt
        if f.life<=0 then
            if f.finish then f.finish(f,f.c) end
            table.remove(s.fields,i)
        end
    end
    for _,field in ipairs(s.pending) do
        if #s.fields>=48 then table.remove(s.fields,1).life=0 end
        s.fields[#s.fields+1]=field
    end
    s.pending=nil
end
return M
