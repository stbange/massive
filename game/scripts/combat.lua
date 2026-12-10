local M = {}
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

function M.hero(x, z, s)
    return {x=x, z=z, ax=0, az=-1, mx=0, mz=0, hp=M.max_life, focus=M.max_focus, sword=s.sword,
            spell=s.spell, wait=0, evade=0, dodge=0, invuln=0, hurt=0, elapsed=0, last_aim=false}
end

function M.enemy(id, def, x, z, boss)
    local radius = def.size and def.size * .26 or .45
    return {id=id, def=def, x=x, z=z, home_x=x, home_z=z, hp=def.hp, radius=radius,
            boss=boss, ax=0, az=1, tx=0, tz=1, phase="idle", timer=0, elapsed=0, hurt=0}
end

function M.hero_damage(p, damage)
    if p.evade > 0 or p.invuln > 0 then return false end
    p.hp = math.max(0, p.hp - damage)
    p.hurt, p.invuln = .24, .26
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
                e.hurt = .19
                if not guarding and e.phase == "wind" and not e.boss then
                    e.phase, e.timer = "recover", .28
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
    local speed = p.attack and 3.6 or 5.3
    if p.evade > 0 then dx, dz, speed = p.roll_x, p.roll_z, 14 end
    if dx ~= 0 or dz ~= 0 then p.x, p.z = world.move(p.x, p.z, dx * speed * dt, dz * speed * dt, .36) end
    if p.wait == 0 and p.evade == 0 and (input.cast or input.sword) then
        local kind = input.cast and "spell" or "sword"
        local move = M.technique(kind, p[kind])
        if p.focus >= move.cost then
            p.focus, p.wait, p.last_attack_time = p.focus - move.cost, move.total, move.total
            p.attack = {kind=kind, move=move, x=p.ax, z=p.az, timer=move.wind, tap=input.tap}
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
            attack.hits = M.hit_enemies(p, attack, world.enemies, world.visible)
            world.signal(attack.kind, p, attack)
        end
    end
end

function M.step_enemy(e, p, dt, world)
    if e.hp <= 0 then return end
    e.elapsed, e.hurt = e.elapsed + dt, math.max(0, e.hurt - dt)
    local dx, dz, distance = M.direction(p.x - e.x, p.z - e.z)
    if e.phase == "wind" then
        e.timer = e.timer - dt
        if e.timer > 0 then return end
        local style = e.def.style
        local dot = e.tx * dx + e.tz * dz
        local reach = e.def.range + .35
        if distance <= reach and (style == "pulse" or distance <= .7 or dot >= .70)
            and world.visible(e.x, e.z, p.x, p.z) then
            M.hero_damage(p, e.def.hit)
        end
        if style == "charge" then
            e.x, e.z = world.move(e.x, e.z, e.tx * 2.0, e.tz * 2.0, e.radius)
        end
        e.phase, e.timer = "recover", e.def.recover
        world.signal("enemy", e)
    elseif e.phase == "recover" then
        e.timer = e.timer - dt
        if e.timer <= 0 then e.phase = "idle" end
    elseif e.home_chunk and (p.x-e.home_x)^2+(p.z-e.home_z)^2 > 32^2 then
        local hx,hz,d=M.direction(e.home_x-e.x,e.home_z-e.z)
        if d>.15 then
            local step=math.min(d,e.def.speed*dt)
            e.ax,e.az=hx,hz
            e.x,e.z=world.move(e.x,e.z,hx*step,hz*step,e.radius)
        end
    elseif distance < 13 then
        e.ax, e.az = dx, dz
        if distance <= e.def.range and world.visible(e.x, e.z, p.x, p.z) then
            e.phase, e.timer, e.tx, e.tz = "wind", e.def.wind, dx, dz
        else
            e.x, e.z = world.move(e.x, e.z, dx * e.def.speed * dt, dz * e.def.speed * dt, e.radius)
        end
    end
end

return M
