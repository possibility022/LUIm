--- The pages of the way "Step by Step" that belong to a module, and the last page of both ways, which says what "Install" will do.
---
--- A module gets its page by itself, with a switch and a picture. What the page asks for is in `info.choices` of the module: only what changes how things look or
--- feel, because everything else is in the settings window. An entry is a row of the toolkit (see ui/README.md) without `get` and `set`, and with
---   key                   the name of the setting in the profile, or
---   read(settings), set(settings, value)   for a setting that is deeper in there, or for several at once
--- `disabled(settings)` and `hidden()` are optional. The picture is `info.drawPreview` or `info.drawLayout`, see pages.lua.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UI = LUIm.UI
local Pixel = UI.Pixel
local Installer = LUIm.Installer ---@type LUImInstaller

local CreateFrame, ipairs, min, pairs = CreateFrame, ipairs, math.min, pairs

local GREATEST_HEIGHT = 300 -- of a picture, so that the choices below it are on the page too

-- ####################################################################################################################
-- ##### Modules ######################################################################################################
-- ####################################################################################################################

local function CreatePicture(parent, module)
	local frame = CreateFrame("Frame", nil, parent)
	local canvas = Installer.CreateCanvas(frame)
	canvas:SetPoint("TOP", frame, "TOP", 0, 0)
	local object = {frame = frame, canvas = canvas}
	function object:Refresh()
		if self.width then canvas:DrawModule(self.width, module) end
	end
	function object:Measure(width)
		self.width = Pixel:Floor(frame, min(width, GREATEST_HEIGHT * UIParent:GetWidth() / UIParent:GetHeight()))
		self:Refresh()
		return canvas:GetHeight()
	end
	return object
end

local function CreateChoice(module, choice)
	local row = {}
	for key, value in pairs(choice) do row[key] = value end
	row.get = function()
		local settings = Installer.GetChosenSettings(module)
		if choice.read then return choice.read(settings) end
		return settings[choice.key]
	end
	row.set = function(value) Installer.ChooseSetting(module, choice, value) end
	row.disabled = function()
		return not Installer.IsModuleChosen(module) or choice.disabled ~= nil and choice.disabled(Installer.GetChosenSettings(module))
	end
	return row
end

local function CreateModulePage(module)
	local info = module.info
	local rows = {{
		kind = "toggle", name = L["Use this module"], wide = true,
		get = function() return Installer.IsModuleChosen(module) end, set = function(wanted) Installer.ChooseModule(module, wanted) end,
	}}
	if info.drawPreview or info.drawLayout or info.getAreas then
		rows[2] = {kind = "custom", create = function(parent) return CreatePicture(parent, module) end}
	end
	local sections = {{rows = rows}}
	if info.choices then
		local choices = {}
		for i, choice in ipairs(info.choices) do choices[i] = CreateChoice(module, choice) end
		sections[2] = {title = L["Look and feel"], note = L["The settings have much more."], rows = choices}
	end
	return {
		id = "module:" .. module.name, title = info.title, desc = info.desc, sections = sections,
		isSkipped = function() return not Installer.IsModuleChosen(module) end,
	}
end

local modulePages

--- The pages of the modules, made once: the client cannot free the pictures.
---@return table[]
function Installer:GetModulePages()
	if not modulePages then
		modulePages = {}
		for i, module in ipairs(LUIm.modules) do modulePages[i] = CreateModulePage(module) end
	end
	return modulePages
end

-- ####################################################################################################################
-- ##### Last Page ####################################################################################################
-- ####################################################################################################################

local function CreateSummary()
	local sections = {}
	for _, page in ipairs(Installer.pages) do
		if page.summary then
			sections[#sections + 1] = {
				title = page.title, hidden = function() return page.summary() == nil end,
				rows = {{kind = "text", text = function() return page.summary() or "" end}},
			}
		end
	end
	sections[#sections + 1] = {hidden = function() return LUIm.isNew end, rows = {{
		kind = "text", text = function() return L["All settings in the profile \"%s\" are replaced. To keep them, make a new profile first."]:format(LUIm.db:GetCurrentProfile()) end,
	}}}
	return sections
end

Installer.lastPage = {id = "done", title = L["Ready"], desc = L["This is what \"Install\" does now. /luim opens all settings afterwards."], sections = CreateSummary}
