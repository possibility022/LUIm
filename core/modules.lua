--- Modules: the parts of the addon the player can turn on and off. AGENTS.md shows how to write one.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)

local error, format, ipairs, setmetatable, type = error, string.format, ipairs, setmetatable, type

-- Whether a module is on, by name. Without an entry its own default counts.
LUIm.defaults.profile.modules = {}
LUIm.Sharing.core.modules = LUIm.Sharing.Map(function(name) return type(name) == "string" and LUIm:GetModule(name) and name or nil end,
	function(enabled) if type(enabled) == "boolean" then return enabled end end)

--- All modules in the order they were made.
---@type LUImModule[]
LUIm.modules = {}

---@class LUImModule
---@field name string
---@field info table
---@field db table @ an AceDB namespace, there before OnEnable runs. Always read module.db.profile anew: it is another table after a change of the profile
---@field enabled boolean
---@field OnSettingsLoaded function? @ (self) before the player is in the world, also when the module is off: for what the client reads that early
---@field OnEnable function? @ (self) make or show frames, register events
---@field OnDisable function? @ (self) hide everything; events and callbacks are removed afterwards
---@field OnProfileChanged function? @ (self) the module stays on, but all its settings may be others
local Module = {}
Module.__index = Module

-- ####################################################################################################################
-- ##### Creation #####################################################################################################
-- ####################################################################################################################

local started = false

-- Defaults are given to AceDB as they are.
local function OpenModuleDatabase(module)
	module.db = LUIm.db:RegisterNamespace(module.name, module.info.defaults)
end

---@param name string @ key in the saved settings, must never change
---@param info table @ {title, desc?, defaults? = {profile = {...}}, enabled? = false to start turned off, options? = sections of a settings page (see ui/README.md) or function(module) returning them, pages? = function(module) returning more pages below the one of the module, sharing? = rules for the settings in a text of the profile, trusted? = names of settings that sell or spend something or act on other players, both see sharing.lua, layouts? = {[id of a layout] = what it changes on the defaults}, drawLayout? = function(canvas, settings) for the picture in the installer, see installer/pages.lua, choices? and drawPreview? for its page there, see installer/steps.lua, preview? = {isShown = function(module), set = function(module, shown)} for a button at the lower edge of the settings window that shows what the module draws, see options/window.lua}
---@return LUImModule
function LUIm:NewModule(name, info)
	if self:GetModule(name) then error(format("LUIm: there is a module %q already", name), 2) end
	local module = setmetatable({name = name, info = info, enabled = false}, Module)
	self.modules[#self.modules + 1] = module
	if self.db then OpenModuleDatabase(module) end
	-- A module that comes later, from an addon loaded on demand, still has to get its functions.
	if started then C_Timer.After(0, function() LUIm:UpdateModules() end) end
	return module
end

---@param name string
---@return LUImModule?
function LUIm:GetModule(name)
	for _, module in ipairs(self.modules) do
		if module.name == name then return module end
	end
end

--- The player is in the world: turn on what is wanted.
function LUIm:StartModules()
	started = true
	self:UpdateModules()
end

-- ####################################################################################################################
-- ##### Turning On and Off ###########################################################################################
-- ####################################################################################################################

local function CallHook(module, hook)
	if module[hook] then LUIm.Call(module[hook], module) end
end

--- The saved settings are there.
function LUIm:OpenModuleDatabases()
	for _, module in ipairs(self.modules) do OpenModuleDatabase(module) end
	for _, module in ipairs(self.modules) do CallHook(module, "OnSettingsLoaded") end
end

local function Enable(module)
	module.enabled = true
	CallHook(module, "OnEnable")
end

local function Disable(module)
	module.enabled = false
	CallHook(module, "OnDisable")
	if module.eventFrame then module.eventFrame:UnregisterAllEvents() end
	LUIm.UnregisterAllCallbacks(module)
end

--- Turn modules on and off as the profile says. An error in one of them does not stop the others.
---@param profileChanged boolean? @ modules that stay on are told about it
function LUIm:UpdateModules(profileChanged)
	if not started then return end
	for _, module in ipairs(self.modules) do
		local wanted = module:IsWanted()
		if wanted and not module.enabled then
			Enable(module)
		elseif module.enabled and not wanted then
			Disable(module)
		elseif wanted and profileChanged then
			CallHook(module, "OnProfileChanged")
		end
	end
	self.callbacks:Fire("ModulesChanged")
end

--- Whether the player wants the module, by the current profile.
---@return boolean
function Module:IsWanted()
	local saved = LUIm.db.profile.modules[self.name]
	if saved == nil then return self.info.enabled ~= false end
	return saved
end

--- Turn the module on or off and remember it in the profile.
---@param enabled boolean
function Module:SetEnabled(enabled)
	LUIm.db.profile.modules[self.name] = enabled
	LUIm:UpdateModules()
end

-- ####################################################################################################################
-- ##### Events #######################################################################################################
-- ####################################################################################################################

local function OnEvent(frame, event, ...)
	local handler = frame.handlers[event]
	if type(handler) == "string" then handler = frame.module[handler] end
	handler(frame.module, event, ...)
end

--- Listen to an event of the game until the module is turned off. Register events in OnEnable.
---@param event string
---@param handler (string|function)? @ function(module, event, ...) or the name of a method, by default the one named like the event
function Module:RegisterEvent(event, handler)
	if not self.enabled then error("LUIm: a module can only register events while it is on", 2) end
	local frame = self.eventFrame
	if not frame then
		frame = CreateFrame("Frame")
		frame.module, frame.handlers = self, {}
		frame:SetScript("OnEvent", OnEvent)
		self.eventFrame = frame
	end
	frame.handlers[event] = handler or event
	frame:RegisterEvent(event)
end

---@param event string
function Module:UnregisterEvent(event)
	if self.eventFrame then self.eventFrame:UnregisterEvent(event) end
end
