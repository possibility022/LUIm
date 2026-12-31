--- The settings of the unit frames. Sizes, places and colors are the ones of LUI, the textures of the bars the ones the owner had in it.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames

local floor, ipairs, pairs, type = math.floor, ipairs, pairs, type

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

-- What UnitFrames:UpdateProfile has done with the profile.
defaults.mirrored, defaults.flat = false, false

defaults.style = {
	healthTexture = "Flat", powerTexture = "Flat", castbarTexture = "LUI_Gradient",
	-- What the owner had not changed in LUI: the empty part of a cast bar, the points and runes of a class, and the mana of a druid in a form.
	castbarEmptyTexture = "LUI_Minimalist", pointsTexture = "LUI_Gradient", manaTexture = "LUI_Minimalist",
	highlight = true, -- a faint light on the frame under the mouse
	font = "LUIm Prototype", numberFont = "LUIm Prototype", outline = "",
	border = "LUI_Glow", borderColor = Color(0, 0, 0), borderSize = 5, padding = 4, background = Color(0, 0, 0),
	smooth = true, empty = 0.4, emptyAlpha = 1,
}

-- ####################################################################################################################
-- ##### Shared by All Units ##########################################################################################
-- ####################################################################################################################

-- outline: "shared" is the one of the style. color: "class" (health of others than players by reaction, their names by resource), "custom", and "health" or "power" by value or resource.
local TEXT = {enabled = false, format = "", size = 15, point = "CENTER", relativePoint = "CENTER", x = 0, y = 0, width = 0, outline = "shared", color = "custom", custom = Color(1, 1, 1)}
local AURAS = {
	enabled = false, size = 26, count = 8, perRow = 8, spacing = 5, mine = false, x = 0, y = 30,
	time = false, timeSize = 12, spiral = true, reverse = true, kind = true, countSize = 12, sort = "time",
}
-- An icon stands with one of its corners at the same corner of the frame.
local function Icon(enabled, size, point, x, y) return {enabled = enabled, size = size, point = point, x = x, y = y} end
-- A border in another color around the target of the player, where there are several frames.
local MARK = {enabled = false, custom = Color(1, 1, 1)}
local LEADER, ROLE, READY = Icon(true, 17, "TOPLEFT", 0, 10), Icon(true, 22, "TOPRIGHT", 15, 10), Icon(true, 20, "CENTER", 0, 0)

local BASE = {
	enabled = true, width = 200, point = "CENTER", x = 0, y = 0,
	-- The frame this one is tied to, by the key of its unit; empty for the screen.
	anchor = "",
	fading = {enabled = false, alpha = 0.35, target = false},
	scale = 1,
	-- width: 0 is the one of the frame. x, y: away from the usual place. foot: what the frame is higher than its bars.
	health = {height = 24, width = 0, x = 0, y = 0, color = "custom", custom = Color(0.25, 0.25, 0.25), tapping = true, inverted = false},
	power = {enabled = false, height = 10, width = 0, x = 0, y = 0, color = "class", custom = Color(0.8, 0.8, 0.8), inverted = false},
	foot = 0,
	heals = {enabled = false, own = Color(0, 0.5, 0, 0.25), others = Color(0, 1, 0, 0.25)},
	shields = {enabled = false, custom = Color(0, 1, 0, 0.5)},
	texts = {
		name = Merge(TEXT, {enabled = true, format = "name", width = 120, classification = "none", levelColor = true, firstName = false}),
		health = Merge(TEXT, {format = "current", whenFull = true, point = "TOPRIGHT", relativePoint = "BOTTOMRIGHT", x = -2, y = -2}),
		percent = Merge(TEXT, {format = "status", whenFull = false}),
		missing = Merge(TEXT, {format = "short", whenFull = false}),
		power = Merge(TEXT, {format = "current", whenFull = true, whenEmpty = true, point = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 2, y = -2}),
		powerpercent = Merge(TEXT, {format = "percent", whenFull = false, whenEmpty = false}),
		powermissing = Merge(TEXT, {format = "short", whenFull = false, whenEmpty = false}),
	},
	icons = {raid = Icon(true, 55, "CENTER", 0, 0)},
}

local LEFT_TEXT = {point = "LEFT", relativePoint = "LEFT", x = 5}
local RIGHT_TEXT = {enabled = true, size = 14, point = "RIGHT", relativePoint = "RIGHT", x = -5}

