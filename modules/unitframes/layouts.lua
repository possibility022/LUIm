--- What the layouts of the installer change on the unit frames, how they look in its small pictures, and how much of the
--- screen the frames need.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames

local abs, ceil, floor, ipairs, max, min, pairs, select = math.abs, math.ceil, math.floor, ipairs, math.max, math.min, pairs, select

-- ####################################################################################################################
-- ##### Layouts ######################################################################################################
-- ####################################################################################################################

-- With the line between the bars the frame is 40 high.
local SLIM = {height = 28}
-- Player and target are as far from the middle of the screen, on both sides of it, and so are their cast bars.
local FROM_MIDDLE, CASTBAR_FROM_MIDDLE = 235, 390
-- Numbers in the lower corners of the frame instead of below it.
local INSIDE = {format = "short", x = 0, y = 0}

UnitFrames.info.layouts = {
	-- Places and sizes of the settings of LUI on Retail 9.0. The colors stay the ones of LUI.
	compact = {
		units = {
			player = {
				x = -FROM_MIDDLE, y = -371, foot = 0,
				health = SLIM,
				texts = {
					health = INSIDE,
					power = {format = "short", point = "BOTTOMLEFT", relativePoint = "BOTTOMLEFT", x = 0, y = 0, whenEmpty = false},
				},
				icons = {role = {enabled = false}},
				castbar = {point = "CENTER", relativePoint = "CENTER", x = -CASTBAR_FROM_MIDDLE, y = -120},
			},
			target = {
				x = FROM_MIDDLE, y = -371, foot = 0,
				health = SLIM,
				texts = {
					name = {relativePoint = "TOPLEFT", x = 0, y = 8}, -- above the crown of a leader
					health = INSIDE,
					percent = {y = 6},
					power = {format = "short", point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT", x = 0, y = 0, whenEmpty = false},
				},
				castbar = {point = "CENTER", relativePoint = "CENTER", x = CASTBAR_FROM_MIDDLE, y = -120},
				buffs = {point = "TOPLEFT", relativePoint = "BOTTOMLEFT", y = -6, growY = "DOWN"},
				debuffs = {point = "TOPRIGHT", relativePoint = "BOTTOMRIGHT", y = -39, growY = "DOWN"},
			},
			targettarget = {x = 465, y = -307}, -- raised as much as the name of the target
			-- It was tied to the left edge of the screen, opposite of the target's target on the screen of that time.
			focus = {x = -465, y = -307},
			pet = {point = "BOTTOM", x = -442, y = 1.5},
			pettarget = {point = "BOTTOM", x = -442, y = 47},
			raid = {enabled = false},
			arena = {enabled = false},
		},
	},
}

-- Until 2026-12-23 "Compact" had the player 5 closer to the middle than the target, with a slim cast bar right above the frame.
local OLD_PLACE = {point = "CENTER", anchor = "", x = -230, y = -371}
local OLD_CASTBAR = {width = 250, height = 20, icon = false, point = "CENTER", relativePoint = "CENTER", x = -230, y = -340}

local function HasValues(settings, values)
	for key, value in pairs(values) do
		if settings[key] ~= value then return false end
	end
	return true
end

local function Mirror(profile, new)
	local player = profile.units.player
	new = new.units.player
	if HasValues(player, OLD_PLACE) then player.x = new.x end
	if HasValues(player.castbar, OLD_CASTBAR) then
		for key in pairs(OLD_CASTBAR) do player.castbar[key] = new.castbar[key] end
	end
end

-- Until the same day its bars had two textures with a common gradient, and health and power touched.
local OLD_STYLE = {healthTexture = "LUIm Flat", powerTexture = "LUIm Flat Lower", castbarTexture = "LUIm Flat"}
local OLD_GAP, OLD_FOOT, LINE = 2, -2, 2

local function Flatten(profile, new)
	local function Change(style)
		for key, old in pairs(OLD_STYLE) do
			if style[key] == old then style[key] = new.style[key] end
		end
	end
	Change(profile.style)
	for _, unit in pairs(profile.units) do Change(unit.style) end
	for _, key in ipairs({"player", "target"}) do
		local unit = profile.units[key]
		if unit.power.y == OLD_GAP and unit.foot == OLD_FOOT and unit.health.height > LINE then
			-- The line takes its place from the health, so that the frame and the power stay where they are.
			unit.power.y, unit.foot, unit.health.height = 0, 0, unit.health.height - LINE
		end
	end
end

--- Bring a profile up to date that was made before the layout "Compact" changed. Each step happens once in each profile, when that is first
--- used again. What the player has changed stays. Other layouts follow the default settings by themselves.
function UnitFrames:UpdateProfile()
	local profile, compact = self.db.profile, LUIm.db.profile.layout == "compact"
	local new = compact and LUIm:GetLayoutSettings(self, "compact")
	if compact and not profile.mirrored then Mirror(profile, new) end
	if compact and not profile.flat then Flatten(profile, new) end
	profile.mirrored, profile.flat = true, true
end

-- ####################################################################################################################
-- ##### Pictures #####################################################################################################
-- ####################################################################################################################

local SHOWN = {"player", "target", "targettarget", "focus", "pet", "pettarget"}
local PARTY = 4 -- without the player

local function GetBarColor(bar, resource)
	if bar.color == "class" then return LUIm:GetColor(LUIm.playerClass) end
	if bar.color == "power" then return LUIm:GetColor(resource) end
	return bar.custom.r, bar.custom.g, bar.custom.b
end

-- A frame with its bars. Returns the box around it.
local function DrawFrame(canvas, settings, style)
	local scale = canvas.scale
	local frame = canvas:Box(1, 0, 0, 0)
	frame:SetSize(settings.width * scale, UnitFrames.GetHeight(settings) * scale)
	local health = canvas:Bar(2, style.healthTexture, GetBarColor(settings.health))
	health:SetSize(settings.width * scale, settings.health.height * scale)
	health:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	if settings.power.enabled then
		local power = canvas:Bar(2, style.powerTexture, GetBarColor(settings.power, "MANA"))
		power:SetSize(settings.width * scale, settings.power.height * scale)
		power:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, settings.foot > 0 and settings.foot * scale or 0)
	end
	return frame
