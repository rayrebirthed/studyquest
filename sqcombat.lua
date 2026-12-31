local D = require("sqdata")
local G = require("sqgame")
local P = require("sqprefs")
local C = {}

local function byId(list, id)
    for _, v in ipairs(list) do if v.id == id then return v end end
end
function C.item(id) return byId(D.items, id) end

function C.rpg(d)
    local r = d.rpg
    r.bag, r.gear, r.wins = r.bag or {}, r.gear or {}, r.wins or 0
    r.zone, r.tower, r.kills, r.cleared = r.zone or 1, r.tower or 1, r.kills or {}, r.cleared or {}
    r.zwins = r.zwins or { forest = r.wins }
    r.mats, r.up, r.owned, r.skills, r.prestige = r.mats or {}, r.up or {}, r.owned or {}, r.skills or {}, r.prestige or 0
    return r
end

function C.stats(d)
    local r = C.rpg(d)
    local c, lv = byId(D.classes, r.class), G.level(d)
    local s = { hp = c.hp + lv * 8, atk = c.atk + lv * 2, def = c.def + lv, skill = c.skill }
    for _, id in pairs(r.gear) do
        s.atk = s.atk + (C.item(id).atk or 0)
        s.def = s.def + (C.item(id).def or 0)
    end
    local k = r.skills
    s.atk = s.atk + 3 * (k.power or 0) + (r.gear.weapon and 2 * (r.up.weapon or 0) or 0) + (r.pet == "cat" and 4 or 0)
    s.def = s.def + 3 * (k.guard or 0) + (r.gear.armour and 2 * (r.up.armour or 0) or 0) + (r.pet == "turtle" and 4 or 0)
    s.hp = s.hp + 15 * (k.vigour or 0) + (r.pet == "owl" and 40 or 0)
    for _, id in ipairs{ "bed", "desk", "shelf", "hearth" } do if r.owned[id] then s.hp = s.hp + 10 end end
    for _, key in ipairs{ "hp", "atk", "def" } do s[key] = math.floor(s[key] * (1 + 0.1 * r.prestige)) end
    r.hp = math.min(r.hp or s.hp, s.hp)
    return s
end

function C.give(d, id, n)
    local bag = C.rpg(d).bag
    bag[id] = (bag[id] or 0) + n
    if bag[id] <= 0 then bag[id] = nil end
end

function C.buy(d, id)
    local it = C.item(id)
    if d.game.gold < it.price then return false end
    d.game.gold = d.game.gold - it.price
    C.give(d, id, 1)
    return true
end

function C.sell(d, id)
    if not C.rpg(d).bag[id] then return false end
    C.give(d, id, -1)
    d.game.gold = d.game.gold + math.floor(C.item(id).price / 2)
    return true
end

function C.equip(d, id)
    local r, kind = C.rpg(d), C.item(id).kind
    if not r.bag[id] then return false end
    C.give(d, id, -1)
    if r.gear[kind] then C.give(d, r.gear[kind], 1) end
    r.gear[kind] = id
    return true
end

function C.rest(d)
    local s = C.stats(d)
    d.game.gold = math.max(0, d.game.gold - 5)
    d.rpg.hp = s.hp
end

function C.unlocked(d, i)
    return i == 1 or C.rpg(d).cleared[D.zones[i - 1].id] == true
end

local function scaled(f)
    local base, k = D.monsters[f.id], f.mul or 1
    if k == 1 then return base end
    local m = {}
    for key, v in pairs(base) do m[key] = v end
    for _, key in ipairs{ "hp", "atk", "def", "xp", "gold" } do m[key] = math.floor(m[key] * k) end
    return m
end
C.monster = scaled

