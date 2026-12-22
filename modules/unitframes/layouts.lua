--- What the layouts of the installer change on the unit frames, and how they look in its small pictures.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames

local ipairs = ipairs

-- ####################################################################################################################
-- ##### Layouts ######################################################################################################
-- ####################################################################################################################

-- Bars that touch, in a frame that is as high as both.
local NO_GAP, NO_FOOT = 2, -2
-- Numbers in the lower corners of the frame instead of below it.
local INSIDE = {format = "short", x = 0, y = 0}

UnitFrames.info.layouts = {
	-- Places, sizes and flat bars of the settings of LUI on Retail 9.0. The colors stay the ones of LUI.
	compact = {
		style = {healthTexture = "LUIm Flat", powerTexture = "LUIm Flat Lower", castbarTexture = "LUIm Flat"},
		units = {
			player = {
				x = -230, y = -371, foot = NO_FOOT,
				power = {y = NO_GAP},
				texts = {
					health = INSIDE,
					power = {format = "short", point = "BOTTOMLEFT", relativePoint = "BOTTOMLEFT", x = 0, y = 0, whenEmpty = false},
				},
				icons = {role = {enabled = false}},
				castbar = {width = 250, height = 20, icon = false, point = "CENTER", relativePoint = "CENTER", x = -230, y = -340},
			},
			target = {
				x = 235, y = -371, foot = NO_FOOT,
				power = {y = NO_GAP},
				texts = {
					name = {relativePoint = "TOPLEFT", x = 0, y = 8}, -- above the crown of a leader
					health = INSIDE,
					percent = {y = 6},
					power = {format = "short", point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT", x = 0, y = 0, whenEmpty = false},
				},
				castbar = {point = "CENTER", relativePoint = "CENTER", x = 390, y = -120},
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
local function DrawFrame(canvas, settings)
	local scale = canvas.scale
	local frame = canvas:Box(1, 0, 0, 0)
	frame:SetSize(settings.width * scale, UnitFrames.GetHeight(settings) * scale)
	local health = canvas:Box(2, GetBarColor(settings.health))
	health:SetSize(settings.width * scale, settings.health.height * scale)
	health:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	if settings.power.enabled then
		local power = canvas:Box(2, GetBarColor(settings.power, "MANA"))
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
			DrawFrame(canvas, settings):SetPoint(settings.point, canvas, settings.point, settings.x * scale, settings.y * scale)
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
		DrawFrame(canvas, party):SetPoint(party.point, canvas, party.point, party.x * scale, (party.y + ((PARTY + 1) / 2 - i) * step) * scale)
	end
end