end

function UnitFrames.info.drawLayout(canvas, profile)
	local scale = canvas.scale
	for _, key in ipairs(SHOWN) do
		local settings = profile.units[key]
		if settings.enabled then
			DrawFrame(canvas, settings, profile.style):SetPoint(settings.point, canvas, settings.point, settings.x * scale, settings.y * scale)
			local castbar = settings.castbar
			if castbar and castbar.enabled and castbar.screen then
				local r, g, b = LUIm:GetColor(LUIm.playerClass)
				local box = canvas:Box(0, r, g, b, 0.4)
				box:SetSize(castbar.width * scale, castbar.height * scale)
				box:SetPoint(castbar.point, canvas, castbar.relativePoint, castbar.x * scale, castbar.y * scale)
			end
		end
	end
	local party = profile.units.party
	local step = UnitFrames.GetHeight(party) + party.spacing
	for i = 1, party.enabled and PARTY or 0 do
		DrawFrame(canvas, party, profile.style):SetPoint(party.point, canvas, party.point, party.x * scale, (party.y + ((PARTY + 1) / 2 - i) * step) * scale)
	end
end

-- ####################################################################################################################
-- ##### Space ########################################################################################################
-- ####################################################################################################################

-- Worked out from settings that may belong to a layout nobody has installed yet, so no frame can be asked.

local MEMBERS = {party = 4, maintank = 4} -- without the player
local ICONS = 4 -- auras beside a frame that count: a full line would reach across the screen
local RAID_GROUPS, RAID_MEMBERS = 8, 5

