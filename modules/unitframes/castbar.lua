--- The cast bars of the unit frames.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames

local CreateFrame = CreateFrame

local BAR_ALPHA = 0.68
local HOLD = 0.6 -- seconds an interrupted cast stays on the screen

-- ####################################################################################################################
-- ##### Colors #######################################################################################################
-- ####################################################################################################################

local function UpdateColor(castbar, unit)
	local settings = castbar.frame.settings.castbar
	local color = settings.color == "class" and UnitFrames.GetUnitColor(unit == "pet" and "player" or unit)
	if color then
		local r, g, b = color:GetRGB()
		castbar:SetStatusBarColor(r, g, b, BAR_ALPHA)
	else
		castbar:SetStatusBarColor(settings.custom.r, settings.custom.g, settings.custom.b, BAR_ALPHA)
	end
end

local function ShowFailure(castbar)
	castbar:SetStatusBarColor(0.8, 0.1, 0.1, BAR_ALPHA)
end

-- ####################################################################################################################
-- ##### Creation #####################################################################################################
-- ####################################################################################################################

function UnitFrames:CreateCastbar(frame)
	local castbar = LUIm:CreateBar(frame)
	castbar.frame = frame
	castbar:SetFrameLevel(frame:GetFrameLevel() + 10)
	castbar:Hide()
	castbar.shade:Hide()
	castbar.backdrop = LUIm:CreateBackdrop(castbar, {edge = 4})
	castbar.backdrop:SetFillColor(0, 0, 0, 0)

	-- Lies over the bar while the cast cannot be interrupted. Only the game may know that, so oUF passes it on as the alpha.
	castbar.Shield = castbar:CreateTexture(nil, "ARTWORK", nil, 2)
	castbar.Shield:SetAllPoints(castbar)
	castbar.Shield:SetColorTexture(0.5, 0, 0, 0.45)

	local icon = CreateFrame("Frame", nil, castbar)
	icon.backdrop = LUIm:CreateBackdrop(icon, {edge = 4})
	castbar.iconHolder = icon
	castbar.Icon = icon:CreateTexture(nil, "ARTWORK")
	castbar.Icon:SetAllPoints(icon)
	castbar.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	castbar.Text = castbar:CreateFontString(nil, "OVERLAY")
	castbar.Text:SetPoint("LEFT", castbar, "LEFT", 5, 1)
	castbar.Text:SetJustifyH("LEFT")
	castbar.Text:SetWordWrap(false)
	castbar.Time = castbar:CreateFontString(nil, "OVERLAY")
	castbar.Time:SetPoint("RIGHT", castbar, "RIGHT", -5, 1)
	castbar.Time:SetJustifyH("RIGHT")
	for _, text in ipairs({castbar.Text, castbar.Time}) do
		-- oUF writes into them as soon as the element is turned on.
		self.SetFont(text, self.db.profile.style, frame.settings.castbar.size)
		text:SetTextColor(0.9, 0.9, 0.9)
		text:SetShadowColor(0, 0, 0, 1)
		text:SetShadowOffset(1, -1)
	end

	if frame.settings.castbar.latency ~= nil then
		castbar.latency = castbar:CreateTexture(nil, "ARTWORK", nil, 1)
		castbar.latency:SetColorTexture(0.11, 0.11, 0.11, 0.74)
		castbar.SafeZone = castbar.latency
	end

	castbar.timeToHold = HOLD
	castbar.PostCastStart, castbar.PostCastFail, castbar.PostCastInterrupted = UpdateColor, ShowFailure, ShowFailure
	frame.Castbar = castbar
end

-- ####################################################################################################################
-- ##### Settings #####################################################################################################
-- ####################################################################################################################

-- When the action bar of a vehicle or a quest comes or goes.
UnitFrames.vehicleEvents = {"UPDATE_OVERRIDE_ACTIONBAR", "UPDATE_VEHICLE_ACTIONBAR", "UPDATE_POSSESS_BAR"}

function UnitFrames.HasSpecialActionBar()
	for _, name in ipairs({"HasOverrideActionBar", "HasVehicleActionBar", "HasPossessBar"}) do
		local func = C_ActionBar[name] or _G[name]
		if func and func() then return true end
	end
	return false
end

--- Leave the cast bar to the game while the player is in a vehicle, if that is wanted.
function UnitFrames:UpdateVehicleCastbar()
	local frame = self.frames.player and self.frames.player[1]
	local settings = self.db.profile.units.player.castbar
	if not frame or self.previewing or not settings.enabled or not settings.vehicle then return end
	-- oUF gives the game its cast bar back when the element is turned off.
	self.SetElementEnabled(frame, "Castbar", not self.HasSpecialActionBar())
end

-- A cast that never ends, to see the bar while it is set up.
local function ShowExample(castbar)
	castbar:SetMinMaxValues(0, 1)
	castbar:SetValue(0.6)
	castbar.Text:SetText(L["Example"])
	castbar.Time:SetText("1.5")
	castbar.Icon:SetTexture("Interface\\Icons\\Spell_Nature_Lightning")
	castbar.Shield:SetAlpha(0)
	UpdateColor(castbar, "player")
	castbar:Show()
end

function UnitFrames:ApplyCastbar(frame, style)
	local castbar, settings = frame.Castbar, frame.settings.castbar
	castbar:SetSize(settings.width, settings.height)
	self.Place(castbar, settings, not settings.screen and frame or nil)
	castbar:SetBarTexture(style.castbarTexture)
	castbar.empty:SetTexture(LUIm:GetMedia("statusbar", style.powerTexture))
	castbar.empty:SetVertexColor(0.15, 0.15, 0.15, 0.67)
	local border = style.borderColor
	for _, backdrop in ipairs({castbar.backdrop, castbar.iconHolder.backdrop}) do
		backdrop:SetStyle({border = style.border, edge = 4})
		backdrop:SetBorderColor(border.r, border.g, border.b, 0.7 * border.a)
	end

	castbar.iconHolder:SetShown(settings.icon)
	castbar.iconHolder:SetSize(settings.height, settings.height)
	castbar.iconHolder:ClearAllPoints()
	castbar.iconHolder:SetPoint("RIGHT", castbar, "LEFT", -10, 0)

	self.SetFont(castbar.Text, style, settings.size)
	self.SetFont(castbar.Time, style, settings.size)
	castbar.Time:SetShown(settings.time)
	castbar.Text:SetWidth(math.max(1, settings.width - 10 - (settings.time and settings.size * 3 or 0)))
	if castbar.latency then
		castbar.SafeZone = settings.latency and castbar.latency or nil
		castbar.latency:SetShown(settings.latency)
	end

	-- While it is off, the game's own cast bar of the player comes back.
	if settings.enabled and not self.previewing and not (settings.vehicle and self.HasSpecialActionBar()) then
		if not frame:IsElementEnabled("Castbar") then castbar:Hide() end
		frame:EnableElement("Castbar")
	else
		frame:DisableElement("Castbar")
		castbar:Hide()
		if settings.enabled and self.previewing then ShowExample(castbar) end
	end
end
