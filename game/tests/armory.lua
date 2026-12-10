local S=game.state
local combat=eng.mod.include("scripts/combat.lua")
local spoils=eng.mod.include("scripts/spoils.lua")
local ids={1,17,34,49}
local projectile_seen,finished=false,false

function playtest_frame(frame)
    local p,w=S.hero,S.world
    if frame<30 then return end
    local family=math.floor((frame-30)/90)+1
    if family>4 then
        local saved=spoils.bag(w.seed).arms
        assert(saved.items[saved.equipped].id==49 and projectile_seen)
        for i=1,4 do assert(saved.xp[i]>0) end
        finished,S.playtest_done=true,true
        return
    end
    local tick=(frame-30)%90
    eng.input.inject("armory",tick==0 or tick==8)
    eng.input.inject("arm_f"..family,tick==3)
    eng.input.inject("arm_equip",tick==5)
    eng.input.inject("fire",tick==14)
    if tick==1 then assert(w.arm_open) end
    if tick==7 then assert(p.arms.items[p.arms.equipped].id==ids[family]) end
    if tick==10 then
        assert(not w.arm_open)
        local e=w.quest[1]
        e.x,e.z,e.hp,e.phase,e.timer=p.x+1.6,p.z,1000,"recover",120
        w.enemies={e}
        local x,y=combat.screen(1,0)
        eng.input.inject_axis("aim_x",x)
        eng.input.inject_axis("aim_y",y)
    end
    if p.shots and #p.shots>0 then projectile_seen=true end
    if tick==80 then assert(p.arms.xp[family]>0 and w.quest[1].hp<1000,"Equipped weapon hit through normal input") end
end
function playtest_verify() assert(finished) end
