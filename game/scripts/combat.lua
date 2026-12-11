local M = {}
local magic=eng.mod.include("scripts/spell_combat.lua")
local books=eng.mod.include("scripts/grimoires.lua")
local weapon_combat=eng.mod.include("scripts/weapon_combat.lua")
local cos, sqrt, abs = math.cos, math.sqrt, math.abs
M.max_life, M.max_focus, M.dodge_delay = 100,68,.9
local thresholds={0,8,26,62}
local angles = {.51, .93, 1.27, 1.64}

function M.direction(dx, dz)
    local length = sqrt(dx * dx + dz * dz)
    if length < 0.00001 then return 0, 0, 0 end
    return dx / length, dz / length, length
end

function M.screen(x, y)
    local diagonal = .70710678118655
    return (x + y) * diagonal, (x - y) * diagonal
end

function M.rank(xp)
    for i=#thresholds,2,-1 do if xp>=thresholds[i] then return i-1 end end
    return 0
end

function M.practice(xp)
    local i=M.rank(xp)+1
    if i==#thresholds then return 1 end
    return (xp-thresholds[i])/(thresholds[i+1]-thresholds[i])
end

function M.technique(kind, xp)
    local tier = M.rank(xp) + 1
    if kind == "spell" then
        return {damage=17 * 3^(tier - 1), range=8 + tier * 1.8, width=.57 + .32 * tier,
                wind=.18, total=.70, cost=13, tier=tier}
    end
    return {damage=13 * 3^(tier - 1), range=2.1 + tier * .73, width=cos(angles[tier]),
            wind=.12, total=.43, cost=0, tier=tier}
end

function M.equipped_move(p)
    if p.arms then return weapon_combat.move(p,M.rank(p.sword)+1) end
    return M.technique("sword",p.sword)
end

function M.equipped_spell(p)
    if p.grimoire then return books.move(p.grimoire,p.grimoire.equipped,M.rank(p.spell)+1) end
    return M.technique("spell",p.spell)
end

function M.hero(x, z, s)
    return {x=x, z=z, ax=0, az=-1, mx=0, mz=0, hp=M.max_life, focus=M.max_focus, sword=s.sword,
            spell=s.spell, wait=0, evade=0, dodge=0, invuln=0, hurt=0, elapsed=0, last_aim=false}
end

function M.enemy(id, def, x, z, boss)
    local radius = def.size and def.size * .26 or .45
    return {id=id, def=def, x=x, z=z, home_x=x, home_z=z, hp=def.hp, radius=radius,
            boss=boss, ax=0, az=1, tx=0, tz=1, phase="idle", timer=0, elapsed=0, hurt=0}
end

function M.hero_damage(p, damage, enemy, world)
    if p.evade>0 then magic.dodged(p);return false end
    if p.invuln>0 then return false end
    damage=magic.defend(p,enemy,damage,world)
    if damage<=0 then return false end
    p.hp = math.max(0, p.hp - math.max(1,damage-(p.ward or 0)))
    p.hurt, p.invuln = .24, .26
    magic.after_wound(p)
    return true
end

