local M = {}
local limits = {2147483646, 4, 2, 2, 1000000, 1000000, 1, 1000000}

function M.new(seed)
    return {seed = math.max(1, math.floor(seed or 42) % 2147483647), chapter = 1,
            area = 1, choice = 0, sword = 0, spell = 0, victory = false, revision = 0}
end

function M.encode(s)
    return string.format("M1:%d:%d:%d:%d:%d:%d:%d:%d", s.seed, s.chapter, s.area,
                         s.choice, s.sword, s.spell, s.victory and 1 or 0, s.revision)
end

function M.decode(raw)
    if type(raw) ~= "string" or #raw > 90 then return end
    local p = {raw:match("^M1:(%d+):(%d+):(%d+):(%d+):(%d+):(%d+):(%d+):(%d+)$")}
    if #p ~= #limits then return end
    for i, v in ipairs(p) do
        p[i] = tonumber(v)
        if p[i] > limits[i] then return end
    end
    if p[1] < 1 or p[2] < 1 or p[3] < 1 then return end
    if p[2] > 1 and p[4] == 0 then return end
    if p[7] == 1 and (p[2] ~= 4 or p[3] ~= 2) then return end
    return {seed=p[1], chapter=p[2], area=p[3], choice=p[4], sword=p[5], spell=p[6],
            victory=p[7] == 1, revision=p[8]}
end

function M.load(read)
    local a, b = M.decode(read("massive-a")), M.decode(read("massive-b"))
    if b and (not a or b.revision > a.revision) then return b end
    return a
end

function M.save(s, write)
    if s.revision >= limits[8] then return false end
    s.revision = s.revision + 1
    local slot = s.revision % 2 == 0 and "massive-b" or "massive-a"
    local ok = write(slot, M.encode(s))
    if not ok then s.revision = s.revision - 1 end
    return ok
end

function M.advance(s, choice)
    if s.area == 1 then
        s.area = 2
    elseif s.chapter == 4 then
        s.victory = true
    else
        if s.chapter == 1 then
            assert(choice == 1 or choice == 2, "Choose a route out of the tollhouse")
            s.choice = choice
        end
        s.chapter, s.area = s.chapter + 1, 1
    end
end

function M.story(content, s, derive)
    local chapter = content.chapters[s.chapter]
    local motive = content.motives[s.seed % #content.motives + 1]
    local biome = derive(s.seed, "crossing", s.chapter) % 2 == 0 and -1 or 1
    if s.chapter == 2 then biome = s.choice == 1 and -1 or 1 end
    local objective = s.area == 1 and chapter.field or chapter.keep
    if s.chapter == 1 and s.area == 1 then objective = motive.raid end
    if s.chapter == 2 and s.area == 1 then
        objective = s.choice == 1 and "Your family opened the millrace. Take the west bridge."
            or "The courier marked the east ford. Cut through the warband."
    end
    if s.chapter == 2 and s.area == 2 and s.choice == 2 then
        objective = "Defeat the warchief and recover " .. motive.delayed .. "."
    end
    return chapter, motive, biome * 6.0, objective
end

function M.ending(s, motive)
    if s.choice == 1 then return "The gate is sealed. You brought back " .. motive.loss .. ". Ashwick stands together." end
    return "The gate is sealed. You saved " .. motive.delayed .. " at the stockade. The charter is burned."
end

function M.layout(content, s, derive)
    local chapter, motive, crossing, objective = M.story(content, s, derive)
    local map = {chapter=chapter, motive=motive, crossing=crossing, objective=objective, rooms={}, exits={}}
    if s.area == 1 then
        map.start = {0, 12}
        map.rooms = {
            {x=0, z=5, width=8, count=2 + (s.chapter - 1) * 2},
            {x=crossing, z=-13, width=7, count=3 + (s.chapter - 1) * 3},
            {x=0, z=-25, width=11, count=4 + (s.chapter - 1) * 3},
        }
        map.rooms[3].boss = chapter.elite
        map.exits[1] = {0, -31, "Enter " .. chapter.areas[2]}
    else
        map.start = {0, 10}
        for i = 1, 3 do
            local door = derive(s.seed, "door" .. s.chapter, i) % 3 - 1
            map.rooms[i] = {x=door * 4, z=2 - (i - 1) * 14, width=10, count=2 + i + (s.chapter - 1) * 3}
        end
        map.rooms[3].boss = chapter.boss
        map.exits[1] = {0, -34, s.chapter == 4 and "Seal the breach" or "Read the gateworks ledger"}
        if s.chapter == 1 then
            map.exits[1] = {-6, -34, motive.secure}
            map.exits[2] = {6, -34, motive.pursuit}
        end
        if s.chapter == 2 and s.choice == 2 then map.exits[1][3] = "Recover " .. motive.delayed end
    end
    return map
end

return M