local function Join(area, other)
	area.left, area.bottom = min(area.left, other.left), min(area.bottom, other.bottom)
	area.right, area.top = max(area.right, other.right), max(area.top, other.top)
end

local function Shift(area, x, y) return {left = area.left + x, bottom = area.bottom + y, right = area.right + x, top = area.top + y} end

local function GetScreen() return {left = 0, bottom = 0, right = UIParent:GetWidth(), top = UIParent:GetHeight()} end

-- A rectangle at a point of another one. The distance is scaled with the frame it belongs to.
local function PlaceAt(other, relativePoint, settings, width, height, scale)
	local toX, toY = LUIm.GetFractions(relativePoint)
	local fromX, fromY = LUIm.GetFractions(settings.point)
	local left = other.left + toX * (other.right - other.left) + settings.x * scale - fromX * width
	local bottom = other.bottom + toY * (other.top - other.bottom) + settings.y * scale - fromY * height
	return {left = left, bottom = bottom, right = left + width, top = bottom + height}
end

-- What a unit stands on: the screen or the frame it is tied to, with the same exceptions as UnitFrames:GetAnchor.
local GetFrames
local function GetGround(units, key)
	local settings = units[key]
	local seen, anchor = {[key] = true}, settings.anchor
	while units[anchor] do
		if seen[anchor] then return GetScreen(), settings.point end -- a circle
		seen[anchor] = true
		anchor = units[anchor].anchor
	end
	if not units[settings.anchor] then return GetScreen(), settings.point end
	return GetFrames(units, settings.anchor)[1], settings.relativePoint or settings.point, true
end

--- Whether a unit is tied to the frame of another one, and goes where that one goes. One that is turned off goes nowhere.
function UnitFrames.IsTied(units, key)
	local anchor = units[units[key].anchor]
	return select(3, GetGround(units, key)) == true and anchor.enabled and UnitFrames:IsAvailable(units[key].anchor)
end

-- All frames of a unit without what is around them.
function GetFrames(units, key)
	local settings, info = units[key], UnitFrames.unitInfo[key]
	local scale = settings.scale
	local width, height = settings.width * scale, UnitFrames.GetHeight(settings) * scale
	local ground, relativePoint = GetGround(units, key)
	local count = info.count or MEMBERS[key] and MEMBERS[key] + (settings.showPlayer and 1 or 0) or 1
	local _, _, x, y = unpack(UnitFrames.directions[settings.grow or "DOWN"])
	x, y = x * (width + (settings.spacing or 0) * scale), y * (height + (settings.spacing or 0) * scale)
	local first
	if info.group then -- all of them together have the place
		local all = PlaceAt(ground, relativePoint, settings, width + abs(x) * (count - 1), height + abs(y) * (count - 1), 1)
		first = {left = x < 0 and all.right - width or all.left, bottom = y < 0 and all.top - height or all.bottom}
		first.right, first.top = first.left + width, first.bottom + height
	else
		first = PlaceAt(ground, relativePoint, settings, width, height, 1)
		if info.usual and select(2, LUIm.GetFractions(settings.point)) == 0.5 then first = Shift(first, 0, -y * (info.usual - 1) / 2) end
	end
	local frames = {}
	for i = 1, count do frames[i] = Shift(first, x * (i - 1), y * (i - 1)) end
	return frames
end

-- One line of auras.
local function GetAuraLine(frame, settings, scale)
	local count = min(settings.count, settings.perRow)
	local from, to = LUIm.GetFractions(settings.point), LUIm.GetFractions(settings.relativePoint)
	if from ~= to then count = min(count, ICONS) end
	return PlaceAt(frame, settings.relativePoint, settings, (count * (settings.size + settings.spacing) - settings.spacing) * scale, settings.size * scale, scale)
end

