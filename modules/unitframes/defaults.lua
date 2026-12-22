--- The settings of the unit frames. Sizes, places and colors are the ones of LUI.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames

local pairs, type = pairs, type

--- A copy of `base` with the values of `changes`, at every depth.
local function Merge(base, changes)
	local result = {}
	for key, value in pairs(base) do result[key] = type(value) == "table" and Merge(value, {}) or value end
	for key, value in pairs(changes) do
		result[key] = type(value) == "table" and Merge(type(result[key]) == "table" and result[key] or {}, value) or value
	end
	return result
end

local function Color(r, g, b, a) return {r = r, g = g, b = b, a = a or 1} end

-- ####################################################################################################################
-- ##### Shared by All Frames #########################################################################################
-- ####################################################################################################################

local defaults = UnitFrames.info.defaults.profile

defaults.style = {
	healthTexture = "LUIm Gradient", powerTexture = "LUIm Smooth", castbarTexture = "LUIm Gradient",
	font = "LUIm Noto Sans", outline = "",
	border = "LUIm Glow", borderColor = Color(0, 0, 0), borderSize = 5, padding = 4, background = Color(0, 0, 0),
	smooth = true, empty = 0.4,
}

-- ####################################################################################################################
-- ##### Shared by All Units ##########################################################################################
-- ####################################################################################################################

-- color: "class" (others than players by reaction), "custom", and "health" or "power" by value or resource.
local TEXT = {enabled = false, format = "", size = 15, point = "CENTER", relativePoint = "CENTER", x = 0, y = 0, width = 0, color = "custom", custom = Color(1, 1, 1)}
local AURAS = {enabled = false, size = 26, count = 8, perRow = 8, spacing = 2, mine = false, time = false, x = 0, y = 30}

local BASE = {
	enabled = true, width = 200, point = "CENTER", x = 0, y = 0,
	-- The frame this one is tied to, by the key of its unit; empty for the screen.
	anchor = "",
	fading = {enabled = false, alpha = 0.35, target = false},
	health = {height = 24, color = "custom", custom = Color(0.25, 0.25, 0.25), prediction = false},
	power = {enabled = false, height = 10, color = "class", custom = Color(0.8, 0.8, 0.8)},
	texts = {
		name = Merge(TEXT, {enabled = true, format = "name", width = 120}),
		health = Merge(TEXT, {format = "current"}),
		percent = Merge(TEXT, {format = "percent", whenFull = false}),
		power = Merge(TEXT, {format = "current"}),
	},
	icons = {raid = {enabled = true, size = 24}},
}

local LEFT_TEXT = {point = "LEFT", relativePoint = "LEFT", x = 5}
local RIGHT_TEXT = {enabled = true, size = 14, point = "RIGHT", relativePoint = "RIGHT", x = -5}

-- Units with casts and auras.
local FULL = Merge(BASE, {
	aggro = false,
	portrait = {enabled = false, kind = "model", alpha = 0.5},
	texts = {absorb = Merge(TEXT, {format = "exact", size = 12, custom = Color(0.5, 1, 0.5)})},
	castbar = {
		enabled = true, width = 200, height = 26, point = "BOTTOM", relativePoint = "TOP", x = 0, y = 20, icon = true, time = true, size = 15,
		color = "class", custom = Color(0.13, 0.59, 1),
	},
	buffs = Merge(AURAS, {point = "TOPLEFT", relativePoint = "TOPLEFT", growX = "RIGHT", growY = "UP"}),
	debuffs = Merge(AURAS, {point = "TOPRIGHT", relativePoint = "TOPRIGHT", growX = "LEFT", growY = "UP", y = 60, dim = false, dimGray = true, dimBrightness = 0.5}),
	icons = {pvp = {enabled = false, size = 30}},
})

-- Health above power, 250 x 43 in all.
local TWO_BARS = {health = {height = 30}, power = {enabled = true}}

local SMALL = Merge(BASE, {width = 130})

-- ####################################################################################################################
-- ##### Units ########################################################################################################
-- ####################################################################################################################

