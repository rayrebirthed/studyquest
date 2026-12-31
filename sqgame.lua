local T = require("sqtasks")
local P = require("sqprefs")
local G = {}

local function state(d)
    local g = d.game
    g.xp, g.energy, g.gold = g.xp or 0, g.energy or 0, g.gold or 0
    g.rewards, g.won, g.crit, g.focus = g.rewards or {}, g.won or {}, g.crit or {}, g.focus or {}
    return g
end

-- each key pays once until revoked
function G.reward(d, key, r)
    local g = state(d)
    if g.rewards[key] then return false end
    local scaled = {}
    for k, v in pairs(r) do scaled[k] = (k == "xp" or k == "gold") and math.floor(v * P.pct(d, k)) or v end
    r = scaled
    g.rewards[key] = r
    for k, v in pairs(r) do g[k] = g[k] + v end
    return true
end

function G.revoke(d, key)
    local g = state(d)
    for k, v in pairs(g.rewards[key] or {}) do g[k] = math.max(0, g[k] - v) end
    g.rewards[key] = nil
end

function G.boss(d, today)
    local hp, dmg = 0, state(d).crit[today] or 0
    for _, t in ipairs(T.view(d, "today", today)) do
        hp = hp + t.difficulty * 10
        if t.done then dmg = dmg + t.difficulty * 10 end
    end
    return hp, math.max(0, hp - dmg)
end

function G.complete(d, id, today)
    if not T.complete(d, id, today) then return end
    local n = T.find(d, id).difficulty
    G.reward(d, "task:" .. id, { xp = n * 10, energy = n })
end

function G.undo(d, id)
    local t = T.find(d, id)
    local date = t and t.done
    if T.undo(d, id) then
        G.revoke(d, "task:" .. id)
        local g = state(d)
        if g.day and g.day.date == date then
            G.revoke(d, "boss:" .. date)
            g.won[date] = nil
        end
    end
end

-- settles the boss; call after every change and on opening
function G.sync(d, today)
    local g, note = state(d), nil
    local day = g.day
    if day and day.date < today and day.hp > 0 and not day.won then
        local lost = math.min(g.gold, d.settings.plain and 0 or d.settings.penalty or 10)
        g.gold = g.gold - lost
        if lost > 0 then note = "The boss of " .. day.date .. " escaped. -" .. lost .. " gold" end
    end
    -- a clock moved backwards keeps the later day record
    if day and day.date > today then day = nil end
    local hp, left = G.boss(d, today)
    local key = "boss:" .. today
    if hp > 0 and left == 0 and G.reward(d, key, { gold = 20, xp = 20 }) then note = "Boss defeated! Chest: 20 gold, 20 XP" end
    local won = g.rewards[key] ~= nil
    g.won[today] = won or nil
    if day or not g.day then g.day = { date = today, hp = hp, won = won } end
    return note
end

function G.level(d)
    local xp = state(d).xp
    local lv = math.floor(math.sqrt(xp / 50)) + 1
    return lv, xp, lv * lv * 50
end

function G.streak(d, today)
    local won, n = state(d).won, 0
    local day = won[today] and today or T.addDays(today, -1)
    while won[day] do n, day = n + 1, T.addDays(day, -1) end
    return n
end

-- f.minutes == nil means stopwatch
function G.start(d, now, minutes, task, rest, brk)
    d.focus = { start = now, minutes = minutes, task = task, rest = rest, brk = brk }
end

function G.remaining(d, now)
    local f = d.focus
    if f and f.minutes then return math.max(0, f.start + f.minutes * 60 - now) end
end

function G.finish(d, now)
    local f = d.focus
    if not f then return end
    d.focus = nil
    local full = G.remaining({ focus = f }, now) == 0
    if f.rest then return "Break over." end
    local mins = math.floor(math.max(0, now - f.start) / 60)
    mins = math.min(mins, f.minutes or 180)
    if mins < 1 then return "Too short to count." end
    -- a custom pomodoro rolls into its break
    if full and f.brk then G.start(d, now, f.brk, nil, true) end
    local crit = full and f.task and T.find(d, f.task) ~= nil
    local xp = crit and mins * 2 or mins
    local date = T.today(now)
    if G.reward(d, "focus:" .. f.start, { xp = xp, energy = math.floor(mins / 10) }) then
        local g = state(d)
        g.focus[date] = (g.focus[date] or 0) + mins
        if crit then g.crit[date] = (g.crit[date] or 0) + mins end
    end
    return string.format("%s%d min focused. +%d XP", crit and "Critical hit! " or "", mins, xp)
end

return G