function M.hit_enemies(p, attack, enemies, visible)
    local hits = 0
    for _, e in ipairs(enemies) do
        if e.hp > 0 then
            local dx, dz, dist = M.direction(e.x - p.x, e.z - p.z)
            local dot = dx * attack.x + dz * attack.z
            local cross = abs((dx * attack.z - dz * attack.x) * dist)
            local directed = dist < .45 or (attack.kind == "spell" and dot > 0 and cross <= attack.move.width + e.radius)
                or (attack.kind == "sword" and dot >= attack.move.width)
            if directed and dist <= attack.move.range + e.radius and visible(p.x, p.z, e.x, e.z) then
                local guarding = e.def.style == "guard" and e.phase == "idle"
                    and -(dx * e.ax + dz * e.az) > .58 and attack.kind == "sword"
                e.hp = math.max(0, e.hp - attack.move.damage * (guarding and .48 or 1))
                if e.hp==0 then
                    attack.kills=attack.kills or {}
                    attack.kills[#attack.kills+1]=e
                end
                e.hurt = .19
                if not guarding and e.phase == "wind" and not e.boss then
                    e.phase, e.timer, e.ally, e.call_x, e.call_z = "recover", .28, nil, nil, nil
                end
                if not attack.victim or dist<attack.victim_distance then attack.victim,attack.victim_distance=e,dist end
                hits = hits + 1
            end
        end
    end
    if hits > 0 then p[attack.kind] = math.min(1000000, p[attack.kind] + 1) end
    return hits
end

function M.step_hero(p, input, dt, world)
    magic.update(p,dt)
    weapon_combat.step(p,world,dt)
    p.elapsed = p.elapsed + dt
    p.evade, p.dodge = math.max(0, p.evade - dt), math.max(0, p.dodge - dt)
    p.hurt, p.invuln = math.max(0, p.hurt - dt), math.max(0, p.invuln - dt)
    p.wait, p.focus = math.max(0, p.wait - dt), math.min(M.max_focus, p.focus + dt * 13)
    local dx, dz = input.mx, input.mz
    p.mx, p.mz = dx, dz
    if input.ax then
        p.ax, p.az = input.ax, input.az
        p.last_aim = input.direct or p.last_aim
    elseif not p.last_aim and dx * dx + dz * dz > .01 then
        p.ax, p.az = M.direction(dx, dz)
    end
    if input.dodge and p.dodge == 0 then
        p.evade, p.dodge = .25, M.dodge_delay
        p.roll_x, p.roll_z = dx, dz
        if dx == 0 and dz == 0 then p.roll_x, p.roll_z = p.ax, p.az end
        p.attack = nil
        world.signal("dodge", p)
    end
    local speed = (p.attack and 3.6 or 5.3)*magic.hero_speed(p)
    if p.evade > 0 then dx, dz, speed = p.roll_x, p.roll_z, 14 end
    if dx ~= 0 or dz ~= 0 then p.x, p.z = world.move(p.x, p.z, dx * speed * dt, dz * speed * dt, .36) end
    if p.wait == 0 and p.evade == 0 and (input.cast or input.sword) then
        local kind = input.cast and "spell" or "sword"
        local move = kind=="sword" and M.equipped_move(p) or M.equipped_spell(p)
        if p.focus >= move.cost then
            magic.tempo(p,move)
            p.focus, p.wait, p.last_attack_time = p.focus - move.cost, move.total, move.total
            move.damage=move.damage*(1+.09*(kind=="spell" and (p.sigil or 0) or (p.blade or 0)))
            p.attack = {kind=kind, move=move, x=p.ax, z=p.az, timer=move.wind, tap=input.tap,spot=input.spot}
        end
    end
    local attack = p.attack
    if attack then
        if attack.tap then
            local tap = attack.tap
            local target = tap.target and tap.target.hp > 0 and tap.target or tap
            local ax, az, distance = M.direction(target.x-p.x, target.z-p.z)
            if distance > 0 then
                attack.x, attack.z, p.ax, p.az = ax, az, ax, az
            end
        end
        attack.timer = attack.timer - dt
        if attack.timer <= 0 then
            p.attack = nil
            if attack.move.item then weapon_combat.release(p,attack,world)
            elseif attack.move.spell_id then magic.release(p,attack,world)
            else attack.hits=M.hit_enemies(p,attack,world.enemies,world.visible) end
            world.signal(attack.kind, p, attack)
        end
    end
end

local function wounded(e,world)
    local ally,lowest=nil,.94
    for _,other in ipairs(world.nearby or world.enemies) do
        if other~=e and other.hp>0 and other.hp/other.def.hp<lowest
                and (other.x-e.x)^2+(other.z-e.z)^2<9^2 and world.visible(e.x,e.z,other.x,other.z) then
            ally,lowest=other,other.hp/other.def.hp
        end
    end
    return ally
end

function M.step_enemy(e, p, dt, world)
    if e.hp <= 0 or magic.enemy(p,e,dt,world) then return end
    if e.arrival then e.arrival=math.max(0,e.arrival-dt) end
    e.elapsed, e.hurt = e.elapsed + dt, math.max(0, e.hurt - dt)
    local dx, dz, distance = M.direction(p.x - e.x, p.z - e.z)
    if e.phase == "wind" then
        e.timer = e.timer - dt
        if e.timer > 0 then return end
        local style = e.def.style
        local dot = e.tx * dx + e.tz * dz
        local reach = e.def.range + .35
        e.heal_x,e.heal_z=nil,nil
        if e.call_x then
            e.mark_x,e.mark_z=e.call_x,e.call_z
            if (p.x-e.call_x)^2+(p.z-e.call_z)^2<2.8^2 and world.visible(e.x,e.z,p.x,p.z) then M.hero_damage(p,e.def.hit,e,world) end
            e.call_x,e.call_z=nil,nil
            e.call_impact=true
        elseif e.ally then
            local ally=e.ally
            if ally.hp>0 and (e.x-ally.x)^2+(e.z-ally.z)^2<=10^2 and world.visible(e.x,e.z,ally.x,ally.z) then
                e.heal_x,e.heal_z=ally.x,ally.z
                ally.hp=math.min(ally.def.hp,ally.hp+math.max(6,ally.def.hp*.16))
            end
            e.ally=nil
        elseif style=="mortar" then
            if (p.x-(e.mark_x or e.x))^2+(p.z-(e.mark_z or e.z))^2<2.8^2 and world.visible(e.x,e.z,p.x,p.z) then
                M.hero_damage(p,e.def.hit,e,world)
            end
        elseif style=="lance" then
            local along=(p.x-e.x)*e.tx+(p.z-e.z)*e.tz
            local across=math.abs((p.x-e.x)*e.tz-(p.z-e.z)*e.tx)
            if along>=0 and along<=reach and across<=.88 and world.visible(e.x,e.z,p.x,p.z) then M.hero_damage(p,e.def.hit,e,world) end
            e.x,e.z=magic.enemy_move(p,e,world,e.tx*1.6,e.tz*1.6)
        elseif distance <= reach and (style == "pulse" or distance <= .7 or dot >= .70)
            and world.visible(e.x, e.z, p.x, p.z) then
            M.hero_damage(p,e.def.hit,e,world)
        end
        if style == "charge" then
            e.x, e.z = magic.enemy_move(p,e,world,e.tx*2,e.tz*2)
        end
        e.phase, e.timer = "recover", e.def.recover
        world.signal("enemy", e)
        e.call_impact=nil
    elseif e.phase == "recover" then
        e.timer = e.timer - dt
        if e.timer <= 0 then e.phase = "idle" end
    elseif (e.home_chunk or e.story) and (p.x-e.home_x)^2+(p.z-e.home_z)^2 > 32^2 then
        local hx,hz,d=M.direction(e.home_x-e.x,e.home_z-e.z)
        if d>.15 then
            local step=math.min(d,e.def.speed*dt)
            e.ax,e.az=hx,hz
            e.x,e.z=magic.enemy_move(p,e,world,hx*step,hz*step)
        end
    elseif distance < (e.patrol and 21 or 15) then
        e.ax, e.az = dx, dz
        local style=e.def.style
        if style=="mend" and not magic.silenced(p,e) then e.ally=wounded(e,world) end
        if e.ally then
            e.tx,e.tz=M.direction(e.ally.x-e.x,e.ally.z-e.z)
            e.phase,e.timer="wind",e.def.wind
        elseif style=="kite" and distance<4.2 and e.elapsed%(e.def.recover+1.6)>.8 then
            e.x,e.z=magic.enemy_move(p,e,world,-dx*e.def.speed*dt,-dz*e.def.speed*dt)
        elseif distance <= e.def.range and world.visible(e.x, e.z, p.x, p.z) then
            -- A pack trades places at the front rather than releasing every wind-up on one frame.
            if world.attack_slots and world.attack_slots<=0 and not e.boss then return end
            if world.attack_slots then world.attack_slots=world.attack_slots-1 end
            e.phase, e.timer, e.tx, e.tz = "wind", e.def.wind, dx, dz
            if style=="mortar" then e.mark_x,e.mark_z=p.x,p.z end
        else
            if style=="flank" and distance>2.7 and distance<10 then
                local side=e.id%2==0 and 1 or -1
                dx,dz=dx*.8+dz*.6*side,dz*.8-dx*.6*side
            end
            e.x, e.z = magic.enemy_move(p,e,world,dx*e.def.speed*dt,dz*e.def.speed*dt)
        end
    end
end

return M
