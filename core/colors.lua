--- The colors all modules share. The player can change each of them; the changes are kept in the profile.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local ipairs, issecretvalue, UnitEffectiveLevel = ipairs, issecretvalue, UnitEffectiveLevel

-- ####################################################################################################################
-- ##### Default Colors ###############################################################################################
-- ####################################################################################################################

--- {id, title, colors = {{key, name, r, g, b}}}. Keys are unique across the groups. Classes, reactions and resources use the
--- game's own keys: class tokens, the number of the reaction, power tokens.
LUIm.ColorGroups = {
	{id = "classes", title = L["Classes"], colors = {
		{"DEATHKNIGHT", L["Death Knight"], 0.8, 0.1, 0.1},
		{"DEMONHUNTER", L["Demon Hunter"], 0.65, 0.2, 0.8},
		{"DRUID", L["Druid"], 1, 0.44, 0.15},
		{"EVOKER", L["Evoker"], 0.2, 0.58, 0.5},
		{"HUNTER", L["Hunter"], 0.22, 0.91, 0.18},
		{"MAGE", L["Mage"], 0.12, 0.58, 0.89},
		{"MONK", L["Monk"], 0, 1, 0.59},
		{"PALADIN", L["Paladin"], 0.96, 0.21, 0.73},
		{"PRIEST", L["Priest"], 0.9, 0.9, 0.9},
		{"ROGUE", L["Rogue"], 0.95, 0.86, 0.16},
		{"SHAMAN", L["Shaman"], 0.04, 0.39, 0.98},
		{"WARLOCK", L["Warlock"], 0.57, 0.22, 1},
		{"WARRIOR", L["Warrior"], 1, 0.78, 0.55},
	}},
	{id = "resources", title = L["Resources"], colors = {
		{"MANA", L["Mana"], 0.31, 0.45, 0.63},
		{"RAGE", L["Rage"], 0.69, 0.31, 0.31},
		{"FOCUS", L["Focus"], 0.71, 0.43, 0.27},
		{"ENERGY", L["Energy"], 0.65, 0.63, 0.35},
		{"RUNIC_POWER", L["Runic Power"], 0, 0.82, 1},
		{"RUNES", L["Runes"], 0.55, 0.57, 0.61},
		{"FUEL", L["Fuel"], 0, 0.55, 0.5},
		{"COMBO_POINTS", L["Combo Points"], 0.95, 0.86, 0.16},
		{"ARCANE_CHARGES", L["Arcane Charges"], 0.12, 0.58, 0.89},
		{"HOLY_POWER", L["Holy Power"], 0.9, 0.88, 0.06},
		{"SOUL_SHARDS", L["Soul Shards"], 0.57, 0.22, 1},
		{"CHI", L["Chi"], 0, 1, 0.59},
		{"LUNAR_POWER", L["Astral Power"], 0.3, 0.52, 0.9},
		{"MAELSTROM", L["Maelstrom"], 0.04, 0.39, 0.98},
		{"PAIN", L["Pain"], 1, 0.61, 0},
		{"INSANITY", L["Insanity"], 0.4, 0, 0.8},
		{"FURY", L["Fury"], 0.79, 0.26, 0.99},
		{"ESSENCE", L["Essence"], 0.39, 0.68, 0.81},
		{"ALTERNATE", L["Alternate Power"], 0.7, 0.7, 0.6},
		{"ICICLES", L["Icicles"], 0.45, 0.85, 0.96},
		{"TIP_OF_THE_SPEAR", L["Tip of the Spear"], 0.42, 0.74, 0.16},
	}},
	{id = "reactions", title = L["Reactions"], colors = {
		{"Standing1", L["Hated"], 1, 0.3, 0.3},
		{"Standing2", L["Hostile"], 0.9, 0.2, 0},
		{"Standing3", L["Unfriendly"], 1, 0.3, 0.3},
		{"Standing4", L["Neutral"], 0.9, 0.7, 0},
		{"Standing5", L["Friendly"], 0, 0.6, 0.1},
		{"Standing6", L["Honored"], 0, 0.6, 0.1},
		{"Standing7", L["Revered"], 0, 0.6, 0.1},
		{"Standing8", L["Exalted"], 0, 0.6, 0.1},
	}},
	{id = "factions", title = L["Factions"], colors = {
		{"Alliance", L["Alliance"], 0, 0.6, 1},
		{"Horde", L["Horde"], 1, 0.3, 0.3},
		{"Neutral", L["Neutral"], 0.9, 0.7, 0},
		{"Sanctuary", L["Sanctuary"], 0, 1, 1},
		{"Kyrian", L["Kyrian"], 0.25, 0.78, 0.92},
		{"Necrolord", L["Necrolord"], 0.05, 0.97, 0.6},
		{"NightFae", L["Night Fae"], 0.64, 0.19, 0.79},
		{"Venthyr", L["Venthyr"], 0.77, 0.07, 0.23},
	}},
	{id = "other", title = L["Other"], colors = {
		{"Experience", L["Experience"], 0.56, 0.48, 1},
		{"Honor", L["Honor"], 0.88, 0.31, 0.25},
		{"Breath", L["Breath"], 0, 0.6, 1},
		{"Fatigue", L["Fatigue"], 1, 1, 0.5},
		{"FeignDeath", L["Feigned death"], 0.92, 0.63, 0},
		{"Good", L["Good"], 0, 1, 0},
		{"Medium", L["Medium"], 1, 1, 0},
		{"Bad", L["Bad"], 0.8, 0.3, 0.2},
		{"Warning", L["Warning"], 1, 0.55, 0.1},
		{"DiffSkull", L["Far above your level"], 0.69, 0.31, 0.31},
		{"DiffHard", L["Above your level"], 0.71, 0.43, 0.27},
		{"DiffEqual", L["Around your level"], 0.84, 0.75, 0.65},
		{"DiffEasy", L["Below your level"], 0.33, 0.59, 0.33},
		{"DiffLow", L["Far below your level"], 0.55, 0.57, 0.61},
	}},
}

