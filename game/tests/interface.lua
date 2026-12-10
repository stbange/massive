local S=game.state
local stage,frames=0,0
local start_x,bridge

function playtest_frame(frame)
    local p,w=S.hero,S.world
    if stage==0 then
        -- Start opposite the bridge. A direct line to the destination crosses water.
        bridge=w.map.crossing
        start_x=-bridge
        p.x,p.z=start_x,2
        for _,e in ipairs(w.enemies) do e.hp=0 end
        p.order={x=start_x,z=-11}
        stage=1
    elseif stage==1 then
        if p.z< -1.7 and p.z> -8.3 then assert(math.abs(p.x-bridge)<2.9,'Walked across the broken riverbank') end
        if not p.order then
            assert(math.abs(p.x-start_x)<.5 and p.z< -10.6,'Mouse order reached the far bank through the ford')
            eng.input.inject('map',true);stage=2
        end
    elseif stage==2 then
        eng.input.inject('map',false)
        assert(w.map_open,'Area map opens during play')
        p.order={x=p.x+4,z=p.z};eng.input.inject('jump',true);stage=3
    else
        eng.input.inject('jump',false)
        assert(not p.order and p.dodge>0,'A dodge cancels the destination')
        frames=frame
        S.playtest_done=true
    end
    assert(frame<1800,'The hero could not find the ford')
end

function playtest_verify() assert(stage==3 and frames>0) end