-- Units with casts and auras.
local FULL = Merge(BASE, {
	aggro = false,
	portrait = {enabled = false, kind = "model", alpha = 0.5, side = "LEFT"},
	texts = {absorb = Merge(TEXT, {format = "exact", size = 12, custom = Color(0.5, 1, 0.5)})},
	castbar = {
		enabled = true, width = 200, height = 26, point = "BOTTOM", relativePoint = "TOP", x = 0, y = 20,
		icon = true, iconSize = 28.5, iconGap = 13, side = "LEFT", color = "class", custom = Color(0.13, 0.59, 1), alpha = 0.68,
		background = Color(0.15, 0.15, 0.15, 0.67), border = Color(0, 0, 0, 0.7), borderSize = 4,
		name = true, size = 15, nameX = 5, nameY = 1, nameColor = Color(0.9, 0.9, 0.9),
		time = true, timeSize = 13, timeX = -5, timeY = 1, timeColor = Color(0.9, 0.9, 0.9), total = false,
		-- Casts that were interrupted or failed, and for how many seconds they stay.
		failColor = Color(0.8, 0.1, 0.1), hold = 0.6,
		-- Casts that cannot be interrupted.
		shielded = true, shieldText = true, shieldColor = Color(0.5, 0, 0, 0.1),
		shieldBorder = false, shieldBorderColor = Color(0.13, 0.59, 1, 0.68),
	},
	buffs = Merge(AURAS, {point = "TOPLEFT", relativePoint = "TOPLEFT", growX = "RIGHT", growY = "UP"}),
	debuffs = Merge(AURAS, {point = "TOPRIGHT", relativePoint = "TOPRIGHT", growX = "LEFT", growY = "UP", y = 60, dim = false, dimGray = true, dimBrightness = 0.5}),
	icons = {pvp = Icon(false, 35, "TOPLEFT", -12, 10)},
})

-- Health above power, 250 x 43 in all.
local TWO_BARS = {health = {height = 30}, power = {enabled = true}, foot = 1}

local SMALL = Merge(BASE, {width = 130})

-- ####################################################################################################################
-- ##### Units ########################################################################################################
-- ####################################################################################################################

local units = {}
defaults.units = units

local MAIN = Merge(Merge(FULL, TWO_BARS), {
	width = 250, y = -200,
	texts = {
		-- The outline is not a default of LUI, but the owner wants the numbers and the name of the target to have it.
		health = {enabled = true, size = 28, x = 0, y = -31, outline = "OUTLINE"},
		percent = {enabled = true, size = 16, y = 6},
		power = {enabled = true, size = 21, x = 0, y = -52, color = "class", outline = "OUTLINE"},
	},
	icons = {raid = {y = 10}, leader = LEADER, role = ROLE},
	castbar = {screen = true, width = 360, height = 33, x = 13, y = 155, point = "BOTTOM", relativePoint = "BOTTOM"},
})

