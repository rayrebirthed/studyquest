local Blitbuffer = require("ffi/blitbuffer")
local ButtonDialog = require("ui/widget/buttondialog")
local CenterContainer = require("ui/widget/container/centercontainer")
local ConfirmBox = require("ui/widget/confirmbox")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local GestureRange = require("ui/gesturerange")
local InfoMessage = require("ui/widget/infomessage")
local InputContainer = require("ui/widget/container/inputcontainer")
local InputDialog = require("ui/widget/inputdialog")
local DataStorage = require("datastorage")
local Prefs = require("sqprefs")
local Settings = require("sqsettings")
local SpinWidget = require("ui/widget/spinwidget")
local Widget = require("ui/widget/widget")
local Menu = require("ui/widget/menu")
local MultiInputDialog = require("ui/widget/multiinputdialog")
local TextWidget = require("ui/widget/textwidget")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local _ = require("gettext")
local Tasks = require("sqtasks")
local Game = require("sqgame")
local RPG = require("sqrpg")
local Screen = Device.screen

local UI = {}

local function now(data) return os.date(data.settings.h24 and "%H:%M" or "%I:%M %p") end
local function untilMinute() return 61 - os.date("*t").sec end

-- run fn every minute until stopped
local function ticker(fn)
    local function tick() fn() UIManager:scheduleIn(untilMinute(), tick) end
    UIManager:scheduleIn(untilMinute(), tick)
    return function() UIManager:unschedule(tick) end,
        function() UIManager:unschedule(tick) tick() end
end

-- rotates if asked to; returns a function that puts the screen back
local function orient(data)
    local previous = Screen:getRotationMode()
    if not data.settings.landscape or previous % 2 == 1 then return function() end end
    Screen:setRotationMode(Screen.DEVICE_ROTATED_CLOCKWISE)
    return function()
        Screen:setRotationMode(previous)
        UIManager:setDirty("all", "full")
    end
end

local Analog = Widget:extend{ size = 300 }
function Analog:getSize() return { w = self.size, h = self.size } end
function Analog:paintTo(bb, x, y)
    local r, cx, cy = self.size / 2, x + self.size / 2, y + self.size / 2
    local function dot(angle, len, w)
        bb:paintRect(math.floor(cx + math.sin(angle) * len - w / 2), math.floor(cy - math.cos(angle) * len - w / 2), w, w, Blitbuffer.COLOR_BLACK)
    end
    for i = 0, 11 do dot(i * math.pi / 6, r - 8, i % 3 == 0 and 12 or 6) end
    local t = os.date("*t")
    for _, hand in ipairs{ { (t.hour % 12 + t.min / 60) * math.pi / 6, r * 0.5, 10 }, { t.min * math.pi / 30, r * 0.8, 6 } } do
        for len = 0, hand[2], 2 do dot(hand[1], len, hand[3]) end
    end
end

local function face(data)
    local style = Prefs.theme(data).clock
    if style == "analog" then return Analog:new{ size = math.floor(math.min(Screen:getWidth(), Screen:getHeight()) * 0.65) } end
    if style == "large" then
        return TextWidget:new{ text = os.date(data.settings.h24 and "%H:%M" or "%I:%M"), face = Font:getFace("cfont", 160), bold = true }
    end
    return TextWidget:new{ text = now(data), face = Font:getFace("cfont", 72), bold = true }
end

local ClockScreen = InputContainer:extend{ covers_fullscreen = true }

function ClockScreen:init()
    self.dimen = Screen:getSize()
    self.ges_events = { TapClose = { GestureRange:new{ ges = "tap", range = self.dimen } } }
    self:build()
end

function ClockScreen:build()
    self[1] = FrameContainer:new{
        background = Blitbuffer.COLOR_WHITE, bordersize = 0, padding = 0,
        CenterContainer:new{ dimen = self.dimen, VerticalGroup:new{
            face(self.data),
            TextWidget:new{ text = os.date("%A, %d %B %Y"), face = Font:getFace("cfont", 22) },
        } },
    }
