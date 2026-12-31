local T = {}

function T.today(now) return os.date("%Y-%m-%d", now) end

function T.addDays(date, n)
    local y, m, d = date:match("(%d+)-(%d+)-(%d+)")
    return os.date("%Y-%m-%d", os.time{ year = y, month = m, day = d + n, hour = 12 })
end

function T.validDate(s)
    return s:match("^%d%d%d%d%-%d%d%-%d%d$") ~= nil and T.addDays(s, 0) == s
end

function T.find(data, id)
    for i, t in ipairs(data.tasks) do if t.id == id then return t, i end end
end

function T.add(data, fields)
    local t = { title = "", difficulty = 2, priority = 2, tags = "", notes = "", due = T.today(), ["repeat"] = "none" }
    for k, v in pairs(fields) do t[k] = v end
    t.id, data.next_id = data.next_id, data.next_id + 1
    table.insert(data.tasks, t)
    return t
end

function T.complete(data, id, today)
    local t = T.find(data, id)
    if not t or t.done then return false end
    t.done = today
    local step = ({ daily = 1, weekly = 7, custom = t.every })[t["repeat"]]
    if step then
        local due = T.addDays(t.due, step)
        while due <= today do due = T.addDays(due, step) end
        local copy = {}
        for k, v in pairs(t) do copy[k] = v end
        copy.done, copy.due = nil, due
        if t.subs then
            copy.subs = {}
            for i, sub in ipairs(t.subs) do copy.subs[i] = { title = sub.title } end
        end
        t.spawned = T.add(data, copy).id
    end
    return true
end

function T.undo(data, id)
    local t = T.find(data, id)
    if not t or not t.done then return false end
    if t.spawned then
        local child, i = T.find(data, t.spawned)
        -- keep the next copy if it was already completed
        if child and not child.done then table.remove(data.tasks, i) end
        if not child or not child.done then t.spawned = nil end
    end
    t.done = nil
    -- a kept child means this task must not spawn twice
    if t.spawned then t["repeat"] = "none" end
    return true
end

function T.delete(data, id)
    local _, i = T.find(data, id)
    if i then table.remove(data.tasks, i) end
end

function T.view(data, name, today)
    local out = {}
    for _, t in ipairs(data.tasks) do
        local show
        if name == "done" then show = t.done ~= nil
        elseif name == "today" then
            show = t.done == today or (not t.done and (t.due == today or (data.settings.carry and t.due < today)))
        elseif name == "upcoming" then show = not t.done and t.due > today
        elseif name == "overdue" then show = not t.done and t.due < today
        end
        if show then out[#out+1] = t end
    end
    if name == "done" then table.sort(out, function(a, b)
        if a.done ~= b.done then return a.done > b.done end
        return a.id > b.id
    end) end
    return out
end

-- highest priority unfinished task for today
function T.nextTask(data, today)
    local best
    for _, t in ipairs(T.view(data, "today", today)) do
        if not t.done and (not best or t.priority > best.priority) then best = t end
    end
    return best
end

local template = { "title", "difficulty", "priority", "tags", "notes", "repeat", "every", "estimate", "subs" }
function T.copyFields(t)
    local out = {}
    for _, k in ipairs(template) do out[k] = t[k] end
    if t.subs then
        out.subs = {}
        for i, sub in ipairs(t.subs) do out.subs[i] = { title = sub.title } end
    end
    return out
end

-- swap with the neighbour in the same view
function T.move(data, id, dir, view, today)
    local list = T.view(data, view, today)
    for i, t in ipairs(list) do
        local other = list[i + dir]
        if t.id == id and other then
            local _, a = T.find(data, id)
            local _, b = T.find(data, other.id)
            data.tasks[a], data.tasks[b] = data.tasks[b], data.tasks[a]
            return true
        end
    end
    return false
end

return T
