local M={}
local books=eng.mod.include("scripts/grimoires.lua")
local weapons=eng.mod.include("scripts/weapons.lua")
local chunks=eng.mod.include("scripts/chunks.lua")
local floor,min,max=math.floor,math.min,math.max
local function slot(seed,key) return "spoils-"..seed.."-"..key end

local function unpack_piles(raw)
    local serial,items=0,{}
    if type(raw)~="string" or #raw>4194304 or not raw:match("^L[12]:%d+;") then return {serial=0,items={}} end
    serial=min(2^48,tonumber(raw:match("^L[12]:(%d+);")))
    for id,data in raw:gmatch(";([qrpc]%d+)=([^;]+)") do
        local kind,n=id:sub(1,1),tonumber(id:sub(2))
        local limit=kind=="c" and 3 or (kind=="p" and serial or 48)
        if n>=1 and n<=limit then
            if data=="x" then items[id]=true
            else
                local stats,weapon=data:match("^([^~]+)~(.+)$")
                local x,z,roll,grade,count=(stats or data):match("^(%-?%d+),(%-?%d+),(%d+),([123]),(%d+)$")
                if count and math.abs(tonumber(x))<=32768 and math.abs(tonumber(z))<=32768 and tonumber(roll)<10000
                        and tonumber(count)>=1 and tonumber(count)<=999 then
                    items[id]={x=tonumber(x)/4,z=tonumber(z)/4,roll=tonumber(roll),grade=tonumber(grade),count=tonumber(count),weapon=weapons.unpack(weapon),legacy=not stats}
                end
            end
        end
    end
    return {serial=serial,items=items}
end

