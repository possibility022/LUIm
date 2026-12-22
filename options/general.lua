--- The page "General".

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local function Accent() return LUIm.db.profile.accent end

function LUIm.Options.CreateGeneralPage()
	return {
		id = "general", title = L["General"], desc = L["Settings for the whole interface."],
		sections = {
			{title = L["Accent"], rows = {
				{
					kind = "dropdown", name = L["Accent color"], desc = L["The color of everything that is active or selected."],
					items = {{value = false, text = L["Class Color"]}, {value = true, text = L["Custom"]}},
					get = function() return Accent().custom end,
					set = function(custom) LUIm:SetAccentCustom(custom) end,
				},
				{
					kind = "color", name = L["Custom color"], desc = L["Used when the accent color is set to Custom."],
					disabled = function() return not Accent().custom end,
					get = Accent,
					set = function(r, g, b) LUIm:SetAccentColor(r, g, b) end,
				},
			}},
			{title = L["Installer"], rows = {
				{kind = "buttons", buttons = {{text = L["Open the Installer"], tooltip = L["Choose a layout and the modules again."], onClick = function()
					LUIm.Options.window:Hide()
					LUIm.Installer:Show()
				end}}},
			}},
		},
	}
end
