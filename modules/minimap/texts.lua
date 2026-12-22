--- The name of the zone and the coordinates, on the map while the mouse is over it.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local Map = LUIm:GetModule("Minimap") ---@type LUImMinimap

local C_Map, C_Timer, CreateFrame, ipairs, issecretvalue = C_Map, C_Timer, CreateFrame, ipairs, issecretvalue

local MARGIN = 6 -- to the edges of the map
local SIGNS = 42 -- what the signs in the upper corners need
local ABOVE = 6 -- levels above the map
-- The game has no event for the coordinates. The owner allowed to ask for them, but only while the mouse is over the map.
local INTERVAL = 0.2

local texts -- the frame with both

-- ####################################################################################################################
-- ##### Values #######################################################################################################
-- ####################################################################################################################

local function UpdateZone()
	texts.zone:SetText(_G.GetMinimapZoneText() or "")
end

-- In instances the game gives no coordinates, and it could keep them secret.
local function UpdateCoordinates()
	local map = C_Map.GetBestMapForUnit("player")
	local position = map and C_Map.GetPlayerMapPosition(map, "player")
	local x, y
	if position then x, y = position:GetXY() end
	if x and y and not issecretvalue(x) and not issecretvalue(y) then
		texts.coordinates:SetFormattedText("%.1f, %.1f", x * 100, y * 100)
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

local function Show()
	if not Map.taken then return end
	local settings = Map.db.profile
	if settings.zone then UpdateZone() end
	Stop()
	if settings.coordinates then
		UpdateCoordinates()
		texts.ticker = C_Timer.NewTicker(INTERVAL, UpdateCoordinates)
	end
	texts:Show()
end

function Map:HideTexts()
	if texts then texts:Hide() end
end

function Map:OnZoneChanged()
	if texts and texts:IsShown() and self.db.profile.zone then UpdateZone() end
end

function Map:RegisterZoneEvents()
	for _, event in ipairs({"ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA"}) do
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
	texts.zone:SetPoint("TOPLEFT", texts, "TOPLEFT", SIGNS, -MARGIN)
	texts.zone:SetPoint("TOPRIGHT", texts, "TOPRIGHT", -SIGNS, -MARGIN)
	texts.zone:SetJustifyH("CENTER")
	texts.coordinates = CreateText()
	texts.coordinates:SetPoint("BOTTOMRIGHT", texts, "BOTTOMRIGHT", -MARGIN, MARGIN)
	-- Also when the map disappears under the mouse.
	texts:SetScript("OnHide", function()
		Stop()
		texts:Hide()
	end)
	map:HookScript("OnEnter", Show)
	map:HookScript("OnLeave", function() texts:Hide() end)
	self.texts = texts
end

--- The settings of the texts.
function Map:ArrangeTexts()
	if not texts then CreateTexts(self) end
	local settings = self.db.profile
	texts:SetFrameLevel(_G.Minimap:GetFrameLevel() + ABOVE)
	for _, key in ipairs({"zone", "coordinates"}) do
		LUIm.SetFont(texts[key], settings.fontSize, "OUTLINE")
		texts[key]:SetShown(settings[key])
	end
	if texts:IsShown() then Show() end
end
