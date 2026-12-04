local S = game.state
local combat = eng.mod.include("scripts/combat.lua")

function playtest_frame(frame)
    local p, w = S.hero, S.world
    local e = w.enemies[2].hp > 0 and w.enemies[2] or w.enemies[1]
    local dx,dz = e.x-p.x,e.z-p.z
    local d = math.sqrt(dx*dx+dz*dz)
    if d > .1 then
        local ax,ay = combat.screen(dx/d,dz/d)
        eng.input.inject_axis("aim_x",ax)
        eng.input.inject_axis("aim_y",ay)
        eng.input.inject_axis("move_x",d > 2.55 and ax or 0)
        eng.input.inject_axis("move_y",d > 2.55 and ay or 0)
    end
    eng.input.inject("cast",p.sword > 0)
    eng.input.inject("fire",p.sword == 0)
    eng.input.inject("jump",frame == 8)
    if S.wave > 1 then S.playtest_done = true end
end

function playtest_verify()
    assert(S.journey.seed == game.seed, "Uses the supplied campaign seed")
    assert(S.wave >= 2 and S.hero.hp > 0, "Defeat the first raiders by normal input")
    assert(S.hero.sword > 0 and S.hero.spell > 0, "Earn practice from both attacks")
    assert(eng.save.read("massive-a"), "Created an opening checkpoint")
end
