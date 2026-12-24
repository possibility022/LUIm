--- The minimap: the map of the game as a square, with a black edge, the soft shadow and neon corners. This file has the look, the
--- place and the settings; game.lua takes the map out of the frame of the game and gives it back, texts.lua writes on it.
---
--- The map keeps everything the game does with it: pings, blips, tooltips and the zoom with the mouse wheel. Size and place change
--- only outside of combat.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UI = LUIm.UI

local C_Timer, CreateFrame, floor, KeepOnScreen = C_Timer, CreateFrame, math.floor, LUIm.KeepOnScreen

local CORNERS = 6 -- how far the neon corners are outside of the map
local LEVEL = 5 -- leaves room below the map for its shadow

---@class LUImMinimap : LUImModule
---@field frame Frame @ where the map is; the map itself is a child of it while the module is on
---@field art Frame @ all that is drawn around the map
local Map = LUIm:NewModule("Minimap", {
	title = L["Minimap"], desc = L["A square minimap with neon corners. A right click opens the tracking menu."],
	defaults = {profile = {size = 250, point = "TOPRIGHT", x = -8, y = -8, unlocked = false,
		corners = true, signScale = 1, zone = true, zoneAlways = false, zoneColor = false, coordinates = true, decimals = 1, fontSize = 12}},
	sharing = {signScale = LUIm.Sharing.Scale, decimals = LUIm.Sharing.Range(0, 2)},
	options = function(self) return self:CreateSections() end,
	layouts = {
		-- Near the lower right corner, where it was in the settings of LUI on both clients.
		compact = {point = "BOTTOMRIGHT", x = -35, y = 48},
	},
	getAreas = function(add, settings)
		local left, bottom, right, top = LUIm:GetModule("Minimap"):GetPlaceOf(settings)
		local outside = settings.corners and CORNERS or 0
		add(L["Minimap"], left - outside, bottom, right + outside, top)
	end,
	choices = { -- for the installer, see installer/steps.lua
		{kind = "slider", key = "size", name = L["Size"], min = 120, max = 400, step = 1},
		{kind = "toggle", key = "corners", name = L["Neon corners"], desc = L["Lines in the accent color around the corners of the map."]},
	},
	drawLayout = function(canvas, settings)
		local scale = canvas.scale
		local size = settings.size * scale
		local map = canvas:Box(2, 0.17, 0.24, 0.2)
		map:SetSize(size, size)
		map:SetPoint(settings.point, canvas, settings.point, settings.x * scale, settings.y * scale)
		local edge = canvas:Box(1, 0, 0, 0)
		edge:SetPoint("TOPLEFT", map, "TOPLEFT", -1, 1)
		edge:SetPoint("BOTTOMRIGHT", map, "BOTTOMRIGHT", 1, -1)
		if not settings.corners then return end
		-- Too small for lines beside the edge: the edge itself has colored corners.
		local r, g, b = LUIm:GetAccent()
		for _, point in ipairs({"TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT"}) do
			local corner = canvas:Box(1, r, g, b)
			corner:SetSize(size / 4, size / 4)
			corner:SetPoint(point, map, point, point:find("LEFT") and -1.5 or 1.5, point:find("TOP") and 1.5 or -1.5)
		end
	end,
})

-- ####################################################################################################################
-- ##### Look #########################################################################################################
-- ####################################################################################################################

local function CreateMap(self)
	local frame = CreateFrame("Frame", "LUImMinimap", UIParent)
	frame:SetFrameStrata("LOW") -- as the map of the game
	frame:SetFrameLevel(LEVEL)
	frame:Hide()
	self.frame = frame
	-- It belongs to the map, so that it goes when the game hides that. Map:Take puts it below the map.
	local art = CreateFrame("Frame", nil, _G.Minimap)
	art:Hide()
	art:SetAllPoints(frame)
	art:SetFrameStrata("LOW")
	art.shadow = LUIm:CreateBackdrop(art)
	art.shadow:SetFillColor(0, 0, 0, 0) -- in some places the game draws its map in a lower strata, which a fill would cover
	art.edge = UI:CreateEdge(art, "ARTWORK")
	art.corners = LUIm:CreateNeonCorners(art, CORNERS)
	self.art = art
