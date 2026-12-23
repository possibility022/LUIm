--- The installer: opens at the first login with a profile, and with /luim install. It has a page for every choice; the pages do their
--- work together when the player presses "Install" on the last one.
---
--- There are two ways through it, chosen on the first page: "quick" with the pages that have `quick = true`, and "steps" with all of them and one more for every
--- module, see steps.lua. They are the same pages. What was chosen on pages that are not on the way is forgotten, so that nothing happens the player does not see.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UI = LUIm.UI

local ipairs, wipe = ipairs, wipe

-- Whether something was installed in this profile, or the player did not want to. The installer does not come by itself again then.
LUIm.defaults.profile.installed = false
LUIm.Sharing.core.installed = false -- see LUIm.Sharing.Create

---@class LUImInstaller
---@field window UIWindow? @ once it was opened
---@field first boolean? @ see Installer.IsFirstTime
---@field way "quick"|"steps"
---@field steps table[] @ the pages of the window, in their order
local Installer = {pages = {}, way = "quick", steps = {}}
LUIm.Installer = Installer

--- Add a page. Call it while the addon loads.
---@param page table @ a page of the UI toolkit, see ui/README.md, with `install = function()` in addition: it writes the choices of the page to the settings. The pages run in their order, and the modules are told afterwards. `quick = true`: it is on the quick way too. `forget = function()` drops the choices; a page without `quick` needs it. `summary = function()` returns what "Install" will do, or nothing, for the last page. `finish = function()` is for what comes last of all, such as a reload
function Installer:AddPage(page)
	self.pages[#self.pages + 1] = page
end

--- Whether nothing was installed in this profile yet. While the pages do their work it is still what the player saw, although the layout resets the profile.
---@return boolean
function Installer.IsFirstTime()
	if Installer.first ~= nil then return Installer.first end
	return not LUIm.db.profile.installed
end

--- Do what was chosen. An error on one page does not stop the others.
function Installer:Install()
	self.first = self.IsFirstTime()
	for _, page in ipairs(self.pages) do
		if page.install then LUIm.Call(page.install) end
	end
	self.first = nil
	LUIm.db.profile.installed = true
	LUIm:ApplyProfile()
	if self.window then self.window:Hide() end
	LUIm:Print(L["Installed. /luim opens the settings, /luim install brings the installer back."])
	for _, page in ipairs(self.pages) do
		if page.finish then LUIm.Call(page.finish) end
	end
end

-- Settings that somebody may have made are not replaced without a question.
local function AskToInstall()
	if LUIm.isNew then return Installer:Install() end
	UI:ShowDialog(Installer.window, {
		title = L["Install"],
		text = L["Replace all settings of the profile \"%s\"? To keep them, make a new profile first."]:format(LUIm.db:GetCurrentProfile()),
		buttons = {{text = L["Cancel"]}, {text = L["Install"], style = "Primary", onClick = function() Installer:Install() end}},
	})
end

-- ####################################################################################################################
-- ##### Steps ########################################################################################################
-- ####################################################################################################################

-- The pages of the way, as groups for the sidebar. The modules follow the page that turns them on and off.
local function GetGroups()
	local group = {title = L["Installation"], pages = {}}
	local groups, steps = {group}, wipe(Installer.steps)
	local function Add(page)
		group.pages[#group.pages + 1] = page
		steps[#steps + 1] = page
	end
	local function Open(title)
		group = {title = title, pages = {}}
		groups[#groups + 1] = group
	end
	for _, page in ipairs(Installer.pages) do
		if page.quick or Installer.way == "steps" then Add(page) end
		if page.id == "modules" and Installer.way == "steps" then
			Open(L["Modules"])
			for _, module in ipairs(Installer:GetModulePages()) do Add(module) end
			Open(L["More"])
		end
	end
	Add(Installer.lastPage)
	return groups
end

---@param way "quick"|"steps"
function Installer:SetWay(way)
	if self.way == way then return end
	self.way = way
	if way == "quick" then
		for _, page in ipairs(self.pages) do
			if page.forget and not page.quick then page.forget() end
		end
	end
	if self.window then self.window:SetPages(GetGroups()) end
end

-- The next page in a direction. Those of modules that are turned off have nothing to ask.
local function FindStep(direction)
	local steps, current = Installer.steps, Installer.window:GetPage()
	for i, page in ipairs(steps) do
		if page.id == current then
			repeat i = i + direction until not steps[i] or not (steps[i].isSkipped and steps[i].isSkipped())
			return steps[i]
		end
	end
end

local function Go(direction)
	local step = FindStep(direction)
	if step then Installer.window:OpenPage(step.id) end
end

-- ####################################################################################################################
-- ##### Window #######################################################################################################
-- ####################################################################################################################

local function IsLast(window) return window:GetPage() == Installer.lastPage.id end

local function Create()
	Installer.window = UI:CreateSettingsWindow({
		name = "Installer", title = "LUIm", version = C_AddOns.GetAddOnMetadata(LUIm.name, "Version"), search = false,
		groups = GetGroups(),
		footer = {
			left = {{text = L["Not Now"], style = "Link", onClick = function()
				LUIm.db.profile.installed = true
				Installer.window:Hide()
			end}},
			right = {
				{text = L["Install"], style = "Primary", onClick = AskToInstall, hidden = function(window) return not IsLast(window) end},
				{text = L["Next"], style = "Primary", onClick = function() Go(1) end, hidden = IsLast},
				{text = L["Back"], onClick = function() Go(-1) end, hidden = function(window) return window:GetPage() == Installer.steps[1].id end},
			},
		},
		-- The game closes windows too, so this is no answer: it comes again at the next login. But settings can be made from now on.
		onHide = function() LUIm.isNew = false end,
	})
end

function Installer:Show()
	if not self.window then Create() elseif not self.window:IsShown() then self.window:OpenPage(self.steps[1].id) end
	self.window:Show()
	self.window:RefreshPage()
end

--- The player logs in. While the world is entered the game closes all windows, so the installer waits for the first quiet moment.
function Installer:Start()
	if LUIm.db.profile.installed then return end
	local frame = CreateFrame("Frame")
	frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	frame:SetScript("OnEvent", function()
		frame:UnregisterAllEvents()
		C_Timer.After(1, function()
			if not LUIm.db.profile.installed then self:Show() end
		end)
	end)
end
