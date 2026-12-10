return function(open,content,combat,view)
    local include=eng.mod.include
    local spoils,sight=include("scripts/spoils.lua"),include("scripts/sight.lua")
    local encounters=include("scripts/encounters.lua")
    local w,p=open(1,1,0)
    local ch=w.chunks["0_0"]
    local enemy=w.quest[1]
    local function step_loot()
        w.loot_wait=0
        spoils.step(w,p,.2)
    end
    local function face(kind,id,x,z)
        return combat.enemy(id,content.enemies[kind],x,z,false)
    end
    local count=0
    for _,def in pairs(content.enemies) do
        count=count+1
        assert(def.name and (def.sprite or def.voxel))
    end
    assert(count==25)
    local forms,formations={},{}
    for roll=0,7 do
        local trio={}
        for j=1,5 do
            local kind=content.pack_member(content.chapters[1],roll,j)
            forms[kind]=true
            if j<=3 then trio[j]=kind end
        end
        local signature=table.concat(trio,",")
        assert(not formations[signature])
        formations[signature]=true
    end
    assert(forms.pavise and forms.slinger and forms.runner and forms.archer)

    -- Healers need a living visible ally. Mortars lock ground and lances lock a direction.
    local sim={enemies={},visible=function() return true end,signal=function() end,
        move=function(x,z,dx,dz) return x+dx,z+dz end}
    local hero=combat.hero(0,0,{sword=0,spell=0})
    local healer,patient=face("hexer",1,2,0),face("pike",2,3,0)
    sim.enemies={healer,patient}
    patient.hp=10
    combat.step_enemy(healer,hero,.01,sim)
    assert(healer.ally==patient and healer.phase=="wind")
    combat.step_enemy(healer,hero,1,sim)
    assert(patient.hp>10 and not healer.ally and hero.hp==100)
    local mortar=face("slinger",3,6,0)
    combat.step_enemy(mortar,hero,.01,sim)
    assert(mortar.mark_x==0 and mortar.mark_z==0)
    hero.z=4
    combat.step_enemy(mortar,hero,2,sim)
    assert(hero.hp==100)
    mortar.phase="idle"
    combat.step_enemy(mortar,hero,.01,sim);combat.step_enemy(mortar,hero,2,sim)
    assert(hero.hp==100-mortar.def.hit)
    local equipped=combat.hero(0,0,{sword=0,spell=0})
    equipped.blade,equipped.sigil,equipped.ward=3,4,5
    combat.step_hero(equipped,{sword=true,mx=0,mz=0},.01,sim)
    assert(equipped.attack.move.damage>combat.technique("sword",0).damage)
    equipped.attack,equipped.wait=nil,0
    combat.step_hero(equipped,{cast=true,mx=0,mz=0},.01,sim)
    assert(equipped.attack.move.damage>combat.technique("spell",0).damage)
    combat.hero_damage(equipped,12);assert(equipped.hp==93)
    hero.z,hero.hp,hero.invuln=0,100,0
    local lance=face("lancer",4,3,0)
    combat.step_enemy(lance,hero,.01,sim)
    hero.z=2
    combat.step_enemy(lance,hero,2,sim)
    assert(hero.hp==100 and lance.x<3)
    hero.z=0;lance.phase="idle"
    combat.step_enemy(lance,hero,.01,sim);combat.step_enemy(lance,hero,2,sim)
    assert(hero.hp<100)
    local flank=face("runner",5,6,0)
    combat.step_enemy(flank,hero,.2,sim)
    assert(flank.z~=0 and flank.x<6)
    local bow=face("stalker",6,2,0);bow.elapsed=1
    combat.step_enemy(bow,hero,.1,sim);assert(bow.x>2)
    sim.attack_slots=0;lance.phase="idle"
    combat.step_enemy(lance,hero,.01,sim);assert(lance.phase=="idle")
    local original=w.enemies
    w.enemies={healer,lance,flank,bow,mortar}
    for _,e in ipairs(w.enemies) do e.x,e.z,e.phase=p.x+2,p.z+1,"wind" end
    healer.ally=bow;mortar.mark_x,mortar.mark_z=p.x,p.z
    view.draw(w,p)
    local giant=face("bell_ogre",7,p.x+2,p.z)
    view.attach(w,giant,include("scripts/landscape.lua"))
    view.animate(giant,w);assert(not giant.hidden)
    giant.x=p.x+80;view.animate(giant,w);assert(giant.hidden)
    w.enemies=original

    -- Only walked time advances the fallback. It must offer a group on a clear approach.
    w.enemies={};w.wave=1
    local visible=w.visible
    for i=1,80 do encounters.step(w,p,p.x,p.z,.1) end
    assert(w.director.quiet==0)
    for i=1,67 do encounters.step(w,p,p.x-.1,p.z,.1) end
    assert(#w.director.pack>=3 and #w.director.pack<=5 and encounters.contact(w,p))
    local sequence=w.director.sequence
    w.enemies={};w.director.quiet=7;w.director.check=0
    w.visible=function(x,z,tx,tz) return (x-tx)^2+(z-tz)^2<4 end
    encounters.step(w,p,p.x-.1,p.z,.1)
    assert(w.director.sequence==sequence+1 and #w.director.pack>=1)
    w.enemies={};w.director.quiet=7;w.director.check=0
    w.visible=function() return false end
    encounters.step(w,p,p.x-.1,p.z,.1)
    assert(#w.director.pack==1 and w.director.pack[1].x==p.x-.1)
    assert(w.director.pack[1].arrival>0)
    w.visible=visible
    local in_sight=w.in_sight
    w.in_sight=function() return true end
    w.visible=w.in_sight
    w.enemies={};w.director.quiet=7;w.director.check=0
    for i=1,14 do
        local sentry=face("runner",i,p.x+13,p.z)
        sentry.patrol,sentry.room=true,0
        w.enemies[i]=sentry
    end
    encounters.step(w,p,p.x-.1,p.z,.1)
    local caller=w.director.pack[1]
    assert(#w.enemies==14 and caller.call_x==p.x and encounters.contact(w,p))
    local hp=p.hp
    combat.step_enemy(caller,p,.9,w)
    assert(not caller.call_x and p.hp<hp)
    view.signal(w,"enemy",mortar)
    healer.heal_x,healer.heal_z=p.x,p.z
    view.signal(w,"enemy",healer)
    view.draw(w,p)
    w.in_sight,w.visible=in_sight,visible
    w.enemies=original

    -- At a fog boundary the texture fades over multiple updates; memory survives streaming and reload.
    local old_x,old_z=p.x,p.z
    local captured
    local upload=eng.render.sight
    eng.render.sight=function(_,_,_,bytes) captured=bytes end
    p.x,p.z=48,48
    sight.update(w,p,0,true)
    local ix,iz=math.floor(p.x/6),math.floor(p.z/6)
    local function value(gx,gz)
        return captured:byte(((gz-w.sight.top)*32+gx-w.sight.left+1)*2)
    end
    assert(#captured==2048 and value(ix,iz)==0 and not sight.visible(w,p.x+30,p.z))
    p.x=p.x+24
    sight.update(w,p,.16)
    assert(value(ix,iz)>0 and value(ix,iz)<139)
    for i=1,8 do sight.update(w,p,.16) end
    assert(value(ix,iz)==139 and sight.explored(ch,(ix+12)%24,(iz+12)%24))
    sight.queue(w,ch)
    local other={key=ch.key}
    sight.load(w,other,w.seed)
    assert(sight.explored(other,(ix+12)%24,(iz+12)%24))
    assert(not sight.visible(w,-1000,321))
    p.x,p.z=old_x,old_z;sight.update(w,p,0,true)
    eng.render.sight=upload

    -- A paid purse and an unwritten chunk receipt must recover without double rewards.
    enemy.x,enemy.z=p.x+1,p.z
    assert(spoils.fallen(w,enemy))
    local id="q"..enemy.id
    local item=ch.book.items[id]
    assert(item and not spoils.fallen(w,enemy))
    local raw_before=eng.save.read("spoils-"..w.seed.."-"..ch.key)
    local real_write=eng.save.write
    eng.save.write=function(name,value)
        if name:match("^spoils%-") then return false end
        return real_write(name,value)
    end
    p.hp,p.focus=60,23
    step_loot()
    local paid=w.bag.coins
    assert(paid>0 and w.bag.key==ch.key and w.loot_error)
    assert(eng.save.read("spoils-"..w.seed.."-"..ch.key)==raw_before)
    eng.save.write=real_write
    w.bag=spoils.bag(w.seed)
    w.pending={}
    spoils.load_chunk(w,ch,nil,w.map)
    assert(type(ch.book.items[id])=="table" and spoils.settle(w))
    step_loot()
    assert(w.bag.coins==paid and ch.book.items[id]==true)
    local chest=ch.chests[1]
    p.x,p.z=chest.x,chest.z
    sight.update(w,p,0,true)
    step_loot();assert(type(ch.book.items.c1)=="table")
    spoils.draw(w,p)
    for i=1,4 do step_loot() end
    assert(ch.book.items.c1==true and w.bag.coins>paid and w.at_coffer)
    local coins=w.bag.coins
    p.hp,p.focus=50,10
    assert(spoils.restock(w,p) and w.bag.coins==coins-12 and p.hp==100 and p.focus==68)
    assert(not spoils.restock(w,p))
    assert(spoils.bag(w.seed).coins==w.bag.coins)
    for n=0,2 do
        local r=spoils.reward({grade=3,roll=n*7,count=2},4)
        assert(r.gear==({"blade","ward","sigil"})[n+1] and r.rank>=6 and r.life>0 and r.focus>0)
    end
    local patrol=face("runner",3,p.x+9,p.z)
    patrol.patrol,patrol.home_chunk=true,ch
    for i=1,14 do assert(spoils.fallen(w,patrol)) end
    local piles,total=0,0
    for k,it in pairs(ch.book.items) do
        if k:sub(1,1)=="p" then piles=piles+1;total=total+it.count end
    end
    assert(piles==12 and total==14)
    p.x=p.x+9;step_loot()
    local late=w.chunks["1_0"]
    local last=late.roamers[#late.roamers]
    assert(#late.roamers>=36 and #late.roamers<=45)
    w.enemies={last};last.hp=0
    assert(include('scripts/stream.lua').record(w))
    assert(tonumber(eng.save.read(late.save_key))==2^(last.id-1))
end
