--- What is on a unit frame. CreateElements makes it once, ApplySettings sets it up as often as the settings change.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames
local oUF = LUIm.oUF

local CreateFrame, format, GetComboPoints, GetRuneCooldown, ipairs, issecretvalue, max, min, pairs = CreateFrame, string.format, GetComboPoints, GetRuneCooldown, ipairs, issecretvalue, math.max, math.min, pairs
local pcall, select, setmetatable, UnitHealthPercent, UnitIsConnected, UnitPower, UnitPowerMax, UnitPowerPercent = pcall, select, setmetatable, UnitHealthPercent, UnitIsConnected, UnitPower, UnitPowerMax, UnitPowerPercent

local GAP = 2 -- between health and power

-- Some elements ask whose frame it is: the game loses its cast bar to the player, and gets it back from there. Left alone oUF would take the unit the frame has
-- at the moment, which is the vehicle inside of one, and after a preview still the player.
local function SetElementEnabled(frame, name, enabled)
	if enabled then frame:EnableElement(name, frame.ownUnit) else frame:DisableElement(name, frame.ownUnit) end
end

-- ####################################################################################################################
-- ##### Bars #########################################################################################################
-- ####################################################################################################################

-- A curve that is 1 where a text is to be seen: always between empty and full, there only if that is wanted.
local curves = {}
local function GetCurve(whenEmpty, whenFull)
	local key = (whenEmpty and 1 or 0) + (whenFull and 2 or 0)
	local curve = curves[key]
	if not curve then
		curve = C_CurveUtil.CreateCurve()
		curve:SetType(Enum.LuaCurveType.Step)
		curve:AddPoint(0, whenEmpty and 1 or 0)
		curve:AddPoint(0.0001, 1)
		curve:AddPoint(1, whenFull and 1 or 0)
		curves[key] = curve
	end
	return curve
end

local HEALTH_TEXTS, POWER_TEXTS = {"health", "percent", "missing"}, {"power", "powerpercent", "powermissing"}

local function UpdateHealthTexts(health, unit)
	local frame = health.__owner
	local connected = UnitIsConnected(unit)
	for _, id in ipairs(HEALTH_TEXTS) do
		local always = frame.settings.texts[id].whenFull or not connected
		frame.texts[id]:SetAlpha(always and 1 or UnitHealthPercent(unit, true, GetCurve(true, false)))
	end
end

-- Whether a text of the power comes and goes with it. Without the bar it still needs what oUF tells the bar.
local function HasPowerText(settings)
	for _, id in ipairs(POWER_TEXTS) do
		local text = settings.texts[id]
		if text.enabled and not (text.whenEmpty and text.whenFull) then return true end
	end
	return false
end

local function UpdatePowerTexts(power, unit)
	local frame = power.__owner
	for _, id in ipairs(POWER_TEXTS) do
		local settings = frame.settings.texts[id]
		local always = settings.whenEmpty and settings.whenFull
		frame.texts[id]:SetAlpha(always and 1 or UnitPowerPercent(unit, nil, true, GetCurve(settings.whenEmpty, settings.whenFull)))
	end
end

-- Unlike the one of the power, this callback of oUF gets no unit: it is always the player.
local function UpdateManaText(mana)
	local frame = mana.__owner
	local always = frame.settings.texts.mana.whenFull
	frame.texts.mana:SetAlpha(always and 1 or UnitPowerPercent("player", Enum.PowerType.Mana, true, GetCurve(true, false)))
end

-- oUF colors the bar, this its empty part.
local function ColorEmpty(bar, _, color)
	if color then bar.empty:SetVertexColor(color:GetRGB()) end
end

local healthLeft = C_CurveUtil.CreateColorCurve()
healthLeft:AddPoint(0, CreateColor(0.69, 0.31, 0.31))
healthLeft:AddPoint(0.5, CreateColor(0.69, 0.69, 0.31))
healthLeft:AddPoint(1, CreateColor(0.31, 0.69, 0.31))

-- From red to green by the health left. oUF can do that too (colorSmooth), but not in Forever, which lacks a function for it.
local function OnHealthColor(health, unit, color)
	local frame = health.__owner
	if frame.settings.health.color == "health" and color == frame.colors.health then
		color = UnitHealthPercent(unit, true, healthLeft)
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
	health.colorDisconnected, health.colorHealth = true, true
	health.incomingHealOverflow = 1
	health.PostUpdate, health.PostUpdateColor = UpdateHealthTexts, OnHealthColor
	frame.Health = health

	local power = LUIm:CreateBar(frame)
	power.colorDisconnected, power.frequentUpdates = true, frame.key == "player"
	power.PostUpdate, power.PostUpdateColor = UpdatePowerTexts, OnPowerColor
	frame.Power = power
end

