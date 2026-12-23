--- The installer: opens at the first login with a profile, and with /luim install. It has a page for every choice; the pages do their
--- work together when the player presses "Install".

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UI = LUIm.UI

local ipairs = ipairs

-- Whether something was installed in this profile, or the player did not want to. The installer does not come by itself again then.
LUIm.defaults.profile.installed = false
LUIm.Sharing.core.installed = false -- see LUIm.Sharing.Create

---@class LUImInstaller
---@field window UIWindow? @ once it was opened
---@field first boolean? @ see Installer.IsFirstTime
local Installer = {pages = {}}
LUIm.Installer = Installer

--- Add a page. Call it while the addon loads.
---@param page table @ a page of the UI toolkit, see ui/README.md, with `install = function()` in addition: it writes the choices of the page to the settings. The pages run in their order, and the modules are told afterwards. `finish = function()` is for what comes last of all, such as a reload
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

local function Create()
	Installer.window = UI:CreateSettingsWindow({
		name = "Installer", title = "LUIm", version = C_AddOns.GetAddOnMetadata(LUIm.name, "Version"), search = false,
		groups = {{title = L["Installation"], pages = Installer.pages}},
		footer = {
			left = {{text = L["Not Now"], style = "Link", onClick = function()
				LUIm.db.profile.installed = true
				Installer.window:Hide()
			end}},
			right = {{text = L["Install"], style = "Primary", onClick = AskToInstall}},
		},
		-- The game closes windows too, so this is no answer: it comes again at the next login. But settings can be made from now on.
		onHide = function() LUIm.isNew = false end,
	})
end

function Installer:Show()
	if not self.window then Create() end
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
