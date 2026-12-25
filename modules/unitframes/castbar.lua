--- The cast bars of the unit frames.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames

local abs, CreateFrame, max, min = math.abs, CreateFrame, math.max, math.min

-- ####################################################################################################################
-- ##### Colors #######################################################################################################
-- ####################################################################################################################

local function UpdateColor(castbar, unit)
	local settings = castbar.frame.settings.castbar
	local color = settings.color == "class" and UnitFrames.GetUnitColor(unit == "pet" and "player" or unit)
	if color then
		local r, g, b = color:GetRGB()
		castbar:SetStatusBarColor(r, g, b, settings.alpha)
	else
		castbar:SetStatusBarColor(settings.custom.r, settings.custom.g, settings.custom.b, settings.alpha)
	end
end

-- Casts that cannot be interrupted can be left out. Only the game may know which these are.
local function OnCastStart(castbar, unit, _, notInterruptible)
	UpdateColor(castbar, unit)
	if castbar.frame.settings.castbar.shielded then castbar:SetAlpha(1) else castbar:SetAlphaFromBoolean(notInterruptible, 0, 1) end
end

local function OnInterruptible(castbar, _, _, notInterruptible)
	if not castbar.frame.settings.castbar.shielded then castbar:SetAlphaFromBoolean(notInterruptible, 0, 1) end
end

local function ShowFailure(castbar)
	local settings = castbar.frame.settings.castbar
	castbar:SetStatusBarColor(settings.failColor.r, settings.failColor.g, settings.failColor.b, settings.alpha)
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
	local shield = CreateFrame("Frame", nil, castbar)
	shield:SetAllPoints(castbar)
	shield.fill = shield:CreateTexture(nil, "ARTWORK")
	shield.fill:SetAllPoints(shield)
	shield.backdrop = LUIm:CreateBackdrop(shield, {edge = 4})
	shield.backdrop:SetFillColor(0, 0, 0, 0)
	shield.text = shield:CreateFontString(nil, "OVERLAY")
	shield.text:SetPoint("CENTER", shield, "CENTER", 0, 0)
	castbar.Shield = shield

	local icon = CreateFrame("Frame", nil, castbar)
	castbar.iconHolder = icon
	castbar.Icon = LUIm:CreateIcon(icon)

	castbar.Text = castbar:CreateFontString(nil, "OVERLAY")
	castbar.Text:SetJustifyH("LEFT")
	castbar.Text:SetWordWrap(false)
	castbar.Time = castbar:CreateFontString(nil, "OVERLAY")
	castbar.Time:SetJustifyH("RIGHT")
	for _, text in ipairs({castbar.Text, castbar.Time, shield.text}) do
		-- oUF writes into them as soon as the element is turned on.
		self.SetFont(text, self:GetStyle(frame.key), frame.settings.castbar.size)
		text:SetShadowColor(0, 0, 0, 1)
		text:SetShadowOffset(1, -1)
	end

	if frame.settings.castbar.latency ~= nil then
		castbar.latency = castbar:CreateTexture(nil, "ARTWORK", nil, 1)
		castbar.SafeZone = castbar.latency
	end

	castbar.PostCastStart, castbar.PostCastInterruptible = OnCastStart, OnInterruptible
	castbar.PostCastFail, castbar.PostCastInterrupted = ShowFailure, ShowFailure
	frame.Castbar = castbar
end

-- ####################################################################################################################
-- ##### Settings #####################################################################################################
-- ####################################################################################################################

-- When the action bar of a vehicle or a quest comes or goes.
UnitFrames.vehicleEvents = {"UPDATE_OVERRIDE_ACTIONBAR", "UPDATE_VEHICLE_ACTIONBAR", "UPDATE_POSSESS_BAR"}

function UnitFrames.HasSpecialActionBar()
	for _, name in ipairs({"HasOverrideActionBar", "HasVehicleActionBar", "IsPossessBarVisible"}) do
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
	castbar.Time:SetText(castbar.frame.settings.castbar.total and "1.5 / 3.0" or "1.5")
	castbar.Icon:SetTexture("Interface\\Icons\\Spell_Nature_Lightning")
	castbar.Shield:SetAlpha(0)
	castbar:SetAlpha(1)
	UpdateColor(castbar, "player")
	castbar:Show()
end

-- A thick border grows outwards. Inside it would lie on the empty part of the bar.
local BORDER = 4
local function GetBorderStyle(style, settings)
	return {border = style.border, edge = settings.borderSize, padding = max(BORDER, settings.borderSize)}
end

local function ApplyShield(shield, settings, style)
	local fill, border = settings.shieldColor, settings.shieldBorder and settings.shieldBorderColor or nil
	shield.fill:SetColorTexture(fill.r, fill.g, fill.b, fill.a)
	shield.backdrop:SetStyle(GetBorderStyle(style, settings))
	shield.backdrop:SetShown(border ~= nil)
	if border then shield.backdrop:SetBorderColor(border.r, border.g, border.b, border.a) end
	UnitFrames.SetFont(shield.text, style, settings.size)
	shield.text:SetText("** " .. L["Shielded"] .. " **")
	shield.text:SetTextColor(settings.nameColor.r, settings.nameColor.g, settings.nameColor.b)
	shield.text:SetShown(settings.shieldText)
