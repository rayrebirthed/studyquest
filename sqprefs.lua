local P = {}
P.keys = { "plain", "xp", "gold", "diff", "ecost", "penalty" }
P.presets = {
    Minimal = { plain = true, xp = 100, gold = 100, diff = 100, ecost = 100, penalty = 0 },
    Balanced = { plain = false, xp = 100, gold = 100, diff = 100, ecost = 100, penalty = 10 },
    Cozy = { plain = false, xp = 125, gold = 150, diff = 70, ecost = 100, penalty = 0 },
    Hardcore = { plain = false, xp = 100, gold = 75, diff = 150, ecost = 150, penalty = 25 },
}
P.themes = {
    Classic = { rows = 10, font = 22, done = "[x] ", todo = "[ ] ", clock = "digital" },
    Compact = { rows = 14, font = 18, done = "✓ ", todo = "· ", clock = "digital" },
    Big = { rows = 7, font = 28, done = "■ ", todo = "□ ", clock = "large" },
    Gallery = { rows = 9, font = 22, done = "● ", todo = "○ ", clock = "analog" },
}
P.widgets = { "next", "boss", "stats", "focus", "adventure" }

function P.pct(d, key) return (d.settings[key] or 100) / 100 end

function P.apply(d, preset)
    for _, k in ipairs(P.keys) do d.settings[k] = preset[k] end
end

function P.save(d, name)
    local out = {}
    for _, k in ipairs(P.keys) do out[k] = d.settings[k] end
    d.settings.saved = d.settings.saved or {}
    d.settings.saved[name] = out
end

function P.theme(d)
    local out = {}
    for k, v in pairs(P.themes.Classic) do out[k] = v end
    for k, v in pairs(d.settings.theme or {}) do out[k] = v end
    return out
end

-- a theme file returns a table; bad values are ignored
function P.readTheme(path)
    local chunk = loadfile(path)
    if not chunk then return end
    setfenv(chunk, {})
    local ok, t = pcall(chunk)
    if not ok or type(t) ~= "table" then return end
    local out = {}
    for k, v in pairs(P.themes.Classic) do
        if type(t[k]) == type(v) then out[k] = t[k] end
    end
    if out.rows then out.rows = math.max(6, math.min(16, out.rows)) end
    if out.font then out.font = math.max(16, math.min(32, out.font)) end
    return out
end

-- full list in the saved order, including hidden ones
function P.order(d)
    local out, seen = {}, {}
    for _, list in ipairs{ d.settings.order or {}, P.widgets } do
        for _, k in ipairs(list) do
            if not seen[k] then out[#out+1], seen[k] = k, true end
        end
    end
    return out
end

function P.move(d, key, dir)
    local o = P.order(d)
    for i, k in ipairs(o) do
        if k == key and o[i + dir] then
            o[i], o[i + dir] = o[i + dir], k
            break
        end
    end
    d.settings.order = o
end

return P
