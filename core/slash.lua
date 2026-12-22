--- The chat command /luim.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local commands = {
	[""] = function() LUIm.Options:Toggle() end,
	install = function() LUIm.Installer:Show() end,
	ui = function() LUIm.UI.Gallery:Toggle() end,
}

local function Help()
	LUIm:Print(L["Commands:"])
	LUIm:Print("/luim - " .. L["open or close the settings"])
	LUIm:Print("/luim install - " .. L["open the installer"])
	LUIm:Print("/luim ui - " .. L["show all controls of the UI toolkit"])
end

_G.SLASH_LUIM1 = "/luim"
SlashCmdList.LUIM = function(input)
	local command = commands[input:trim():lower()] or Help
	command()
end