local colors = {}
for _, group in ipairs(LUIm.ColorGroups) do
	for _, color in ipairs(group.colors) do
		colors[color[1]] = {r = color[3], g = color[4], b = color[5]}
	end
end

LUIm.defaults.profile.colors = colors
-- The accent is the class color, or with `custom` the one given here.
LUIm.defaults.profile.accent = {custom = false, r = 0, g = 0.82, b = 1}

-- ####################################################################################################################
-- ##### API ##########################################################################################################
-- ####################################################################################################################

--- A color of the table; white for a key that is not in it or that is secret.
---@param key string
---@return number r, number g, number b
function LUIm:GetColor(key)
	local color = not issecretvalue(key) and key ~= nil and self.db.profile.colors[key]
	if not color then return 1, 1, 1 end
	return color.r, color.g, color.b
end

--- How difficult a level is for the player, as a color; white when the player's own level is secret.
---@param level number @ not secret; 0 or less is a level that the game does not tell
---@return number r, number g, number b
function LUIm:GetLevelColor(level)
	local own = UnitEffectiveLevel("player")
	if issecretvalue(own) then return 1, 1, 1 end
	local difference = level - own
	return self:GetColor((level <= 0 or difference >= 5) and "DiffSkull" or difference >= 3 and "DiffHard" or difference >= -2 and "DiffEqual"
		or difference >= -8 and "DiffEasy" or "DiffLow")
end

local function Write(color, r, g, b)
	color.r, color.g, color.b = r, g, b
	LUIm.callbacks:Fire("ColorsChanged")
end

---@param key string
function LUIm:SetColor(key, r, g, b)
	Write(self.db.profile.colors[key], r, g, b)
end

--- Give the colors of one group their default values.
---@param group table @ an entry of LUIm.ColorGroups
function LUIm:ResetColors(group)
	for _, color in ipairs(group.colors) do
		local saved = self.db.profile.colors[color[1]]
		saved.r, saved.g, saved.b = color[3], color[4], color[5]
	end
	self.callbacks:Fire("ColorsChanged")
end

--- The color that marks what is active, in the settings window and in the modules.
---@return number r, number g, number b
function LUIm:GetAccent()
	local accent = self.db.profile.accent
	if accent.custom then return accent.r, accent.g, accent.b end
	return self:GetColor(self.playerClass)
end

---@param custom boolean @ false: use the class color
function LUIm:SetAccentCustom(custom)
	self.db.profile.accent.custom = custom
	self.callbacks:Fire("ColorsChanged")
end

--- The accent used while it is not the class color.
function LUIm:SetAccentColor(r, g, b)
	Write(self.db.profile.accent, r, g, b)
end
