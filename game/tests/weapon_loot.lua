local S=game.state
local combat=eng.mod.include("scripts/combat.lua")
local W=eng.mod.include("scripts/weapons.lua")
local spoils=eng.mod.include("scripts/spoils.lua")
local tick,finished=0,false
function playtest_frame(frame)
    local p,w=S.hero,S.world
    assert(frame<390,"Could not recover the farm coffer")
    if #p.arms.items==4 then
        local c=w.chunks["0_0"].chests[1]
        local dx,dz=combat.direction(c.x-p.x,c.z-p.z)
        local x,y=combat.screen(dx,dz)
        eng.input.inject_axis("move_x",x)
        eng.input.inject_axis("move_y",y)
        return
    end
    eng.input.inject_axis("move_x",0)
    eng.input.inject_axis("move_y",0)
    tick=tick+1
    assert(W.name(p.arms.items[5])=="The Last Furrow" and p.arms.items[5].rarity==6)
    eng.input.inject("armory",tick==1 or tick==8)
    eng.input.inject("arm_equip",tick==4)
    if tick==12 then
        local restored=spoils.bag(w.seed).arms
        assert(restored.equipped==5 and W.pack(restored.items[5])==W.pack(p.arms.items[5]))
        finished,S.playtest_done=true,true
    end
end
function playtest_verify() assert(finished) end
