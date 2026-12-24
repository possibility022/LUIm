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

-- The module a page belongs to, by the id of the page.
local owners = {}

local function SetOwner(pages, module)
	for _, page in ipairs(pages or {}) do
		if page.id then owners[page.id] = module end
		SetOwner(page.pages or page.children, module)
	end
end

local function CreateGroups()
	local groups = {{title = L["Settings"], pages = {
		Options.CreateGeneralPage(), Options.CreateColorsPage(), Options.CreateModulesPage(), Options.CreateProfilesPage(),
	}}}
	local own = {}
	for _, module in ipairs(LUIm.modules) do
		if module.info.options then
			local page = Options.CreateModulePage(module)
			own[#own + 1] = page
			SetOwner({page}, module)
		end
	end
	if #own > 0 then groups[2] = {title = L["Modules"], pages = own} end
	return groups
end

--- The module whose page is open, if it can show what it draws although there is nothing to draw now.
local function GetPreviewed(window)
	local module = owners[window:GetPage()]
	local preview = module and module.enabled and module.info.preview
	return preview and (not preview.isPossible or preview.isPossible(module)) and module or nil
end

-- It is there on every page and tab of the module, so that every change can be seen.
local function CreatePreviewButton()
	return {
		text = function(window)
			local module = GetPreviewed(window)
			if not module then return "" end
			return module.info.preview.isShown(module) and L["End Preview"] or L["Show Preview"]
		end,
		tooltip = L["Shows what the module draws, although there is nothing to draw now."],
		hidden = function(window) return GetPreviewed(window) == nil end,
		onClick = function()
			local module = GetPreviewed(Options.window)
			if not module then return end
			LUIm.Call(module.info.preview.set, module, not module.info.preview.isShown(module))
			Options.window:RefreshPage()
			Options.window:RefreshFooter()
		end,
	}
end

local function Create()
	local window
	window = UI:CreateSettingsWindow({
		name = "Options", title = "LUIm", version = LUIm.GetVersion(), groups = CreateGroups(),
		footer = {left = {CreatePreviewButton()}, right = {{text = L["Done"], style = "Primary", onClick = function() window:Hide() end}}},
	})
	Options.window = window
	-- Rows ask for their values when they are shown, so only what is open now has to be told.
	LUIm.RegisterCallback(Options, "ProfileChanged", function() window:RefreshPage() end)
	LUIm.RegisterCallback(Options, "OptionsChanged", function()
		window:RefreshPage()
		window:RefreshFooter()
	end)
	LUIm.RegisterCallback(Options, "ModulesChanged", function() window:RefreshFooter() end)
end

function Options:Toggle()
	if not self.window then Create() end
	self.window:Toggle()
end
