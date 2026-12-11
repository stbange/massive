local weapons=eng.mod.include("scripts/weapons.lua")
local magic=eng.mod.include("scripts/spell_combat.lua")
local effects=eng.mod.include("scripts/spell_world.lua")
local M={}
local min,max,sqrt=math.min,math.max,math.sqrt

function M.move(p,tier)
    local a=p.arms
    local item=a.items[a.equipped]
    local spread=1+.20*(tier-1)
    return {item=item,tier=tier,cost=0,wind=item.wind/1000,total=item.cycle/1000,
        range=item.reach/100*(1+.12*(tier-1)),width=item.arc<0 and -item.arc/100*spread or
            math.cos(math.rad(min(178,item.arc*spread))*.5),force=weapons.force(a,item),
        damage=(item.low+item.high)*.5*3^(tier-1),scale=3^(tier-1)*(1+.09*(p.blade or 0))}
end

local function defenses(e,kind)
    local style=e.def.style
    local agile=style=="flank" or style=="kite"
    local armor=e.def.armor or (style=="guard" and .39 or (e.def.voxel and .23 or .08))
    local evasion=e.def.evasion or (agile and 18 or (e.def.voxel and 7 or 11))
    -- Cutting, piercing and crushing weapons each carry a 75/20/5 physical mix.
    local cut,pierce,crush=1-armor,1-armor*.62,1-armor*.31
    local reduction=kind==1 and (.75*cut+.20*pierce+.05*crush) or
        (kind==2 and (.75*pierce+.20*cut+.05*crush) or (.75*crush+.20*pierce+.05*cut))
    return evasion,1-reduction
end

