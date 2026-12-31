local InfoMessage = require("ui/widget/infomessage")
local UIManager = require("ui/uimanager")
local C = require("sqcombat")
local M = require("sqcamp")
local Tasks = require("sqtasks")

local function note(text) UIManager:show(InfoMessage:new{ text = text }) end

return function(dialog, data, done, back)
    local r = C.rpg(data)
    local camp
    -- run an action, save, report, and stay on the same screen
    local function act(fn, screen, fail)
        return function()
            local result = fn()
            done()
            screen()
            if type(result) == "string" then note(result) elseif not result then note(fail or "You can't afford that yet.") end
        end
    end
    local function craft()
        local list = {}
        for _, rec in ipairs(M.recipes) do
            local need = rec.fish and rec.fish .. " fish" or rec.ore and rec.ore .. " ore" or rec.crystal .. " crystal"
            list[#list+1] = { C.item(rec.id).name .. " (" .. need .. ")", act(function() return M.craft(data, rec) end, craft) }
        end
        for _, slot in ipairs{ "weapon", "armour" } do
            local lv = r.up[slot] or 0
            list[#list+1] = { string.format("Upgrade %s +%d (%dg %d ore)", slot, lv + 1, 30 * (lv + 1), 2 * (lv + 1)),
                act(function() return M.upgrade(data, slot) end, craft, "Equip one first, or gather more (max +10).") }
        end
        for _, e in ipairs{ "fire", "light", "dark" } do
            list[#list+1] = { "Enchant " .. e .. " (5 crystal)", act(function() return M.enchant(data, e) end, craft) }
        end
        list[#list+1] = { "Back", camp }
        dialog(string.format("Forge. Fish %d  Ore %d  Crystal %d", r.mats.fish or 0, r.mats.ore or 0, r.mats.crystal or 0), list, nil, true)
    end
    local function skills()
        local list = {}
        for _, b in ipairs{ { "power", "+3 ATK" }, { "guard", "+3 DEF" }, { "vigour", "+15 HP" } } do
            list[#list+1] = { b[1] .. " " .. (r.skills[b[1]] or 0) .. " (" .. b[2] .. ")",
                act(function() return M.learn(data, b[1]) end, skills, "No points. Level up first.") }
        end
        list[#list+1] = { "Reset points", act(function() r.skills = {} return true end, skills) }
        list[#list+1] = { "Prestige (Lv 20)", act(function() return M.prestige(data) end, skills, "Reach level 20 first.") }
        list[#list+1] = { "Back", camp }
        dialog("Skill points: " .. M.points(data) .. "\nPrestige " .. r.prestige .. " (+10% stats each)", list, nil, true)
    end
    local function home()
        local list = {}
        for _, p in ipairs(M.pets) do
            local cost = r.pet == p.id and " ✓" or r.owned[p.id] and "" or " " .. p.price .. "g"
            list[#list+1] = { p.name .. cost, act(function() return M.adopt(data, p) end, home) }
        end
        list[#list+1] = { r.mount and "Horse ✓" or "Horse 300g (+1 gathering)",
            act(function() return M.buyOnce(data, "horse", 300) end, home, "Already yours, or not enough gold.") }
        local placed = {}
        for _, f in ipairs(M.furniture) do
            if r.owned[f.id] then placed[#placed+1] = f.name
            else list[#list+1] = { f.name .. " " .. f.price .. "g (+10 HP)", act(function() return M.buyOnce(data, f.id, f.price) end, home) } end
        end
        list[#list+1] = { "Back", camp }
        dialog("Your house: " .. (#placed > 0 and table.concat(placed, ", ") or "empty"), list, nil, true)
    end
    camp = function()
        local item, n = M.request(data, Tasks.today())
        local delivered = data.game.rewards["npc:" .. Tasks.today()]
        dialog(string.format("Camp. EN %d\nVillager wants %d %s: %s", data.game.energy or 0, n, item, delivered and "done today" or "60g, 30 XP"), {
            { "Fish (1)", act(function() return M.gather(data, "fish") end, camp) },
            { "Mine (1)", act(function() return M.gather(data, "mine") end, camp) },
            { "Deliver", act(function() return M.deliver(data, Tasks.today()) end, camp, "Not enough, or already done.") },
            { "Forge", craft }, { "Skills", skills }, { "Pets & house", home }, { "Back", back },
        }, nil, true)
    end
    camp()
end
