return function(open,combat,view)
    local include=eng.mod.include
    local W=include("scripts/weapons.lua")
    local strikes=include("scripts/weapon_combat.lua")
    local rack=include("scripts/armory.lua")
    local spoils=include("scripts/spoils.lua")
    local hud=include("scripts/hud.lua")
    assert(#W.catalog==64 and #W.families==4)
    local found,unique={},{}
    for seed=1,1300 do
        local a=W.drop(seed,"0_0/c1",1,2,1)
        local b=W.drop(seed,"0_0/c1",1,2,1)
        assert(W.pack(a)==W.pack(b))
        found[a.id]=true
        assert(W.drop(seed,"0_0/q6",1,3,4).rarity>=3)
    end
    for id,d in ipairs(W.catalog) do
        assert(found[id] and not unique[d.name] and d.family==1+math.floor((id-1)/16))
        unique[d.name]=true
        local old=0
        for r=1,6 do
            local item=W.make(id,r,2,2,W.random(712))
            local dps=(item.low+item.high)*500/item.cycle
            assert(dps>old and item.reach>0 and item.wind<item.cycle)
            old=dps
            assert(W.pack(W.unpack(W.pack(item)))==W.pack(item))
        end
    end
    for _,v in ipairs({{0,1},{5999,1},{6000,2},{8799,2},{8800,3},{9799,3},{9800,4},{9979,4},{9980,5},{9998,5},{9999,6}}) do
        assert(W.rarity_at(v[1],false)==v[2])
    end
    for _,v in ipairs({{0,3},{7199,3},{7200,4},{9499,4},{9500,5},{9979,5},{9980,6}}) do
        assert(W.rarity_at(v[1],true)==v[2])
    end
    local field=0
    for seed=1,1200 do if W.drop(seed,"farm/q3",1,1,1) then field=field+1 end end
    assert(field>65 and field<140)
    local counts,boss_counts={0,0,0,0,0,0},{0,0,0,0,0,0}
    for roll=0,9999 do
        local r,b=W.rarity_at(roll,false),W.rarity_at(roll,true)
        counts[r],boss_counts[b]=counts[r]+1,boss_counts[b]+1
    end
    assert(table.concat(counts,",")=="6000,2800,1000,180,19,1")
    assert(table.concat(boss_counts,",")=="0,0,7200,2300,480,20")
    local a=W.new()
    local fork=a.items[3]
    assert(fork.id==34 and fork.low==12 and fork.high==16 and fork.reach==320)
    assert(W.rank(a,3)==0 and not W.can_equip(a,W.make(43,1,2,1,W.random(14))))
    local grades={}
    for q=1,4 do grades[q]=W.make(43,3,q,2,W.random(7)).high end
    assert(grades[1]<grades[2] and grades[2]<grades[3] and grades[3]<grades[4])
    a.str,a.agi=14,12
    local weak=W.chance(a,fork,15)
    assert(weak>78 and weak<83 and W.force(a,fork)>1 and W.chance(a,fork,999)==55)
    for i=1,150 do W.train(a,fork) end
    assert(W.rank(a,3)==10 and W.rank(a,1)==0 and W.chance(a,fork,15)>weak and W.chance(a,fork,0)==98)
    assert(W.can_equip(a,W.make(43,1,2,1,W.random(14))))
    assert(W.decode("A1/1,10,10,0,9,0,0,0,0/1")==nil and not W.unpack("2.-3"))
    local legacy=spoils.bag(921,26)
    assert(legacy.arms.items[legacy.arms.equipped].id==9 and W.rank(legacy.arms,1)>0)
    local novice=W.new(1)
    assert(novice.items[novice.equipped].id==5 and W.can_equip(novice,novice.items[novice.equipped]))

    local w,p=open(1,1,0)
    local now=p.elapsed
    local real_pressed=eng.input.pressed
    eng.input.pressed=(function(previous)
        return function(key) if key=="armory" then return true end;return previous(key) end
    end)(eng.input.pressed)
    update(.02);assert(w.arm_open and p.elapsed==now)
    draw()
    assert(w.review.id==34 and w.review.lines[2]:find("Sound"))
    update(.02);assert(not w.arm_open)
    eng.input.pressed=real_pressed
    rack.command(w,p,"armory");rack.command(w,p,"arm_next")
    rack.command(w,p,"arm_f1");assert(w.arm_index==1)
    rack.command(w,p,"arm_prev");assert(w.arm_index==4)
    rack.command(w,p,"arm_equip");assert(p.arms.equipped==4)
    local saved=spoils.bag(w.seed)
    assert(saved.arms.equipped==4)
    assert(rack.milestone(p.arms,2) and W.points(p.arms)==4)
    rack.command(w,p,"arm_str");rack.command(w,p,"arm_agi")
    assert(p.arms.str==11 and p.arms.agi==11 and W.points(p.arms)==2)
    local myth=W.make(34,6,2,1,W.random(781))
    p.arms.items[5]=myth
    w.arm_index=5;w.arm_dirty=true;draw()
    assert(rack.card(w,p).lines[1]=="The Last Furrow")
    local x,y=640,360
    assert(not hud.arm_hit(1280,720,x,y))
    assert(hud.arm_hit(1280,720,460,491)=="arm_prev")
    hud.xr_armory(w,p)
    local old_write=eng.save.write
    eng.save.write=function() return false end
    rack.command(w,p,"arm_equip");assert(p.arms.equipped==4 and w.arm_note)
    eng.save.write=old_write
    rack.command(w,p,"arm_equip");assert(p.arms.equipped==5)
    rack.command(w,p,"arm_f1");rack.command(w,p,"arm_equip")
    w.arm_index=5
    rack.command(w,p,"arm_salvage");assert(w.arm_confirm and #p.arms.items==5)
    rack.command(w,p,"arm_salvage");assert(#p.arms.items==4 and w.bag.coins==18)
    rack.command(w,p,"armory")
    local ch=w.chunks["0_0"]
    p.x,p.z=ch.chests[1].x,ch.chests[1].z
    local function step() w.loot_wait=0;spoils.step(w,p,.2) end
    step()
    local loose=ch.book.items.c1
    assert(loose.weapon and W.pack(loose.weapon)==W.pack(W.drop(w.seed,"0_0/c1",1,2,ch.region)))
    local exact=W.pack(loose.weapon)
    spoils.load_chunk(w,ch,nil,w.map)
    assert(W.pack(ch.book.items.c1.weapon)==exact)
    spoils.draw(w,p)
    local base=#p.arms.items
    for i=base+1,W.limit do p.arms.items[i]=fork end
    step();assert(type(ch.book.items.c1)=="table" and w.pickup_note:find("full"))
    for i=W.limit,base+1,-1 do p.arms.items[i]=nil end
    step();step()
    assert(ch.book.items.c1==true and W.pack(spoils.bag(w.seed).arms.items[5])==exact)
    assert(#p.arms.items==5)

    local book_key="spoils-"..w.seed.."-"..ch.key
    eng.save.write(book_key,"L1:0;c1=x;c2=0,0,153,2,1;")
    spoils.load_chunk(w,ch,nil,w.map)
    assert(ch.book.items.c1==true and W.pack(ch.book.items.c2.weapon)==W.pack(W.drop(w.seed,ch.key.."/c2",1,2,1)))
    local field_world={seed=15,chunks=w.chunks,pending={},map=w.map}
    assert(spoils.fallen(field_world,{x=p.x,z=p.z,home_chunk=ch,id=1,def={}}))
    assert(ch.book.items.r1.weapon)
    assert(spoils.fallen(w,{x=p.x,z=p.z,id=12,def={},boss=true}))
    assert(ch.book.items.q12.weapon.rarity>=3)
    eng.save.write("purse-157","B1:87:2:3:4::")
    local migrated=spoils.bag(157,27)
    assert(migrated.coins==87 and migrated.blade==2 and migrated.ward==3 and migrated.sigil==4)
    assert(migrated.arms.items[migrated.arms.equipped].id==9 and W.rank(migrated.arms,1)>0)

    local function enemy(id,x,z)
        return combat.enemy(id,{style="guard",hp=10000,hit=4,range=3,speed=1,wind=.2,recover=.5},x,z,false)
    end
    local sim={enemies={},seed=8,signal=function() end,visible=function() return true end,
        move=function(x,z,dx,dz) return x+dx,z+dz end}
    local hero=combat.hero(0,0,{sword=0,spell=0})
    hero.arms=W.new();hero.ax,hero.az=1,0
    local function ready(id)
        local item=W.make(id,6,3,1,W.random(3))
        hero.arms.items[5],hero.arms.equipped=item,5
        return {move=combat.equipped_move(hero),ox=0,oz=0,x=1,z=0,hits=0,rand=function() return 0 end}
    end
    for _,id in ipairs({1,17,34,49}) do
        local hit=ready(id)
        local f=W.catalog[id].family
        assert(#W.name(hit.move.item)>0)
        local first,second,behind=enemy(1,1,0),enemy(2,2,0),enemy(3,5,0)
        sim.enemies={first,second,behind}
        hero.arms.chain=2
        local initial=hero.arms.xp[f]
        strikes.resolve(hero,hit,sim,0,hit.move.range)
        assert(hit.full and hero.arms.chain==0 and hero.weapon_echo and first.hp<10000)
        assert(hero.arms.xp[f]==initial+hit.move.item.cycle)
        if f==3 or f==4 then assert(behind.hp<10000) end
        p.weapon_echo=hero.weapon_echo;view.draw(w,p)
        strikes.step(hero,sim,1);assert(not hero.weapon_echo)
    end
    local hit=ready(39)
    hit.move.item.trait=4
    local target=enemy(1,2,0)
    sim.enemies={target}
    strikes.resolve(hero,hit,sim,0,hit.move.range);assert(target.x<2)
    local full_loss=10000-target.hp
    target.hp,target.x=10000,2
    hit=ready(39);hit.rand=function(n) return n-1 end
    strikes.resolve(hero,hit,sim,0,hit.move.range)
    assert(not hit.full and 10000-target.hp<full_loss*.5)
    hit=ready(34);sim.visible=function() return false end
    strikes.resolve(hero,hit,sim,0,hit.move.range);assert(hit.hits==0)
    hit=ready(49);target.x,target.z,target.hp=6,0,10000
    strikes.release(hero,hit,sim);strikes.step(hero,sim,.08)
    assert(#hero.shots==0 and target.hp==10000)
    sim.visible=function() return true end
    strikes.release(hero,ready(49),sim);strikes.step(hero,sim,.05)
    assert(#hero.shots==1 and target.hp==10000)
    p.shots=hero.shots;view.draw(w,p)
    strikes.step(hero,sim,.5);assert(#hero.shots==0 and target.hp<10000)
end
