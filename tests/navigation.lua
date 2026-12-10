-- Drive real combat movement through a map with a wall across the short route.
return function(nav,combat,content,journey)
    local p=combat.hero(0,0,journey)
    local w={enemies={},signal=function() end,move=function(x,z,dx,dz) return x+dx,z+dz end}
    function w.visible(x,z,tx,tz)
        if (x<3 and tx>=3) or (x>=3 and tx<3) then
            return math.abs(z+(tz-z)*(3-x)/(tx-x))>2.5
        end
        return true
    end
    p.order={x=8,z=0}
    local detour=0
    for _=1,240 do
        local input={mx=0,mz=0}
        local ox,oz=p.x,p.z
        nav.step(w,p,input,.05,combat)
        combat.step_hero(p,input,.05,w)
        assert(w.visible(ox,oz,p.x,p.z),'A path segment crossed the wall')
        detour=math.max(detour,math.abs(p.z))
        if not p.order then break end
    end
    assert(detour>2.5 and math.abs(p.x-8)<.22 and math.abs(p.z)<.22)
    p.order={x=18,z=1}; nav.step(w,p,{mx=.5,mz=0},.05,combat);assert(not p.order)
    local target=combat.enemy(1,content.enemies.raider,p.x+4,p.z,false)
    w.enemies={target};p.order={x=target.x,z=target.z,target=target}
    for i=1,90 do
        local input={mx=0,mz=0}
        if i==2 then target.z=target.z+3 end
        nav.step(w,p,input,.05,combat);combat.step_hero(p,input,.05,w)
    end
    assert(target.hp<target.def.hp and not p.order,'A clicked moving enemy takes a strike')
    p.wait,p.evade=0,0
    target.x,target.z=p.x+1,p.z
    p.order={x=target.x,z=target.z,target=target}
    local held={mx=0,mz=0,hold=true}
    nav.step(w,p,held,.02,combat)
    assert(held.sword and p.order)
    local released={mx=0,mz=0,hold=false}
    nav.step(w,p,released,.02,combat)
    assert(not p.order and not released.sword,'Releasing a held attack ends repetition after the current swing')
    p.order={x=p.x,z=p.z,target=target}; target.hp=0
    nav.step(w,p,{mx=0,mz=0},.05,combat);assert(not p.order)
    w.visible=function() return false end;p.order={x=90,z=90}
    assert(nav.step(w,p,{mx=0,mz=0},.05,combat)=='Path blocked.' and not p.order)
    w.visible=function() return true end;p.order={x=90,z=90}
    local message
    for _=1,12 do message=nav.step(w,p,{mx=0,mz=0},.05,combat) or message end
    assert(message=='Path blocked.' and not p.order,'An obstructed order stops')
end