-- Heals on their way and shields continue the health bar, one after the other.
local PREDICTION = {{"HealingPlayer", "heals", "own"}, {"HealingOther", "heals", "others"}, {"DamageAbsorb", "shields", "custom"}}

local function CreatePrediction(health)
	local clip = CreateFrame("Frame", nil, health)
	clip:SetAllPoints(health)
	clip:SetClipsChildren(true)
	local parts, after = {}, health
	for _, part in ipairs(PREDICTION) do
		local bar = CreateFrame("StatusBar", nil, clip)
		bar:SetPoint("TOP", health, "TOP", 0, 0)
		bar:SetPoint("BOTTOM", health, "BOTTOM", 0, 0)
		bar:SetPoint("LEFT", after:GetStatusBarTexture(), "RIGHT", 0, 0)
		bar:SetStatusBarTexture(LUIm:GetMedia("statusbar", "LUIm Gradient"))
		-- An empty one takes no space, so that the next one follows the health.
		bar:SetMinMaxValues(0, 1)
		bar:SetValue(0)
		bar:Hide()
		parts[part[1]], after = bar, bar
	end
	return parts
end

local function ApplyPrediction(frame, style)
	local health, settings = frame.Health, frame.settings
	local wanted = settings.heals.enabled or settings.shields.enabled
	if not wanted and not health.prediction then return end
	health.prediction = health.prediction or CreatePrediction(health)
	-- oUF looks for the parts when the element is turned on.
	SetElementEnabled(frame, "Health", false)
	for _, part in ipairs(PREDICTION) do
		local bar, group = health.prediction[part[1]], settings[part[2]]
		local color = group[part[3]]
		bar:SetStatusBarTexture(LUIm:GetMedia("statusbar", style.healthTexture))
		bar:SetStatusBarColor(color.r, color.g, color.b, color.a)
		if not group.enabled then bar:SetValue(0) end
		health[part[1]] = group.enabled and bar or nil
	end
	SetElementEnabled(frame, "Health", true)
end

-- Set up one of the two bars: `settings` is its part of the unit's settings.
local function ApplyBar(frame, bar, settings, texture, style)
	local width = UnitFrames:GetWidth(frame.key)
	-- In a large raid all frames can be narrower than their settings say, and their bars with them.
	if settings.width > 0 then width = settings.width * width / frame.settings.width end
	bar:SetSize(width, settings.height)
	bar:SetBarTexture(texture)
	bar:SetEmptyBrightness(style.empty)
	bar:SetInverted(settings.inverted)
	bar.empty:SetAlpha(style.emptyAlpha)
	bar.shade:SetAlpha(settings.inverted and 1 or style.emptyAlpha)
	bar.smoothing = style.smooth and Enum.StatusBarInterpolation.ExponentialEaseOut or Enum.StatusBarInterpolation.Immediate
	bar:ClearAllPoints()
end

local function ApplyBars(frame, style)
	local settings = frame.settings
	local health, power = frame.Health, frame.Power

	ApplyBar(frame, health, settings.health, style.healthTexture, style)
	health:SetPoint("TOPLEFT", frame, "TOPLEFT", settings.health.x, settings.health.y)
	health.colorClass = settings.health.color == "class"
	health:SetColorReaction(health.colorClass)
	health:SetColorTapping(settings.health.tapping)
	local custom = settings.health.custom
	frame.colors.health:SetRGB(custom.r, custom.g, custom.b)
	ApplyPrediction(frame, style)

	-- oUF shows the bar whenever it is updated, so one that is only there for the texts cannot be hidden.
	SetElementEnabled(frame, "Power", settings.power.enabled or HasPowerText(settings))
	power:SetAlpha(settings.power.enabled and 1 or 0)
	if not frame:IsElementEnabled("Power") then
		for _, id in ipairs(POWER_TEXTS) do frame.texts[id]:SetAlpha(1) end
	end
	if settings.power.enabled then
		ApplyBar(frame, power, settings.power, style.powerTexture, style)
		power:SetPoint("TOPLEFT", frame, "TOPLEFT", settings.power.x, settings.power.y - settings.health.height - GAP)
		power.colorPower, power.colorClass = settings.power.color == "power", settings.power.color == "class"
		power.colorClassNPC = power.colorClass
	end
end

--- The width of the frames of a unit.
function UnitFrames:GetWidth(key)
	return key == "raid" and self:GetRaidLayout() or self.db.profile.units[key].width
end

--- The height of a frame with these settings.
function UnitFrames.GetHeight(settings)
	return settings.health.height + (settings.power.enabled and GAP + settings.power.height or 0) + settings.foot
end

-- ####################################################################################################################
-- ##### Texts ########################################################################################################
-- ####################################################################################################################

