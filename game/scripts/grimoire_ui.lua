local books=eng.mod.include("scripts/grimoires.lua")
local spoils=eng.mod.include("scripts/spoils.lua")
local M={}
local input=eng.input
local names={}
for i,s in ipairs(books.schools) do names[i]=s.name end
local seals={"Expose a counterblow","Brand foes with fire","Chill foes","Leave a static charge","Scatter slowing burrs",
    "Fracture armor","Break shields","Expose a blind side","Draw a thread of Life","Weight the next charge"}
function M.command(w,p,cmd)
    local g=p.grimoire
    if cmd==-5 then
        w.book_open=not w.book_open
        w.book_index=w.new_school and (w.new_school-1)*10+1 or g.equipped
        w.new_school,w.book_note,p.order=nil,nil,nil
    elseif not w.book_open then return
    elseif cmd==-4 then w.book_open=false
    elseif cmd>=1 and cmd<=100 then w.book_index=cmd;w.book_note=nil
    elseif cmd==-3 or cmd==-1 or cmd==-2 then
        local id=w.book_index
        if not books.learned(g,id) or (cmd~=-3 and books.mastery(g,id)<5) then return end
        local equipped,form=g.equipped,g.forms[id]
        if cmd==-3 then g.equipped=id else g.forms[id]=-cmd end
        if not spoils.settle(w) or not spoils.save_bag(w,w.bag) then
            g.equipped,g.forms[id]=equipped,form;w.book_note="Could not save. Try again."
        else w.book_note=cmd==-3 and "Prepared" or "Form selected" end
    end
    w.book_dirty=true
end
function M.input(w,p,hit)
    if input.pressed("grimoire") then M.command(w,p,-5);return true end
    if not w.book_open then return false end
    local id=w.book_index
    local school,chapter=books.school(id),books.chapter(id)
    local cmd=input.grimoire_choice()
    if not cmd or cmd==0 then
        if input.pressed("arm_close") then cmd=-4
        elseif input.pressed("arm_prev") then cmd=(school-1)*10+(chapter-2)%10+1
        elseif input.pressed("arm_next") then cmd=(school-1)*10+chapter%10+1
        elseif input.pressed("arm_str") or input.pressed("up") then cmd=((school-2)%10)*10+1
        elseif input.pressed("arm_agi") or input.pressed("down") then cmd=(school%10)*10+1
        elseif input.pressed("interact") then cmd=-3
        elseif input.pressed("book_form") then cmd=p.grimoire.forms[id]==1 and -2 or -1
        elseif input.pressed("point") then
            local x,y=input.pointer()
            if x then
                local width,height=eng.camera.size()
                local slot=hit(width,height,x,y)
                if slot then cmd=({(school-1)*10+(chapter-2)%10+1,(school-1)*10+chapter%10+1,
                    ((school-2)%10)*10+1,(school%10)*10+1,-3,p.grimoire.forms[id]==1 and -2 or -1,-4})[slot] end
            end
        end
    end
    if cmd and cmd~=0 then M.command(w,p,cmd) end
    return true
end
function M.card(w,p)
    local g=p.grimoire
    local id=w.book_index or g.equipped
    local s,k=books.school(id),books.chapter(id)
    local d,entry=books.schools[s],books.entry(id)
    local level,mastery=books.level(g,s),books.mastery(g,id)
    local next_school,next_spell=books.progress(g,id)
    local chapters,levels={},{}
    for i=1,10 do chapters[i]=d.spells[i][1];levels[i]=books.level(g,i) end
    local status=level==0 and "Search coffers, defeat champions or recover chapter records." or
        (k>level and ("Opens at school level "..k) or (id==g.equipped and "Prepared" or "Ready to prepare"))
    local school_line=level==0 and "Undiscovered" or ("School "..level.."/10"..(next_school and ("  |  "..g.schools[s].."/"..next_school.." uses") or ""))
    local mastery_line=k>level and "Unlearned" or "Mastery "..mastery.."/10"..(next_spell and ("  |  "..g.practice[id].."/"..next_spell.." uses") or "")
    local signature=id==2 and "Peal carries the interrupt. Knell builds stagger on one foe." or
        (seals[s].." at mastery 10. The first form spreads it. The second concentrates it and adds stagger.")
    local lines={books.entry(g.equipped)[1],id,d.name,level,d.book,entry[1],entry[2],mastery,school_line,mastery_line,
        books.move(g,id,1).cost,d.forms[1],d.forms[2],g.forms[id],g.equipped,level>=k and 1 or 0,status,w.book_note or "",signature,
        table.concat(names,"\t"),table.concat(chapters,"\t"),table.concat(levels,","),books.school(g.equipped)}
    return {id=id,lines=lines}
end
function M.publish(w,p)
    if not w.book_dirty then return end
    local card=M.card(w,p)
    w.book_card=card
    w.web_book=eng.render.grimoire_card(w.book_open,table.concat(card.lines,"\n"))
    w.book_dirty=false
end
return M