units.player = Merge(MAIN, {
	x = -200,
	texts = {
		name = {enabled = false, format = "levelname", size = 24, point = "BOTTOMLEFT", relativePoint = "BOTTOMRIGHT", width = 0, color = "class", classification = "long"},
		health = {point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT"},
		power = {point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT"},
		points = Merge(TEXT, {enabled = true, size = 10, x = 95}), -- on the bars of the class resource, the mana and the alternative power
		mana = Merge(TEXT, {enabled = true, format = "current", size = 14, whenFull = false}),
		group = Merge(TEXT, {format = "group", size = 14, point = "BOTTOM", relativePoint = "TOP", y = 5}),
		altpower = Merge(TEXT, {format = "current", size = 10}),
		pvp = Merge(TEXT, {enabled = true, format = "timer", size = 12, point = "TOPLEFT", relativePoint = "BOTTOMLEFT", y = -4, custom = Color(1, 0.1, 0.1)}),
	},
	icons = {resting = Icon(true, 27, "TOPLEFT", -12, 13), combat = Icon(false, 27, "BOTTOMLEFT", -15, -30), ready = READY},
	castbar = {latency = true, latencyColor = Color(0.11, 0.11, 0.11, 0.74), vehicle = false},
	classpower = {enabled = true, height = 8, width = 0, spacing = 1, x = 0, y = 0.5},
	mana = {enabled = true, height = 10, inside = true, x = 0, y = 0}, -- of druids in a form and the like
	altpower = {enabled = false, height = 10, width = 0, x = 0, y = 0}, -- of some quests and bosses
	totems = {enabled = true, size = 24, spacing = 5, x = 0, y = 0},
	buffs = {point = "BOTTOMRIGHT", relativePoint = "BOTTOMLEFT", x = -9, y = 0, growX = "LEFT", growY = "DOWN"},
	debuffs = {point = "BOTTOMLEFT", relativePoint = "TOPLEFT", x = 0, y = 20, growX = "RIGHT", growY = "UP", count = 16, dispel = false},
})

units.target = Merge(MAIN, {
	x = 200,
	texts = {
		name = {format = "levelname", size = 25, point = "BOTTOMLEFT", relativePoint = "BOTTOMRIGHT", x = 5, width = 0, color = "class", classification = "long", outline = "OUTLINE"},
		health = {point = "BOTTOMLEFT", relativePoint = "BOTTOMLEFT"},
		percent = {y = 0},
		power = {point = "BOTTOMLEFT", relativePoint = "BOTTOMLEFT", y = -51},
	},
	castbar = {y = 205},
	buffs = {enabled = true, count = 32},
	debuffs = {enabled = true, count = 32, dim = true, dispel = false},
})

local SECONDARY = {width = 200, health = {color = "class"}, texts = {name = LEFT_TEXT, percent = RIGHT_TEXT}}
units.targettarget = Merge(Merge(BASE, SECONDARY), {line = true, x = 435, y = -250})
units.targettargettarget = Merge(Merge(BASE, SECONDARY), {line = true, enabled = false, x = 465, y = -285})
units.focus = Merge(Merge(FULL, SECONDARY), {line = true, x = -435, y = -250, debuffs = {dim = true, dispel = false}})
units.focustarget = Merge(Merge(BASE, SECONDARY), {line = true, enabled = false, x = -465, y = -285})

units.pet = Merge(Merge(FULL, TWO_BARS), {
	width = 130, y = -200, power = {color = "power"},
	texts = {name = {size = 19, y = -22}, percent = {enabled = true, size = 16, y = 6}},
	icons = {raid = {enabled = false, y = 10}, happiness = Icon(true, 16, "TOPRIGHT", 8, 8)},
	castbar = {enabled = false, width = 130, y = 1},
})
units.pettarget = Merge(SMALL, {y = -160})

local GROUP = Merge(Merge(FULL, TWO_BARS), {
	width = 170, y = 100, spacing = 50, grow = "DOWN", mark = MARK,
	texts = {name = {size = 19, y = -20, width = 165, color = "class", outline = "OUTLINE"}, percent = {enabled = true, size = 16, y = 6}},
	castbar = {width = 100, height = 20, icon = false, iconSize = 20, iconGap = 10, size = 12, timeSize = 12, shieldText = false},
	debuffs = {enabled = true, size = 22},
})
units.party = Merge(GROUP, {
	point = "LEFT", x = 150, showPlayer = false, inRaid = "small", order = "group", fade = 0.5,
	icons = {
		raid = {y = 10}, leader = LEADER, role = ROLE, ready = READY,
	},
	castbar = {point = "BOTTOMLEFT", relativePoint = "BOTTOMRIGHT", x = 10, y = 1},
	debuffs = {point = "TOPLEFT", relativePoint = "TOPRIGHT", x = 9, y = 0, growX = "RIGHT", growY = "DOWN", dispel = false},
})
units.partypet = Merge(SMALL, {health = {color = "class"}, point = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = -15, y = -10})
units.partytarget = Merge(SMALL, {line = true, foot = 10, health = {height = 14}, texts = {name = {size = 12, point = "LEFT", relativePoint = "LEFT", x = 5, y = 5}}, enabled = false, point = "TOPLEFT", relativePoint = "BOTTOMRIGHT", x = 8, y = -8})

units.raid = Merge(BASE, {
	width = 77.5, point = "BOTTOMRIGHT", x = -28.5, y = 40.5, spacing = 4, groupSpacing = 4, groupsPerRow = 5, compact = true, fade = 0.5,
	order = "group", mark = MARK, aggro = false,
	labels = {enabled = true, size = 12, spacing = 6, custom = Color(1, 1, 1)},
	health = {height = 26}, power = {enabled = true, height = 5},
	texts = {name = {size = 12, width = 73, color = "class"}},
	icons = {
		raid = Icon(false, 14, "CENTER", 0, 4), leader = Icon(false, 14, "TOPLEFT", 0, 4), role = Icon(false, 14, "TOPRIGHT", 2, 2), ready = READY,
	},
	debuffs = Merge(AURAS, {
		size = 14, count = 4, perRow = 4, point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT", x = -1, y = 1, growX = "LEFT", growY = "UP", dispel = false,
	}),
	-- Only the own ones: the marks of a healer on the others.
	buffs = Merge(AURAS, {
		size = 14, count = 3, perRow = 3, mine = true, point = "BOTTOMLEFT", relativePoint = "BOTTOMLEFT", x = 1, y = 1, growX = "RIGHT", growY = "UP",
	}),
})

units.maintank = Merge(SMALL, {enabled = false, point = "BOTTOMRIGHT", x = -10, y = 350, spacing = 6, grow = "DOWN", fade = 0.5})
units.maintanktarget = Merge(SMALL, {point = "TOPRIGHT", relativePoint = "TOPLEFT", x = -8})
units.maintanktargettarget = Merge(SMALL, {enabled = false, point = "TOPRIGHT", relativePoint = "TOPLEFT", x = -146})

local LEFT_DEBUFFS = {point = "TOPRIGHT", relativePoint = "TOPLEFT", x = -9, y = 0, growX = "LEFT", growY = "DOWN", mine = true}
units.boss = Merge(FULL, {
	width = 130, point = "TOPRIGHT", x = -25, y = -250, spacing = 6, grow = "DOWN", mark = MARK,
	castbar = {enabled = false, width = 130, height = 16, point = "TOP", relativePoint = "BOTTOM", y = -4, icon = false, iconSize = 16, iconGap = 10, size = 12, timeSize = 12, shieldText = false},
	debuffs = Merge(LEFT_DEBUFFS, {enabled = true}),
})
units.bosstarget = Merge(SMALL, {line = true, texts = {name = {point = "LEFT", relativePoint = "LEFT", x = 5, y = 1}}, enabled = false, point = "TOPRIGHT", relativePoint = "BOTTOMLEFT", x = -8, y = -8})

units.arena = Merge(GROUP, {
	point = "RIGHT", x = -150,
	castbar = {point = "RIGHT", relativePoint = "LEFT", x = -10, y = 0},
	debuffs = {size = 26, point = "LEFT", relativePoint = "RIGHT", x = 9, y = -5, growX = "RIGHT", growY = "DOWN", mine = true},
})
units.arenapet = Merge(SMALL, {point = "TOPRIGHT", relativePoint = "BOTTOMRIGHT", x = 15, y = -10})
units.arenatarget = Merge(SMALL, {line = true, texts = {name = {point = "LEFT", relativePoint = "LEFT", x = 5, y = 1}}, point = "TOPRIGHT", relativePoint = "BOTTOMLEFT", x = -8, y = -8})

-- Every unit can have a style of its own instead of the shared one.
for _, unit in pairs(units) do unit.style = Merge(defaults.style, {own = false}) end

-- ####################################################################################################################
-- ##### Reset ########################################################################################################
-- ####################################################################################################################

local function Restore(target, source)
	for key, value in pairs(source) do
		if type(value) == "table" then Restore(target[key], value) else target[key] = value end
	end
end

--- Give the style (without a key) or a unit the settings of the installed layout, or else the default ones.
---@param key string?
function UnitFrames:Reset(key)
	local installed, profile = LUIm.GetInstalledSettings(self), self.db.profile
	if key then
		profile.units[key].relativePoint = installed.units[key].relativePoint -- not every unit has one
		Restore(profile.units[key], installed.units[key])
	else
		Restore(profile.style, installed.style)
	end
	self:Update(key)
end

-- What stays when settings are copied: where the frame is and what it is made of.
local KEPT = {enabled = true, point = true, relativePoint = true, x = true, y = true, anchor = true}

local function CopyShared(target, source, kept)
	for key, value in pairs(source) do
		if not kept[key] and type(value) == type(target[key]) then
			if type(value) == "table" then CopyShared(target[key], value, {}) else target[key] = value end
		end
	end
end

local PLACE = {"point", "relativePoint", "x", "y"}

--- Give a unit the settings of another one, as far as both have them.
function UnitFrames:CopySettings(from, to)
	local source, target = self.db.profile.units[from], self.db.profile.units[to]
	-- A cast bar on the screen has a place of its own. Two would lie on each other, and that of one at its frame could be off the screen.
	local castbar, place = target.castbar, nil
	if castbar and source.castbar and (castbar.screen or source.castbar.screen) then
		place = {}
		for _, key in ipairs(PLACE) do place[key] = castbar[key] end
	end
	local scale = target.scale
	CopyShared(target, source, KEPT)
	for key, value in pairs(place or {}) do castbar[key] = value end
	-- Its distance is scaled with the frame. On the screen it has to stay the same.
	if place and castbar.screen then
		castbar.x, castbar.y = floor(castbar.x * scale / target.scale + 0.5), floor(castbar.y * scale / target.scale + 0.5)
	end
	self:Update(to)
end

--- The style of the frames of a unit.
function UnitFrames:GetStyle(key)
	local own = self.db.profile.units[key].style
	return own.own and own or self.db.profile.style
end

--- Start or stop to give a unit a style of its own. It starts like the shared one.
function UnitFrames:SetOwnStyle(key, own)
	local style = self.db.profile.units[key].style
	if own and not style.own then CopyShared(style, self.db.profile.style, {}) end
	style.own = own
	self:Update(key)
end
