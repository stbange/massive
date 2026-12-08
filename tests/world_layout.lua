-- Verify reachability on the generated tiles independently of the carving algorithm.
return function(chunks)
    local n=chunks.tiles
    local function verify(plan)
        local g=plan.gates
        for i=1,n do
            assert((plan.rows[1]:sub(i,i)==".")==(math.abs(i-g.north)<=1))
            assert((plan.rows[n]:sub(i,i)==".")==(math.abs(i-g.south)<=1))
            assert((plan.rows[i]:sub(1,1)==".")==(math.abs(i-g.west)<=1))
            assert((plan.rows[i]:sub(n,n)==".")==(math.abs(i-g.east)<=1))
        end
        local queue,seen={{g.north,1}},{}
        local head=1
        seen[g.north]=true
        while head<=#queue do
            local x,z=unpack(queue[head])
            head=head+1
            for _,dir in ipairs({{-1,0},{1,0},{0,-1},{0,1}}) do
                local u,v=x+dir[1],z+dir[2]
                local key=(v-1)*n+u
                if u>=1 and u<=n and plan.rows[v] and plan.rows[v]:sub(u,u)=="." and not seen[key] then
                    seen[key]=true
                    queue[#queue+1]={u,v}
                end
            end
        end
        local _,walkable=table.concat(plan.rows):gsub("%.","")
        assert(#queue==walkable,"Every carved tile connects to every entrance")
    end
    assert(chunks.key(-0,0)==chunks.key(0,-0))
    assert(chunks.index(-chunks.size*.5)==0 and chunks.index(-chunks.size*.5-.01)==-1)
    local layouts={}
    for seed=1,36 do
        local x,z=seed%9-4,9-seed
        local plan=chunks.layout(seed,x,z)
        verify(plan)
        assert(plan.gates.east==chunks.gates(seed,x+1,z).west)
        assert(plan.gates.south==chunks.gates(seed,x,z+1).north)
        local signature=table.concat(plan.rows)
        assert(not layouts[signature])
        layouts[signature]=true
        assert(signature==table.concat(chunks.layout(seed,x,z).rows))
    end
    verify(chunks.layout(42,0,-1))
    verify(chunks.layout(99,-10000003,10000001))
end
