--- What only some unit frames have: portrait, totems, the bar of quests and bosses, a border that warns of aggro, and one for the target.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames

local CreateFrame, issecretvalue, ipairs, min = CreateFrame, issecretvalue, ipairs, math.min
local UnitExists, UnitIsUnit, UnitThreatSituation = UnitExists, UnitIsUnit, UnitThreatSituation

-- ####################################################################################################################
-- ##### Portrait #####################################################################################################
-- ####################################################################################################################

-- A model lies over the whole frame, a picture is a square at one of its ends. Both are made when they are chosen first.
local function GetPortrait(frame, kind)
	local field = kind == "model" and "portraitModel" or "portraitPicture"
	if not frame[field] then
		local holder = frame.portraitHolder
		local portrait = kind == "model" and CreateFrame("PlayerModel", nil, holder) or holder:CreateTexture(nil, "ARTWORK")
		portrait:Hide()
		frame[field] = portrait
	end
	return frame[field]
end

local function ApplyPortrait(frame)
	local settings = frame.settings.portrait
	UnitFrames.SetElementEnabled(frame, "Portrait", false)
	if not settings.enabled then return end
	local portrait = GetPortrait(frame, settings.kind)
	local height = UnitFrames.GetHeight(frame.settings)
	portrait:ClearAllPoints()
	local corner = settings.kind ~= "model" and settings.side == "RIGHT" and "TOPRIGHT" or "TOPLEFT"
	portrait:SetPoint(corner, frame, corner, 0, 0)
	portrait:SetSize(settings.kind == "model" and frame.settings.width or height, height)
	portrait:SetAlpha(settings.alpha)
	portrait.showClass = settings.kind == "class"
	if settings.kind == "picture" then portrait:SetTexCoord(0.15, 0.85, 0.15, 0.85) elseif settings.kind == "class" then portrait:SetTexCoord(0, 1, 0, 1) end
	frame.Portrait = portrait
	UnitFrames.SetElementEnabled(frame, "Portrait", true)
end

-- ####################################################################################################################
-- ##### Totems #######################################################################################################
-- ####################################################################################################################

local MAX_TOTEMS = _G.MAX_TOTEMS or 4

-- Icons above the frame. A click with the right button takes a totem away, which only a protected button can do.
local function CreateTotems(frame)
	local totems = {}
	for i = 1, MAX_TOTEMS do
		local totem = CreateFrame("Button", nil, frame, "SecureActionButtonTemplate")
		totem:RegisterForClicks("RightButtonUp")
		totem:SetAttribute("type2", "destroytotem")
		totem.Icon = LUIm:CreateIcon(totem)
		totem.Cooldown = CreateFrame("Cooldown", nil, totem, "CooldownFrameTemplate")
		totem.Cooldown:SetAllPoints(totem.Icon)
		totem.Cooldown:SetReverse(true)
		totem.Cooldown:SetDrawEdge(false)
		totem:SetAlpha(0)
		totems[i] = totem
	end
	-- The game shows its totems in another order than it counts them, and oUF follows it.
	local order = LUIm.playerClass == "SHAMAN" and _G.SHAMAN_TOTEM_PRIORITIES or _G.STANDARD_TOTEM_PRIORITIES
	for slot = 1, MAX_TOTEMS do totems[order[slot]]:SetAttribute("totem-slot", slot) end
	frame.Totems = totems
end

local function ApplyTotems(frame)
	local settings, classpower = frame.settings.totems, frame.settings.classpower
	-- Above the class resource, whether there is one just now or not: protected buttons could not move in a fight.
	local y = 8 + (classpower.enabled and classpower.height + 8 or 0)
	for i, totem in ipairs(frame.Totems) do
		totem:SetSize(settings.size, settings.size)
		LUIm.SetIconSize(totem.Icon, settings.size)
		totem:ClearAllPoints()
		totem:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", settings.x + (i - 1) * (settings.size + settings.spacing), settings.y + y)
	end
	UnitFrames.SetElementEnabled(frame, "Totems", settings.enabled)
end

-- ####################################################################################################################
-- ##### Alternative Power ############################################################################################
-- ####################################################################################################################

local function CreateAlternativePower(frame)
	local bar = LUIm:CreateBar(frame)
	bar.backdrop = LUIm:CreateBackdrop(bar)
	bar.colorPower = true
	bar.PostUpdateColor = UnitFrames.ColorEmpty
	bar:Hide()
	frame.AlternativePower = bar
	frame.textParents.altpower = UnitFrames.CreateTextLayer(bar)
