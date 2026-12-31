local ConfirmBox = require("ui/widget/confirmbox")
local DataStorage = require("datastorage")
local InfoMessage = require("ui/widget/infomessage")
local InputDialog = require("ui/widget/inputdialog")
local SpinWidget = require("ui/widget/spinwidget")
local UIManager = require("ui/uimanager")
local P = require("sqprefs")
local Storage = require("sqstorage")

local function note(text) UIManager:show(InfoMessage:new{ text = text }) end

local S = {}

local function pickPreset(data, choose, done)
    local list = {}
    for _, name in ipairs{ "Minimal", "Balanced", "Cozy", "Hardcore" } do list[#list+1] = { name, P.presets[name] } end
    for name, v in pairs(data.settings.saved or {}) do list[#list+1] = { name, v } end
    choose("Preset", list, function(v) P.apply(data, v) done() end)
end

function S.firstRun(data, choose, done)
    choose("Welcome to StudyQuest", { { "Full RPG", false }, { "Just tasks and clock", true } }, function(plain)
        data.settings.setup, data.settings.plain = true, plain
        done()
        if not plain then pickPreset(data, choose, done) end
    end)
end

-- reopen rebuilds the home screen after layout changes
function S.open(data, choose, done, reopen)
    local s = data.settings
    local function toggle(key, label)
        return { label .. (s[key] and ": on" or ": off"), function() s[key] = not s[key] done() S.open(data, choose, done, reopen) end }
    end
    local function slider(key, label, default, max, step)
        return { label .. ": " .. (s[key] or default), function()
            UIManager:show(SpinWidget:new{ title_text = label, value = s[key] or default, value_min = key == "penalty" and 0 or 25,
                value_max = max, value_step = step, callback = function(spin) s[key] = spin.value done() end })
        end }
    end
    local function widgets()
        local list = {}
        for _, key in ipairs(P.order(data)) do
            local hidden = s.hidden and s.hidden[key]
            list[#list+1] = { key .. (hidden and " (hidden)" or ""), function()
                choose(key, { { hidden and "Show" or "Hide", 0 }, { "Move up", -1 }, { "Move down", 1 } }, function(v)
                    if v == 0 then
                        s.hidden = s.hidden or {}
                        s.hidden[key] = not hidden or nil
                    else P.move(data, key, v) end
                    done()
                    widgets()
                end)
            end }
        end
        choose("Home widgets", list, function(fn) fn() end)
    end
    local function themes()
        local list = {}
        for _, name in ipairs{ "Classic", "Compact", "Big", "Gallery" } do list[#list+1] = { name, P.themes[name] } end
        list[#list+1] = { "Import theme file", "import" }
        choose("Theme", list, function(v)
            if v == "import" then
                v = P.readTheme(DataStorage:getDataDir() .. "/studyquest_theme.lua")
                if not v then return note("Put a valid studyquest_theme.lua in the koreader folder.") end
            end
            s.theme = v
            done()
            reopen()
        end)
    end
    local backup = DataStorage:getDataDir() .. "/studyquest_backup.lua"
    local rows = {
        toggle("plain", "Plain mode (no game)"),
        { "Presets", function() pickPreset(data, choose, done) end },
        { "Save current as preset", function()
            local d
            d = InputDialog:new{ title = "Preset name", buttons = { {
                { text = "Cancel", id = "close", callback = function() UIManager:close(d) end },
                { text = "Save", is_enter_default = true, callback = function()
                    if d:getInputText() ~= "" then P.save(data, d:getInputText()) done() end
                    UIManager:close(d)
                end },
            } } }
            UIManager:show(d)
            d:onShowKeyboard()
        end },
        slider("diff", "Monster strength %", 100, 200, 5), slider("xp", "XP %", 100, 200, 25),
        slider("gold", "Gold %", 100, 200, 25), slider("ecost", "Fight energy cost %", 100, 200, 25),
        slider("penalty", "Missed boss penalty (gold)", 10, 100, 5),
        { "Home widgets", widgets }, { "Theme", themes },
        { (s.h24 and "Clock: 24-hour" or "Clock: 12-hour"), function() s.h24 = not s.h24 done() end },
        toggle("carry", "Carry over late tasks"),
        { s.landscape and "Use portrait" or "Use landscape", function() s.landscape = not s.landscape done() reopen() end },
        { "Export backup", function() note(Storage.write(backup, data) and "Saved to " .. backup or "Export failed.") end },
        { "Import backup", function()
            local f = io.open(backup)
            if not f then return note("No backup at " .. backup) end
            f:close()
            UIManager:show(ConfirmBox:new{ text = "Replace everything with the backup?", ok_callback = function()
                local saved, _, newer = Storage.load(backup)
                if newer then return note("That backup is from a newer version.") end
                for key in pairs(data) do data[key] = nil end
                for key, v in pairs(saved) do data[key] = v end
                done()
                reopen()
            end })
        end },
        { "Reset all data", function()
            UIManager:show(ConfirmBox:new{ text = "Erase all StudyQuest data?", ok_callback = function()
                for key in pairs(data) do data[key] = nil end
                for key, v in pairs(Storage.defaults()) do data[key] = v end
                done()
                reopen()
            end })
        end },
    }
    choose("Settings", rows, function(fn) fn() end)
end

return S
