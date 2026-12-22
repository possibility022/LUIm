-- Run from the repository root with Lua 5.1: turning modules on and off, their events and errors in them.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Addon = dofile("tests/fixtures/addon.lua")
local game = Addon({savedVariables = {profileKeys = {["Player - Realm"] = "Default"}, profiles = {Default = {modules = {Off = false}}}}})
local LUIm, ui = game.LUIm, game.ui

local log = {}
local function Log(text) log[#log + 1] = text end
local function TakeLog()
	local text = table.concat(log, " ")
	log = {}
	return text
end
local function NewModule(name, info)
	info = info or {}
	info.title = name
	local module = LUIm:NewModule(name, info)
	function module:OnEnable() Log(name .. "+") end
	function module:OnDisable() Log(name .. "-") end
	function module:OnProfileChanged() Log(name .. "*") end
	return module
end

-- ##### Startup ######################################################################################################
local first = NewModule("First", {defaults = {profile = {size = 5, colors = {bar = "red"}}}})
local broken = NewModule("Broken")
function broken:OnEnable() Log("Broken+") error("broken module") end
local last = NewModule("Last")
local off = NewModule("Off")
local optional = NewModule("Optional", {enabled = false})
local seenDatabase
function last:OnEnable()
	Log("Last+")
	seenDatabase = self.db.profile ~= nil
end
Check(not pcall(LUIm.NewModule, LUIm, "First", {title = "First"}), "a name can be used once")
Check(LUIm:GetModule("Last") == last and LUIm:GetModule("Nothing") == nil, "modules are found by name")
ui.Fire("ADDON_LOADED", "LUIm")
Check(TakeLog() == "" and first.db.profile.size == 5, "settings are there before anything is turned on")
ui.Fire("PLAYER_LOGIN")
Check(TakeLog() == "First+ Broken+ Last+", "modules start in the order they were made, without those that are off")
Check(seenDatabase, "with their settings")
Check(#ui.errors == 1 and ui.errors[1]:find("broken module"), "an error in one module is reported and does not stop the others")
Check(not off.enabled and not off:IsWanted() and not optional.enabled, "a module can be off by profile and by default")

-- ##### On and off ###################################################################################################
first:SetEnabled(false)
Check(TakeLog() == "First-" and not first.enabled and LUIm.db.profile.modules.First == false, "turning off")
first:SetEnabled(false)
Check(TakeLog() == "", "nothing happens twice")
first:SetEnabled(true)
optional:SetEnabled(true)
Check(TakeLog() == "First+ Optional+" and optional.enabled, "turning on")
broken.OnDisable = function() error("cannot stop") end
broken:SetEnabled(false)
Check(not broken.enabled and #ui.errors == 2, "a module is off also when its OnDisable fails")

-- ##### Events #######################################################################################################
local heard = {}
function first:PLAYER_LEVEL_UP(event, level) heard[#heard + 1] = event .. level .. tostring(self == first) end
function first:OnZone() heard[#heard + 1] = "zone" end
first:RegisterEvent("PLAYER_LEVEL_UP")
first:RegisterEvent("ZONE_CHANGED", "OnZone")
first:RegisterEvent("BAG_UPDATE", function(module, event, bag) heard[#heard + 1] = module.name .. event .. bag end)
ui.Fire("PLAYER_LEVEL_UP", 7)
ui.Fire("ZONE_CHANGED")
ui.Fire("BAG_UPDATE", 3)
Check(table.concat(heard, " ") == "PLAYER_LEVEL_UP7true zone FirstBAG_UPDATE3", "events arrive at a method or a function")
first:UnregisterEvent("ZONE_CHANGED")
ui.Fire("ZONE_CHANGED")
Check(#heard == 3, "an event can be left again")
local colors = 0
LUIm.RegisterCallback(first, "ColorsChanged", function() colors = colors + 1 end)
LUIm:SetColor("MANA", 0, 0, 0)
first:SetEnabled(false)
LUIm:SetColor("MANA", 1, 1, 1)
ui.Fire("PLAYER_LEVEL_UP", 8)
ui.Fire("BAG_UPDATE", 3)
Check(#heard == 3 and colors == 1, "a module that is off hears neither events nor callbacks")
Check(not pcall(first.RegisterEvent, first, "ZONE_CHANGED"), "and cannot register events")
first:SetEnabled(true)
ui.Fire("PLAYER_LEVEL_UP", 9)
Check(#heard == 3, "events are registered anew with the next OnEnable")
first:RegisterEvent("PLAYER_LEVEL_UP")
last:RegisterEvent("PLAYER_LEVEL_UP", function() error("broken event") end)
ui.Fire("PLAYER_LEVEL_UP", 10)
Check(#heard == 4 and #ui.errors == 3, "an error in one module's event does not reach another module")
TakeLog()

-- ##### Profiles #####################################################################################################
first.db.profile.size = 9
first.db.profile.colors.bar = "blue"
LUIm.db:SetProfile("Second")
-- Broken was turned off in the first profile only.
Check(TakeLog() == "First* Broken+ Last* Off+ Optional-", "a profile turns modules on and off and tells those that stay")
Check(first.db.profile.size == 5 and first.db.profile.colors.bar == "red", "a module has settings of its own in each profile")
LUIm.db:CopyProfile("Default")
Check(TakeLog() == "First* Last* Off- Optional+" and first.db.profile.size == 9, "copying a profile")
LUIm.db:ResetProfile()
Check(TakeLog() == "First* Broken+ Last* Off+ Optional-" and first.db.profile.size == 5, "resetting a profile")
LUIm.db:SetProfile("Default")
Check(first.db.profile.size == 9 and first.db.profile.colors.bar == "blue", "the first profile is as it was")
TakeLog()

-- ##### Modules that come late #######################################################################################
local late = NewModule("Late", {defaults = {profile = {value = 1}}})
Check(late.db.profile.value == 1 and TakeLog() == "", "a late module gets its settings, but can still be written")
ui.Update(0)
Check(TakeLog() == "Late+", "then it is turned on")

-- ##### Before the login #############################################################################################
local early = Addon()
local module = early.LUIm:NewModule("Early", {title = "Early"})
early.ui.Fire("ADDON_LOADED", "LUIm")
early.LUIm.db:SetProfile("Another")
Check(not module.enabled and #early.ui.errors == 0, "a profile chosen before the login does not start anything")

print("Module checks passed: " .. passed)
