--- The settings window. It is made when it is opened for the first time; the other files of options/ describe its pages.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UI = LUIm.UI

local ipairs = ipairs

---@class LUImOptions
---@field window UIWindow? @ once it was opened
local Options = {}
LUIm.Options = Options

local function CreateGroups()
	local groups = {{title = L["Settings"], pages = {
		Options.CreateGeneralPage(), Options.CreateColorsPage(), Options.CreateModulesPage(), Options.CreateProfilesPage(),
	}}}
	local own = {}
	for _, module in ipairs(LUIm.modules) do
		if module.info.options then own[#own + 1] = Options.CreateModulePage(module) end
	end
	if #own > 0 then groups[2] = {title = L["Modules"], pages = own} end
	return groups
end

local function Create()
	local window
	window = UI:CreateSettingsWindow({
		name = "Options", title = "LUIm", version = C_AddOns.GetAddOnMetadata(LUIm.name, "Version"), groups = CreateGroups(),
		footer = {right = {{text = L["Done"], style = "Primary", onClick = function() window:Hide() end}}},
	})
	Options.window = window
	-- Rows ask for their values when they are shown, so only what is open now has to be told.
	LUIm.RegisterCallback(Options, "ProfileChanged", function() window:RefreshPage() end)
	LUIm.RegisterCallback(Options, "OptionsChanged", function() window:RefreshPage() end)
end

function Options:Toggle()
	if not self.window then Create() end
	self.window:Toggle()
end