local function GetRaidArea(units)
	local settings = units.raid
	local ground, relativePoint = GetGround(units, "raid")
	local perRow = settings.groupsPerRow
	local rows = ceil(RAID_GROUPS / (settings.compact and select(2, UnitFrames.GetNarrowLayout(settings)) or perRow))
	local height = RAID_MEMBERS * (UnitFrames.GetHeight(settings) + settings.spacing) - settings.spacing
	local label = settings.labels.enabled and settings.labels.size + settings.labels.spacing or 0
	local area = PlaceAt(ground, relativePoint, settings, perRow * (settings.width + settings.groupSpacing) - settings.groupSpacing, height, 1)
	local more = (rows - 1) * (height + settings.groupSpacing * 2 + label)
	if settings.point:find("BOTTOM") then area.top = area.top + more else area.bottom = area.bottom - more end
	area.top = area.top + label
	return area
end

-- A cast bar with its icon.
local function GetCastbarArea(frame, settings)
	local castbar, scale = settings.castbar, settings.scale
	local bar = PlaceAt(castbar.screen and GetScreen() or frame, castbar.relativePoint, castbar, castbar.width * scale, castbar.height * scale, scale)
	local icon = castbar.icon and (castbar.iconGap + castbar.iconSize) * scale or 0
	if castbar.side == "RIGHT" then bar.right = bar.right + icon else bar.left = bar.left - icon end
	return bar
end

--- The space of all frames of a unit with their auras, cast bars and the frames that belong to them.
---@param units table @ settings of all units
---@param key string @ a unit without a parent
---@return table area @ left, bottom, right, top
---@return table? castbar @ the same for a cast bar with a place of its own on the screen
function UnitFrames.GetUnitArea(units, key)
	if key == "raid" then return GetRaidArea(units) end
	local settings, area, screenCastbar = units[key], nil, nil
	local scale, castbar = settings.scale, settings.castbar
	for _, frame in ipairs(GetFrames(units, key)) do
		area = area or Shift(frame, 0, 0)
		Join(area, frame)
		if castbar and castbar.enabled then
			local bar = GetCastbarArea(frame, settings)
			if castbar.screen then screenCastbar = bar else Join(area, bar) end
		end
		for _, auras in ipairs({settings.buffs or false, settings.debuffs or false}) do
			if auras and auras.enabled then Join(area, GetAuraLine(frame, auras, scale)) end
		end
		for _, info in ipairs(UnitFrames.units) do
			local child = units[info.key]
			if info.parent == key and child.enabled then
				local size = info.suffix and scale or child.scale -- those of a group are scaled with it
				Join(area, PlaceAt(frame, child.relativePoint, child, child.width * size, UnitFrames.GetHeight(child) * size, size))
			end
		end
	end
	return area, screenCastbar
end

local function Round(value) return floor(value + 0.5) end

--- Tie a unit to another one, or with "" to the screen. It stays where it is: only what its place is counted from is another one.
---@param key string
---@param anchor string
function UnitFrames:SetAnchor(key, anchor)
	local units = self.db.profile.units
	local settings, before = units[key], GetFrames(units, key)[1]
	settings.anchor = anchor
	local after = GetFrames(units, key)[1]
	settings.x, settings.y = Round(settings.x + before.left - after.left), Round(settings.y + before.bottom - after.bottom)
	self:Update(key)
end

-- How far something has to be moved to be on the screen.
local function GetWayBack(area)
	local screen = GetScreen()
	return max(screen.left - area.left, min(0, screen.right - area.right)), max(screen.bottom - area.bottom, min(0, screen.top - area.top))
end

