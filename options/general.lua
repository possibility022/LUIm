--- The page "General".

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local function Accent() return LUIm.db.profile.accent end

local icons = LUIm.CreateRows({update = function() LUIm:UpdateIcons() end, find = function(profile) return profile.icons end})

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
			{title = L["Texts"], rows = {
				{
					kind = "dropdown", name = L["Font"], desc = L["For all texts that have no font of their own: the ones of unit frames, chat and damage meter are on their pages. This window keeps its own. Not every font has all letters."],
					items = function() return LUIm:GetMediaItems("font") end,
					get = function() return LUIm.db.profile.font end, set = function(name) LUIm:SetSharedFont(name) end,
				},
				{
					kind = "text", hidden = function() return LUIm.GetFontName() == LUIm.db.profile.font end,
					text = function() return L["The font \"%s\" is not there any more. The usual one is used."]:format(LUIm.db.profile.font) end,
				},
			}},
			LUIm.CreateSection(L["Icons"], {
				icons.Slider(L["Thickness of the edge"], "edge", 0, 4, {desc = L["The edge shows the quality of an item or the kind of an aura. Action buttons with the skin of LUIm for Masque keep theirs."]}),
				icons.Percent(L["Cut off the picture"], "crop", 0, 0.2, {step = 0.01, desc = L["On each side. Without it the frame that the game draws into its pictures is seen. Also for the skin of Masque."]}),
				icons.Percent(L["Shadow"], "shadow", 0, 1, {desc = L["How dark it is. The thin black line around an icon stays."]}),
			}, {note = L["of auras, casts, items and others; auras on unit frames need a /reload"]}),
			{title = L["Installer"], rows = {
				{kind = "buttons", buttons = {{text = L["Open the Installer"], tooltip = L["Choose a layout and the modules again."], onClick = function()
					LUIm.Options.window:Hide()
					LUIm.Installer:Show()
				end}}},
			}},
		},
	}
end
