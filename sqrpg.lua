local ButtonDialog = require("ui/widget/buttondialog")
local Device = require("device")
local ImageWidget = require("ui/widget/imagewidget")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local DataStorage = require("datastorage")
local CenterContainer = require("ui/widget/container/centercontainer")
local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local Geom = require("ui/geometry")
local D = require("sqdata")
local Camp = require("sqcamp")
local campScreen = require("sqcampui")
local C = require("sqcombat")
local Screen = Device.screen

local R = {}
local root = debug.getinfo(1, "S").source:match("^@(.*/)") or "./"

local function note(text) UIManager:show(InfoMessage:new{ text = text }) end

-- user art first (survives updates), then art shipped with the plugin
local function find(name)
    for _, dir in ipairs{ DataStorage:getDataDir() .. "/studyquest_assets/", root .. "assets/" } do
        local f = io.open(dir .. name .. ".png")
        if f then f:close() return dir .. name .. ".png" end
    end
end

local function bar(v, max)
    local n = math.ceil(10 * math.max(0, v) / max)
    return string.rep("█", n) .. string.rep("░", 10 - n)
end

-- buttons is a list of {label, fn}; pics is a list of asset names
local function dialog(title, buttons, pics, locked, cols, wide)
    local d
    local rows = {}
    cols = cols or 2
    if not locked then buttons[#buttons+1] = { "Close", function() end } end
    for i, b in ipairs(buttons) do
        if (i - 1) % cols == 0 then rows[#rows+1] = {} end
        table.insert(rows[#rows], { text = b[1], callback = function() UIManager:close(d) b[2]() end })
    end
    d = ButtonDialog:new{ title = title, buttons = rows, dismissable = not locked }
    local files = {}
    for _, name in ipairs(pics or {}) do files[#files+1] = find(name) end
    if #files > 0 then
        local short = math.min(Screen:getWidth(), Screen:getHeight())
        local h = math.floor(short * (wide and 0.18 or 0.27))
        local group = HorizontalGroup:new{}
        for _, file in ipairs(files) do
            table.insert(group, ImageWidget:new{ file = file, width = wide and h * 3 or h, height = h, scale_factor = 0 })
        end
        d:addWidget(CenterContainer:new{ dimen = Geom:new{ w = d:getAddedWidgetAvailableWidth(), h = h }, group })
    end
    UIManager:show(d)
end

local function fight(data, done)
    local r, s = C.rpg(data), C.stats(data)
    local f = r.fight
    local m = C.monster(f)
    local function act(a)
        return function()
            local result, over = C.turn(data, a)
            done()
            if over or not r.fight then note(result) return end
            if result then note(result) end
            fight(data, done)
        end
    end
    local function items()
        local list = {}
        for _, it in ipairs(D.items) do
            if r.bag[it.id] and (it.heal or it.damage) then list[#list+1] = { it.name .. " x" .. r.bag[it.id], act(it.id) } end
        end
        list[#list+1] = { "Back", function() fight(data, done) end }
        dialog("Use item", list, nil, true)
    end
    dialog(string.format("%s  %s %d\nYou  %s %d/%d\n%s", m.name, bar(f.hp, m.hp), f.hp, bar(r.hp, s.hp), r.hp, s.hp, f.log),
        { { "Attack", act("attack") }, { s.skill.name .. (f.cd > 0 and " (" .. f.cd .. ")" or ""), act("skill") },
          { "Item", items }, { "Defend", act("defend") }, { "Flee", act("flee") },
          { "Auto", function()
              local result, over
              repeat
                  result, over = C.turn(data, "attack")
              until over or not r.fight or r.hp < s.hp * 0.3
              done()
              if r.fight then fight(data, done) end
              note(over and result or "Auto stopped: low HP.")
          end } },
        { "hero_" .. r.class, "monster_" .. f.id }, true)
end

local function shop(data, done)
    local list = {}
    for _, it in ipairs(D.items) do
        list[#list+1] = { it.name .. " " .. it.price .. "g", function()
            if not C.buy(data, it.id) then note("Not enough gold.") end
            done()
            shop(data, done)
        end }
    end
    dialog("Shop. Gold: " .. data.game.gold, list)
end

local function inventory(data, done)
    local r, s = C.rpg(data), C.stats(data)
    local list, worn = {}, {}
    for _, id in pairs(r.gear) do worn[#worn+1] = C.item(id).name end
    for _, it in ipairs(D.items) do
        if r.bag[it.id] then
            list[#list+1] = { it.name .. " x" .. r.bag[it.id], function()
                local usable = not (it.heal or it.damage)
                local options = { { "Sell for " .. math.floor(it.price / 2), function() C.sell(data, it.id) done() inventory(data, done) end } }
                if usable then options[#options+1] = { "Equip", function() C.equip(data, it.id) done() inventory(data, done) end } end
                if it.heal then options[#options+1] = { "Drink", function()
                    C.give(data, it.id, -1)
                    r.hp = math.min(s.hp, r.hp + it.heal)
                    done() inventory(data, done)
                end } end
                dialog(it.name, options)
            end }
        end
    end
    dialog(string.format("HP %d/%d  ATK %d  DEF %d\nWorn: %s", r.hp, s.hp, s.atk, s.def,
        #worn > 0 and table.concat(worn, ", ") or "nothing"), list)
end

function R.open(data, done)
    local r = C.rpg(data)
    if not r.class then
        local list = {}
        for _, c in ipairs(D.classes) do list[#list+1] = { c.name, function() r.class = c.id done() R.open(data, done) end } end
        return dialog("Choose your class", list)
    end
    local s = C.stats(data)
    if r.fight then return fight(data, done) end
    local z = D.zones[r.zone]
    local function go(kind)
        return function()
            local ok, why = C.start(data, kind)
            if not ok then return note(why) end
            done()
            fight(data, done)
        end
    end
    local function explore()
        local text, pic = C.explore(data)
        done()
        if text == "fight" then return fight(data, done) end
        dialog(text, { { "Continue", function() R.open(data, done) end } }, pic and { "event_" .. pic }, true)
    end
    local function map()
        local list = {}
        for i, zone in ipairs(D.zones) do
            local open = C.unlocked(data, i)
            local mark = r.cleared[zone.id] and "★ " or open and "○ " or "× "
            list[#list+1] = { mark .. zone.name, function()
                if not open then note("Beat the boss of the zone before it.") return map() end
                r.zone = i
                done()
                R.open(data, done)
                note(zone.story)
            end }
        end
        dialog("World map\n★ cleared  ○ open  × locked", list, { "map" }, false, 2, true)
    end
    local function bestiary()
        local list = {}
        for _, zone in ipairs(D.zones) do
            local ids = { zone.boss }
            for _, id in ipairs(zone.monsters) do ids[#ids+1] = id end
            for _, id in ipairs(ids) do
                if r.kills[id] then
                    local m = D.monsters[id]
                    list[#list+1] = { m.name .. " x" .. r.kills[id], function()
                        dialog(string.format("%s\nHP %d  ATK %d  DEF %d\nWeak to %s", m.name, m.hp, m.atk, m.def, m.weak),
                            { { "Back", bestiary } }, { "monster_" .. id }, true)
                    end }
                end
            end
        end
        dialog(#list > 0 and "Bestiary" or "Bestiary: nothing defeated yet", list, nil, false, 3)
    end
    local function dungeon()
        local ok, why = Camp.dungeon(data)
        if not ok then return note(why) end
        done()
        fight(data, done)
    end
    dialog(string.format("%s\nHP %s %d/%d\nEN %d  Gold %d  Hunt %d/10", z.name, bar(r.hp, s.hp), r.hp, s.hp,
        data.game.energy or 0, data.game.gold or 0, math.min(10, r.zwins[z.id] or 0)),
        { { "Explore (1)", explore }, { "Fight (1)", go() }, { "Boss (3)", go("boss") },
          { "Tower F" .. r.tower, go("tower") }, { "Dungeon (3)", dungeon }, { "Camp", function() campScreen(dialog, data, done, function() R.open(data, done) end) end },
          { "World map", map }, { "Bestiary", bestiary },
          { "Inventory", function() inventory(data, done) end }, { "Shop", function() shop(data, done) end },
          { "Inn (5g)", function() C.rest(data) done() R.open(data, done) end } }, { "zone_" .. z.id }, false, 3, true)
end

return R