end

function ClockScreen:onTapClose() UIManager:close(self) return true end
function ClockScreen:onCloseWidget() self.stop() UIManager:setDirty(nil, "full") end

function UI.clock(plugin)
    local restore = orient(plugin.data)
    local w = ClockScreen:new{ data = plugin.data }
    local stop, again = ticker(function() w:build() UIManager:setDirty(w, "ui") end)
    local previous = plugin.refresh
    w.stop = function()
        stop()
        restore()
        plugin.refresh = previous
        if previous then previous() end
    end
    plugin.refresh = again
    UIManager:show(w, "full")
end

local function choose(title, options, fn)
    local d
    local rows = {}
    for _, o in ipairs(options) do
        rows[#rows+1] = { { text = o[1], callback = function() UIManager:close(d) fn(o[2]) end } }
    end
    d = ButtonDialog:new{ title = title, buttons = rows }
    UIManager:show(d)
end

local function edit(plugin, task, done)
    local t = task or { title = "", tags = "", notes = "", due = Tasks.today() }
    local d
    d = MultiInputDialog:new{
        title = task and _("Edit task") or _("New task"),
        fields = {
            { text = t.title, hint = _("Title") },
            { text = t.due, hint = _("Due YYYY-MM-DD") },
            { text = t.tags, hint = _("Subject / tags") },
            { text = t.notes, hint = _("Notes") },
        },
        buttons = { {
            { text = _("Cancel"), id = "close", callback = function() UIManager:close(d) end },
            { text = _("Save"), callback = function()
                local f = d:getFields()
                if f[1] == "" or not Tasks.validDate(f[2]) then
                    UIManager:show(InfoMessage:new{ text = _("Enter a title and a date like 2027-01-05.") })
                    return
                end
                local v = { title = f[1], due = f[2], tags = f[3], notes = f[4] }
                if task then for k, x in pairs(v) do task[k] = x end
                else Tasks.add(plugin.data, v) end
                UIManager:close(d)
                done()
            end },
        } },
    }
    UIManager:show(d)
    d:onShowKeyboard()
end

local function actions(plugin, t, view, done)
    local data, today = plugin.data, Tasks.today()
    local function set(key, title, opts)
        return { title, function() choose(title, opts, function(v) t[key] = v done() end) end }
    end
    local levels = { { _("Low / Easy"), 1 }, { _("Medium"), 2 }, { _("High / Hard"), 3 } }
    local options = {
        { t.done and _("Undo") or _("Complete"), function()
            if t.done then Game.undo(data, t.id) else Game.complete(data, t.id, today) end
            done()
        end },
        { _("Edit"), function() edit(plugin, t, done) end },
        -- locked once done, so rewards stay matched
        not t.done and set("difficulty", _("Difficulty"), levels) or { _("Difficulty locked (done)"), function() end },
        set("priority", _("Priority"), levels),
        set("repeat", _("Repeat"), { { _("Never"), "none" }, { _("Daily"), "daily" }, { _("Weekly"), "weekly" } }),
        { _("Move up"), function() Tasks.move(data, t.id, -1, view, today) done() end },
        { _("Move down"), function() Tasks.move(data, t.id, 1, view, today) done() end },
        { _("Delete"), function()
            UIManager:show(ConfirmBox:new{ text = _("Delete this task?"), ok_callback = function() Tasks.delete(data, t.id) done() end })
        end },
    }
    local function ask(title, fn)
        local d
        d = InputDialog:new{ title = title, buttons = { {
            { text = _("Cancel"), id = "close", callback = function() UIManager:close(d) end },
            { text = _("Add"), is_enter_default = true, callback = function()
                if d:getInputText() ~= "" then fn(d:getInputText()) end
                UIManager:close(d)
                done()
            end },
        } } }
        UIManager:show(d)
        d:onShowKeyboard()
    end
    local function subtasks()
        local list = {}
        for _, s in ipairs(t.subs or {}) do
            list[#list+1] = { (s.done and "[x] " or "[ ] ") .. s.title, function() s.done = not s.done or nil done() subtasks() end }
        end
        list[#list+1] = { _("+ Add subtask"), function()
            ask(_("Subtask"), function(title) t.subs = t.subs or {} table.insert(t.subs, { title = title }) end)
        end }
        list[#list+1] = { _("Remove finished"), function()
            for i = #(t.subs or {}), 1, -1 do if t.subs[i].done then table.remove(t.subs, i) end end
            done()
        end }
        choose(t.title, list, function(fn) fn() end)
    end
    local function number(title, key, max, after)
        UIManager:show(SpinWidget:new{ title_text = title, value = t[key] or 2, value_min = 1, value_max = max, value_step = 1,
            callback = function(spin) t[key] = spin.value if after then after() end done() end })
    end
    table.insert(options, 3, { _("Subtasks"), subtasks })
    table.insert(options, 4, { _("Estimate (minutes)"), function() number(_("Minutes"), "estimate", 600) end })
    table.insert(options, 5, { _("Repeat every N days"), function()
        number(_("Days"), "every", 90, function() t["repeat"] = "custom" end)
    end })
    table.insert(options, 6, { _("Save as template"), function()
        data.templates = data.templates or {}
        table.insert(data.templates, Tasks.copyFields(t))
        done()
    end })
    local info = string.format("%s\nDue %s  D%d P%d  %s\n%s\n%s", t.title, t.due, t.difficulty, t.priority, t["repeat"], t.tags, t.notes)
    choose(info, options, function(fn) fn() end)
end

function UI.home(plugin)
    local data = plugin.data
    local view, menu, stop, again = "today"
    local names = { today = _("Today"), upcoming = _("Upcoming"), overdue = _("Overdue"), done = _("History") }
    local items
    local picked -- nil unless selecting tasks to delete
    local restore = orient(data)
    local function note(text)
        if text then UIManager:show(InfoMessage:new{ text = text }) end
    end
    local function settle()
        local text
        if data.focus and Game.remaining(data, os.time()) == 0 then text = Game.finish(data, os.time()) end
        local boss = Game.sync(data, Tasks.today())
        if text and boss then text = text .. "\n" .. boss end
        if data.settings.plain then boss = nil end
        return text or boss
    end
    local function redraw()
        local text = settle()
        if text then plugin:save() note(text) end
        menu:switchItemTable(now(data) .. "  " .. os.date("%a %d %b"), items(), -1)
    end
    local function done()
        local text = settle()
        plugin:save()
        redraw()
        note(text)
    end
    local function focusMenu()
        if data.focus then
            choose(_("Session running"), { { data.focus.rest and _("End break") or _("Finish now"), 1 }, { _("Cancel session"), 2 } }, function(v)
                if v == 1 then note(Game.finish(data, os.time())) else data.focus = nil end
                done()
            end)
            return
        end
        local starts = { { _("Pomodoro 25 min"), 25 }, { _("Long 50 min"), 50 }, { _("Break 5 min"), "rest" }, { _("Stopwatch"), "watch" }, { _("Custom"), "custom" } }
        local last = data.last_focus
        if last then table.insert(starts, 1, { _("Repeat last: ") .. (last.minutes and last.minutes .. " min" or _("stopwatch")), "last" }) end
        choose(_("Start focus"), starts, function(v)
            if v == "last" then
                Game.start(data, os.time(), last.minutes, nil, nil, last.brk)
                return done()
            end
            if v == "rest" then Game.start(data, os.time(), 5, nil, true) return done() end
            local minutes, brk = v ~= "watch" and v or nil, nil
            local function link()
            local links = { { _("No task"), false } }
            for _, t in ipairs(Tasks.view(data, "today", Tasks.today())) do
                if not t.done and #links < 7 then links[#links+1] = { t.title, t.id } end
            end
            choose(_("Link a task"), links, function(id)
                data.last_focus = { minutes = minutes, brk = brk }
                Game.start(data, os.time(), minutes, id or nil, nil, brk)
                done()
            end)
            end
            if v ~= "custom" then return link() end
            local d
            d = MultiInputDialog:new{
                title = _("Custom timer"),
                fields = {
                    { description = _("Hours"), text = "0", input_type = "number" },
                    { description = _("Minutes"), text = "25", input_type = "number" },
                    { description = _("Break after, in minutes (Pomodoro; 0 = none)"), text = "0", input_type = "number" },
                },
                buttons = { {
                    { text = _("Cancel"), id = "close", callback = function() UIManager:close(d) end },
                    { text = _("Next"), callback = function()
                        local f = d:getFields()
                        local total = math.floor((tonumber(f[1]) or 0) * 60 + (tonumber(f[2]) or 0))
                        local rest = math.floor(tonumber(f[3]) or 0)
                        if total < 1 or total > 720 or rest < 0 or rest > 120 then
                            return note(_("Use 1 minute to 12 hours, and a break up to 120 minutes."))
                        end
                        minutes, brk = total, rest > 0 and rest or nil
                        UIManager:close(d)
                        link()
                    end },
                } },
            }
            UIManager:show(d)
            d:onShowKeyboard()
        end)
    end
    local function focusLabel()
        local f = data.focus
        if not f then return _("Start focus / timer"), "" end
        local left = Game.remaining(data, os.time())
        local mins = left and math.ceil(left / 60) or math.floor((os.time() - f.start) / 60)
        return f.rest and _("Break") or _("Focusing"), mins .. (left and " min left" or " min")
    end
    items = function()
        local today, theme = Tasks.today(), Prefs.theme(data)
        local hp, left = Game.boss(data, today)
        local lv, xp, nxt = Game.level(data)
        local g = data.game
        local label, value = focusLabel()
        local function progress()
            local mins, wins = 0, 0
            for i = 0, 6 do
                local day = Tasks.addDays(today, -i)
                mins = mins + (g.focus[day] or 0)
                if g.won[day] then wins = wins + 1 end
            end
            local total = 0
            for _ in pairs(g.won) do total = total + 1 end
            note(string.format("Last 7 days: %d bosses, %d focus min\nBosses ever: %d\nStreak: %d", wins, mins, total, Game.streak(data, today)))
        end
        if picked then
            local shown, count, rows = Tasks.view(data, view, today), 0, {}
            for _, t in ipairs(shown) do
                if picked[t.id] then count = count + 1 end
                rows[#rows+1] = { text = (picked[t.id] and "[x] " or "[ ] ") .. t.title, mandatory = t.due, callback = function()
                    picked[t.id] = not picked[t.id] or nil
                    redraw()
                end }
            end
            local head = {
                { text = _("Delete selected (") .. count .. ")", callback = function()
                    if count == 0 then return end
                    UIManager:show(ConfirmBox:new{ text = string.format(_("Delete %d tasks?"), count), ok_callback = function()
                        for id in pairs(picked) do Tasks.delete(data, id) end
                        picked = nil
                        done()
                    end })
                end },
                { text = count == #shown and _("Select none") or _("Select all"), callback = function()
                    local all = count ~= #shown
                    picked = {}
                    if all then for _, t in ipairs(shown) do picked[t.id] = true end end
                    redraw()
                end },
                { text = _("Cancel"), callback = function() picked = nil redraw() end },
            }
            for _, row in ipairs(rows) do head[#head+1] = row end
            return head
        end
        local next_task = Tasks.nextTask(data, today)
        local widgets = {
            next = { text = _("▶ Start next: ") .. (next_task and next_task.title or _("nothing left")),
              mandatory = next_task and next_task.estimate and next_task.estimate .. " min" or "", callback = function()
                if not next_task then return end
                if data.focus then return note(_("A session is already running.")) end
                Game.start(data, os.time(), next_task.estimate or 25, next_task.id)
                done()
            end },
            boss = { text = hp == 0 and _("No boss: add a task for today") or left == 0 and _("Boss defeated!") or _("Daily boss"),
              mandatory = hp > 0 and (left .. "/" .. hp .. " HP") or "", callback = progress },
            stats = { text = string.format("Lv %d  XP %d/%d  EN %d  G %d", lv, xp, nxt, g.energy, g.gold), callback = progress },
            focus = { text = label, mandatory = value, callback = focusMenu },
            adventure = { text = _("Adventure"), mandatory = "EN " .. g.energy, callback = function() RPG.open(data, done) end },
        }
        local list = {}
        for _, key in ipairs(Prefs.order(data)) do
            local game_only = key == "boss" or key == "stats" or key == "adventure"
            if not (data.settings.hidden or {})[key] and not (data.settings.plain and game_only) then
                list[#list+1] = widgets[key]
            end
        end
        list[#list+1] = { text = _("Full-screen clock"), callback = function() stop() UI.clock(plugin) end }
        list[#list+1] = { text = _("+ From template"), callback = function()
            local rows = {}
            for i, tpl in ipairs(data.templates or {}) do if i <= 12 then rows[#rows+1] = { tpl.title, tpl } end end
            if #rows == 0 then return note(_("Open a task and choose Save as template first.")) end
            choose(_("Template"), rows, function(tpl) Tasks.add(data, Tasks.copyFields(tpl)) done() end)
        end }
        for _, item in ipairs{
            { text = _("View: ") .. names[view], mandatory = "▼", callback = function()
                choose(_("View"), { { names.today, "today" }, { names.upcoming, "upcoming" }, { names.overdue, "overdue" }, { names.done, "done" } },
                    function(v) view = v redraw() end)
            end },
            { text = _("Delete several…"), callback = function() picked = {} redraw() end },
            { text = _("+ Quick add"), callback = function()
                local d
                d = InputDialog:new{ title = _("Task for today"), buttons = { {
                    { text = _("Cancel"), id = "close", callback = function() UIManager:close(d) end },
                    { text = _("Add"), is_enter_default = true, callback = function()
                        local title = d:getInputText()
                        if title ~= "" then Tasks.add(data, { title = title }) end
                        UIManager:close(d)
                        done()
                    end },
                } } }
                UIManager:show(d)
                d:onShowKeyboard()
            end },
            { text = _("+ Add task"), callback = function() edit(plugin, nil, done) end },
        } do list[#list+1] = item end
        for _, t in ipairs(Tasks.view(data, view, Tasks.today())) do
            list[#list+1] = {
                text = (t.done and theme.done or theme.todo) .. t.title,
                mandatory = view == "today" and (t.due < Tasks.today() and "late" or "") or (t.done or t.due),
                callback = function() actions(plugin, t, view, done) end,
            }
        end
        list[#list+1] = { text = _("Settings"), callback = function()
            Settings.open(data, choose, done, function() UIManager:close(menu) UI.home(plugin) end)
        end }
        return list
    end
    menu = Menu:new{
        title = "StudyQuest", item_table = {}, covers_fullscreen = true,
        is_borderless = true, is_popout = false, items_per_page = math.floor(Prefs.theme(data).rows * (Screen:getWidth() > Screen:getHeight() and 0.7 or 1)),
        items_font_size = Prefs.theme(data).font,
        width = Screen:getWidth(), height = Screen:getHeight(),
    }
    menu.onMenuSelect = function(_, item) item.callback() return true end
    menu.close_callback = function() UIManager:close(menu) end
    menu.onCloseWidget = function(m) stop() plugin.refresh = nil Menu.onCloseWidget(m) restore() end
    stop, again = ticker(redraw)
    -- restarts the timer after the clock screen or a suspend
    plugin.refresh = again
    redraw()
    UIManager:show(menu)
    if not data.settings.setup then Settings.firstRun(data, choose, done) end
end

return UI
