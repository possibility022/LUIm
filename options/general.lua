--- The page "General".

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local function Accent() return LUIm.db.profile.accent end

local function CreateIconRow(name, key, high, step, row)
	row.kind, row.name, row.min, row.max, row.step = "slider", name, 0, high, step
	row.get = function() return LUIm:GetIconLook()[key] end
	row.set = function(value)
		LUIm:GetIconLook()[key] = value
		LUIm:UpdateIcons()
	end
	return row
end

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
			{title = L["Icons"], note = L["of auras, casts, items and others; auras on unit frames need a /reload"], rows = {
				CreateIconRow(L["Edge"], "edge", 4, 1, {desc = L["The edge shows the quality of an item or the kind of an aura. Action buttons with the skin of LUIm for Masque keep theirs."]}),
				CreateIconRow(L["Cut off the picture"], "crop", 0.2, 0.01, {percent = true, desc = L["On each side. Without it the frame that the game draws into its pictures is seen. Also for the skin of Masque."]}),
				CreateIconRow(L["Shadow"], "shadow", 1, 0.05, {percent = true, desc = L["How dark it is. The thin black line around an icon stays."]}),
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
