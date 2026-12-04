local S = game.state
local combat = eng.mod.include("scripts/combat.lua")
local definitions = eng.mod.include("scripts/content.lua")
local landscape = eng.mod.include("scripts/landscape.lua")
local view = eng.mod.include("scripts/presentation.lua")

function playtest_frame(frame)
    local w,p = S.world,S.hero
    if frame == 1 then
        w.enemies = {}
        for i = 1,64 do
            local angle = i*math.pi/16
            local radius = i>32 and 9 or 6.8
            local e = combat.enemy(i,definitions.enemies.raider,p.x+math.cos(angle)*radius,p.z+math.sin(angle)*radius,false)
            e.room, w.enemies[i] = 1,e
        end
        local giant = combat.enemy(65,definitions.enemies.minotaur,p.x+4,p.z-4,true)
        giant.room, w.enemies[65] = 1,giant
        view.attach(w,giant,landscape)
        w.alive = #w.enemies
        p.spell = 65
    end
    p.hp = 100
    p.ax,p.az=0,-1
    eng.input.inject("cast",frame>30 and frame<38)
    if frame==80 then S.playtest_done=true end
end

function playtest_verify()
    assert(#S.world.enemies==65 and S.world.enemies[65].root)
    assert(S.hero.spell > 65 and #S.world.fires>=2)
end
