--- The name of the zone and the coordinates, on the map while the mouse is over it. The name of the zone can stay there: the game tells when it
--- changes.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local Map = LUIm:GetModule("Minimap") ---@type LUImMinimap

local C_Map, C_PvP, C_Timer, CreateFrame, format, ipairs, issecretvalue = C_Map, C_PvP, C_Timer, CreateFrame, string.format, ipairs, issecretvalue
local floor, max, min = math.floor, math.max, math.min

local MARGIN = 6 -- to the edges of the map
local NAME = 7.5 -- how wide the name of the zone is at least, in sizes of its font: enough for most of them
local SIGN = 0.5 -- how wide a sign of the coordinates is, in the same measure
local ABOVE = 6 -- levels above the map
-- The game has no event for the coordinates. The owner allowed to ask for them, but only while the mouse is over the map.
local INTERVAL = 0.2

local texts -- the frame with both
local over = false -- whether the mouse is over the map

-- The kinds of areas of the game, and our colors for them. In all others the name is white.
local AREAS = {sanctuary = "Sanctuary", friendly = "Good", contested = "Neutral", hostile = "Bad", arena = "Bad", combat = "Bad"}

-- ####################################################################################################################
-- ##### Values #######################################################################################################
-- ####################################################################################################################

local function GetZoneColor()
	local kind
	if Map.db.profile.zoneColor and C_PvP and C_PvP.GetZonePVPInfo then kind = C_PvP.GetZonePVPInfo() end
	local key = kind and not issecretvalue(kind) and AREAS[kind]
	if key then return LUIm:GetColor(key) end
	return 1, 1, 1
end

local function UpdateZone()
	texts.zone:SetText(_G.GetMinimapZoneText() or "")
	texts.zone:SetTextColor(GetZoneColor())
end

-- In instances the game gives no coordinates, and it could keep them secret.
local function UpdateCoordinates()
	local map = C_Map.GetBestMapForUnit("player")
	local position = map and C_Map.GetPlayerMapPosition(map, "player")
	local x, y
	if position then x, y = position:GetXY() end
	if x and y and not issecretvalue(x) and not issecretvalue(y) then
		texts.coordinates:SetFormattedText(texts.form, x * 100, y * 100)
	else
		texts.coordinates:SetText("")
	end
end

-- ####################################################################################################################
-- ##### Showing ######################################################################################################
-- ####################################################################################################################

local function Stop()
	if texts.ticker then texts.ticker:Cancel() end
	texts.ticker = nil
end

local function Update()
	local settings = Map.db.profile
	local zone = Map.taken and settings.zone and (over or settings.zoneAlways) or false
	local coordinates = Map.taken and settings.coordinates and over or false
	Stop()
	if zone then UpdateZone() end
	if coordinates then
		UpdateCoordinates()
		texts.ticker = C_Timer.NewTicker(INTERVAL, UpdateCoordinates)
	end
	texts.zone:SetShown(zone)
	texts.coordinates:SetShown(coordinates)
	texts:SetShown(zone or coordinates)
end

local function SetOver(value)
	over = value
	Update()
end

--- The map belongs to the game again.
function Map:HideTexts()
	if texts then SetOver(false) end
end

--- Another zone, or other colors.
function Map:OnZoneChanged()
	if texts and texts:IsShown() and texts.zone:IsShown() then UpdateZone() end
end

function Map:RegisterZoneEvents()
	for _, event in ipairs({"ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD"}) do
		self:RegisterEvent(event, "OnZoneChanged")
	end
end

-- ####################################################################################################################
-- ##### Arrangement ##################################################################################################
-- ####################################################################################################################

local function CreateText()
	local text = texts:CreateFontString(nil, "OVERLAY")
	text:SetWordWrap(false)
	text:SetTextColor(1, 1, 1)
	return text
end

local function CreateTexts(self)
	local map = _G.Minimap
	texts = CreateFrame("Frame", nil, map)
	texts:Hide()
	texts:SetAllPoints(map)
	texts.zone = CreateText()
	texts.zone:SetJustifyH("CENTER")
	texts.coordinates = CreateText()
	texts.coordinates:SetPoint("BOTTOMRIGHT", texts, "BOTTOMRIGHT", -MARGIN, MARGIN)
	-- Also when the map disappears under the mouse.
	texts:SetScript("OnHide", function() SetOver(false) end)
	map:HookScript("OnEnter", function() SetOver(true) end)
	map:HookScript("OnLeave", function() SetOver(false) end)
	self.texts = texts
end

--- The settings of the texts.
function Map:ArrangeTexts()
	if not texts then CreateTexts(self) end
	local settings = self.db.profile
	texts:SetFrameLevel(_G.Minimap:GetFrameLevel() + ABOVE)
	local _, top, bottom = self:GetSignScale()
	-- Between the signs in the upper corners. On a small map only a few letters would be left there, so the name goes over them, and is not larger
	-- than the map has room for.
	local fontSize = min(settings.fontSize, floor((settings.size - 2 * MARGIN) / NAME))
	local side = max(MARGIN, min(top, (settings.size - NAME * fontSize) / 2))
	LUIm.SetFont(texts.zone, fontSize, "OUTLINE")
	texts.zone:ClearAllPoints()
	texts.zone:SetPoint("TOPLEFT", texts, "TOPLEFT", side, -MARGIN)
	texts.zone:SetPoint("TOPRIGHT", texts, "TOPRIGHT", -side, -MARGIN)
	local number = format("%%.%df", settings.decimals)
	texts.form = number .. ", " .. number
	-- Beside the letter for mail, so on a small map not larger than there is room for.
	local signs = #format(texts.form, 99, 99)
	LUIm.SetFont(texts.coordinates, min(settings.fontSize, floor((settings.size - MARGIN - bottom) / (SIGN * signs))), "OUTLINE")
	Update()
end