-- A font file that is missing is an error in some clients and a `false` in others. It must not cost the whole frame.
---@param font string? @ which font of the style: "font" (without it) or "numberFont"
local function SetFont(text, style, size, outline, font)
	if not outline or outline == "shared" then outline = style.outline end
	local ok, loaded = pcall(text.SetFont, text, LUIm:GetMedia("font", style[font or "font"]), size, outline)
	if not ok or loaded == false then
		text:SetFont(_G.STANDARD_TEXT_FONT, size, outline)
	end
end
UnitFrames.SetFont = SetFont

-- The texts that are words. All others are numbers.
local WORDS = {name = true, group = true}

local function GetTextFont(id) return WORDS[id] and "font" or "numberFont" end

local function CreateTexts(frame)
	frame.texts = {}
	for id, settings in pairs(frame.settings.texts) do
		-- Texts on a bar of their own disappear with it.
		local text = (frame.textParents[id] or frame.overlay):CreateFontString(nil, "OVERLAY")
		SetFont(text, UnitFrames:GetStyle(frame.key), settings.size, nil, GetTextFont(id)) -- some are written before their settings are applied
		text:SetWordWrap(false)
		text:SetShadowColor(0, 0, 0, 1)
		text:SetShadowOffset(1.25, -1.25)
		frame.texts[id] = text
	end
end

local function ApplyTexts(frame, style)
	for id, text in pairs(frame.texts) do
		local settings = frame.settings.texts[id]
		text:SetShown(settings.enabled)
		if settings.enabled then
			SetFont(text, style, settings.size, settings.outline, GetTextFont(id))
			UnitFrames.Place(text, settings, frame.textParents[id] or frame)
			-- A frame can be narrower than its settings say, see GetWidth.
			local width = frame.key == "raid" and settings.width > 0 and min(settings.width, UnitFrames:GetWidth("raid") - 4) or settings.width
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

-- Name in the settings: element of oUF.
local ICONS = {
	raid = "RaidTargetIndicator", leader = "LeaderIndicator", role = "GroupRoleIndicator", ready = "ReadyCheckIndicator",
	resting = "RestingIndicator", combat = "CombatIndicator", pvp = "PvPIndicator", happiness = "Happiness",
}

local function CreateIcons(frame)
	for id in pairs(frame.settings.icons) do
		local icon = frame.overlay:CreateTexture(nil, "OVERLAY")
		icon:Hide()
		frame[ICONS[id]] = icon
	end
end

local function ApplyIcons(frame)
	for id, settings in pairs(frame.settings.icons) do
		local icon = frame[ICONS[id]]
		icon:SetSize(settings.size, settings.size)
		icon:ClearAllPoints()
		icon:SetPoint(settings.point, frame, settings.point, settings.x, settings.y)
		SetElementEnabled(frame, ICONS[id], settings.enabled)
	end
end

-- ####################################################################################################################
-- ##### Class Resources ##############################################################################################
-- ####################################################################################################################

local MAX_POINTS = 10
local SMALLEST_POINT = 2
local EMPTY_POINT = 0.08 -- a point that is not there is nearly black, as in LUI, and not a darker one like the empty part of a bar

-- Spread the points in use over the width of the frame.
local function ArrangePoints(points, count)
	local settings = points.frame.settings
	local space = points.holder:GetWidth()
	-- On a narrow frame the points come closer together before nothing is left of them.
	local spacing = count > 1 and max(0, min(settings.classpower.spacing, (space - count * SMALLEST_POINT) / (count - 1))) or 0
	local width = (space - (count - 1) * spacing) / count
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
	holder:SetFrameLevel(frame:GetFrameLevel() + 6)
	holder.backdrop = LUIm:CreateBackdrop(holder)
	local points = {holder = holder, frame = frame}
	for i = 1, runes and 6 or MAX_POINTS do
		points[i] = LUIm:CreateBar(holder)
		points[i].shade:Hide()
		points[i]:Hide()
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
		function points:PostUpdate(current, maximum, _, changed)
			if changed and maximum then ArrangePoints(self, maximum) end
			-- The soul fragments of a Devourer are a single bar, and oUF says how much of it is full.
			local isShare = current and maximum == 1
			self.frame.texts.points:SetText(isShare and format("%.0f%%", current * 100) or current and format("%d", current) or "")
		end
		if LUIm.playerClass == "ROGUE" or LUIm.playerClass == "DRUID" then points.Override = UpdateComboPoints end
		frame.ClassPower = points
	end
	frame.classPoints = points
	frame.textParents.points = UnitFrames.CreateTextLayer(holder)

	local mana = LUIm:CreateBar(frame)
	mana:SetFrameLevel(frame:GetFrameLevel() + 3)
	mana.PostUpdate = UpdateManaText
	function mana:PostVisibility(visible) UnitFrames:ArrangeMana(frame, visible) end
	mana.backdrop = LUIm:CreateBackdrop(mana)
	mana.colorPower = true
	mana:Hide() -- oUF shows it to those who have one
	function mana:PostUpdateColor(color) ColorEmpty(self, nil, color) end
	frame.AdditionalPower = mana
	frame.textParents.mana = UnitFrames.CreateTextLayer(mana)