local function encode(book)
    local out={"L2:"..book.serial}
    for id,item in pairs(book.items) do
        local data="x"
        if item~=true then
            data=string.format("%.0f,%.0f,%d,%d,%d",item.x*4,item.z*4,item.roll,item.grade,item.count)
            if not item.legacy then data=data.."~"..(item.weapon and weapons.pack(item.weapon) or "-") end
        end
        out[#out+1]=id.."="..data
    end
    return table.concat(out,";")..";"
end

local function write_book(w,key,book)
    local name=slot(w.seed,key)
    w.pending[name]=encode(book)
    if not eng.save.write(name,w.pending[name]) then return false end
    w.pending[name]=nil
    return true
end

function M.load_chunk(w,ch,plan,map)
    local name=slot(w.seed,ch.key)
    ch.book=unpack_piles(w.pending[name] or eng.save.read(name))
    for id,it in pairs(ch.book.items) do
        if it~=true and it.legacy then
            it.weapon=weapons.drop(w.seed,ch.key.."/"..id,1,it.grade,ch.region)
            it.legacy=nil
        end
    end
    ch.chests={}
    if plan then
        for _,i in ipairs({2,5,9}) do
            local room=plan.rooms[i]
            ch.chests[#ch.chests+1]={x=chunks.meters(room.x)+3,z=chunks.meters(room.z)-2}
        end
    else
        local start=map.start
        ch.chests={{x=start[1]+3.2,z=start[2]+2},{x=map.rooms[2].x-2,z=map.rooms[2].z},{x=map.exits[1][1]+2,z=map.exits[1][2]+1}}
    end
end

function M.bag(seed,old_sword,old_spell,library)
    local raw=eng.save.read("purse-"..seed) or ""
    local header,arms,magic=raw:match("^([^|]+)|([^|]+)|(.+)$")
    if not header then header,arms=raw:match("^([^|]+)|(.+)$") end
    local coin,blade,ward,sigil,key,id=(header or raw):match("^B[123]:(%d+):(%d+):(%d+):(%d+):([%d_%-]*):([qrpc]?%d*)$")
    return {coins=min(999999999,tonumber(coin) or 0),blade=min(9,tonumber(blade) or 0),ward=min(9,tonumber(ward) or 0),
            sigil=min(9,tonumber(sigil) or 0),key=key~="" and key or nil,id=id,grimoire=books.decode(magic) or books.new(old_spell,library),arms=weapons.decode(arms) or weapons.new(old_sword)}
end

function M.save_bag(w,b)
    return eng.save.write("purse-"..w.seed,string.format("B3:%d:%d:%d:%d:%s:%s|%s|%s",b.coins,b.blade,b.ward,b.sigil,b.key or "",b.id or "",weapons.encode(b.arms),books.encode(b.grimoire)))
end

-- The purse contains the last paid source. Finish its receipt before paying another pile,
-- even when a crash or a failed write leaves that source in an unloaded chunk.
function M.settle(w)
    local bag=w.bag
    if not bag.key then return true end
    local ch=w.chunks[bag.key]
    local key=slot(w.seed,bag.key)
    local book=ch and ch.book or unpack_piles(w.pending[key] or eng.save.read(key))
    if bag.id:sub(1,1)=="p" then book.items[bag.id]=nil else book.items[bag.id]=true end
    if not write_book(w,bag.key,book) then return false end
    bag.key,bag.id=nil,nil
    return true
end

local function drop(w,ch,id,x,z,grade,weapon)
    if ch.book.items[id] then return end
    ch.book.items[id]={x=x-ch.cx*chunks.size,z=z-ch.cz*chunks.size,grade=grade,count=1,weapon=weapon,
        roll=eng.gen.seed_derive(w.seed,"spoils"..ch.key..id,ch.region)%10000}
    return write_book(w,ch.key,ch.book)
end

function M.fallen(w,e)
    local ch=e.home_chunk or w.chunks[chunks.key(0,w.map.cz)]
    if not ch or not ch.book then return end
    local id=(e.home_chunk and "r" or "q")..e.id
    local grade=e.boss and 3 or (e.def.voxel and 2 or 1)
    if e.patrol then
        ch=w.chunks[chunks.key(chunks.index(e.x),chunks.index(e.z))] or ch
        ch.book.serial=ch.book.serial+1
        id="p"..ch.book.serial
    end
    local weapon=weapons.drop(w.seed,ch.key.."/"..id,1,grade,ch.region)
    if e.patrol then
        local loose,nearest,dist=0,nil,math.huge
        for k,it in pairs(ch.book.items) do
            if k:sub(1,1)=="p" and it~=true then
                loose=loose+1
                local d=(it.x+ch.cx*chunks.size-e.x)^2+(it.z+ch.cz*chunks.size-e.z)^2
                if d<dist and (not weapon or not it.weapon) then nearest,dist=it,d end
            end
        end
        if loose>=12 and nearest then
            nearest.count=min(999,nearest.count+1)
            nearest.weapon=nearest.weapon or weapon
            return write_book(w,ch.key,ch.book)
        end
    end
    return drop(w,ch,id,e.x,e.z,grade,weapon)
end

local gear={"blade","ward","sigil"}
local names={blade="Iron edge",ward="Grave ward",sigil="Ember seal"}
function M.reward(item,region)
    local n=item.roll
    local reward={coins=(2+n%6+region)*(item.grade==1 and 1 or item.grade*2)*item.count}
    reward.life=(n%2==0 or item.grade>1) and 8+region*3 or 0
    reward.focus=(n%2==1 or item.grade>1) and 6+region*2 or 0
    if item.grade>1 or n%5==0 then
        reward.gear=gear[1+floor(n/7)%3]
        reward.rank=min(9,region+item.grade-1+floor(n/31)%3)
    end
    return reward
end

local function collect(w,p,ch,id,it)
    if not M.settle(w) or ch.book.items[id]~=it then return end
    local b,r=w.bag,M.reward(it,ch.region)
    local arms=b.arms
    if it.weapon then
        if #arms.items>=weapons.limit then
            w.pickup_note,w.pickup_time="Armory full. Salvage a weapon to collect this pile.",2.7
            return false
        end
        arms=weapons.copy(arms)
        arms.items[#arms.items+1]=it.weapon
    end
    local g,found=b.grimoire,nil
    if it.grade>=2 then g,found=books.discover(g,eng.gen.seed_derive(w.seed,"grimoire/"..ch.key.."/"..id,1)%9) end
    local next_bag={arms=arms,grimoire=g,coins=min(999999999,b.coins+r.coins),blade=b.blade,ward=b.ward,sigil=b.sigil,key=ch.key,id=id}
    local note="+"..r.coins.." crowns"
    if r.gear and r.rank>b[r.gear] then
        next_bag[r.gear]=r.rank
        note=note.."  /  "..names[r.gear].." +"..r.rank
    end
    if not M.save_bag(w,next_bag) then w.loot_error=true;return end
    w.bag,p.arms,p.grimoire=next_bag,arms,g
    if found then w.book_dirty=true;w.new_school=found end
    if it.weapon then w.last_weapon=#arms.items;w.arm_dirty=true end
    p.blade,p.ward,p.sigil=next_bag.blade,next_bag.ward,next_bag.sigil
    p.hp,p.focus=min(100,p.hp+r.life),min(68,p.focus+r.focus)
    if r.life>0 then note=note.."  /  Life +"..r.life end
    if r.focus>0 then note=note.."  /  Focus +"..r.focus end
    if it.weapon then note=weapons.rarity[it.weapon.rarity].." "..weapons.name(it.weapon).."  /  "..note end
    if found then note="Found "..books.schools[found].book.."  /  "..note end
    w.pickup_note,w.pickup_time=note,found and 4 or 2.7
    eng.audio.play(w.assets.audio.loot,p.x-w.base_x,.3,p.z-w.base_z,0)
    if not M.settle(w) then w.loot_error=true end
    return true
end

function M.restock(w,p)
    if not w.at_coffer or w.bag.coins<12 or (p.hp>=100 and p.focus>=68) then return end
    if not M.settle(w) then w.loot_error=true;return end
    local b=w.bag
    local after={arms=w.bag.arms,grimoire=b.grimoire,coins=b.coins-12,blade=b.blade,ward=b.ward,sigil=b.sigil}
    if not M.save_bag(w,after) then w.loot_error=true;return end
    w.bag,p.hp,p.focus=after,100,68
    w.pickup_note,w.pickup_time="Supplies restored Life and Focus.  -12 crowns",2.7
    return true
end

function M.step(w,p,dt)
    w.pickup_time=max(0,(w.pickup_time or 0)-dt)
    w.loot_wait=(w.loot_wait or 0)-dt
    if w.loot_wait>0 then return end
    w.loot_wait=.16
    if not M.settle(w) then w.loot_error=true;return end
    w.at_coffer=false
    for _,ch in pairs(w.chunks) do
        local x,z=p.x-ch.cx*chunks.size,p.z-ch.cz*chunks.size
        if math.abs(x)<128 and math.abs(z)<128 then
            for i,chest in ipairs(ch.chests) do
                local id="c"..i
                local near=(x-chest.x)^2+(z-chest.z)^2<2.8^2 and w.visible(p.x,p.z,ch.cx*chunks.size+chest.x,ch.cz*chunks.size+chest.z)
                if near and ch.book.items[id]==true then w.at_coffer=true end
                if near and not ch.book.items[id] then
                    if not drop(w,ch,id,ch.cx*chunks.size+chest.x,ch.cz*chunks.size+chest.z,2,weapons.drop(w.seed,ch.key.."/"..id,1,2,ch.region)) then w.loot_error=true end
                    chest.opening=.38
                end
                if chest.opening then chest.opening=chest.opening-.16;if chest.opening<=0 then chest.opening=nil end end
            end
            for id,it in pairs(ch.book.items) do
                if it~=true and (x-it.x)^2+(z-it.z)^2<3.2^2 and not (id:sub(1,1)=="c" and ch.chests[tonumber(id:sub(2))].opening)
                        and w.visible(p.x,p.z,ch.cx*chunks.size+it.x,ch.cz*chunks.size+it.z) then
                    if collect(w,p,ch,id,it)~=false then return end
                end
            end
        end
    end
end

function M.draw(w,p)
    local function icon(ch,x,z,index,height,y)
        eng.render.draw_sprite(x+ch.cx*chunks.size-w.base_x,y,z+ch.cz*chunks.size-w.base_z,height,height,w.assets.tex.spoils,
            1,1,1,0,false,{index/8,0,(index+1)/8,1})
    end
    for _,ch in pairs(w.chunks) do
        local lx,lz=p.x-ch.cx*chunks.size,p.z-ch.cz*chunks.size
        if math.abs(lx)<144 and math.abs(lz)<144 then
            for i,c in ipairs(ch.chests) do
                if w.in_sight(c.x+ch.cx*chunks.size,c.z+ch.cz*chunks.size) then
                    icon(ch,c.x,c.z,ch.book.items["c"..i] and 1 or 0,2.3,.04)
                end
            end
            for id,it in pairs(ch.book.items) do
                if it~=true and w.in_sight(it.x+ch.cx*chunks.size,it.z+ch.cz*chunks.size) then
                    local r=M.reward(it,ch.region)
                    local bob=.28+.13*math.sin(p.elapsed*3+it.roll)
                    icon(ch,it.x-.45,it.z,2,1.3,bob)
                    icon(ch,it.x+.45,it.z,r.life>0 and 3 or 4,1.15,bob+.12)
                    if it.weapon then
                        local cell=it.weapon.id-1
                        local u,v=cell%16/16,math.floor(cell/16)/4
                        eng.render.draw_sprite(it.x+ch.cx*chunks.size-w.base_x,bob+.5,it.z+ch.cz*chunks.size-w.base_z,
                            2.2,2.2,w.assets.tex.weapons,1,1,1,0,false,{u,v,u+1/16,v+.25})
                    end
                    if r.gear then icon(ch,it.x,it.z-.48,r.gear=="blade" and 5 or (r.gear=="ward" and 6 or 7),1.6,bob+.35) end
                end
            end
        end
    end
end
return M
