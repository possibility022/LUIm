--- The chat command /luim.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local commands = {
	[""] = function() LUIm.Options:Toggle() end,
	install = function() LUIm.Installer:Show() end,
	ui = function() LUIm.UI.Gallery:Toggle() end,
	items = function(name)
		local Storage = LUIm:GetModule("Storage")
		if name == "" then Storage:Toggle() else Storage:Open(name) end
	end,
}

local function Help()
	LUIm:Print(L["Commands:"])
	LUIm:Print("/luim - " .. L["open or close the settings"])
	LUIm:Print("/luim install - " .. L["open the installer"])
	LUIm:Print("/luim items - " .. L["your bank and your other characters; with a name behind it, search for an item everywhere"])
	LUIm:Print("/luim ui - " .. L["show all controls of the UI toolkit"])
end

_G.SLASH_LUIM1 = "/luim"
SlashCmdList.LUIM = function(input)
	local name, rest = input:trim():match("^(%S*)%s*(.-)$")
	local command = commands[name:lower()] or Help
	command(rest)
end
