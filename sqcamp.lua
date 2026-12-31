local C = require("sqcombat")
local D = require("sqdata")
local G = require("sqgame")
local M = {}

M.pets = { { id = "cat", name = "Study cat (+4 ATK)", price = 150 }, { id = "turtle", name = "Turtle (+4 DEF)", price = 150 },
    { id = "owl", name = "Owl (+40 HP)", price = 200 } }
M.furniture = { { id = "bed", name = "Bed", price = 80 }, { id = "desk", name = "Desk", price = 120 },
    { id = "shelf", name = "Bookshelf", price = 200 }, { id = "hearth", name = "Hearth", price = 350 } }
M.recipes = { { id = "potion", fish = 2 }, { id = "bigpotion", fish = 5 }, { id = "firebomb", crystal = 1 },
    { id = "steel", ore = 12 }, { id = "mail", ore = 10 } }

local function pay(d, cost)
    local r = C.rpg(d)
    if (d.game.gold or 0) < (cost.gold or 0) then return false end
    for _, k in ipairs{ "fish", "ore", "crystal" } do
        if (r.mats[k] or 0) < (cost[k] or 0) then return false end
    end
    d.game.gold = d.game.gold - (cost.gold or 0)
    for _, k in ipairs{ "fish", "ore", "crystal" } do r.mats[k] = (r.mats[k] or 0) - (cost[k] or 0) end
    return true
end

function M.gather(d, kind)
    local r = C.rpg(d)
    if (d.game.energy or 0) < 1 then return "Not enough energy." end
    d.game.energy = d.game.energy - 1
    local n = math.random(1, 3) + (r.mount and 1 or 0)
    local item = kind == "fish" and "fish" or "ore"
    r.mats[item] = (r.mats[item] or 0) + n
    local text = "+" .. n .. " " .. item
    if kind == "mine" and math.random() < 0.25 then
        r.mats.crystal = (r.mats.crystal or 0) + 1
        text = text .. ", +1 crystal"
    end
    return text
end

function M.craft(d, rec)
    if not pay(d, rec) then return false end
    C.give(d, rec.id, 1)
    return true
end

-- slot: weapon or armour
function M.upgrade(d, slot)
    local r = C.rpg(d)
    local lv = r.up[slot] or 0
    if not r.gear[slot] or lv >= 10 or not pay(d, { gold = 30 * (lv + 1), ore = 2 * (lv + 1) }) then return false end
    r.up[slot] = lv + 1
    return true
end

function M.enchant(d, element)
    if not pay(d, { crystal = 5 }) then return false end
    C.rpg(d).element = element
    return true
end

-- buy once, switch freely
function M.adopt(d, pet)
    local r = C.rpg(d)
    if not r.owned[pet.id] and not pay(d, { gold = pet.price }) then return false end
    r.owned[pet.id], r.pet = true, pet.id
    return true
end

function M.buyOnce(d, key, price)
    local r = C.rpg(d)
    if r.owned[key] or not pay(d, { gold = price }) then return false end
    r.owned[key] = true
    if key == "horse" then r.mount = true end
    return true
end

function M.points(d)
    local used = 0
    for _, n in pairs(C.rpg(d).skills) do used = used + n end
    return (G.level(d)) - 1 - used
end

function M.learn(d, branch)
    if M.points(d) < 1 then return false end
    local s = C.rpg(d).skills
    s[branch] = (s[branch] or 0) + 1
    return true
end

function M.prestige(d)
    if G.level(d) < 20 then return false end
    local r = C.rpg(d)
    d.game.xp, r.skills, r.prestige = 0, {}, r.prestige + 1
    return true
end

-- one villager request per day
function M.request(d, date)
    local n = tonumber((date:gsub("-", "")))
    local item = ({ "fish", "ore", "crystal" })[n % 3 + 1]
    return item, item == "crystal" and 2 or 6
end

function M.deliver(d, date)
    local item, n = M.request(d, date)
    local key = "npc:" .. date
    if (d.game.rewards or {})[key] or not pay(d, { [item] = n }) then return false end
    return G.reward(d, key, { gold = 60, xp = 30 })
end

-- three fights in a row, no inn between
function M.dungeon(d)
    local r = C.rpg(d)
    if r.fight then return true end
    if (d.game.energy or 0) < 3 then return false, "A dungeon needs 3 energy." end
    if r.hp and r.hp <= 0 then return false, "Rest at the inn first." end
    d.game.energy = d.game.energy - 3
    C.start(d, nil, true)
    r.fight.dungeon = 1
    return true
end

return M
