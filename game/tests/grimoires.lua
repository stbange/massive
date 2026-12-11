-- Cast through the input bindings, learn a chapter, prepare it and recover a second book.
local S=game.state
local combat=eng.mod.include("scripts/combat.lua")
local books=eng.mod.include("scripts/grimoires.lua")
local spoils=eng.mod.include("scripts/spoils.lua")
local finished=false

function playtest_frame(frame)
    local p,w=S.hero,S.world
    if frame<25 then return end
    local e=w.quest[1]
    if frame==25 then
        assert(books.level(p.grimoire,1)==1 and not books.learned(p.grimoire,2))
        e.x,e.z,e.hp,e.phase,e.timer=p.x+1.6,p.z,10000,"recover",120
        w.enemies={e}
        local x,y=combat.screen(1,0)
        eng.input.inject_axis("aim_x",x)
        eng.input.inject_axis("aim_y",y)
    end
    eng.input.inject("cast",frame==35 or frame==125 or frame==250)
    eng.input.inject("grimoire",frame==210 or frame==225)
    eng.input.inject("arm_next",frame==215)
    eng.input.inject("interact",frame==220)
    if frame==195 then
        assert(e.hp<10000 and books.level(p.grimoire,1)==2)
        assert(books.mastery(p.grimoire,1)==2 and p.grimoire.practice[2]==0)
    end
    if frame==224 then assert(w.book_open and p.grimoire.equipped==2) end
    if frame==245 then e.phase,e.timer="wind",7 end
    if frame==278 then
        assert(e.phase=="recover" and p.grimoire.practice[2]==1,"Passing Bell interrupted and earned practice")
        local saved=spoils.bag(w.seed).grimoire
        assert(saved.equipped==2 and saved.practice[1]==2 and saved.practice[2]==1)
        local ch=w.chunks["0_0"]
        local chest=ch.chests[1]
        p.x,p.z=ch.cx*144+chest.x,ch.cz*144+chest.z
    end
    if frame==390 then
        local saved=spoils.bag(w.seed)
        local count=0
        for _,value in ipairs(saved.grimoire.schools) do if value>=0 then count=count+1 end end
        assert(count==2 and saved.coins>0 and saved.grimoire.equipped==2,"The coffer saved the new grimoire and its other contents")
        finished,S.playtest_done=true,true
    end
end
function playtest_verify() assert(finished) end
