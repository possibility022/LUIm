--- The page of the installer for the chat. Its look comes with the module "Chat" in every layout; what is missing there is the size of the text, which is a setting of
--- the game. The owner of LUIm wants it for everybody, so it is chosen from the start for a profile in which nothing was installed yet. It only changes when the player
--- presses "Install".

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Installer = LUIm.Installer ---@type LUImInstaller
local Chat = LUIm:GetModule("Chat") ---@type LUImChat

local SIZE = 12

local wanted -- nil while the player has not said anything

local function IsSet() return Chat:GetTextSize() == SIZE end
local function CanSet() return Chat:GetTextSize() ~= nil and not Chat:HasPratSize() end

local function IsWanted()
	if wanted == nil then return Installer.IsFirstTime() and Installer.IsModuleChosen(Chat) end
	return wanted
end

local function InstallSize()
	if IsWanted() and CanSet() and not IsSet() then Chat:SetTextSize(SIZE) end
	wanted = nil
end

Installer:AddPage({
	id = "chat", title = L["Text of the Chat"], desc = L["What belongs to the look of the chat, but not to a profile of LUIm."],
	sections = {{rows = {
		{
			kind = "toggle", name = L["Text of size %d"]:format(SIZE), wide = true,
			desc = L["For the main window and those that have the same size as it."],
			hidden = function() return not CanSet() end,
			-- On, and nothing to do, while the game is set like this.
			disabled = IsSet, get = function() return IsSet() or IsWanted() end, set = function(value) wanted = value end,
		},
		{kind = "text", hidden = function() return not CanSet() end, text = function()
			return L["Now it is %d. This is a setting of the game, for this character: a right click on the tab of a window changes it again."]:format(Chat:GetTextSize() or 0)
		end},
		{kind = "text", hidden = function() return not Chat:HasPratSize() end, text = L["The size of the text is set in Prat, under \"Font\"."]},
		{kind = "text", hidden = function() return not Chat:HasPratBubbles() end,
			text = L["The text in speech bubbles is written by Prat. \"Set up Prat\" on the page \"Other Addons\" makes it smaller, so that short words stay on one line."]},
	}}},
	forget = function() wanted = nil end,
	summary = function() return IsWanted() and CanSet() and not IsSet() and L["The text gets the size %d. This is a setting of the game. \"Step by Step\" can leave it as it is."]:format(SIZE) or nil end,
	install = InstallSize,
})