end

--- Colors, and which parts are shown. Nothing here is protected.
function Map:Paint()
	local corners = self.art.corners
	corners:SetShown(self.db.profile.corners)
	corners:SetColor(LUIm:GetAccent())
end

-- ####################################################################################################################
-- ##### Place ########################################################################################################
-- ####################################################################################################################

local function GetPlace()
	local settings = Map.db.profile
	return KeepOnScreen(settings.point, settings.x, settings.y, settings.size, settings.size)
end

--- Where the map is with these settings, for what stands above or below it: the neon corners are part of the height, but not of the width.
---@param settings table
---@return number left, number bottom, number right, number top @ in units of UIParent from the bottom left
function Map:GetPlaceOf(settings)
	local size, outside = settings.size, settings.corners and CORNERS or 0
	local x, y = KeepOnScreen(settings.point, settings.x, settings.y, size, size)
	local fromLeft, fromBottom = LUIm.GetFractions(settings.point)
	local left, bottom = fromLeft * (UIParent:GetWidth() - size) + x, fromBottom * (UIParent:GetHeight() - size) + y
	return left, bottom - outside, left + size, bottom + size + outside
end

--- The same for the map as it is now. Nothing while the game has it. The callback MinimapChanged tells when this is something else.
function Map:GetArea()
	if self.taken then return self:GetPlaceOf(self.db.profile) end
end

local function Announce() LUIm.callbacks:Fire("MinimapChanged") end

--- Put the map where the settings say, but never off the screen. What is saved stays.
function Map:Place()
	local point = self.db.profile.point
	self.frame:ClearAllPoints()
	self.frame:SetPoint(point, UIParent, point, GetPlace())
end

local function Move(x, y)
	local settings = Map.db.profile
	x, y = KeepOnScreen(settings.point, x, y, settings.size, settings.size)
	x, y = floor(x + 0.5), floor(y + 0.5)
	if x == settings.x and y == settings.y then return end
	settings.x, settings.y = x, y
	Map:Place()
	Announce()
end

--- Show the cover the map is dragged with while it is unlocked, and not in combat.
function Map:UpdateMover(event)
	local unlocked = self.taken and self.db.profile.unlocked or false
	if unlocked and not self.mover then self.mover = LUIm:CreateMover(self.frame, GetPlace, Move) end
	if self.mover then self.mover:Update(unlocked, event) end
end

-- Runs outside of combat only, where the module may be off again by now.
local function Arrange()
	local self = Map
	self.waiting = nil
	if not self.enabled then
		if self.taken then
			self:GiveBack()
			Announce()
		end
		return
	end
	if not self.taken and not self:Take() then return end
	local size = self.db.profile.size
	self.frame:SetSize(size, size)
	self:Place()
	LUIm.ResizeMap(size, size)
	UI:PaintEdge(self.art.edge, {Color = {0, 0, 0}, Size = 1, Outset = 1})
	self:PlaceSigns()
	self:ArrangeTexts()
	self:Paint()
	self:UpdateMover()
	Announce()
end

--- Bring everything up to date, after the fight if there is one.
function Map:Update()
	if self.waiting then return end
	self.waiting = true
	LUIm:RunOutOfCombat(Arrange)
end

-- ####################################################################################################################
-- ##### Module #######################################################################################################
-- ####################################################################################################################

function Map:OnColorsChanged()
	if not self.taken then return end
	self:Paint()
	self:OnZoneChanged()
	self:UpdateMover()
end

