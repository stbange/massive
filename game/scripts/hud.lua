local books=eng.mod.include("scripts/grimoires.lua")
local M={}
local advance=eng.mod.include('scripts/hud_metrics.lua')
local chunks=eng.mod.include('scripts/chunks.lua')
local sight=eng.mod.include("scripts/sight.lua")
local white,ink,muted,gold,ivory=0xffffffff,0x141211ec,0xc0ad93ff,0xd7b37aff,0xf5ebd7ff
local roman={'I','II','III','IV'}
local weapons=eng.mod.include('scripts/weapons.lua')
local skills={'Weapon','Spell','Dodge','Use'}
local binds={'LMB','RMB / Q','SPACE','E'}
local pad={'WEST','RB','SOUTH','EAST'}
local batch,n={},0

local function tile(x,y,w,h,sx,sy,sw,sh,color)
    if w<=0 or h<=0 or sw<=0 or sh<=0 then return end
    n=n+1
    local q=batch[n] or {}
    q[1],q[2],q[3],q[4]=x,y,w,h
    q[5],q[6],q[7],q[8],q[9]=sx,sy,sw,sh,color or white
    batch[n]=q
end

local function rect(x,y,w,h,color)
    tile(x,y,w,h,1016,4,1,1,color)
end

local function measure(s,size,face)
    local a=advance[face]
    local width=0
    for i=1,#s do width=width+(a[s:byte(i)-31] or a[32]) end
    return width*size/(face==2 and 22 or 24)
end

local function text(s,x,y,size,color,face,align)
    face=face or 1
    local scale=size/(face==2 and 22 or 24)
    if align=='center' then x=x-measure(s,size,face)/2 end
    for k=1,#s do
        local i=s:byte(k)-32
        if i<0 or i>94 then i=31 end
        if i>0 then tile(x-scale,y-3*scale,32*scale,33*scale,i%32*32,210+(face-1)*112+math.floor(i/32)*35,32,33,color) end
        x=x+advance[face][i+1]*scale
    end
end

