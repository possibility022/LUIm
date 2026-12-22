--- What is on a unit frame. CreateElements makes it once, ApplySettings sets it up as often as the settings change.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames
local oUF = LUIm.oUF

local CreateFrame, format, GetComboPoints, GetRuneCooldown, issecretvalue, pairs = CreateFrame, string.format, GetComboPoints, GetRuneCooldown, issecretvalue, pairs
local pcall, select, setmetatable, UnitHealthPercent, UnitIsConnected, UnitPower, UnitPowerMax = pcall, select, setmetatable, UnitHealthPercent, UnitIsConnected, UnitPower, UnitPowerMax

local GAP = 2 -- between health and power
local FOOT = 1 -- LUI's frames are one unit higher than their bars

local function SetElementEnabled(frame, name, enabled)
	if enabled then frame:EnableElement(name) else frame:DisableElement(name) end
end

-- ####################################################################################################################
-- ##### Bars #########################################################################################################
-- ####################################################################################################################

-- 0 with full health, else 1.
local notFull = C_CurveUtil.CreateCurve()
notFull:SetType(Enum.LuaCurveType.Step)
notFull:AddPoint(0, 1)
notFull:AddPoint(1, 0)

local function UpdatePercentAlpha(health, unit)
	local frame = health.__owner
	local whenFull = frame.settings.texts.percent.whenFull or not UnitIsConnected(unit)
	frame.texts.percent:SetAlpha(whenFull and 1 or UnitHealthPercent(unit, true, notFull))
end

-- oUF colors the bar, this its empty part.
local function ColorEmpty(bar, _, color)
	if color then bar.empty:SetVertexColor(color:GetRGB()) end
end

-- From red to green by the health left. oUF can do that too (colorSmooth), but not in Forever, which lacks a function for it.
local function OnHealthColor(health, unit, color)
	local frame = health.__owner
	if frame.settings.health.color == "health" and color == frame.colors.health then
		color = UnitHealthPercent(unit, true, color:GetCurve())
		health:SetStatusBarColor(color:GetRGB())
	end
	ColorEmpty(health, unit, color)
end

local function OnPowerColor(power, _, color, r, g, b)
	if color then
		r, g, b = color:GetRGB()
	elseif not r then
		local custom = power.__owner.settings.power.custom
		r, g, b = custom.r, custom.g, custom.b
	end
	power:SetBarColor(r, g, b)
end

local function CreateBars(frame)
	local health = LUIm:CreateBar(frame)
	health:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	health.colorTapping, health.colorDisconnected, health.colorHealth = true, true, true
	health.incomingHealOverflow = 1
	health.PostUpdate, health.PostUpdateColor = UpdatePercentAlpha, OnHealthColor
	frame.Health = health

	local power = LUIm:CreateBar(frame)
	power:SetPoint("TOPLEFT", health, "BOTTOMLEFT", 0, -GAP)
	power.colorDisconnected, power.frequentUpdates = true, frame.key == "player"
	power.PostUpdateColor = OnPowerColor
	frame.Power = power
end

-- Heals on their way and shields continue the health bar.
local function CreatePrediction(health)
	local clip = CreateFrame("Frame", nil, health)
	clip:SetAllPoints(health)
	clip:SetClipsChildren(true)
	local function Add(r, g, b, a, after)
		local bar = CreateFrame("StatusBar", nil, clip)
		bar:SetPoint("TOP", health, "TOP", 0, 0)
		bar:SetPoint("BOTTOM", health, "BOTTOM", 0, 0)
		bar:SetPoint("LEFT", after:GetStatusBarTexture(), "RIGHT", 0, 0)
		bar:SetStatusBarTexture(LUIm:GetMedia("statusbar", "LUIm Smooth"))
		bar:SetStatusBarColor(r, g, b, a)
		return bar
	end
	local heals = Add(0, 0.8, 0, 0.35, health)
	return {HealingAll = heals, DamageAbsorb = Add(0.6, 0.9, 1, 0.45, heals)}
end

local function ApplyPrediction(frame, enabled)
	local health = frame.Health
	if (health.HealingAll ~= nil) == enabled then return end
	-- oUF looks for the parts when the element is turned on.
	frame:DisableElement("Health")
	if enabled then health.prediction = health.prediction or CreatePrediction(health) end
	for name, bar in pairs(health.prediction) do health[name] = enabled and bar or nil end
	frame:EnableElement("Health")
