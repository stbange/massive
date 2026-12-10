local S=game.state
local combat=eng.mod.include("scripts/combat.lua")
local direction,legs,events,intercepts= -1,0,0,0
local quiet,worst,distance=0,0,0
local prev_x,prev_z,prev_time
local function walk(z)
    local ax,ay=combat.screen(0,z)
    eng.input.inject_axis("move_x",ax)
    eng.input.inject_axis("move_y",ay)
end
function playtest_frame(frame)
    local w,p=S.world,S.hero
    if frame==1 then
        p.x,p.z=0,-171
        walk(direction)
        return
    end
    if not prev_time then prev_x,prev_z,prev_time=p.x,p.z,p.elapsed end
    local d=math.sqrt((p.x-prev_x)^2+(p.z-prev_z)^2)
    if d>.001 then quiet=quiet+p.elapsed-prev_time;distance=distance+d end
    worst=math.max(worst,quiet)
    assert(quiet<=10,"More than ten walking seconds without a reachable threat")
    local contact=false
    for _,e in ipairs(w.enemies) do
        if legs==1 and not e.patrol then e.hp=0 end
        if e.hp>0 and (e.arrival or 0)<=0 and (p.x-e.x)^2+(p.z-e.z)^2<=9^2
                and w.in_sight(e.x,e.z) and w.visible(p.x,p.z,e.x,e.z) then
            contact=true
            if e.patrol then intercepts=intercepts+1 end
            -- Remove each encountered foe to measure the next actual gap.
            e.hp=0
        end
    end
    if contact then quiet=0;events=events+1 end
    if legs==0 and p.z<=-300 then legs=1;direction=1 end
    if legs==1 and p.z>=-171 then
        legs=2
        assert(eng.save.write("pace-report",string.format("PACE seed %.0f: %.1f m, %d contacts, longest gap %.2f s",game.seed,distance,events,worst)))
        S.playtest_done=true
    end
    prev_x,prev_z,prev_time=p.x,p.z,p.elapsed
    walk(direction)
    assert(frame<4800,"Pace route stalled")
end
function playtest_verify()
    assert(legs==2 and distance>=255 and events>=6 and intercepts>=3)
end