function Map:OnEnable()
	if not self:HasMap() then return end
	if not self.frame then CreateMap(self) end
	self:RegisterEvent("UI_SCALE_CHANGED", "Update")
	self:RegisterEvent("DISPLAY_SIZE_CHANGED", "Update")
	self:RegisterEvent("PLAYER_REGEN_DISABLED", "UpdateMover")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", "UpdateMover")
	self:RegisterEvent("ADDON_LOADED", "OnAddonLoaded")
	self:RegisterEvent("MINIMAP_UPDATE_TRACKING", "RefreshTrackingMenu")
	self:RegisterZoneEvents()
	LUIm.RegisterCallback(self, "ColorsChanged", "OnColorsChanged")
	-- Not during a login: other addons that change the map have done so then, and it can be seen that it is not free.
	C_Timer.After(0, function() self:Update() end)
end

function Map:OnDisable()
	if self.frame then self:Update() end
end

function Map:OnProfileChanged()
	if self.frame then self:Update() end
end

-- ####################################################################################################################
-- ##### Settings #####################################################################################################
-- ####################################################################################################################

function Map:CreateSections()
	local function Get(key) return function() return self.db.profile[key] end end
	local function Set(key)
		return function(value)
			self.db.profile[key] = value
			if self.enabled and self.frame then self:Update() end
		end
	end
	local function NoZone() return not self.db.profile.zone end
	local function NoTexts() return not (self.db.profile.zone or self.db.profile.coordinates) end
	return {
		{title = L["Look"], rows = {
			{kind = "slider", name = L["Size"], min = 120, max = 400, step = 1, get = Get("size"), set = Set("size")},
			{kind = "toggle", name = L["Neon corners"], desc = L["Lines in the accent color around the corners of the map."],
				get = Get("corners"), set = Set("corners")},
			{kind = "slider", name = L["Size of the signs"], min = 0.5, max = 2, step = 0.05, percent = true, desc = L["The letter for mail, the difficulty of a dungeon, and the button of the expansion."],
				get = Get("signScale"), set = Set("signScale")},
		}},
		{title = L["Texts"], note = L["They are shown while the mouse is over the map. The name of the zone can stay there."], rows = {
			{kind = "toggle", name = L["Name of the zone"], get = Get("zone"), set = Set("zone")},
			{kind = "toggle", name = L["Always show the zone"], desc = L["Also without the mouse over the map."], get = Get("zoneAlways"), set = Set("zoneAlways"), disabled = NoZone},
			{kind = "toggle", name = L["Color by the kind of area"], desc = L["Green in areas of your faction, red in those of the other one, yellow in contested ones."],
				get = Get("zoneColor"), set = Set("zoneColor"), disabled = NoZone},
			{kind = "toggle", name = L["Coordinates"], desc = L["The game gives none in dungeons, raids and battlegrounds."],
				get = Get("coordinates"), set = Set("coordinates")},
			{kind = "slider", name = L["Decimals"], min = 0, max = 2, step = 1, desc = L["How exact the coordinates are."], get = Get("decimals"), set = Set("decimals"),
				disabled = function() return not self.db.profile.coordinates end},
			{kind = "slider", name = L["Font size"], min = 8, max = 24, step = 1, get = Get("fontSize"), set = Set("fontSize"), disabled = NoTexts},
		}},
		{title = L["Position"], rows = {
			{kind = "toggle", name = L["Lock position"], desc = L["Unlocked, the map can be dragged anywhere with the mouse, outside of combat."],
				get = function() return not self.db.profile.unlocked end,
				set = function(value) return Set("unlocked")(not value) end},
			{kind = "slider", name = L["Horizontal"], min = -2500, max = 2500, step = 1, get = Get("x"), set = Set("x")},
			{kind = "slider", name = L["Vertical"], min = -1500, max = 1500, step = 1, get = Get("y"), set = Set("y")},
			{kind = "buttons", buttons = {{text = L["Reset Position"], onClick = function()
				-- The place in the layout that was installed, or else the default.
				local place = LUIm:GetLayoutSettings(self, LUIm.db.profile.layout or "")
				local settings = self.db.profile
				settings.point, settings.x, settings.y = place.point, place.x, place.y
				if self.enabled and self.frame then self:Update() end
				LUIm.callbacks:Fire("OptionsChanged")
			end}}},
		}},
	}
end