end

local MARGIN = 5 -- behind the name, without a time

local function ApplyText(text, castbar, settings, style, id, point)
	local isName = id == "name"
	UnitFrames.SetFont(text, style, isName and settings.size or settings.timeSize, nil, isName and "font" or "numberFont")
	text:ClearAllPoints()
	text:SetPoint(point, castbar, point, settings[id .. "X"], settings[id .. "Y"])
	local color = settings[id .. "Color"]
	text:SetTextColor(color.r, color.g, color.b)
	text:SetShown(settings[id])
end

local formatter -- like the one of oUF, which keeps it to itself

-- The game writes the time by itself, because it can be secret, and can put the whole time behind it. oUF makes the binding when the cast bar
-- is turned on for the first time.
local function ApplyTotal(castbar, settings)
	local binding = castbar.Time.binding
	if not binding or (castbar.hasTotal or false) == settings.total then return end
	castbar.hasTotal = settings.total
	if not formatter then
		formatter = C_StringUtil.CreateSecondsFormatter()
		formatter:SetDefaultAbbreviation(Enum.SecondsFormatterAbbreviation.OneLetter)
		formatter:SetMinInterval(Enum.SecondsFormatterInterval.Seconds)
		formatter:SetMillisecondsThreshold(60)
	end
	local property = Enum.DurationTextBindingProperty
	local left, whole = {property = property.RemainingDuration, formatter = formatter}, {property = property.TotalDuration, formatter = formatter}
	if settings.total then binding:SetTextFormat("{} / {}", {left, whole}) else binding:SetTextFormat("{}", {left}) end
end

function UnitFrames:ApplyCastbar(frame, style)
	local castbar, settings = frame.Castbar, frame.settings.castbar
	castbar:SetSize(settings.width, settings.height)
	self.Place(castbar, settings, not settings.screen and frame or nil)
	castbar:SetBarTexture(style.castbarTexture)
	castbar.empty:SetTexture(LUIm:GetMedia("statusbar", style.castbarEmptyTexture))
	local background, border = settings.background, settings.border
	castbar.empty:SetVertexColor(background.r, background.g, background.b, background.a)
	castbar.backdrop:SetStyle(GetBorderStyle(style, settings))
	castbar.backdrop:SetBorderColor(border.r, border.g, border.b, border.a)
	ApplyShield(castbar.Shield, settings, style)

	castbar.iconHolder:SetShown(settings.icon)
	castbar.iconHolder:SetSize(settings.iconSize, settings.iconSize)
	LUIm.SetIconSize(castbar.Icon, settings.iconSize)
	castbar.iconHolder:ClearAllPoints()
	if settings.side == "RIGHT" then
		castbar.iconHolder:SetPoint("LEFT", castbar, "RIGHT", settings.iconGap, 0)
	else
		castbar.iconHolder:SetPoint("RIGHT", castbar, "LEFT", -settings.iconGap, 0)
	end
	castbar.timeToHold = settings.hold

	ApplyText(castbar.Text, castbar, settings, style, "name", "LEFT")
	ApplyText(castbar.Time, castbar, settings, style, "time", "RIGHT")
	-- The name ends inside of the bar, and before the time if that is behind it. The time can also be moved to the other side, or to another line.
	local right, timeWidth = settings.width - MARGIN, settings.timeSize * (settings.total and 6 or 3)
	local timeRight = settings.width + settings.timeX
	local sameLine = abs(settings.nameY - settings.timeY) < (settings.size + settings.timeSize) / 2
	if settings.time and sameLine and timeRight - timeWidth / 2 > settings.nameX then right = min(right, timeRight - timeWidth) end
	local room = right - settings.nameX
	castbar.Text:SetWidth(max(1, room))
	if room < settings.size then castbar.Text:Hide() end -- not even for one letter
	if castbar.latency then
		local color = settings.latencyColor
		castbar.latency:SetTexture(LUIm:GetMedia("statusbar", style.castbarEmptyTexture))
		castbar.latency:SetVertexColor(color.r, color.g, color.b, color.a)
		castbar.SafeZone = settings.latency and castbar.latency or nil
		castbar.latency:SetShown(settings.latency)
	end

	-- While it is off, the game's own cast bar of the player comes back.
	if settings.enabled and not self.previewing and not (settings.vehicle and self.HasSpecialActionBar()) then
		if not frame:IsElementEnabled("Castbar") then castbar:Hide() end
		self.SetElementEnabled(frame, "Castbar", true)
	else
		self.SetElementEnabled(frame, "Castbar", false)
		castbar:Hide()
		if settings.enabled and self.previewing then ShowExample(castbar) end
	end
	ApplyTotal(castbar, settings)
end