--- Bring a unit or its cast bar back to the screen, after another corner was chosen for it: the old distance can lead away from there. Auras do not count.
--- There may be none, and the frame would stand far from its corner for nothing.
---@param key string
---@param castbar boolean? @ the cast bar, one with a place of its own on the screen
function UnitFrames:KeepOnScreen(key, castbar)
	local units = self.db.profile.units
	local settings, scale = units[key], 1
	local area
	if key == "raid" then
		area = GetRaidArea(units)
	else
		local frames, bar = GetFrames(units, key), settings.castbar
		area = Shift(frames[1], 0, 0)
		if castbar then
			area, settings, scale = GetCastbarArea(area, settings), bar, settings.scale
		else
			for _, frame in ipairs(frames) do
				Join(area, frame)
				if bar and bar.enabled and not bar.screen then Join(area, GetCastbarArea(frame, settings)) end
			end
		end
	end
	local x, y = GetWayBack(area)
	settings.x, settings.y = Round(settings.x + x / scale), Round(settings.y + y / scale)
	self:Update(key)
end

-- ####################################################################################################################
-- ##### Sides for Auras ##############################################################################################
-- ####################################################################################################################

-- How far auras are from what they stand above or below, and from the left or right edge of the frame.
local AURA_GAP, AURA_SIDE_GAP = 4, 9

-- How the auras of a side stand. Their own corner is the one they grow away from, so that more lines never come closer to the frame.
local SIDES = {
	above = {own = "BOTTOM", other = "TOP", growY = "UP"},
	below = {own = "TOP", other = "BOTTOM", growY = "DOWN"},
	left = {growX = "LEFT", growY = "DOWN", point = "TOPRIGHT", relativePoint = "TOPLEFT", x = -AURA_SIDE_GAP},
	right = {growX = "RIGHT", growY = "DOWN", point = "TOPLEFT", relativePoint = "TOPRIGHT", x = AURA_SIDE_GAP},
}

-- The frame by itself, in its own scale: where it is on the screen does not matter here.
local function GetBareFrame(settings) return {left = 0, bottom = 0, right = settings.width, top = UnitFrames.GetHeight(settings)} end

local function GetFirstLine(frame, auras)
	local count = min(auras.perRow, auras.dim and not auras.mine and auras.count * 2 or auras.count)
	return PlaceAt(frame, auras.relativePoint, auras, count * (auras.size + auras.spacing) - auras.spacing, auras.size, 1)
end

--- On which side of its frame the first line of auras is: "above", "below", "left", "right", or nil for any other place.
---@param settings table @ of the unit
---@param kind string @ "buffs" or "debuffs"
---@return string?
function UnitFrames.GetAuraSide(settings, kind)
	local auras, frame = settings[kind], GetBareFrame(settings)
	local line = GetFirstLine(frame, auras)
	-- First the sides: below a long name beside the frame they are also lower than the frame.
	if line.right <= frame.left and auras.growX == "LEFT" then return "left" end
	if line.left >= frame.right and auras.growX == "RIGHT" then return "right" end
	if line.bottom >= frame.top and auras.growY == "UP" then return "above" end
	if line.top <= frame.bottom and auras.growY == "DOWN" then return "below" end
end

