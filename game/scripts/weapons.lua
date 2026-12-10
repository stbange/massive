local M={}
M.catalog=eng.mod.include("scripts/weapon_catalog.lua")
M.families={"Blades","Axes and bludgeons","Polearms","Ranged"}
M.rarity={"Common","Uncommon","Rare","Epic","Legendary","Mythic"}
M.quality={"Worn","Sound","Fine","Masterwork"}
M.traits={"Balanced","Keen","Sundering","Quick","Hooked","Concussive","Barbed"}
M.types={"Cutting","Piercing","Crushing"}
M.signatures={"Every third full strike echoes around you.","Every third full strike staggers the pack.",
    "Every third full strike tears a furrow through the line.","Every third full shot pierces the line behind its target."}
M.limit=96
local floor,min,max=math.floor,math.min,math.max
local quality_factor={.90,1,1.06,1.12}
local power={{1,1},{1.15,1.30},{1.45,1.75},{1.90,2.50},{2.80,3.60},{4.50,6}}
local training={0,1200,3200,5800,9200,14000,20000,27500,36800,48000,62000}
local function round(n) return floor(n+.5) end

function M.rarity_at(n,boss)
    local cutoffs=boss and {0,0,7200,9500,9980} or {6000,8800,9800,9980,9999}
    for i,cutoff in ipairs(cutoffs) do if n<cutoff then return i end end
    return 6
end

-- Seed each source once. Its private stream cannot be advanced by other loot or by combat.
function M.random(seed)
    local state=seed%2147483646+1
    return function(n)
        state=state*48271%2147483647
        return floor((state-1)/2147483646*n)
    end
end