local units = {}
defaults.units = units

local MAIN = Merge(Merge(FULL, TWO_BARS), {
	width = 250, y = -200,
	texts = {
		health = {enabled = true, size = 28, y = -31},
		percent = {enabled = true, size = 16, y = 6},
		power = {enabled = true, size = 21, y = -52, color = "class"},
	},
	icons = {raid = {size = 55}, leader = {enabled = true, size = 17}, role = {enabled = true, size = 22}},
	castbar = {screen = true, width = 360, height = 33, x = 13, y = 155, point = "BOTTOM", relativePoint = "BOTTOM"},
})

units.player = Merge(MAIN, {
	x = -200,
	texts = {
		name = {enabled = false, format = "levelname", size = 24, point = "BOTTOMLEFT", relativePoint = "BOTTOMRIGHT", width = 0, color = "class"},
		health = {point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT"},
		power = {point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT"},
		points = Merge(TEXT, {size = 10}), -- on the bars of the class resource, the mana and the alternative power
		mana = Merge(TEXT, {enabled = true, format = "short", size = 12}),
		altpower = Merge(TEXT, {format = "current", size = 10}),
		pvp = Merge(TEXT, {enabled = true, format = "timer", size = 12, point = "TOPLEFT", relativePoint = "BOTTOMLEFT", y = -4, custom = Color(1, 0.1, 0.1)}),
	},
	icons = {resting = {enabled = true, size = 27}, combat = {enabled = false, size = 27}, ready = {enabled = true, size = 20}},
	castbar = {latency = true, vehicle = false},
	classpower = {enabled = true, height = 8, spacing = 1},
	mana = {enabled = true, height = 10}, -- of druids in a form and the like
	altpower = {enabled = false, height = 10}, -- of some quests and bosses
	totems = {enabled = true, size = 24, spacing = 3},
	buffs = {point = "BOTTOMRIGHT", relativePoint = "BOTTOMLEFT", x = -9, y = 0, growX = "LEFT", growY = "DOWN"},
	debuffs = {point = "BOTTOMLEFT", relativePoint = "TOPLEFT", x = 0, y = 20, growX = "RIGHT", growY = "UP", count = 16},
})

units.target = Merge(MAIN, {
	x = 200,
	texts = {
		name = {format = "levelname", size = 25, point = "BOTTOMLEFT", relativePoint = "BOTTOMRIGHT", x = 5, width = 0, color = "class"},
		health = {point = "BOTTOMLEFT", relativePoint = "BOTTOMLEFT"},
		percent = {y = 0},
		power = {point = "BOTTOMLEFT", relativePoint = "BOTTOMLEFT"},
	},
	castbar = {y = 205},
	buffs = {enabled = true, count = 32},
	debuffs = {enabled = true, count = 32, dim = true},
})

local SECONDARY = {width = 200, health = {color = "class"}, texts = {name = LEFT_TEXT, percent = RIGHT_TEXT}}
units.targettarget = Merge(Merge(BASE, SECONDARY), {x = 435, y = -250})
units.targettargettarget = Merge(Merge(BASE, SECONDARY), {enabled = false, x = 465, y = -285})
units.focus = Merge(Merge(FULL, SECONDARY), {x = -435, y = -250, debuffs = {dim = true}})
units.focustarget = Merge(Merge(BASE, SECONDARY), {enabled = false, x = -465, y = -285})

units.pet = Merge(Merge(FULL, TWO_BARS), {
	width = 130, y = -200, power = {color = "power"},
	texts = {name = {size = 19, y = -22}, percent = {enabled = true, size = 16, y = 6}},
	icons = {raid = {enabled = false}, happiness = {enabled = true, size = 20}},
	castbar = {enabled = false, width = 130},
})
units.pettarget = Merge(SMALL, {y = -160})

local GROUP = Merge(Merge(FULL, TWO_BARS), {
	width = 170, y = 100, spacing = 50, grow = "DOWN",
	texts = {name = {size = 19, y = -20, width = 165, color = "class"}, percent = {enabled = true, size = 16, y = 6}},
	castbar = {width = 100, height = 16, icon = false, size = 12},
	debuffs = {enabled = true, size = 22},
})
units.party = Merge(GROUP, {
	point = "LEFT", x = 150, showPlayer = false, fade = 0.5,
	icons = {
		raid = {size = 30}, leader = {enabled = true, size = 17}, role = {enabled = true, size = 22}, ready = {enabled = true, size = 20},
	},
	castbar = {point = "BOTTOMLEFT", relativePoint = "BOTTOMRIGHT", x = 9, y = 1},
	debuffs = {point = "TOPLEFT", relativePoint = "TOPRIGHT", x = 9, y = 0, growX = "RIGHT", growY = "DOWN"},
})
units.partypet = Merge(SMALL, {health = {color = "class"}, point = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = -15, y = -10})
units.partytarget = Merge(SMALL, {enabled = false, point = "TOPLEFT", relativePoint = "BOTTOMRIGHT", x = 8, y = -8})

units.raid = Merge(BASE, {
	width = 77, point = "BOTTOMRIGHT", x = -28, y = 40, spacing = 3, groupSpacing = 4, groupsPerRow = 5, compact = true, fade = 0.5,
	labels = {enabled = true, size = 12, custom = Color(1, 1, 1)},
	health = {height = 26}, power = {enabled = true, height = 5},
	texts = {name = {size = 12, width = 73, color = "class"}},
	icons = {
		raid = {enabled = false, size = 14}, leader = {enabled = false, size = 14}, role = {enabled = false, size = 14},
		ready = {enabled = true, size = 20},
	},
	debuffs = Merge(AURAS, {
		size = 14, count = 4, perRow = 4, point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT", x = -1, y = 1, growX = "LEFT", growY = "UP",
	}),
})

units.maintank = Merge(SMALL, {enabled = false, point = "BOTTOMRIGHT", x = -10, y = 350, spacing = 6, grow = "DOWN", fade = 0.5})
units.maintanktarget = Merge(SMALL, {point = "TOPRIGHT", relativePoint = "TOPLEFT", x = -8})
units.maintanktargettarget = Merge(SMALL, {enabled = false, point = "TOPRIGHT", relativePoint = "TOPLEFT", x = -146})

local LEFT_DEBUFFS = {point = "TOPRIGHT", relativePoint = "TOPLEFT", x = -9, y = 0, growX = "LEFT", growY = "DOWN", mine = true}
units.boss = Merge(FULL, {
	width = 130, point = "TOPRIGHT", x = -25, y = -250, spacing = 12, grow = "DOWN",
	castbar = {enabled = false, width = 130, height = 16, point = "TOP", relativePoint = "BOTTOM", y = -4, icon = false, size = 12},
	debuffs = Merge(LEFT_DEBUFFS, {enabled = true}),
})
units.bosstarget = Merge(SMALL, {enabled = false, point = "TOPRIGHT", relativePoint = "BOTTOMLEFT", x = -8, y = -8})

units.arena = Merge(GROUP, {
	point = "RIGHT", x = -150,
	castbar = {point = "BOTTOMRIGHT", relativePoint = "BOTTOMLEFT", x = -9, y = 1},
	debuffs = LEFT_DEBUFFS,
})
units.arenapet = Merge(SMALL, {point = "TOPRIGHT", relativePoint = "BOTTOMRIGHT", x = 15, y = -10})
units.arenatarget = Merge(SMALL, {point = "TOPRIGHT", relativePoint = "BOTTOMLEFT", x = -8, y = -8})

-- ####################################################################################################################
-- ##### Reset ########################################################################################################
-- ####################################################################################################################

local function Restore(target, source)
	for key, value in pairs(source) do
		if type(value) == "table" then Restore(target[key], value) else target[key] = value end
	end
end

--- Give the style (without a key) or a unit its default settings.
---@param key string?
function UnitFrames:Reset(key)
	if key then Restore(self.db.profile.units[key], units[key]) else Restore(self.db.profile.style, defaults.style) end
	self:Update(key)
end