local function wound(a,e,damage,stun)
    e.hp=max(0,e.hp-damage)
    e.hurt=.19
    if e.hp==0 then
        a.kills=a.kills or {}
        a.kills[#a.kills+1]=e
    elseif stun>0 and not e.boss then
        if e.phase=="wind" or stun>=.24 then
            e.phase,e.timer,e.ally,e.call_x,e.call_z="recover",stun,nil,nil,nil
        end
    end
end

local function practice(p,a)
    local item=a.move.item
    local f=weapons.catalog[item.id].family
    local before=p.arms.xp[f]
    weapons.train(p.arms,item)
    p.sword=min(1000000,p.sword+math.floor(p.arms.xp[f]/430)-math.floor(before/430))
end

local function strike(p,a,e,travel,world)
    local m,item=a.move,a.move.item
    local evasion,resist=defenses(e,item.kind)
    if p.arcane and effects.get(p,e,"sunder") then resist=0 end
    local full=a.rand(10000)<weapons.chance(p.arms,item,evasion)*100
    local raw=(item.low+a.rand(item.high-item.low+1))*m.scale*m.force
    local guard=e.def.style=="guard" and e.phase=="idle" and -(a.x*e.ax+a.z*e.az)>.58
    if p.arcane and effects.get(p,e,"sunder") then guard=false end
    local through=item.pen/100
    local damage=raw*(1-resist*(1-through))*(guard and (.48+.52*through) or 1)
    if full and item.trait==6 and e.hp<e.def.hp*.5 then damage=damage*1.14 end
    local previous,winding=e.hp,e.phase=="wind"
    damage=magic.modify(p,e,damage,true,a)
    wound(a,e,damage*(full and 1 or .25),full and (not guard or item.pen>=35) and item.stagger/1000 or 0)
    if winding and (e.phase~="wind" or e.hp<=0) then effects.interrupted(p) end
    magic.after(p,e,previous-e.hp,true)
    if full and item.trait==4 and not e.boss then
        e.x,e.z=world.move(e.x,e.z,-a.x*.85,-a.z*.85,e.radius)
    end
    if not a.victim or travel<a.victim_distance then a.victim,a.victim_distance=e,travel end
    a.hits=a.hits+1
    if full and not a.full then
        a.full=true
        if not a.ghost and item.rarity==6 and p.arms.items[p.arms.equipped]==item then
            p.arms.chain=(p.arms.chain+1)%3
            if p.arms.chain==0 then a.echo={x=e.x,z=e.z,power=raw} end
        end
    end
end

local function signature(p,a,world)
    local echo=a.echo
    local family=weapons.catalog[a.move.item.id].family
    local radial=family<=2
    local length=radial and (family==1 and 4 or 5.2) or 7
    local x,z=echo.x,echo.z
    if family==1 then x,z=p.x,p.z end
    for _,e in ipairs(world.enemies) do
        if e.hp>0 then
            local dx,dz=e.x-x,e.z-z
            local along,side=dx*a.x+dz*a.z,math.abs(dx*a.z-dz*a.x)
            local inside=radial and dx*dx+dz*dz<=length^2 or
                (not radial and along>=0 and along<=length and side<1.1+e.radius)
            if inside and world.visible(x,z,e.x,e.z) then
                wound(a,e,echo.power*.70,family==2 and .7 or .26)
            end
        end
    end
    p.weapon_echo={x=x,z=z,dx=a.x,dz=a.z,radial=radial,length=length,life=.42}
end

-- Travel bounds restrict a projectile to the portion of its path crossed this tick.
function M.resolve(p,a,world,from,to)
    local m,item=a.move,a.move.item
    local nearest,nearest_along=nil,math.huge
    for _,e in ipairs(world.enemies) do
        if e.hp>0 then
            local dx,dz=e.x-a.ox,e.z-a.oz
            local d2=dx*dx+dz*dz
            if d2<=(to+e.radius)^2 then
                local d=sqrt(d2)
                local along,side=dx*a.x+dz*a.z,math.abs(dx*a.z-dz*a.x)
                local directed=item.arc<0 and along>=-e.radius and side<=m.width+e.radius
                    or (item.arc>0 and along>=m.width*d)
                if (d<.45 or directed) and (item.speed==0 or along+e.radius>=from)
                        and world.visible(a.ox,a.oz,e.x,e.z) then
                    if item.speed==0 then strike(p,a,e,d,world)
                    elseif along<nearest_along then nearest,nearest_along=e,along end
                end
            end
        end
    end
    if nearest then strike(p,a,nearest,nearest_along,world) end
    if a.hits>0 then
        if a.ghost then
            a.credit:credit()
            if a.accelerator then a.accelerator:credit() end
        else practice(p,a) end
        if a.echo then signature(p,a,world) end
    end
end

function M.release(p,a,world)
    magic.weapon(p,a,world,function(copy,w)
        copy.hits,copy.distance,copy.rand=0,0,weapons.random(p.stroke or 1)
        if copy.move.item.speed>0 then
            p.shots=p.shots or {};p.shots[#p.shots+1]=copy
        else
            M.resolve(p,copy,w,0,copy.move.range);w.signal("shot_hit",p,copy)
        end
    end)
    p.stroke=(p.stroke or 0)+1
    a.ox,a.oz,a.hits,a.distance=p.x,p.z,0,0
    a.rand=weapons.random(eng.gen.seed_derive(world.seed or 1,"weapon-strike",p.stroke))
    if a.move.item.speed>0 then
        p.shots=p.shots or {}
        p.shots[#p.shots+1]=a
    else M.resolve(p,a,world,0,a.move.range) end
end

function M.step(p,world,dt)
    if p.weapon_echo then
        p.weapon_echo.life=p.weapon_echo.life-dt
        if p.weapon_echo.life<=0 then p.weapon_echo=nil end
    end
    local shots=p.shots
    if not shots then return end
    for i=#shots,1,-1 do
        local a=shots[i]
        local next_distance=min(a.move.range,a.distance+dt*a.move.item.speed)
        M.resolve(p,a,world,a.distance,next_distance)
        local clear=world.visible(a.ox,a.oz,a.ox+next_distance*a.x,a.oz+next_distance*a.z)
        a.distance=next_distance
        if a.hits>0 then world.signal("shot_hit",p,a) end
        if a.hits>0 or not clear or next_distance>=a.move.range then table.remove(shots,i) end
    end
end
return M