local function wrap(s,maxw,size)
    local lines,part={},''
    for word in s:gmatch('%S+') do
        local next_part=part=='' and word or part..' '..word
        if part~='' and measure(next_part,size,1)>maxw then lines[#lines+1]=part;part=word else part=next_part end
    end
    if part~='' then lines[#lines+1]=part end
    return lines
end

local function card(x,y,w,h)
    rect(x,y,w,h,ink)
    rect(x,y,2,h,0xa58253ff)
    rect(x+2,y,w-2,1,0x746047bd)
end

local function orb(x,y,size,kind,value,maximum,label)
    tile(x,y,size,size,0,0,128,128)
    local fill=math.floor(92*math.max(0,math.min(1,value/maximum))+.5)
    local top=104-fill
    tile(x,y+top*size/128,size,fill*size/128,kind*128,top,128,fill)
    local small=size<75
    local cx=x+size/2
    rect(cx-size*.235,y+size*.43,size*.47,small and 15 or 20,0x151011bb)
    text(tostring(value),cx,y+size*.425,small and 13 or 17,ivory,1,'center')
    text(label,cx,y+size*.85,small and 11 or 13,gold,2,'center')
end

local function belt_layout(w,h)
    local slot=math.floor(math.min(67,math.max(35,(w-174)/4.3),h*.105))
    local orb_size=math.floor(slot*1.52)
    local total=4*slot+3*6
    return math.floor((w-total)/2),h-slot-30,slot,orb_size,total
end

local function map_box(w,h,large)
    if large then
        local size=math.floor(math.min(310,w-54,h-130))
        return math.floor((w-size)/2),math.floor((h-size)/2)-14,size
    end
    local size=w>=870 and (h>=580 and 102 or 76) or 0
    return w-size-18,15,size
end

function M.hit(w,h,touch,large,x,y)
    local mx,my,ms=map_box(w,h,large)
    if ms>0 and x>=mx-5 and x<=mx+ms+5 and y>=my-5 and y<=my+ms+(large and 35 or 17) then return 'map' end
    if touch then
        if y>=h-55 then return 'bar' end
    else
        local left,top,slot,orb_size,total=belt_layout(w,h)
        if y>=top-12 and x>=left-orb_size and x<=left+total+orb_size then
            for i=1,4 do
                local sx=left+(i-1)*(slot+6)
                if x>=sx and x<=sx+slot and y>=top and y<=top+slot+17 then return i end
            end
            return 'bar'
        end
    end
end

local function belt(w,h,p,combat,touch,gamepad,can_use)
    local sword=combat.rank(p.sword)+1
    local id=p.grimoire.equipped
    local school=books.school(id)
    local mastery=books.mastery(p.grimoire,id)
    local _,_,practice=books.progress(p.grimoire,id)
    if touch then
        local size=h<430 and 43 or 53
        local left=math.floor(w/2)-size-56
        tile(left+24,h-33,2*size+64,32,0,132,384,64)
        orb(left,h-size-2,size,1,math.ceil(p.hp),combat.max_life,'Life')
        orb(w-left-size,h-size-2,size,2,math.floor(p.focus),combat.max_focus,'Focus')
        text(weapons.families[weapons.catalog[p.arms.items[p.arms.equipped].id].family]:match('^%S+')..' '..roman[sword],w/2,h-32,12,ivory,1,'center')
        text(books.schools[school].name..' '..mastery,w/2,h-18,12,muted,1,'center')
        rect(w/2-24,h-17,48*combat.practice(p.sword),1,gold)
        rect(w/2-24,h-3,48*practice,1,0x83aebfff)
        return
    end
    local left,top,slot,os,total=belt_layout(w,h)
    tile(left-os*.56,top+8,total+os*1.12,h-top-9,0,132,384,64)
    orb(left-os+6,h-os-2,os,1,math.ceil(p.hp),combat.max_life,'Life')
    orb(left+total-6,h-os-2,os,2,math.floor(p.focus),combat.max_focus,'Focus')
    for i,label in ipairs(skills) do
        local x=left+(i-1)*(slot+6)
        local cx=x+slot/2
        local disabled=(i==2 and p.focus<combat.equipped_spell(p).cost) or (i==4 and not can_use)
        local waiting=i==3 and p.dodge/combat.dodge_delay or (i<3 and p.wait/(p.last_attack_time or .7) or 0)
        local fraction=math.min(1,math.max(0,waiting))
        tile(x,top,slot,slot,512+(i-1)*64,0,64,64,disabled and 0x918a7eff or white)
        if i==1 and p.arms then
            local k=p.arms.items[p.arms.equipped].id-1
            rect(x+3,top+3,slot-6,slot-6,0x211c19ff)
            tile(x+4,top+4,slot-8,slot-8,512+k%16*32,68+math.floor(k/16)*32,32,32,white)
        end
        if i==2 then tile(x+4,top+4,slot-8,slot-8,(school-1)*48,444,48,48,disabled and muted or white) end
        if fraction>0 then rect(x+2,top+2,slot-4,(slot-4)*fraction,0x0c0b10bf) end
        local key=(gamepad and pad or binds)[i]
        local kw=measure(key,11,1)+8
        rect(cx-kw/2,top-5,kw,14,0x211c18ff)
        text(key,cx,top-5,11,gold,1,'center')
        if i==1 then label=weapons.catalog[p.arms.items[p.arms.equipped].id].name
            if measure(label,14,1)>slot+4 then label=weapons.families[weapons.catalog[p.arms.items[p.arms.equipped].id].family]:match('^%S+') end elseif i==2 then label=books.schools[school].name..' '..mastery end
        if i<=2 then
            rect(x+4,h-7,slot-8,2,0x543f32ff)
            rect(x+4,h-7,(slot-8)*(i==1 and combat.practice(p.sword) or practice),2,i==1 and gold or 0x83aebfff)
        end
        text(label,cx,top+slot+1,math.min(15,slot*.34),i==4 and can_use and gold or ivory,1,'center')
    end
end

local function chart(w,p,x,y,size,large)
    local ch=w.chunks[chunks.key(w.cx,w.cz)]
    card(x-4,y-4,size+8,size+(large and 38 or 21))
    rect(x,y,size,size,0x1b201ffe)
    local scale=size/chunks.size
    if ch.rows then
        local s=size/chunks.tiles
        for row,line in ipairs(ch.rows) do
            for start,run in line:gmatch('()(%.+)') do rect(x+(start-1)*s,y+(row-1)*s,#run*s+.3,s+.3,0x665b4aff) end
        end
    else
        rect(x,y,size,size,0x515046ff)
        local half=chunks.size/2
        for _,f in ipairs(ch.features) do
            if f.path then
                local steps=math.max(1,math.ceil(math.sqrt(f.dx*f.dx+f.dz*f.dz)/f.w))
                for i=0,steps do
                    local ax=math.max(0,half+f.x+f.dx*i/steps-f.w/2)
                    local az=math.max(0,half+f.z+f.dz*i/steps-f.w/2)
                    rect(x+ax*scale,y+az*scale,math.min(f.w,chunks.size-ax)*scale,math.min(f.w,chunks.size-az)*scale,0x897554ff)
                end
            else
                local tint=f.water and 0x273b42ff or (f.bridge and 0xa1845eff or 0x242623ff)
                rect(x+(f.x-f.w/2+half)*scale,y+(f.z-f.h/2+half)*scale,math.max(1,f.w*scale),math.max(1,f.h*scale),tint)
            end
        end
    end
    -- Cover unexplored runs after drawing the real geography, before drawing known markers.
    local cell=size/sight.side
    for z=0,sight.side-1 do
        local first
        for col=0,sight.side do
            local hidden=col<sight.side and not sight.explored(ch,col,z)
            if hidden and not first then first=col end
            if first and not hidden then
                rect(x+first*cell,y+z*cell,(col-first)*cell+.15,cell+.15,0x15191cff)
                first=nil
            end
        end
    end
    local function point(wx,wz)
        return x+(wx/chunks.size-w.cx+.5)*size,y+(wz/chunks.size-w.cz+.5)*size
    end
    for _,e in ipairs(w.enemies) do
        if e.hp>0 and chunks.index(e.x)==w.cx and chunks.index(e.z)==w.cz and w.in_sight(e.x,e.z) then
            local ex,ez=point(e.x,e.z); rect(ex-1,ez-1,large and 4 or 2,large and 4 or 2,0xe68c76ff)
        end
    end
    if not w.finished then
        local goals=w.at_quest and w.map.exits or {w.map.start}
        for _,goal in ipairs(goals) do
            local gx,gz=point(goal[1],goal[2])
            gx=math.max(x+3,math.min(x+size-4,gx))
            gz=math.max(y+3,math.min(y+size-4,gz))
            local lx=math.floor((goal[1]-w.cx*144+72)/6)
            local lz=math.floor((goal[2]-w.cz*144+72)/6)
            if not w.at_quest or sight.explored(ch,lx,lz) then
                rect(gx-3,gz-1,7,3,gold)
                rect(gx-1,gz-3,3,7,gold)
            end
        end
    end
    for i,c in ipairs(ch.chests) do
        if not ch.book.items["c"..i] and sight.explored(ch,math.floor((c.x+72)/6),math.floor((c.z+72)/6)) then
            local tx,tz=point(c.x+ch.cx*144,c.z+ch.cz*144)
            rect(tx-2,tz-2,5,4,0xd8995dff)
        end
    end
    local px,pz=point(p.x,p.z)
    rect(px-3,pz-3,7,7,0x202021ff);rect(px-2,pz-2,5,5,ivory)
    text('N',x+6,y+2,12,ivory,2)
    if large then
        text(w.region_name,x+size/2,y+size+1,16,gold,2,'center')
        local lx=x+size/2-91
        for i,item in ipairs({'You','Foe','Coffer','Objective'}) do
            local col=({ivory,0xe68c76ff,0xd8995dff,gold})[i]
            rect(lx,y+size+27,4,4,col)
            text(item,lx+8,y+size+20,12,muted)
            lx=lx+measure(item,12,1)+18
        end
    else text('Map  [M]',x+size/2,y+size+1,12,gold,1,'center') end
end

local rarity_colors={0xc6bba8ff,0xa0c9a1ff,0x9fc8e7ff,0xc5a5e5ff,0xe7b16cff,0xe7a2a3ff}
local arm_buttons={
    {"arm_prev","Previous"},{"arm_next","Next"},{"arm_equip","Equip"},{"arm_salvage","Salvage"},
    {"arm_str","+ Strength"},{"arm_agi","+ Agility"},{"armory","Close"}
}
local function arm_box(width,height)
    local wide=math.min(width-20,475)
    local tall=math.min(359,height-12)
    return math.floor((width-wide)/2),math.floor((height-tall)/2),wide,tall
end
local function arm_button(width,height,i)
    local x,y,w,h=arm_box(width,height)
    local row=math.floor((i-1)/4)
    local cols=row==0 and 4 or 3
    local bw=(w-20)/cols
    return x+10+(i-1-row*4)*bw,y+h-62+row*28,bw-3,25
end
function M.arm_hit(width,height,px,py)
    for i,button in ipairs(arm_buttons) do
        local x,y,w,h=arm_button(width,height,i)
        if px>=x and px<=x+w and py>=y and py<=y+h then return button[1] end
    end
end
local function draw_armory(w,width,height)
    local c=w.review
    local x,y,wide,tall=arm_box(width,height)
    card(x,y,wide,tall)
    local k=c.id-1
    tile(x+12,y+10,47,47,512+k%16*32,68+math.floor(k/16)*32,32,32)
    text(c.lines[1],x+68,y+10,19,rarity_colors[c.rarity],2)
    text(c.lines[2],x+68,y+34,14,ivory)
    local step=math.min(22,(tall-130)/10)
    for j,key in ipairs({3,13,4,5,6,11,7,8,9,10}) do
        text(c.lines[key],x+14,y+60+(j-1)*step,math.min(15,step),key==7 and gold or ivory)
    end
    for i,button in ipairs(arm_buttons) do
        local bx,by,bw,bh=arm_button(width,height,i)
        rect(bx,by,bw,bh,0x51412fff)
        text(i==4 and w.arm_confirm and "Confirm" or button[2],bx+bw/2,by+3,14,ivory,1,'center')
    end
end

local book_buttons={"Prev spell","Next spell","Prev book","Next book","Prepare","Form","Close"}
function M.book_hit(width,height,px,py)
    for i=1,#book_buttons do
        local x,y,w,h=arm_button(width,height,i)
        if px>=x and px<=x+w and py>=y and py<=y+h then return i end
    end
end
local function draw_book(w,width,height)
    local c=w.book_card
    local l=c.lines
    local x,y,wide,tall=arm_box(width,height)
    card(x,y,wide,tall)
    tile(x+12,y+10,45,45,(books.school(c.id)-1)*48,444,48,48)
    text(l[5],x+65,y+10,16,gold,2)
    text(l[6],x+65,y+32,19,ivory,2)
    text(l[9].."   "..l[10],x+14,y+63,14,gold)
    local row=y+86
    for _,line in ipairs(wrap(l[7],wide-30,15)) do text(line,x+14,row,15,ivory);row=row+18 end
    row=row+7;text((l[18]~="" and l[18] or l[17]).."  /  "..l[11].." Focus",x+14,row,14,gold)
    row=row+21;text("Form  "..(l[14]==0 and (l[8]<5 and "Opens at mastery 5" or l[12].." / "..l[13]) or l[11+l[14]]),x+14,row,14,ivory)
    for _,line in ipairs(wrap(l[19],wide-30,13)) do row=row+16;text(line,x+14,row,13,muted) end
    for i,label in ipairs(book_buttons) do
        local bx,by,bw,bh=arm_button(width,height,i)
        rect(bx,by,bw,bh,0x51412fff);text(label,bx+bw/2,by+3,14,ivory,1,'center')
    end
end
function M.xr_armory(w,p)
    local c=w.review
    local lines
    if w.book_open then
        local l=w.book_card.lines
        lines={l[5],l[6].."  /  "..l[11].." Focus",l[9],l[10]}
        for _,line in ipairs(wrap(l[7],280,13)) do lines[#lines+1]=line end
        lines[#lines+1]=l[14]>0 and "Form  "..l[11+l[14]] or (l[8]>=5 and l[12].." / "..l[13] or "Forms open at mastery 5")
        lines[#lines+1]=l[18]~="" and l[18] or l[17]
        lines[#lines+1]="Stick to browse. Left grip to prepare."
        lines[#lines+1]="Right grip changes the form."
    else lines={c.lines[1],c.lines[2],c.lines[3],c.lines[7],c.lines[8],"Stick: browse / train   Grip: equip"} end
    for row,line in ipairs(lines) do
        local offset=-#line*.12
        for j=1,#line do
            local col=line:byte(j)-32
            if col>0 and col<95 then
                local u,v=col%32*32/1024,(210+math.floor(col/32)*35)/512
                local right=offset+j*.24
                eng.render.draw_sprite(p.x-w.base_x+right*.707,5.6-row*.45,p.z-w.base_z+right*.707,.56,.58,
                    w.assets.tex.hud,1,.89,.73,0,false,{u,v,u+32/1024,v+33/512})
            end
        end
    end
end

function M.draw(w,p,c,combat,line,note)
    n=0
    local width,height=eng.camera.size()
    local touch=w.touch
    local narrow=width<780 or height<430
    local margin=narrow and 11 or 21
    local qw=math.min(width-margin*2,narrow and 250 or 309)
    local fontsize=narrow and 14 or 16
    local lines=wrap(line,qw-25,fontsize)
    local bag=w.bag
    local wealth=bag and (bag.coins>0 or bag.blade>0 or bag.ward>0 or bag.sigil>0)
    local inventory=wealth and string.format("%d crowns   Blade %d   Ward %d   Seal %d",bag.coins,bag.blade,bag.ward,bag.sigil) or ""
    local qh=42+#lines*(fontsize+2)+(wealth and 15 or 0)
    card(margin,margin,qw,qh)
    text('Chapter '..roman[c.chapter]..'  /  '..w.map.chapter.title,margin+12,margin+4,11,gold,2)
    text(w.region_name,margin+12,margin+17,narrow and 17 or 20,ivory,2)
    local y=margin+39
    for _,s in ipairs(lines) do text(s,margin+12,y,fontsize,ivory);y=y+fontsize+2 end
    if wealth then
        text(inventory,margin+12,y,12,gold)
    end
    if w.pickup_time and w.pickup_time>0 and not note then note=w.pickup_note end
    if note and p.hp>0 then
        local notes=wrap(note,qw-22,fontsize)
        card(margin,margin+qh+5,qw,#notes*(fontsize+2)+8)
        for i,s in ipairs(notes) do text(s,margin+11,margin+qh+8+(i-1)*(fontsize+2),fontsize,gold) end
    end
    local mx,my,ms=map_box(width,height,false)
    if ms>0 and not touch and not w.map_open then chart(w,p,mx,my,ms,false) end
    local e=w.target
    if e and e.hp>0 and p.hp>0 then
        local tw=math.min(narrow and 202 or 252,width-2*margin)
        local stacked=narrow or (width-tw)/2<margin+qw+6
        local tx=stacked and margin or math.floor((width-tw)/2)
        local ty=stacked and (margin+qh+9+(note and (#wrap(note,qw-22,fontsize)*(fontsize+2)+12) or 0)) or margin
        card(tx,ty,tw,32)
        text(e.def.name,tx+tw/2,ty+1,15,ivory,2,'center')
        rect(tx+6,ty+23,tw-12,5,0x47332fff);rect(tx+6,ty+23,(tw-12)*e.hp/e.def.hp,5,0xb04636ff)
    end
    belt(width,height,p,combat,touch,w.gamepad,w.can_use or p.hp<=0)
    if w.guide then
        local cw=math.min(width-28,348);local x,y=(width-cw)/2,math.max(8,(height-210)/2)
        card(x,y,cw,204);text('Field guide',x+16,y+8,23,gold,2)
        local guide={'Click ground to move, or a foe to strike.','WASD / arrows   Move directly','1 / Enter   Weapon       Q / RMB   Spell','Space   Dodge       E   Interact','G   Grimoire     I   Armory     M   Map','H   Return to the game'}
        for i,s in ipairs(guide) do text(s,x+16,y+23+i*23,15,ivory) end
    elseif w.book_open and not w.web_book then
        draw_book(w,width,height)
    elseif w.arm_open and not w.web_arm then
        draw_armory(w,width,height)
    elseif w.map_open then
        local x,z,size=map_box(width,height,true);chart(w,p,x,z,size,true)
    elseif p.hp<=0 then
        local size=math.min(305,width-24);local x,y=(width-size)/2,height*.43
        card(x,y,size,66);text('You fell',width/2,y+4,24,0xf0b395ff,2,'center')
        text(touch and 'Tap Use to return to your checkpoint.' or (w.gamepad and 'Press East to return to your checkpoint.' or 'Press E to return to your checkpoint.'),width/2,y+37,16,ivory,1,'center')
    end
    for i=#batch,n+1,-1 do batch[i]=nil end
    eng.render.hud_tiles(w.assets.tex.hud,batch)
    local foe=e and e.hp>0 and (e.def.name..' '..math.ceil(100*e.hp/e.def.hp)..'%') or ''
    eng.render.hud_status(math.ceil(p.hp),math.floor(p.focus),combat.rank(p.sword)+1,books.mastery(p.grimoire,p.grimoire.equipped),
        math.ceil(8*p.wait/(p.last_attack_time or .7)),math.ceil(8*p.dodge/combat.dodge_delay),combat.equipped_spell(p).cost,
        w.can_use or p.hp<=0,w.map_open,w.region_name,line,foe,inventory)
end

return M