end

local function ApplyBars(frame, style)
	local settings = frame.settings
	local health, power = frame.Health, frame.Power
	local smoothing = style.smooth and Enum.StatusBarInterpolation.ExponentialEaseOut or Enum.StatusBarInterpolation.Immediate

	local width = UnitFrames:GetWidth(frame.key)
	health:SetSize(width, settings.health.height)
	health:SetEmptyBrightness(style.empty)
	health:SetBarTexture(style.healthTexture)
	health.smoothing = smoothing
	health.colorClass = settings.health.color == "class"
	health:SetColorReaction(health.colorClass)
	local custom = settings.health.custom
	frame.colors.health:SetRGB(custom.r, custom.g, custom.b)
	ApplyPrediction(frame, settings.health.prediction)

	SetElementEnabled(frame, "Power", settings.power.enabled)
	if settings.power.enabled then
		power:SetSize(width, settings.power.height)
		power:SetEmptyBrightness(style.empty)
		power:SetBarTexture(style.powerTexture)
		power.smoothing = smoothing
		power.colorPower, power.colorClass = settings.power.color == "power", settings.power.color == "class"
		power:SetColorReaction(power.colorClass)
	end
end

--- The width of the frames of a unit.
function UnitFrames:GetWidth(key)
	return key == "raid" and self:GetRaidLayout() or self.db.profile.units[key].width
end

--- The height of a frame with these settings.
function UnitFrames.GetHeight(settings)
	return settings.health.height + (settings.power.enabled and GAP + settings.power.height + FOOT or 0)
end

-- ####################################################################################################################
-- ##### Texts ########################################################################################################
-- ####################################################################################################################

-- A font file that is missing is an error in some clients and a `false` in others. It must not cost the whole frame.
local function SetFont(text, style, size)
	local ok, loaded = pcall(text.SetFont, text, LUIm:GetMedia("font", style.font), size, style.outline)
	if not ok or loaded == false then
		text:SetFont(_G.STANDARD_TEXT_FONT, size, style.outline)
	end
end
UnitFrames.SetFont = SetFont

local function CreateTexts(frame)
	frame.texts = {}
	for id, settings in pairs(frame.settings.texts) do
		-- Texts on a bar of their own disappear with it.
		local text = (frame.textParents[id] or frame.overlay):CreateFontString(nil, "OVERLAY")
		SetFont(text, UnitFrames.db.profile.style, settings.size) -- some are written before their settings are applied
		text:SetWordWrap(false)
		text:SetShadowColor(0, 0, 0, 1)
		text:SetShadowOffset(1, -1)
		frame.texts[id] = text
	end
end

local function ApplyTexts(frame, style)
	for id, text in pairs(frame.texts) do
		local settings = frame.settings.texts[id]
		text:SetShown(settings.enabled)
		if settings.enabled then
			SetFont(text, style, settings.size)
			UnitFrames.Place(text, settings, frame.textParents[id] or frame)
			-- A frame can be narrower than its settings say, see GetWidth.
			local width = frame.key == "raid" and settings.width > 0 and math.min(settings.width, UnitFrames:GetWidth("raid") - 4) or settings.width
			text:SetWidth(width) -- 0: as wide as the text. The game cuts longer ones, also secret names.
			text:SetJustifyH(settings.point:match("LEFT") or settings.point:match("RIGHT") or "CENTER")
			text:SetTextColor(settings.custom.r, settings.custom.g, settings.custom.b)
			local tag = UnitFrames:GetTagString(id, settings)
			text.frequentUpdates = id == "pvp" and 1 or nil -- once a second, there is no event for it
			if tag then frame:Tag(text, tag) end
		else
			frame:Untag(text)
		end
	end
end

-- ####################################################################################################################
-- ##### Icons ########################################################################################################
-- ####################################################################################################################