-- What auras should not cover: texts, the cast bar at the frame, the class resource and the first line of the other auras.
local function GetObstacles(frame, settings, kind)
	local list = {}
	for _, text in pairs(settings.texts) do
		-- A text without a longest width has the one of the frame here. How long it really is can be secret.
		if text.enabled then list[#list + 1] = PlaceAt(frame, text.relativePoint, text, text.width > 0 and text.width or settings.width, text.size, 1) end
	end
	local castbar, points = settings.castbar, settings.classpower
	if castbar and castbar.enabled and not castbar.screen then
		local bar = PlaceAt(frame, castbar.relativePoint, castbar, castbar.width, castbar.height, 1)
		if castbar.icon then bar.bottom, bar.top = min(bar.bottom, (bar.bottom + bar.top - castbar.iconSize) / 2), max(bar.top, (bar.bottom + bar.top + castbar.iconSize) / 2) end
		list[#list + 1] = bar
	end
	if points and points.enabled then list[#list + 1] = {left = frame.left, right = frame.right, bottom = frame.top, top = frame.top + max(0, points.y) + points.height} end
	local other = settings[kind == "buffs" and "debuffs" or "buffs"]
	if other and other.enabled then list[#list + 1] = GetFirstLine(frame, other) end
	return list
end

local function IsOver(a, b) return a.left < b.right and b.left < a.right and a.bottom < b.top and b.bottom < a.top end

--- Put the auras of a unit on a side of its frame, next to it but clear of what is there already. Only the first line of the other auras counts.
---@param key string
---@param kind string @ "buffs" or "debuffs"
---@param side string @ "above", "below", "left" or "right"
function UnitFrames:SetAuraSide(key, kind, side)
	local settings, place = self.db.profile.units[key], SIDES[side]
	local auras, frame, before = settings[kind], GetBareFrame(settings), self.GetAuraSide(settings, kind)
	if place.growX then
		auras.point, auras.relativePoint, auras.growX, auras.x, auras.y = place.point, place.relativePoint, place.growX, place.x, 0
	else
		-- The direction for a side is not what was chosen for a line above or below.
		if before == "left" or before == "right" then auras.growX = kind == "buffs" and "RIGHT" or "LEFT" end
		local edge = auras.growX == "LEFT" and "RIGHT" or "LEFT"
		auras.point, auras.relativePoint, auras.x = place.own .. edge, place.other .. edge, 0
		auras.y = side == "above" and AURA_GAP or -AURA_GAP
	end
	auras.growY = place.growY

	-- Every step goes past one of them and never back, so there are at most as many steps as obstacles.
	local obstacles = GetObstacles(frame, settings, kind)
	for _ = 1, #obstacles do
		local line, moved = GetFirstLine(frame, auras), false
		for _, obstacle in ipairs(obstacles) do
			if not moved and IsOver(line, obstacle) then
				auras.y, moved = auras.y + (side == "above" and ceil(obstacle.top + AURA_GAP - line.bottom) or floor(obstacle.bottom - AURA_GAP - line.top)), true
			end
		end
		if not moved then break end
	end
	self:Update(key)
end

function UnitFrames.info.getAreas(add, profile)
	for _, info in ipairs(UnitFrames.units) do
		if not info.parent and profile.units[info.key].enabled and UnitFrames:IsAvailable(info.key) then
			local area, castbar = UnitFrames.GetUnitArea(profile.units, info.key)
			add(info.title, area.left, area.bottom, area.right, area.top)
			if castbar then add(L["%s: cast bar"]:format(info.title), castbar.left, castbar.bottom, castbar.right, castbar.top) end
		end
	end
end

-- What the installer asks for, see installer/steps.lua. The frames that are often not wanted have a line around their place.
local OUTLINED = {"raid", "boss", "arena"}

local function CreateUnitChoice(key, name)
	return {
		kind = "toggle", name = name, hidden = function() return not UnitFrames:IsAvailable(key) end,
		read = function(settings) return settings.units[key].enabled end, set = function(settings, value) settings.units[key].enabled = value end,
	}
end

UnitFrames.info.choices = {
	{
		kind = "dropdown", name = L["Texture of the bars"], items = function() return LUIm:GetMediaItems("statusbar") end,
		read = function(settings) return settings.style.healthTexture end,
		set = function(settings, value) settings.style.healthTexture, settings.style.powerTexture = value, value end,
	},
	CreateUnitChoice("party", L["Party"]), CreateUnitChoice("raid", L["Raid"]), CreateUnitChoice("arena", L["Arena Enemies"]),
}

function UnitFrames.info.drawPreview(canvas, profile)
	UnitFrames.info.drawLayout(canvas, profile)
	for _, key in ipairs(OUTLINED) do
		if profile.units[key].enabled and UnitFrames:IsAvailable(key) then
			local area = UnitFrames.GetUnitArea(profile.units, key)
			canvas:Outline(area.left, area.bottom, area.right, area.top)
		end
	end
end
