-- Exercise every prepared chapter in the native sandbox against an active encounter.
local S=game.state
local books=eng.mod.include("scripts/grimoires.lua")
local combat=eng.mod.include("scripts/combat.lua")
local finished=false

function playtest_frame(frame)
    if frame<24 then return end
    local p,w=S.hero,S.world
    local step=frame-24
    local id,tick=1+math.floor(step/75),step%75
    if step==0 then
        local g=books.new(0,true)
        p.grimoire,w.bag.grimoire=g,g
    end
    if id>100 then
        assert(p.spell>28 and #p.arcane.history==3)
        finished,S.playtest_done=true,true
        return
    end
    if tick==0 then
        local e=w.quest[1]
        e.x,e.z,e.hp,e.phase,e.timer=p.x+1.6,p.z,100000,"wind",2
        w.enemies={e}
        p.grimoire.equipped,p.grimoire.forms[id]=id,1+id%2
        p.wait,p.evade,p.focus,p.hp=0,0,68,80
        local x,y=combat.screen(1,0)
        eng.input.inject_axis("aim_x",x)
        eng.input.inject_axis("aim_y",y)
    end
    eng.input.inject("cast",tick==2)
    if tick==7 then assert(p.attack and p.attack.move.spell_id==id and p.focus<68,"Could not cast "..books.entry(id)[1]) end
    if tick==40 and id<100 then
        local history=p.arcane.history
        assert(history[#history].move.spell_id==id,"Unresolved chapter "..id)
    end
end
function playtest_verify() assert(finished) end