-- Name in the settings: element of oUF, place on the frame.
local ICONS = {
	raid = {"RaidTargetIndicator", "CENTER", 0, 10},
	leader = {"LeaderIndicator", "TOPLEFT", 8, 0},
	role = {"GroupRoleIndicator", "TOPRIGHT", 4, 0},
	ready = {"ReadyCheckIndicator", "CENTER", 0, 0},
	resting = {"RestingIndicator", "TOPLEFT", 0, 0},
	combat = {"CombatIndicator", "BOTTOMLEFT", 0, 0},
	pvp = {"PvPIndicator", "TOPLEFT", 0, -8},
	happiness = {"Happiness", "TOPRIGHT", 0, 0},
}

local function CreateIcons(frame)
	for id in pairs(frame.settings.icons) do
		local element, point, x, y = unpack(ICONS[id])
		local icon = frame.overlay:CreateTexture(nil, "OVERLAY")
		icon:SetPoint("CENTER", frame, point, x, y)
		icon:Hide()
		frame[element] = icon
	end
end

local function ApplyIcons(frame)
	for id, settings in pairs(frame.settings.icons) do
		local element = ICONS[id][1]
		frame[element]:SetSize(settings.size, settings.size)
		SetElementEnabled(frame, element, settings.enabled)
	end
end

-- ####################################################################################################################
-- ##### Class Resources ##############################################################################################
-- ####################################################################################################################

local MAX_POINTS = 10

-- Spread the points in use over the width of the frame.
local function ArrangePoints(points, count)
	local settings = points.frame.settings
	local spacing = settings.classpower.spacing
	local width = (settings.width - (count - 1) * spacing) / count
	for i = 1, count do
		points[i]:SetSize(width, settings.classpower.height)
		points[i]:ClearAllPoints()
		points[i]:SetPoint("LEFT", points.holder, "LEFT", (i - 1) * (width + spacing), 0)
	end
	points.count = count
end

-- Combo points can be secret in a fight, and oUF compares them. Every point gets the whole number and shows its own part of it.
local function UpdateComboPoints(frame, event, _, powerType)
	if powerType and powerType ~= "COMBO_POINTS" then return end
	local points = frame.ClassPower
	local maximum = UnitPowerMax("player", Enum.PowerType.ComboPoints)
	if issecretvalue(maximum) or maximum < 1 then maximum = points.count or 5 end
	local current = LUIm.IsForever and GetComboPoints("player", "target") or UnitPower("player", Enum.PowerType.ComboPoints)
	if points.count ~= maximum then ArrangePoints(points, maximum) end
	frame.texts.points:SetText(current)
	for i = 1, MAX_POINTS do
		points[i]:SetMinMaxValues(i - 1, i)
		points[i]:SetValue(current)
		points[i]:SetShown(event ~= "ClassPowerDisable" and i <= maximum)
	end
end

local function CreateClassPower(frame)
	local runes = LUIm.playerClass == "DEATHKNIGHT"
	local holder = CreateFrame("Frame", nil, frame)
	holder:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 4)
	holder.backdrop = LUIm:CreateBackdrop(holder)
	local points = {holder = holder, frame = frame}
	for i = 1, runes and 6 or MAX_POINTS do
		points[i] = LUIm:CreateBar(holder)
		points[i]:Hide()
	end
	function points:PostUpdateColor(color)
		if not color then return end
		for i = 1, #self do self[i].empty:SetVertexColor(color:GetRGB()) end
	end
	if runes then
		function points:PostUpdate()
			local ready = 0
			for i = 1, 6 do
				local isReady = select(3, GetRuneCooldown(i))
				if not issecretvalue(isReady) and isReady then ready = ready + 1 end
			end
			self.frame.texts.points:SetText(ready)
		end
		frame.Runes = points
	else
		-- Not every class has points, and some only in one specialization.
		holder:Hide()
		function points:PostVisibility(visible) self.holder:SetShown(visible) end
		function points:PostUpdate(current, maximum, changed)
			if changed and maximum then ArrangePoints(self, maximum) end
			self.frame.texts.points:SetText(current and format("%d", current) or "")
		end
		if LUIm.playerClass == "ROGUE" or LUIm.playerClass == "DRUID" then points.Override = UpdateComboPoints end
		frame.ClassPower = points
	end
	frame.classPoints = points
	frame.textParents.points = UnitFrames.CreateTextLayer(holder)

	local mana = LUIm:CreateBar(frame)
	mana:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, -4)
	mana.backdrop = LUIm:CreateBackdrop(mana)
	mana.colorPower = true
	mana.PostUpdateColor = ColorEmpty
	frame.AdditionalPower = mana
	frame.textParents.mana = UnitFrames.CreateTextLayer(mana)