end

--- Whether the second resource is in the bar of the power, which has to be there for that.
function UnitFrames.IsManaInside(settings) return settings.mana.inside and settings.power.enabled end

--- The mana of a druid in a form shares the space of the power bar, or has its own place below the frame.
function UnitFrames:ArrangeMana(frame, visible)
	local settings, mana, power = frame.settings, frame.AdditionalPower, frame.Power
	local inside = self.IsManaInside(settings)
	mana.backdrop:SetShown(not inside)
	mana:ClearAllPoints()
	if inside then
		local gap = min(GAP, max(0, settings.power.height - 2))
		local height = (settings.power.height - gap) / 2
		power:SetHeight(visible and height or settings.power.height)
		mana:SetSize(power:GetWidth(), height)
		mana:SetPoint("BOTTOMLEFT", power, "TOPLEFT", 0, -settings.power.height)
	else
		if settings.power.enabled then power:SetHeight(settings.power.height) end
		mana:SetSize(settings.width, settings.mana.height)
		mana:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", settings.mana.x, settings.mana.y - 4)
	end
end

local function ApplyClassPower(frame, style)
	local settings, points = frame.settings.classpower, frame.classPoints
	local width = settings.width > 0 and settings.width or frame.settings.width
	points.holder:SetSize(width, settings.height)
	points.holder:ClearAllPoints()
	points.holder:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", settings.x, settings.y)
	UnitFrames.ApplyBackdrop(points.holder.backdrop, style, width, settings.height)
	for i = 1, #points do
		points[i]:SetBarTexture(style.pointsTexture)
		points[i].empty:SetColorTexture(EMPTY_POINT, EMPTY_POINT, EMPTY_POINT)
	end
	ArrangePoints(points, points.count or (frame.Runes and 6 or 5))
	SetElementEnabled(frame, frame.Runes and "Runes" or "ClassPower", settings.enabled)
	if frame.Runes or not settings.enabled then points.holder:SetShown(settings.enabled) end

	local mana = frame.AdditionalPower
	mana:SetBarTexture(style.manaTexture)
	mana:SetEmptyBrightness(style.empty)
	UnitFrames.ApplyBackdrop(mana.backdrop, style, frame.settings.width, frame.settings.mana.height)
	UnitFrames:ArrangeMana(frame, frame.settings.mana.enabled and mana:IsShown())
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

-- The light under the mouse is drawn by tools/textures.lua.
local HIGHLIGHT_FILE, HIGHLIGHT_ALPHA = "Interface\\AddOns\\" .. LUIm.name .. "\\media\\statusbars\\highlight.tga", 0.1

local function CreateHighlight(frame)
	local highlight = frame.Health:CreateTexture(nil, "OVERLAY")
	highlight:SetAllPoints(frame)
	highlight:SetTexture(HIGHLIGHT_FILE)
	highlight:SetBlendMode("ADD")
	highlight:SetVertexColor(1, 1, 1, HIGHLIGHT_ALPHA)
	highlight:Hide()
	frame.highlight = highlight
	frame:HookScript("OnEnter", function() highlight:SetShown(UnitFrames:GetStyle(frame.key).highlight) end)
	frame:HookScript("OnLeave", function() highlight:Hide() end)
end

local function ShowTooltip(frame)
	GameTooltip_SetDefaultAnchor(GameTooltip, frame)
	if frame.__unit and GameTooltip:SetUnit(frame.__unit) then GameTooltip:Show() end
end

local function HideTooltip() GameTooltip:Hide() end

--- Give a backdrop the border and the background of a style.
---@param width number @ of what it is around
---@param height number
function UnitFrames.ApplyBackdrop(backdrop, style, width, height)
	-- A border thicker than half of it all would have corners that lie on each other, and sides with less than no length.
	local edge = min(style.borderSize, style.padding + min(width, height) / 2)
	backdrop:SetStyle({border = style.border, edge = edge, padding = style.padding, inset = style.padding - 1})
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
	CreateHighlight(frame)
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
	local style, settings = self:GetStyle(frame.key), frame.settings
	-- The frames of a group are scaled by their header, and their pets and targets with them.
	local info = self.unitInfo[frame.key]
	if not info.group and not info.suffix then frame:SetScale(settings.scale) end
	local width, height = self:GetWidth(frame.key), self.GetHeight(settings)
	frame:SetSize(width, height)
	self.ApplyBackdrop(frame.backdrop, style, width, height)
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
