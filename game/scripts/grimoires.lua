local M={schools=eng.mod.include("scripts/spell_catalog.lua")}
local school_steps={0,2,5,9,14,20,27,35,44,55}
local spell_steps={0,2,5,9,14,21,30,40,52,66}
local floor,min,max=math.floor,math.min,math.max
function M.school(id) return floor((id-1)/10)+1 end
function M.chapter(id) return (id-1)%10+1 end
function M.entry(id) return M.schools[M.school(id)].spells[M.chapter(id)] end
local function rank(xp,steps)
    for i=#steps,1,-1 do if xp>=steps[i] then return i end end
    return 0
end
function M.level(g,s) return rank(g.schools[s],school_steps) end
function M.mastery(g,id) return rank(g.practice[id],spell_steps) end
function M.learned(g,id) return id>=1 and id<=100 and M.level(g,M.school(id))>=M.chapter(id) end
function M.new(old,library)
    old=min(1000000,max(0,old or 0))
    local g={schools={},practice={},forms={},equipped=1,total=old}
    for i=1,10 do g.schools[i]=library and 55 or (i==1 and min(55,old) or -1) end
    for i=1,100 do
        g.practice[i]=library and 66 or (i==1 and min(66,old) or 0)
        g.forms[i]=library and 1 or 0
    end
    return g
end
function M.progress(g,id)
    local s=M.school(id)
    local a,b=M.level(g,s),M.mastery(g,id)
    return school_steps[a+1],spell_steps[b+1],b==10 and 1 or (g.practice[id]-spell_steps[b])/(spell_steps[b+1]-spell_steps[b])
end
function M.train(g,id)
    if not M.learned(g,id) then return end
    local school=M.school(id)
    local old_level,old_mastery=M.level(g,school),M.mastery(g,id)
    g.schools[school]=min(55,g.schools[school]+1)
    g.practice[id]=min(66,g.practice[id]+1)
    g.total=min(1000000,g.total+1)
    if M.level(g,school)>old_level then return "Learned "..M.entry((school-1)*10+old_level+1)[1] end
    if M.mastery(g,id)>old_mastery then return M.entry(id)[1].." reached mastery "..(old_mastery+1) end
end
function M.grant(g,school)
    if g.schools[school]>=0 then return g end
    local copy={equipped=g.equipped,total=g.total,practice=g.practice,forms=g.forms,schools={unpack(g.schools)}}
    copy.schools[school]=0
    return copy,school
end
function M.discover(g,roll)
    for offset=0,8 do
        local school=2+(roll+offset)%9
        if g.schools[school]<0 then
            return M.grant(g,school)
        end
    end
    return g
end
function M.encode(g)
    return table.concat({"G1",g.equipped,g.total,table.concat(g.schools,","),table.concat(g.practice,","),table.concat(g.forms,"")},":")
end
local function numbers(raw,count,low,high)
    local out={}
    for s in (raw..","):gmatch("(.-),") do
        local n=tonumber(s)
        if not s:match("^%-?%d+$") or not n or n<low or n>high then return end
        out[#out+1]=n
    end
    if #out==count then return out end
end
function M.decode(raw)
    if type(raw)~="string" or #raw>720 then return end
    local id,total,schools,practice,forms=raw:match("^G1:(%d+):(%d+):([%d,%-]+):([%d,]+):([012]+)$")
    if not forms or #forms~=100 then return end
    local g={equipped=tonumber(id),total=tonumber(total),schools=numbers(schools,10,-1,55),practice=numbers(practice,100,0,66),forms={}}
    if not g.schools or not g.practice or g.total>1000000 or g.schools[1]<0 or not M.learned(g,g.equipped) then return end
    for i=1,100 do
        g.forms[i]=tonumber(forms:sub(i,i))
        if (g.practice[i]>0 and not M.learned(g,i)) or (g.forms[i]>0 and M.mastery(g,i)<5) then return end
    end
    return g
end
function M.move(g,id,tier)
    local level=M.mastery(g,id)
    local form=level>=5 and g.forms[id] or 0
    local chapter=M.chapter(id)
    local reach=(8+tier*1.8)*(1+.018*(level-1))*(form==1 and (level==10 and 1.55 or 1.22) or 1)
    local power=17*3^(tier-1)*(1+.06*(level-1))*(form==2 and (level==10 and 1.85 or 1.30) or 1)
    local span=(1+.024*(level-1))*(form==1 and (level==10 and 1.8 or 1.3) or 1)
    return {spell_id=id,tier=tier,mastery=level,form=form,damage=power,range=reach,width=(.57+.32*tier)*span,
        span=span,duration=(1+.035*(level-1))*(form==2 and (level==10 and 1.65 or 1.20) or 1),
        wind=.18+(chapter-1)*.012,total=.70+(chapter-1)*.035,cost=max(6,13+chapter-1-floor((level-1)/2))}
end
return M