end

local function ApplyClassPower(frame, style)
	local settings, points = frame.settings.classpower, frame.classPoints
	points.holder:SetSize(frame.settings.width, settings.height)
	UnitFrames.ApplyBackdrop(points.holder.backdrop, style)
	for i = 1, #points do
		points[i]:SetBarTexture(style.healthTexture)
		points[i]:SetEmptyBrightness(style.empty)
	end
	ArrangePoints(points, points.count or (frame.Runes and 6 or 5))
	SetElementEnabled(frame, frame.Runes and "Runes" or "ClassPower", settings.enabled)
	if frame.Runes or not settings.enabled then points.holder:SetShown(settings.enabled) end

	local mana = frame.AdditionalPower
	mana:SetSize(frame.settings.width, frame.settings.mana.height)
	mana:SetBarTexture(style.powerTexture)
	mana:SetEmptyBrightness(style.empty)
	UnitFrames.ApplyBackdrop(mana.backdrop, style)
	SetElementEnabled(frame, "AdditionalPower", frame.settings.mana.enabled)
end

-- ####################################################################################################################
-- ##### Frame ########################################################################################################
-- ####################################################################################################################

--- A layer for texts above everything else on a bar.
function UnitFrames.CreateTextLayer(bar)
	local layer = CreateFrame("Frame", nil, bar)
	layer:SetAllPoints(bar)
	layer:SetFrameLevel(bar:GetFrameLevel() + 5)
	return layer
end

UnitFrames.ColorEmpty = ColorEmpty
UnitFrames.SetElementEnabled = SetElementEnabled

local function ShowTooltip(frame)
	GameTooltip_SetDefaultAnchor(GameTooltip, frame)
	if frame.__unit and GameTooltip:SetUnit(frame.__unit) then GameTooltip:Show() end
end

local function HideTooltip() GameTooltip:Hide() end

function UnitFrames.ApplyBackdrop(backdrop, style)
	backdrop:SetStyle({border = style.border, edge = style.borderSize, padding = style.padding, inset = style.padding - 1})
	local border, fill = style.borderColor, style.background
	backdrop:SetBorderColor(border.r, border.g, border.b, border.a)
	backdrop:SetFillColor(fill.r, fill.g, fill.b, fill.a)
end

function UnitFrames:CreateElements(frame)
	-- The color of the health is its own for every frame, all others are shared.
	frame.colors = setmetatable({health = oUF:CreateColor(1, 1, 1)}, {__index = oUF.colors})
	frame:RegisterForClicks("AnyUp")
	frame:HookScript("OnEnter", ShowTooltip)
	frame:HookScript("OnLeave", HideTooltip)

	frame.backdrop = LUIm:CreateBackdrop(frame)
	CreateBars(frame)
	frame.overlay = CreateFrame("Frame", nil, frame)
	frame.overlay:SetAllPoints(frame)
	frame.overlay:SetFrameLevel(frame:GetFrameLevel() + 8)
	frame.textParents = {}
	if frame.settings.classpower then CreateClassPower(frame) end
	self:CreateExtras(frame)
	CreateTexts(frame)
	CreateIcons(frame)
	if frame.settings.castbar then self:CreateCastbar(frame) end
	self:CreateFading(frame)
end

--- Make a frame look as the settings say. Not in combat.
function UnitFrames:ApplySettings(frame)
	local style, settings = self.db.profile.style, frame.settings
	frame:SetSize(self:GetWidth(frame.key), self.GetHeight(settings))
	self.ApplyBackdrop(frame.backdrop, style)
	ApplyBars(frame, style)
	ApplyTexts(frame, style)
	ApplyIcons(frame)
	if settings.castbar then self:ApplyCastbar(frame, style) end
	if settings.classpower then ApplyClassPower(frame, style) end
	self:ApplyExtras(frame, style)
	self:ApplyAuras(frame)
	self:ApplyFading(frame)
	frame:UpdateAllElements("LUIm")
end
