--- The page "General".

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local function Accent() return LUIm.db.profile.accent end

local accent = LUIm.CreateRows({update = function() LUIm.callbacks:Fire("ColorsChanged") end, find = function(profile) return profile.accent end})
local texts = LUIm.CreateRows({update = function() LUIm:SetSharedFont(LUIm.db.profile.font) end})
local icons = LUIm.CreateRows({update = function() LUIm:UpdateIcons() end, find = function(profile) return profile.icons end})

function LUIm.Options.CreateGeneralPage()
	return {
		id = "general", title = L["General"], desc = L["Settings for the whole interface."],
		sections = {
			LUIm.CreateSection(L["Accent color"], {
				accent.Dropdown(L["Color"], "custom", {{value = false, text = L["Class"]}, {value = true, text = L["Custom"]}}, {desc = L["The color of everything that is active or selected."]}),
				accent.Color(L["Custom color"], "r", {
					keys = {"r", "g", "b"}, disabled = function() return not Accent().custom end,
					get = Accent, set = function(r, g, b) LUIm:SetAccentColor(r, g, b) end,
				}),
			}),
			LUIm.CreateSection(L["Texts"], {
				texts.Font("font", {desc = L["For all texts that have no font of their own: the ones of unit frames, chat and damage meter are on their pages. This window keeps its own. Not every font has all letters."]}),
				{
					kind = "text", hidden = function() return LUIm.GetFontName() == LUIm.db.profile.font end,
					text = function() return L["The font \"%s\" is not there any more. The usual one is used."]:format(LUIm.db.profile.font) end,
				},
			}),
			LUIm.CreateSection(L["Icons"], {
				icons.Slider(L["Thickness of the edge"], "edge", 0, 4, {desc = L["The edge shows the quality of an item or the kind of an aura; with 0 neither is seen. Action buttons with the skin of LUIm for Masque keep theirs."]}),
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