end

local function ApplyAlternativePower(frame, style)
	local settings, mana, bar = frame.settings.altpower, frame.settings.mana, frame.AlternativePower
	local width = settings.width > 0 and settings.width or frame.settings.width
	local below = mana.enabled and not UnitFrames.IsManaInside(frame.settings)
	bar:SetSize(width, settings.height)
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", settings.x, settings.y - 4 - (below and mana.height + 6 or 0))
	bar:SetBarTexture(style.powerTexture)
	bar:SetEmptyBrightness(style.empty)
	UnitFrames.ApplyBackdrop(bar.backdrop, style, width, settings.height)
	UnitFrames.SetElementEnabled(frame, "AlternativePower", settings.enabled)
end

-- ####################################################################################################################
-- ##### Aggro ########################################################################################################
-- ####################################################################################################################

-- Color the border of the frame while its unit is being attacked or is about to be.
local function UpdateAggro(frame, _, unit)
	if unit ~= frame.__unit then return end
	local status = UnitExists(unit) and UnitThreatSituation(unit) or nil
	-- The game can keep it a secret. There is no way to show it then.
	local color = not issecretvalue(status) and status and status > 0 and frame.colors.threat[status]
	if color then
		frame.backdrop:SetBorderColor(color:GetRGB())
	else
		local border = UnitFrames:GetStyle(frame.key).borderColor
		frame.backdrop:SetBorderColor(border.r, border.g, border.b, border.a)
	end
end

local function CreateAggro(frame)
	-- oUF needs a region, but it is the border that changes.
	frame.ThreatIndicator = CreateFrame("Frame", nil, frame)
	frame.ThreatIndicator:Hide()
	frame.ThreatIndicator.Override = UpdateAggro
end

-- ####################################################################################################################
-- ##### Mark of the Target ###########################################################################################
-- ####################################################################################################################

-- Whether a unit is the target can be a secret. The mark is always there, and the game decides whether it can be seen.
local function UpdateMark(frame)
	local mark, isTarget = frame.TargetIndicator, UnitIsUnit(frame.__unit, "target")
	mark:Show()
	mark:SetAlphaFromBoolean(isTarget, 1, 0)
end

local OUTSIDE = 2 -- around the border of the frame, which can warn of aggro at the same time

-- A second border. It is only made for those who want it.
local function ApplyMark(frame, style)
	local settings, mark = frame.settings.mark, frame.TargetIndicator
	if settings.enabled and not mark then
		mark = LUIm:CreateBackdrop(frame)
		mark:SetFrameLevel(frame:GetFrameLevel() + 1)
		mark.Override = UpdateMark
		frame.TargetIndicator = mark
	end
	if not mark then return end
	-- Not thicker than the space around the frame, or it would lie on the bars.
	local padding = style.padding + OUTSIDE
	mark:SetStyle({border = style.border, edge = min(style.borderSize, padding), padding = padding})
	mark:SetBorderColor(settings.custom.r, settings.custom.g, settings.custom.b)
	mark:SetFillColor(0, 0, 0, 0)
	UnitFrames.SetElementEnabled(frame, "TargetIndicator", settings.enabled)
end

-- ####################################################################################################################
-- ##### API ##########################################################################################################
-- ####################################################################################################################

function UnitFrames:CreateExtras(frame)
	local settings = frame.settings
	if settings.portrait then
		frame.portraitHolder = CreateFrame("Frame", nil, frame)
		frame.portraitHolder:SetAllPoints(frame)
		frame.portraitHolder:SetFrameLevel(frame:GetFrameLevel() + 4) -- above the bars, below the texts
	end
	if settings.totems then CreateTotems(frame) end
	if settings.altpower then CreateAlternativePower(frame) end
	if settings.aggro ~= nil then CreateAggro(frame) end
end

function UnitFrames:ApplyExtras(frame, style)
	local settings = frame.settings
	if settings.portrait then ApplyPortrait(frame) end
	if settings.totems then ApplyTotems(frame) end
	if settings.altpower then ApplyAlternativePower(frame, style) end
	if settings.aggro ~= nil then self.SetElementEnabled(frame, "ThreatIndicator", settings.aggro) end
	if settings.mark then ApplyMark(frame, style) end
end