function M.make(id,rarity,quality,level,rand,starter)
    local d=M.catalog[id]
    local trait=0
    if rarity>=2 then
        local native=d.kind==3 and 5 or (d.kind==2 and 6 or 2)
        if id==39 or id==26 or id==45 then native=4 end
        local pool={1,2,3,native}
        trait=pool[1+rand(#pool)]
    end
    local strength=power[rarity]
    local budget=strength[1]+(strength[2]-strength[1])*rand(101)/100
    local tempo=starter and 1 or (.97+rand(7)/100)
    if trait==3 then tempo=tempo*.89 end
    local cycle=round(d.cycle*tempo)
    local damage=d.base*(1+.14*(level-1))*quality_factor[quality]*budget*cycle/d.cycle
    return {id=id,rarity=rarity,quality=quality,level=level,trait=trait,
        low=max(1,round(damage*.86)),high=max(2,round(damage*1.14)),reach=d.reach,
        wind=round(d.wind*tempo),cycle=cycle,arc=d.arc,handling=d.handling,force=d.force,
        stagger=d.stagger+(trait==5 and 130 or 0),pen=d.pen+(trait==2 and 14 or 0),
        speed=d.speed,accuracy=(starter and 0 or rand(7)-3)+(trait==1 and 6 or 0),kind=d.kind,need=d.need}
end

function M.drop(seed,source,ordinal,grade,level)
    local rand=M.random(eng.gen.seed_derive(seed,"weapon-v1/"..source,ordinal))
    if grade==1 and rand(12)~=0 then return end
    local function draw()
        local rarity=M.rarity_at(rand(10000),grade==3)
        local q=rand(100)
        return M.make(1+rand(#M.catalog),rarity,q<20 and 1 or (q<70 and 2 or (q<94 and 3 or 4)),level,rand)
    end
    local best=draw()
    if grade==2 then
        local other=draw()
        if other.rarity>best.rarity or (other.rarity==best.rarity and other.quality>best.quality) then best=other end
    end
    return best
end

function M.name(item)
    if item.rarity==6 then
        if item.id==34 then return "The Last Furrow" end
        return ({"Vigil of the ","Death Knell / ","Grave Tithe / ","Pale Star / "})[M.catalog[item.id].family]..M.catalog[item.id].name
    end
    return (item.trait>0 and M.traits[item.trait+1].." " or "")..M.catalog[item.id].name
end

-- Mechanical rolls are saved as integers, independent of future balance table edits.
local fields={
    {"id",1,64},{"rarity",1,6},{"quality",1,4},{"level",1,99},{"trait",0,6},{"low",1,99999},{"high",1,99999},
    {"reach",1,4000},{"wind",1,3000},{"cycle",1,5000},{"arc",-250,240},{"handling",0,100},{"force",0,100},
    {"stagger",0,2000},{"pen",0,100},{"speed",0,100},{"accuracy",-30,30},{"kind",1,3},{"need",0,10}}
function M.pack(item)
    local out={}
    for i,f in ipairs(fields) do out[i]=tostring(item[f[1]]) end
    return table.concat(out,".")
end
function M.unpack(raw)
    if type(raw)~="string" or #raw>145 or not raw:match("^%-?%d+[%.%d%-]*$") then return end
    local item,i={},0
    for part in (raw.."."):gmatch("(.-)%.") do
        i=i+1
        local f,n=fields[i],tonumber(part)
        if not f or not n or n~=floor(n) or n<f[2] or n>f[3] then return end
        item[f[1]]=n
    end
    if i==#fields and item.high>=item.low and item.wind<item.cycle and item.arc~=0 then return item end
end

function M.rank(a,family)
    for i=#training,2,-1 do if a.xp[family]>=training[i] then return i-1 end end
    return 0
end
function M.can_equip(a,item) return M.rank(a,M.catalog[item.id].family)>=item.need end
function M.new(old_sword)
    local old=min(training[#training],(old_sword or 0)*430)
    local a={xp={old,0,0,0},str=10,agi=10,tier=0,chain=0,equipped=3,items={}}
    for _,id in ipairs({1,17,34,49}) do a.items[#a.items+1]=M.make(id,1,2,1,M.random(id),true) end
    if old>0 then
        local sword=M.rank(a,1)>=2 and 9 or 5
        a.items[5]=M.make(sword,1,2,1,M.random(sword),true)
        a.equipped=5
    end
    return a
end
function M.points(a) return a.tier*2-(a.str-10)-(a.agi-10) end
function M.encode(a)
    local head={a.equipped,a.str,a.agi,a.tier,a.chain,unpack(a.xp)}
    local out={"A1",table.concat(head,",")}
    for _,item in ipairs(a.items) do out[#out+1]=M.pack(item) end
    return table.concat(out,"/")
end
function M.decode(raw)
    if type(raw)~="string" or #raw>16000 then return end
    local header,items=raw:match("^A1/([%d,]+)/(.+)$")
    if not header then return end
    local n={}
    for v in (header..","):gmatch("(.-),") do
        if not v:match("^%d+$") then return end
        n[#n+1]=tonumber(v)
    end
    if #n~=9 or n[4]>3 or n[5]>2 then return end
    local a={equipped=n[1],str=n[2],agi=n[3],tier=n[4],chain=n[5],xp={n[6],n[7],n[8],n[9]},items={}}
    if a.str<10 or a.agi<10 or M.points(a)<0 then return end
    for _,v in ipairs(a.xp) do if v>training[#training] then return end end
    for raw_item in (items.."/"):gmatch("(.-)/") do
        local item=M.unpack(raw_item)
        if not item or #a.items>=M.limit then return end
        a.items[#a.items+1]=item
    end
    if #a.items>=4 and a.items[a.equipped] and M.can_equip(a,a.items[a.equipped]) then return a end
end
function M.copy(a)
    local result={}
    for k,v in pairs(a) do result[k]=v end
    result.items={unpack(a.items)}
    result.xp={unpack(a.xp)}
    return result
end
function M.train(a,item)
    local f=M.catalog[item.id].family
    a.xp[f]=min(training[#training],a.xp[f]+item.cycle)
end
function M.chance(a,item,evasion)
    local h=(a.str*item.handling+a.agi*(100-item.handling))/100
    return max(55,min(98,82+h+2*M.rank(a,M.catalog[item.id].family)+item.accuracy-evasion))
end
function M.force(a,item)
    local f=(a.str*item.force+a.agi*(100-item.force))/100
    return 1+.02*(f-10)+.03*M.rank(a,M.catalog[item.id].family)
end
return M
