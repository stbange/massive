return function(open,combat)
local include=eng.mod.include
local books=include("scripts/grimoires.lua")
local magic=include("scripts/spell_combat.lua")
local world=include("scripts/spell_world.lua")
local art=include("scripts/spell_art.lua")
local ui=include("scripts/grimoire_ui.lua")
local hud=include("scripts/hud.lua")
local spoils=include("scripts/spoils.lua")
local arms=include("scripts/weapons.lua")
local weapon=include("scripts/weapon_combat.lua")

-- Independent school and spell tracks, all ranks, immutable discovery and old saves.
do
    local g=books.new(0)
    local names,school_names={},{}
    assert(#books.schools==10 and books.learned(g,1) and not books.learned(g,2))
    for s,school in ipairs(books.schools) do
        assert(not school_names[school.name] and #school.spells==10 and #school.forms==2)
        school_names[school.name]=true
        if s>1 then
            local old=g
            g=books.discover(g,0)
            assert(books.level(old,s)==0 and books.level(g,s)==1 and books.grant(g,s)==g)
        end
        local first=(s-1)*10+1
        assert(not books.train(g,first+9))
        local seen_levels,seen_masteries={},{}
        for i=0,66 do
            local level,mastery=books.level(g,s),books.mastery(g,first)
            seen_levels[level],seen_masteries[mastery]=true,true
            assert(books.learned(g,first+level-1))
            if level<10 then assert(not books.learned(g,first+level)) end
            if i<66 then books.train(g,first) end
        end
        for chapter,entry in ipairs(school.spells) do
            local id=first+chapter-1
            assert(seen_levels[chapter] and seen_masteries[chapter] and books.learned(g,id))
            assert(books.entry(id)[1]==entry[1] and #entry[2]>30 and not names[entry[1]])
            names[entry[1]]=true
        end
        assert(books.mastery(g,first+1)==1 and g.practice[first]==66)
        g.forms[first]=2
        local deep=books.move(g,first,1)
        g.forms[first]=1
        local wide=books.move(g,first,1)
        assert(deep.damage>wide.damage and wide.width>deep.width and wide.range>deep.range)
        assert(books.move(g,first,2).damage==wide.damage*3 or math.abs(books.move(g,first,2).damage-wide.damage*3)<.00001)
    end
    local thresholds={0,2,5,9,14,21,30,40,52,66}
    for id=1,100 do
        g.practice[id],g.forms[id]=0,0
        local level=1
        for uses=0,66 do
            if uses==thresholds[level+1] then level=level+1 end
            assert(books.mastery(g,id)==level)
            if uses<66 then books.train(g,id) end
        end
    end
    assert(books.discover(g,25)==g)
    g.equipped=100
    local raw=books.encode(g)
    assert(books.encode(books.decode(raw))==raw)
    assert(not books.decode(false) and not books.decode(raw:sub(1,-2)) and not books.decode(raw:gsub("^G1:100","G1:101")))
    assert(not books.decode(raw:gsub("G1:100:%d+","G1:100:1000001")))
    local broken=books.new(0);broken.forms[1]=2
    assert(not books.decode(books.encode(broken)))
    broken.forms[1]=0;broken.practice[91]=3
    assert(not books.decode(books.encode(broken)))
    broken.practice[91]=0;broken.schools[2]=57
    assert(not books.decode(books.encode(broken)))
    local rack=arms.new(0)
    eng.save.write("purse-812","B2:70:2:0:1::|"..arms.encode(rack))
    local bag=spoils.bag(812,0,9)
    assert(bag.coins==70 and bag.sigil==1 and books.mastery(bag.grimoire,1)==4)
    assert(arms.encode(bag.arms)==arms.encode(rack) and bag.grimoire.practice[2]==0)
    assert(spoils.save_bag({seed=812},bag) and books.encode(spoils.bag(812).grimoire)==books.encode(bag.grimoire))
    eng.save.write("purse-813","B1:17:2:1:0::")
    assert(spoils.bag(813,0,5).grimoire.practice[1]==5 and spoils.bag(813).coins==17)
end

local function arena(level,form)
    local p=combat.hero(0,0,{sword=0,spell=0})
    p.ax,p.az,p.arms=1,0,arms.new(0)
    p.grimoire=books.new(0,true)
    for i=1,100 do p.grimoire.practice[i]=level==10 and 66 or 0;p.grimoire.forms[i]=form or 0 end
    magic.start(p)
    local w={enemies={},base_x=0,base_z=0,seed=23,assets={tex={spark=1,grimoires=2}}}
    w.visible=function() return true end
    w.in_sight=function() return true end
    w.move=function(x,z,dx,dz) return x+dx,z+dz end
    w.signal=function() end
    w.kills=0
    w.spell_impact=function(e,killed) if killed then w.kills=w.kills+1;magic.fallen(p,e) end end
    local function enemy(x,z,style)
        local def={style=style,hp=10000,speed=1.3,hit=8,range=style=="ranged" and 9 or 2.2,wind=.2,recover=.8}
        local e=combat.enemy(#w.enemies+1,def,x,z,false)
        e.ax,e.az=1,0
        w.enemies[#w.enemies+1]=e
        return e
    end
    local a,b,d=enemy(2,0,"guard"),enemy(3,.6,"mend"),enemy(3,-.6,"ranged")
    w.nearby=w.enemies
    local function cast(id,t,x,z)
        if t==nil then t=a end
        local m=books.move(p.grimoire,id,1)
        local order={move=m,x=1,z=0,spot={x=x or (t and t.x or 2),z=z or (t and t.z or 0),target=t}}
        magic.release(p,order,w)
        return order
    end
    local function tick(count,dt) for i=1,count do magic.update(p,dt or .2) end end
    local function field(key)
        for _,f in ipairs(p.arcane.fields) do if f.kind==key and f.life>0 then return f end end
    end
    return p,w,a,b,d,cast,tick,field
end

-- Every chapter goes through the shipped target resolver, including its delayed casts
-- and visuals. Exercise the unformed chapter as well as both level-ten signatures.
local persistent={
 [4]="watchlamp",[5]="hush",[7]="threshold",[9]="procession",[10]="tower",[13]="trail",[14]="hearth",
 [17]="firebreak",[18]="backdraft",[19]="kiln",[20]="ashfall",[22]="ice",[25]="ford",[28]="hail",
 [29]="glacier",[30]="lake",[34]="rod",[37]="corona",[38]="orb",[39]="pole",[40]="storm",
 [41]="briar",[42]="burr",[43]="hedge",[44]="scarecrow",[47]="sower",[49]="yew",[50]="harvest",
 [51]="finch",[53]="hand",[54]="hound",[56]="standard",[58]="coffin",[59]="giant",[60]="regiment",
 [62]="stone",[66]="lintel",[67]="ramstone",[69]="fault",[70]="gate",[71]="footfall",[73]="shade",
 [75]="double",[77]="likeness",[80]="shadeblade",[85]="leechlamp",[90]="ledger",[93]="bookmark",[94]="stillair"}
for form=0,2 do
    for id=1,100 do
        local p,w,a,b,d,cast,tick,field=arena(form==0 and 1 or 10,form)
        for _,e in ipairs(w.enemies) do e.phase,e.timer="wind",.1 end
        p.hp,p.focus=68,35
        cast(id)
        if persistent[id] then assert(field(persistent[id]),"Missing field for "..books.entry(id)[1]) end
        art.draw(w,p)
        for n=1,35 do
            if n==3 then p.x=.7 end
            tick(1)
            for _,e in ipairs(w.enemies) do magic.enemy(p,e,.2,w) end
        end
        assert(p.grimoire.total<=1,"A single cast granted repeat practice for "..books.entry(id)[1])
    end
end

-- An attack cannot reach through fog or a wall. A whole rank of foes counts once.
do
    local p,w,a,b,d,cast=arena()
    b.z=6
    w.visible=function(x,z,tx,tz) return tx<2.8 end
    assert(cast(1).hits==1 and a.hp<10000 and d.hp==10000 and p.grimoire.practice[1]==1)
    w.visible=function() return true end
    w.in_sight=function(x,z) return x<2.8 end
    assert(cast(1).hits==1)
    w.in_sight=function() return true end
    assert(cast(1).hits==2 and b.hp==10000)
    cast(11);a.home_chunk={key="old"};w.chunks={}
    local hp=a.hp
    magic.update(p,.18);assert(a.hp==hp,"Burn on an unloaded enemy must expire harmlessly")
    a.home_chunk=nil
    a.hp=1;cast(1);cast(1)
    assert(w.kills==1 and a.hp==0)
end

-- Passing Bell interrupts healers, Peal carries across a pack, and Knell can stop a giant.
do
    local p,w,a,b,d,cast=arena(10,1)
    for _,e in ipairs(w.enemies) do e.phase,e.ally,e.call_x="wind",a,8 end
    cast(2,b)
    for _,e in ipairs(w.enemies) do assert(e.phase=="recover" and not e.ally and not e.call_x) end
    p.grimoire.forms[2]=2;a.boss=true;a.phase="wind";cast(2,a)
    assert(a.phase=="recover" and a.stagger==0)
    b.phase="idle";local total=p.spell;cast(2,b);assert(p.spell==total)
end
do
    local p,w,a,b,d,cast,tick,field=arena()
    a.x,b.x,d.x=10,11,12
    cast(41,false,2,0);tick(3)
    assert(field("briar") and p.grimoire.practice[41]==0)
    a.x=2;tick(1);assert(world.get(p,a,"root") and p.grimoire.practice[41]==1)
    local x,z=magic.enemy_move(p,a,w,1,1);assert(x==2 and z==a.z)
    tick(50);assert(not field("briar") and p.grimoire.practice[41]==1)
    cast(21);cast(23);assert(world.get(p,a,"root"))
    b.x,b.z=2,.5;cast(24);assert(not world.get(p,a,"chill") and world.get(p,b,"chill"))
    cast(11);local hp=a.hp;cast(16);assert(not world.get(p,a,"burn") and a.hp<hp-17)
    cast(15);hp=b.hp;magic.after(p,a,12,true);assert(b.hp<hp)
    cast(30);tick(1);hp=b.hp;magic.after(p,a,2,true);assert(field("lake").broken and b.hp<hp)
    cast(61);assert(magic.modify(p,a,10,true)>10 and magic.modify(p,a,10,true)==10)
    cast(25);assert(magic.hero_speed(p)>1)
end

-- Damage interception, meaningful support practice and charges consumed on use.
do
    local p,w,a,b,d,cast,tick,field=arena()
    cast(3);assert(p.grimoire.practice[3]==0 and magic.defend(p,a,10,w)<2 and p.grimoire.practice[3]==1)
    cast(52);a.x=-1;assert(magic.defend(p,a,10,w)<2 and field("fragment"));a.x=2
    cast(8);local hp=d.hp;assert(magic.defend(p,d,12,w)==0 and d.hp<hp)
    cast(26);assert(magic.defend(p,a,10,w)<4 and world.get(p,b,"chill"))
    cast(6);p.hp=64;a.phase="wind";cast(2);assert(p.hp==80 and p.grimoire.practice[6]==1)
    cast(9);assert(magic.defend(p,a,10,w)==0 and field("procession").shields==3)
    tick(50);cast(32,d);assert(magic.defend(p,d,10,w)==0)
    tick(25);cast(79,d);hp=d.hp;assert(magic.defend(p,d,10,w)==10 and d.hp<hp)
    cast(94,false,1,0);assert(magic.defend(p,d,12,w)==0 and field("missile"))
    hp=p.hp;tick(9);assert(p.hp<hp)
    assert(magic.defend(p,d,12,w)==0);p.z=4;hp=p.hp;tick(9);assert(p.hp==hp)
    p.z=0;tick(50)
    cast(87);p.focus=20;assert(magic.defend(p,a,25,w)==7 and p.focus>20)
    cast(84);assert(magic.defend(p,a,20,w)==9 and field("wound"))
    hp=p.hp;magic.dodged(p);tick(12);assert(p.hp==hp)
    cast(84);magic.defend(p,a,20,w);hp=p.hp;tick(12);assert(p.hp<hp)
    cast(89);p.hp=0;magic.after_wound(p);assert(p.hp==1 and field("lastbeat"))
    magic.after(p,a,2,true);tick(10);assert(p.hp>1)
    cast(89);p.hp=0;magic.after_wound(p);tick(10);assert(p.hp==0)
end

-- Temporary geometry, decoys, grafts and the shadows and servants they can support.
do
    local p,w,a,b,d,cast,tick,field=arena()
    cast(43,false,1,0);cast(46,false,1,0)
    local x,z=magic.enemy_move(p,a,w,-1.7,0)
    assert(x==a.x and z~=a.z and field("berry") and p.grimoire.practice[43]==1)
    p.hp=70;p.x=1;tick(1);assert(p.hp>70 and p.grimoire.practice[46]==1)
    cast(48,false,1,0);assert(field("hedge"))
    tick(50);p.x=0;a.x=2;cast(7,false,1,0)
    magic.enemy_move(p,a,w,-1.7,0);assert(a.phase=="recover")
    tick(50);cast(17,false,1,0);magic.enemy_move(p,a,w,-1.7,0);assert(world.get(p,a,"burn"))
    tick(55);cast(62,false,1,0);local stone=field("stone")
    assert(magic.defend(p,d,10,w)==0 and stone.hp<4)
    local hp=a.hp;cast(64,false,1,0);cast(68,false,1,0)
    assert(stone.life==0 and a.hp<hp)
    tick(50);cast(49,false,0,0);assert(magic.defend(p,d,10,w)==0 and field("yew").missiles==1)
    hp=a.hp;magic.weapon(p,{move={range=3}},w,function() end)
    assert(field("yew").missiles==0 and a.hp<hp)
    tick(55);cast(75);local double=field("double")
    p.x=3;cast(78,false,0,0);assert(p.x==0 and double.x==3)
    a.x=3.1;a.phase="wind";a.timer=.05
    magic.enemy(p,a,.1,w);assert(double.life==0 and world.get(p,a,"counter"))
    cast(77,b);hp=b.hp;a.phase="wind";a.timer=.05;magic.enemy(p,a,.1,w);assert(b.hp<hp)
    cast(51);cast(54);tick(3);local hound=field("hound");hound.hp=2
    magic.fallen(p,a);assert(field("fragment"));cast(55);assert(hound.hp>2)
    cast(56,false,0,0);assert(hound.guard==field("standard"));tick(4)
    hp=a.hp;cast(57);assert(a.hp<hp)
    cast(59);assert(field("giant").max_hp>40 and not field("finch") and not field("hound"))
    tick(80);cast(47);p.x=3;tick(1);assert(field("briar"))
end
do
    local p,w,a,b,d,cast,tick,field=arena()
    p.focus=10;p.hp=44
    cast(81);cast(83);cast(88);local hp=b.hp;magic.after(p,a,30,true)
    assert(b.hp<hp and p.hp>44 and p.focus>10)
    tick(40)
    cast(82);local paid=p.hp
    cast(1,false,0,8);local first=a.hp;cast(1)
    assert(p.hp==paid and first-a.hp==17 and p.grimoire.practice[82]==0)
    cast(82);first=a.hp;cast(1);assert(first-a.hp>17 and p.grimoire.practice[82]==1)
    cast(90);cast(87);magic.after(p,a,40,true);first=a.hp;local life=p.hp;tick(30)
    assert(a.hp<first and p.hp>life)
    cast(86);a.phase="wind";a.timer=.01;first=a.hp
    for i=1,3 do magic.enemy(p,a,.04,w) end
    assert(a.hp<first and not world.get(p,a,"arrears"))
    cast(5,b);tick(1);b.phase,b.ally="wind",a
    magic.enemy(p,b,.05,w);assert(not b.ally and magic.silenced(p,b))
    a.def.style="charge";a.boss=true;a.phase="wind";a.timer=.01
    cast(65);magic.enemy(p,a,.05,w);assert(a.stagger>0)
    a.boss=false;cast(50);first=a.hp;magic.after(p,a,3,true);assert(a.hp<first)
    first=a.hp;magic.after(p,a,3,true);assert(a.hp==first)
end

-- Original-position replay, one meaningful acceleration, tempo and weapon echoes.
do
    local p,w,a,b,d,cast,tick,field=arena()
    cast(92);local m=weapon.move(p,1);local total=m.total;magic.tempo(p,m)
    assert(m.total<total and not world.get(p,p,"quick"))
    p.dodge=2;cast(99);assert(p.dodge==0)
    local one,two=books.move(p.grimoire,91,1),books.move(p.grimoire,91,1)
    local wind=one.wind;magic.tempo(p,one);magic.tempo(p,two)
    assert(one.wind<wind and two.wind<wind and two.total>one.total and not world.get(p,p,"tomorrow"))
    cast(93);p.x=4;cast(93);assert(p.x==0 and not field("bookmark"))
    cast(95)
    local move=weapon.move(p,1);local strike={move=move,x=1,z=0}
    weapon.release(p,strike,w)
    local hp=a.hp;a.x=1.2;cast(97)
    p.z=4;tick(1);assert(a.hp<hp and p.grimoire.practice[95]==1 and p.grimoire.practice[97]==1)
    p.z=0;cast(14,false,0,8);cast(97,false,0,8)
    assert(p.grimoire.practice[97]==1,"Advancing an empty trap must not grant practice")
    cast(14);hp=a.hp;cast(97);assert(a.hp<hp and p.grimoire.practice[97]==2)
    cast(28);cast(97);assert(field("hail").beat==1)
    cast(34);local total_xp=p.grimoire.practice[34];cast(31);assert(p.grimoire.practice[34]>total_xp)
    cast(31);cast(33);assert(b.hp<10000 and d.hp<10000)
    cast(93);cast(91);cast(1)
    local selected=p.arcane.history
    assert(#selected==3 and selected[1].move.spell_id==93 and selected[3].move.spell_id==1)
    p.z=6;hp=a.hp;local xp=p.grimoire.practice[1]
    cast(100,false,2,6);tick(8)
    assert(a.hp<hp and p.grimoire.practice[1]==xp and p.grimoire.practice[100]==1)
    assert(#p.arcane.history==3 and p.arcane.history[3].move.spell_id==1)
end

-- Spells return at three distinct beats, in their original order and at their recorded places.
do
    local p,w,a,b,d,cast,tick=arena()
    cast(1,a);cast(31,b);cast(21,d)
    b.enchant.static,d.enchant.chill=nil,nil
    local hp=a.hp
    p.z=6;cast(100,false,2,6)
    tick(1,.34)
    assert(a.hp<hp and not world.get(p,b,"static") and not world.get(p,d,"chill"))
    tick(1,.34)
    assert(world.get(p,b,"static") and not world.get(p,d,"chill"))
    tick(1,.34)
    assert(world.get(p,d,"chill"))
    for _,id in ipairs({1,21,31,100}) do assert(p.grimoire.practice[id]==1) end
end

-- Footing, contact lines and missiles are evaluated against movement and timing.
do
    local p,w,a,b,d,cast,tick,field=arena()
    a.x,b.x,d.x=2,2,2;cast(41);tick(1)
    assert(world.get(p,a,"root") and not world.get(p,b,"root") and not world.get(p,d,"root"))
    a.phase,b.phase="idle","wind"
    local ax,bx=a.x,b.x;cast(22);tick(1);assert(a.x>ax and b.x==bx)
    tick(40);cast(39,false,0,0)
    local f=field("pole");a.x,a.z=f.x,f.z
    tick(1);local hp=a.hp;tick(3);assert(a.hp==hp)
    a.x,a.z=20,20;tick(3);a.x,a.z=f.x,f.z;tick(3);assert(a.hp<hp)
    a.x,a.z,b.z,d.z=1.5,0,5,0
    cast(6);p.hp=69;a.phase="wind"
    local attack={move=weapon.move(p,1),x=1,z=0,ox=0,oz=0,hits=0,rand=function() return 0 end}
    weapon.resolve(p,attack,w,0,attack.move.range)
    assert(a.phase=="recover" and p.hp>69)
    tick(45);cast(94,false,1,0);magic.defend(p,d,8,w)
    tick(2);magic.defend(p,d,8,w);hp=p.hp
    tick(3);assert(p.hp==hp)
    tick(2);assert(p.hp==hp-16 and not field("missile"),"Shots in the same pocket resume together")
end

-- Bound spell objects during simultaneous expiry and creation. New fields start next tick.
do
    local p,w,a,b,d,cast,tick=arena()
    local c=world.context(p,w,books.move(p.grimoire,13,1),0,0,1,0,a,false)
    for i=1,55 do c:field("wave",0,0,1,.1,1,function() c:field("child",0,0,1,1,1,nil) end) end
    assert(#p.arcane.fields==48)
    tick(1);assert(#p.arcane.fields==48)
    for _,f in ipairs(p.arcane.fields) do assert(f.kind=="child" and f.age==0) end
    tick(8);assert(#p.arcane.fields==0)
end

-- Book controls pass through the same save/rollback transaction on web and native.
do
    local w,p=open(1,1,0)
    local original_press,original_pointer,choice=eng.input.pressed,eng.input.pointer,eng.input.grimoire_choice
    local key,command
    eng.input.pressed=function(name) return name==key end
    eng.input.grimoire_choice=function() return command end
    local function press(name) key=name;ui.input(w,p,hud.book_hit);key=nil end
    press("grimoire");assert(w.book_open)
    ui.publish(w,p);assert(w.book_card.lines[6]=="Rushlight")
    press("arm_next");press("interact");assert(p.grimoire.equipped==1)
    press("arm_prev");press("arm_str");assert(w.book_index==91)
    press("arm_agi");assert(w.book_index==1)
    p.grimoire,w.bag.grimoire=books.new(0,true),nil;w.bag.grimoire=p.grimoire
    command=20;ui.input(w,p,hud.book_hit);command=nil
    press("book_form");assert(p.grimoire.forms[20]==2)
    local write=eng.save.write;eng.save.write=function() return false end
    press("interact");assert(p.grimoire.equipped==1 and w.book_note:match("Could not save"))
    eng.save.write=write;press("interact");assert(spoils.bag(w.seed).grimoire.equipped==20)
    ui.publish(w,p);assert(w.book_card.lines[6]=="Ashfall Furnace" and w.book_card.lines[8]==10)
    w.web_book=false;draw();hud.xr_armory(w,p)
    local cw,ch=eng.camera.size()
    for i=1,7 do
        local x,y=math.floor((cw-475)/2)+15,math.floor((ch-359)/2)+359-56
        if i<=4 then x=x+(i-1)*(455/4) else x=x+(i-5)*(455/3);y=y+28 end
        assert(hud.book_hit(cw,ch,x,y)==i)
        eng.input.pointer=function() return x,y end
        press("point")
    end
    assert(not w.book_open and not ui.input(w,p,hud.book_hit))
    press("grimoire");press("arm_close");assert(not w.book_open)
    eng.input.pressed,eng.input.pointer,eng.input.grimoire_choice=original_press,original_pointer,choice
end
end
