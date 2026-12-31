local DataStorage = require("datastorage")
local Dispatcher = require("dispatcher")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local ffiUtil = require("ffi/util")
local InfoMessage = require("ui/widget/infomessage")
local _ = require("gettext")

local Storage = require("sqstorage")

local Plugin = WidgetContainer:extend{ name = "studyquest", is_doc_only = false }

function Plugin:init()
    self.path_save = DataStorage:getSettingsDir() .. "/studyquest.lua"
    Dispatcher:registerAction("studyquest_open", { category = "none", event = "StudyQuestOpen", title = _("StudyQuest: home"), general = true })
    Dispatcher:registerAction("studyquest_clock", { category = "none", event = "StudyQuestClock", title = _("StudyQuest: clock"), general = true })
    self.ui.menu:registerToMainMenu(self)
end

function Plugin:addToMainMenu(items)
    items.studyquest = { text = _("StudyQuest"), sorting_hint = "tools", callback = function() self:onStudyQuestOpen() end }
end

function Plugin:load()
    -- load once, so open screens share one table
    if self.data then return end
    local warning
    self.data, warning, self.read_only = Storage.load(self.path_save)
    if warning then UIManager:show(InfoMessage:new{ text = warning }) end
    -- keep a copy of the last good save
    if not self.read_only then Storage.write(self.path_save .. ".bak", self.data, ffiUtil.fsyncOpenedFile) end
end

function Plugin:save()
    if self.read_only then return end
    local ok, err = Storage.write(self.path_save, self.data, ffiUtil.fsyncOpenedFile)
    if not ok then UIManager:show(InfoMessage:new{ text = _("Could not save: ") .. tostring(err) }) end
end

function Plugin:onStudyQuestOpen()
    self:load()
    require("squi").home(self)
    return true
end

function Plugin:onStudyQuestClock()
    self:load()
    require("squi").clock(self)
    return true
end

function Plugin:onResume()
    if self.refresh then self.refresh() end
end

return Plugin
