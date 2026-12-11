local weapons=eng.mod.include("scripts/weapons.lua")
local combat=eng.mod.include("scripts/combat.lua")
local spoils=eng.mod.include("scripts/spoils.lua")
local M={}
local input=eng.input

function M.milestone(a,tier)
    tier=math.min(3,tier)
    if tier>a.tier then a.tier=tier;return true end
    return false
end

local function persist(w,p,a,coins)
    if not spoils.settle(w) then return false end
    local b=w.bag
    local next_bag={arms=a,grimoire=b.grimoire,coins=coins,blade=b.blade,ward=b.ward,sigil=b.sigil}
    if not spoils.save_bag(w,next_bag) then return false end
    w.bag,p.arms=next_bag,a
    return true
end

function M.command(w,p,cmd)
    local a=p.arms
    if cmd=="armory" then
        w.arm_open=not w.arm_open
        w.arm_index=w.last_weapon or a.equipped
        w.last_weapon,w.arm_confirm,w.arm_note=nil,false,nil
        p.order=nil
    elseif w.arm_open then
        local i=w.arm_index
        local item=a.items[i]
        if cmd=="arm_prev" or cmd=="arm_next" then
            w.arm_index=1+(i-1+(cmd=="arm_prev" and -1 or 1))%#a.items
        elseif cmd:match("^arm_f[1-4]$") then
            local family=tonumber(cmd:sub(-1))
            for j,owned in ipairs(a.items) do
                if weapons.catalog[owned.id].family==family then w.arm_index=j;break end
            end
        else
            local next_arms=weapons.copy(a)
            local coins=w.bag.coins
            if cmd=="arm_equip" and weapons.can_equip(a,item) and i~=a.equipped then
                next_arms.equipped,next_arms.chain=i,0
            elseif (cmd=="arm_str" or cmd=="arm_agi") and weapons.points(a)>0 then
                local stat=cmd=="arm_str" and "str" or "agi"
                next_arms[stat]=next_arms[stat]+1
            elseif cmd=="arm_salvage" and i>4 and i~=a.equipped then
                if not w.arm_confirm then w.arm_confirm=true;w.arm_dirty=true;return end
                table.remove(next_arms.items,i)
                if i<a.equipped then next_arms.equipped=a.equipped-1 end
                coins=math.min(999999999,coins+item.level*item.rarity*3)
            else return end
            if not persist(w,p,next_arms,coins) then
                w.arm_note="Could not save. Try again."
                w.arm_dirty=true
                return
            end
            w.arm_index=math.min(i,#next_arms.items)
        end
        w.arm_confirm,w.arm_note=false,nil
    end
    w.arm_dirty=true
end

local actions={"arm_prev","arm_next","arm_f1","arm_f2","arm_f3","arm_f4","arm_equip","arm_salvage","arm_str","arm_agi"}
function M.input(w,p,hit)
    if input.pressed("armory") then M.command(w,p,"armory");return true end
    if not w.arm_open then return false end
    if input.pressed("arm_close") then M.command(w,p,"armory");return true end
    for _,action in ipairs(actions) do
        if input.pressed(action) then M.command(w,p,action);return true end
    end
    if input.pressed("interact") then M.command(w,p,"arm_equip");return true end
    if input.pressed("point") then
        local x,y=input.pointer()
        if x then
            local width,height=eng.camera.size()
            local cmd=hit(width,height,x,y)
            if cmd then M.command(w,p,cmd) end
        end
    end
    return true
end

function M.card(w,p)
    local a=p.arms
    local i=w.arm_index or a.equipped
    local item=a.items[i]
    local d=weapons.catalog[item.id]
    local eligible=weapons.can_equip(a,item)
    local points=weapons.points(a)
    local shape=item.arc>0 and (item.arc.." degree sweep") or string.format("%.2f m lane",-2*item.arc/100)
    local speed=item.speed>0 and string.format("  /  %d m/s",item.speed) or ""
    local trait=({"Balanced","Higher accuracy","Armor penetration","Faster recovery","Pulls foes closer",
        "Heavy stagger","Extra damage below half Life"})[item.trait+1]
    local requirement=i==a.equipped and "Equipped" or (eligible and "Ready to equip" or ("Requires rank "..item.need))
    local rank=weapons.rank(a,d.family)
    local flags=(eligible and i~=a.equipped and 1 or 0)+(i>4 and i~=a.equipped and 2 or 0)+(points>0 and 4 or 0)+(w.arm_confirm and 8 or 0)
    local force=weapons.force(a,item)*3^combat.rank(p.sword)*(1+.09*(p.blade or 0))
    local lines={
        weapons.name(item),weapons.rarity[item.rarity].." / "..weapons.quality[item.quality].." / Level "..item.level,
        item.low.."-"..item.high.." "..weapons.types[item.kind].." base damage",
        string.format("%.2f m reach  /  %s%s",item.reach/100,shape,speed),
        string.format("%.2f s wind-up  /  %.2f s recovery",item.wind/1000,(item.cycle-item.wind)/1000),
        string.format("%d%% penetration  /  %d ms stagger",item.pen,item.stagger),
        weapons.families[d.family].."  "..rank.."/10  /  "..requirement,
        string.format("Strength %d  /  Agility %d  /  %d unspent",a.str,a.agi,points),
        item.rarity==6 and weapons.signatures[d.family] or trait,
        w.arm_note or string.format("Weapon %d of %d",i,#a.items),
        string.format("%d%% Strength for accuracy, %d%% for damage",item.handling,item.force),
        weapons.catalog[a.items[a.equipped].id].name,
        string.format("%d-%d trained damage  /  %.0f%% full hit vs raider",
            math.floor(item.low*force+.5),math.floor(item.high*force+.5),weapons.chance(a,item,11)),
    }
    return {lines=lines,flags=flags,id=item.id,rarity=item.rarity}
end
return M