-- kind: nil (normal fight), "boss" or "tower"
function C.start(d, kind, free)
    local r = C.rpg(d)
    C.stats(d)
    if r.fight then return true end
    local z, cost = D.zones[r.zone], free and 0 or kind == "boss" and 3 or 1
    cost = math.ceil(cost * P.pct(d, "ecost"))
    if kind == "boss" and (r.zwins[z.id] or 0) < 5 then return false, "Win 5 fights here first." end
    if (d.game.energy or 0) < cost then return false, "Not enough energy. Finish tasks or focus sessions." end
    if r.hp <= 0 then return false, "Rest at the inn first." end
    d.game.energy = d.game.energy - cost
    local f = { cd = 0 }
    if kind == "tower" then
        local open = 1
        while D.zones[open + 1] and C.unlocked(d, open + 1) do open = open + 1 end
        local pool = D.zones[math.random(open)].monsters
        f.id, f.mul, f.tower = pool[math.random(#pool)], 1 + r.tower * 0.08, true
    else
        f.id = kind == "boss" and z.boss or z.monsters[math.random(#z.monsters)]
        f.zone = z.id
    end
    f.mul = (f.mul or 1) * P.pct(d, "diff")
    f.hp = scaled(f).hp
    f.log = D.monsters[f.id].name .. " appears!"
    r.fight = f
    return true
end

-- returns a message and, for a picture, an event name; "fight" opens combat
function C.explore(d)
    local r = C.rpg(d)
    if (d.game.energy or 0) < 1 then return "Not enough energy. Finish tasks or focus sessions." end
    local s = C.stats(d)
    if r.hp <= 0 then return "Rest at the inn first." end
    local roll = math.random(100)
    if roll <= 45 then C.start(d) return "fight" end
    d.game.energy = d.game.energy - 1
    if roll <= 65 then
        local gold = 8 * r.zone + math.random(10)
        d.game.gold = d.game.gold + gold
        return "A buried chest! +" .. gold .. " gold", "chest"
    elseif roll <= 80 then
        local hurt = math.min(r.hp - 1, math.floor(s.hp * 0.15))
        r.hp = r.hp - hurt
        return "A hidden trap! -" .. hurt .. " HP", "trap"
    elseif roll <= 90 then
        C.give(d, "potion", 1)
        return "A wandering scholar gives you a potion.", "scholar"
    end
    r.hp = s.hp
    return "A quiet shrine. HP fully restored.", "shrine"
end

local function hit(atk, def, mult, element, weak, crit)
    local n = math.max(1, atk * mult - def) * (0.9 + math.random() * 0.2)
    if element and element == weak then n = n * 1.5 end
    if crit then n = n * 1.5 end
    return math.max(1, math.floor(n))
end

-- action: attack, skill, defend, flee, or an item id
function C.turn(d, action)
    local r = C.rpg(d)
    local f, s = r.fight, C.stats(d)
    if not f then return end
    local m, log = scaled(f), {}
    if action == "flee" then r.fight = nil return "You fled." end
    if action == "skill" and f.cd > 0 then return "Skill ready in " .. f.cd .. " turns." end
    if f.cd > 0 then f.cd = f.cd - 1 end
    if action == "attack" or action == "skill" then
        local k = action == "skill" and s.skill or { mult = 1 }
        local crit = k.crit or math.random() < 0.1
        local n = hit(s.atk, m.def, k.mult, k.element or r.element, m.weak, crit)
        f.hp = f.hp - n
        log[#log+1] = (crit and "Critical! " or "") .. "You deal " .. n .. "."
        if action == "skill" then
            f.cd = 2
            if k.status then f.burn = 3 end
            if k.heal then r.hp = math.min(s.hp, r.hp + math.floor(n * k.heal)) end
        end
    elseif action ~= "defend" then
        local it = C.item(action)
        if not r.bag[action] then return "You have none." end
        C.give(d, action, -1)
        if it.heal then r.hp = math.min(s.hp, r.hp + it.heal) log[#log+1] = "You heal " .. it.heal .. "." end
        if it.damage then
            local n = it.element == m.weak and math.floor(it.damage * 1.5) or it.damage
            f.hp = f.hp - n
            log[#log+1] = it.name .. " deals " .. n .. "."
        end
    end
    if f.burn and f.burn > 0 then
        f.burn, f.hp = f.burn - 1, f.hp - 5
        log[#log+1] = "Burn or poison deals 5."
    end
    if f.hp <= 0 then
        r.fight = nil
        r.wins, r.kills[f.id] = r.wins + 1, (r.kills[f.id] or 0) + 1
        if f.tower then
            r.tower = r.tower + 1
            log[#log+1] = "You climb to floor " .. r.tower .. "."
        end
        if f.zone then
            r.zwins[f.zone] = (r.zwins[f.zone] or 0) + 1
            if r.zwins[f.zone] == 10 then
                d.game.gold = d.game.gold + 60
                log[#log+1] = "Hunt quest complete! +60 gold"
            end
            for _, z in ipairs(D.zones) do
                if z.id == f.zone and z.boss == f.id and not r.cleared[z.id] then
                    r.cleared[z.id] = true
                    log[#log+1] = z.outro
                end
            end
        end
        d.game.xp, d.game.gold = d.game.xp + math.floor(m.xp * P.pct(d, "xp")), d.game.gold + math.floor(m.gold * P.pct(d, "gold"))
        if m.drop then C.give(d, m.drop, 1) log[#log+1] = "Found: " .. C.item(m.drop).name .. "." end
        if f.dungeon and f.dungeon < 3 then
            C.start(d, f.dungeon == 2 and "tower" or nil, true)
            r.fight.dungeon, r.fight.tower = f.dungeon + 1, nil
            log[#log+1] = m.name .. " falls. Dungeon floor " .. r.fight.dungeon .. " of 3."
            return table.concat(log, "\n")
        elseif f.dungeon then
            d.game.gold = d.game.gold + 40 * r.zone
            r.mats.ore, r.mats.crystal = (r.mats.ore or 0) + 4, (r.mats.crystal or 0) + 2
            log[#log+1] = "Dungeon cleared! +" .. 40 * r.zone .. " gold, 4 ore, 2 crystals."
        end
        log[#log+1] = string.format("%s falls! +%d XP, +%d gold", m.name, math.floor(m.xp * P.pct(d, "xp")), math.floor(m.gold * P.pct(d, "gold")))
        return table.concat(log, "\n"), true
    end
    local n = hit(m.atk, s.def, 1)
    if action == "defend" then n = math.max(1, math.floor(n / 3)) end
    if f.poison and f.poison > 0 then f.poison, n = f.poison - 1, n + 3 end
    if m.status == "poison" and math.random() < 0.3 then f.poison = 3 log[#log+1] = "You are poisoned." end
    r.hp = math.max(0, r.hp - n)
    log[#log+1] = m.name .. " hits you for " .. n .. "."
    if r.hp == 0 then
        r.fight = nil
        local lost = math.floor(d.game.gold * 0.1)
        d.game.gold, r.hp = d.game.gold - lost, math.floor(s.hp / 2)
        log[#log+1] = "You were beaten. -" .. lost .. " gold."
        return table.concat(log, "\n"), true
    end
    f.log = table.concat(log, "\n")
    return nil
end

return C
