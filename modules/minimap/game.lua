--- What belongs to the game: its map moves into the frame of LUIm, its signs get places on the map, and all the rest around it is
--- hidden: the frame with the name of the zone, clock, calendar, tracking and the menu for addons. When the module is turned off everything
--- goes back.
---
--- The game is only changed through its frames: parent, place, size, level and shown or not. No field of its tables is written, and
--- its functions are hooked, not replaced. The map is never clicked from here: a ping is protected.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Map = LUIm:GetModule("Minimap") ---@type LUImMinimap

local C_Timer, CreateFrame, hooksecurefunc, InCombatLockdown = C_Timer, CreateFrame, hooksecurefunc, InCombatLockdown
local ipairs, min, type, unpack = ipairs, math.min, type, unpack

local SQUARE = "Interface\\Buttons\\WHITE8X8"
-- The game does not tell which mask its map has. Forever sets one by name, Retail leaves the one of the client.
local FOREVER_MASK, ROUND = "ui-hud-minimap-frame-generic-mask", "Textures\\MinimapMask"
local HYBRID_MASK, HYBRID_INSET = "Interface\\CharacterFrame\\TempPortraitAlphaMask", 3

local SPACE = 4 -- between a sign and the edges of the map
local ABOVE = 5 -- levels of the signs above the map; the area for right clicks is in between
local EXPANSION_SCALE = 0.75
-- What is in one row at the top, in the size of the game: the difficulty, 38 wide, and the button of the expansion with 53 * 0.75. The column at the
-- left is lower: the difficulty with 46, and the letter with 24.
local DIFFICULTY, LETTER, ROW = 38, 32, 78

--- Whether the client has the map this module was written for.
---@return boolean
function Map:HasMap()
	local cluster = _G.MinimapCluster
	return _G.Minimap ~= nil and cluster ~= nil and cluster.MinimapContainer ~= nil and cluster.IndicatorFrame ~= nil
end

-- ####################################################################################################################
-- ##### Taking and Giving Back #######################################################################################
-- ####################################################################################################################

local kept = {} -- how the frames were, parents before their children

local function GetPoints(frame)
	local points = {}
	for i = 1, frame:GetNumPoints() do points[i] = {frame:GetPoint(i)} end
	return points
end

-- Children follow their parent into another strata, buttons of addons too, so it is only set when it differs.
local function SetStrata(frame, strata)
	if frame:GetFrameStrata() ~= strata then frame:SetFrameStrata(strata) end
end

local function Keep(frame)
	kept[#kept + 1] = {
		frame = frame, points = GetPoints(frame), parent = frame:GetParent(), scale = frame:GetScale(), strata = frame:GetFrameStrata(), level = frame:GetFrameLevel(),
	}
end

local function RestoreAll()
	for _, old in ipairs(kept) do
		local frame = old.frame
		frame:SetParent(old.parent)
		SetStrata(frame, old.strata)
		frame:SetFrameLevel(old.level)
		frame:SetScale(old.scale)
		frame:ClearAllPoints()
		for _, point in ipairs(old.points) do frame:SetPoint(unpack(point)) end
	end
	kept = {}
end

local function SetCompassShown(shown)
	-- By their alpha: the game shows and hides them itself, by the setting for a rotating map.
	for _, name in ipairs({"MinimapCompassTexture", "MinimapCompassTextureUnderlay"}) do
		if _G[name] then _G[name]:SetAlpha(shown and 1 or 0) end
	end
end

-- ##### Shape ########################################################################################################

local function SetMask()
	local mask = SQUARE
	if not Map.taken then
		local info = _G.C_Texture and _G.C_Texture.GetAtlasInfo and _G.C_Texture.GetAtlasInfo(FOREVER_MASK)
		mask = info and FOREVER_MASK or ROUND
	end
	_G.Minimap:SetMaskTexture(mask)
end

-- In some places indoors the game lays a map of its own over the minimap. It is loaded when it is first needed.
local function SetHybridMask()
	local hybrid = _G.HybridMinimap
	local mask = hybrid and hybrid.CircleMask
	if not mask then return end
	local inset = Map.taken and 0 or HYBRID_INSET
	mask:SetTexture(Map.taken and SQUARE or HYBRID_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:ClearAllPoints()
	mask:SetPoint("TOPLEFT", hybrid, "TOPLEFT", inset, -inset)
	mask:SetPoint("BOTTOMRIGHT", hybrid, "BOTTOMRIGHT", -inset, inset)
end

function Map:OnAddonLoaded(_, name)
	if name == "Blizzard_HybridMinimap" and self.taken then SetHybridMask() end
end

-- ##### Signs ########################################################################################################

-- The game has moved a sign. Remember its new place for the time when the module is off. The game does not always clear the old anchors.
local function KeepPlace(sign)
	for _, old in ipairs(kept) do
		if old.frame == sign then
			local points, names, cleared = {}, {}, true
			for _, point in ipairs(GetPoints(sign)) do
				if point[2] == _G.Minimap then
					cleared = false
				else
					points[#points + 1] = point
					names[point[1]] = true
				end
			end
			if #points == 0 then return end
			for _, point in ipairs(cleared and {} or old.points) do
				if not names[point[1]] then points[#points + 1] = point end
			end
			old.points = points
			return
		end
	end
end

--- How large the signs are: as the settings say, but on a small map only so large that none lies on another.
---@return number share, number top, number bottom @ and what they take from the left edge, in the upper and in the lower corner
function Map:GetSignScale()
	local settings = self.db.profile
	local share = min(settings.signScale, (settings.size - 2 * SPACE) / ROW)
	return share, SPACE + DIFFICULTY * share, SPACE + LETTER * share
end

local function PlaceSign(sign, scale, point, x, y)
	-- None of them is protected as far as the code of the game shows, but another addon may tie something protected to one.
	if InCombatLockdown() and sign:IsProtected() then return true end
	sign:SetFrameLevel(_G.Minimap:GetFrameLevel() + ABOVE)
	local share = Map:GetSignScale()
	sign:SetScale(scale * share)
	sign:ClearAllPoints()
	sign:SetPoint(point, _G.Minimap, point, x / share, y / share) -- as far from the edges in every size
end

-- The scale a sign has in the frame of the game.
local function GetOwnScale(sign)
	for _, old in ipairs(kept) do
		if old.frame == sign then return old.scale end
	end
	return 1
end

local signsWait = false

--- Put them into the corners of the map, as large as the settings say.
function Map:PlaceSigns()
	if not self.taken then return end
	local cluster, expansion = _G.MinimapCluster, _G.ExpansionLandingPageMinimapButton
	local indicator, difficulty = cluster.IndicatorFrame, cluster.InstanceDifficulty
	local wait = PlaceSign(indicator, GetOwnScale(indicator), "BOTTOMLEFT", SPACE, SPACE) -- mail, and beside it crafting orders
	if difficulty then wait = PlaceSign(difficulty, GetOwnScale(difficulty), "TOPLEFT", SPACE, -SPACE) or wait end
	if expansion then wait = PlaceSign(expansion, EXPANSION_SCALE, "TOPRIGHT", 0, 0) or wait end
	if wait and not signsWait then
		signsWait = true
		LUIm:RunOutOfCombat(function()
			signsWait = false
			Map:PlaceSigns()
		end)
	end
end

-- The game puts them back to its own places now and then, in Edit Mode for example.
local function OnSignsMoved()
	if not Map.taken then return end
	local cluster = _G.MinimapCluster
	KeepPlace(cluster.IndicatorFrame)
	if cluster.InstanceDifficulty then KeepPlace(cluster.InstanceDifficulty) end
	if _G.ExpansionLandingPageMinimapButton then KeepPlace(_G.ExpansionLandingPageMinimapButton) end
	Map:PlaceSigns()
end

-- The game hides the letter whenever its frame disappears, also together with the map, and shows it again only for new mail.
local function ShowMail()
	local mail = _G.MinimapCluster.IndicatorFrame.MailFrame
	if mail and mail.MailIcon and mail:IsVisible() and _G.HasNewMail() then mail.MailIcon:Show() end
end

-- ##### Hooks ########################################################################################################

local hooked = false

local function Hook()
	if hooked then return end
	hooked = true
	local cluster = _G.MinimapCluster
	if type(cluster.SetHeaderUnderneath) == "function" then hooksecurefunc(cluster, "SetHeaderUnderneath", OnSignsMoved) end
	if type(_G.MiniMapIndicatorFrame_UpdatePosition) == "function" then hooksecurefunc("MiniMapIndicatorFrame_UpdatePosition", OnSignsMoved) end
	local expansion = _G.ExpansionLandingPageMinimapButton
	if expansion and type(expansion.UpdateIcon) == "function" then hooksecurefunc(expansion, "UpdateIcon", OnSignsMoved) end
	-- Sets the round mask when the setting for a rotating map changes.
	if type(cluster.UpdateMinimapConfig) == "function" then
		hooksecurefunc(cluster, "UpdateMinimapConfig", function()
			if Map.taken then SetMask() end
		end)
	end
	local mail = cluster.IndicatorFrame.MailFrame
	if mail then
		mail:HookScript("OnShow", function()
			if Map.taken then ShowMail() end
		end)
	end
end

-- ##### All of It ####################################################################################################

local attic -- a hidden frame for the buttons of the zoom, which the game shows whenever the mouse is over the map
local clusterShown
local width, height -- of the map in the frame of the game

--- Move the map of the game into the frame of LUIm. Only outside of combat.
---@return boolean taken @ false when another addon has the map
function Map:Take()
	local map, cluster = _G.Minimap, _G.MinimapCluster
	if map:GetParent() ~= cluster.MinimapContainer then
		if not self.warned then LUIm:Print(L["Another addon has changed the minimap already. Turn off the minimap there or in LUIm, then type /reload."]) end
		self.warned = true
		return false
	end
	attic = attic or CreateFrame("Frame")
	attic:Hide()
	self.taken = true
	Hook()

	width, height = map:GetSize()
	self.frame:Show()
	Keep(map)
	map:SetParent(self.frame)
	SetStrata(map, self.frame:GetFrameStrata())
	map:SetFrameLevel(self.frame:GetFrameLevel() + 1)
	map:ClearAllPoints()
	map:SetPoint("CENTER", self.frame, "CENTER", 0, 0)
	-- What is drawn around the map belongs to it, but lies below. A new level of the map would have moved it along.
	for _, part in ipairs({self.art, self.art.shadow, self.art.corners}) do part:SetFrameLevel(self.frame:GetFrameLevel() - 1) end
	self.art:Show()
	-- The wheel still clicks the buttons of the zoom, which works while they are hidden.
	for _, name in ipairs({"ZoomIn", "ZoomOut", "ZoomHitArea"}) do
		if map[name] then
			Keep(map[name])
			map[name]:SetParent(attic)
		end
	end
	SetCompassShown(false)

	-- The signs leave before the rest is hidden, see ShowMail.
	for _, sign in ipairs({cluster.IndicatorFrame, cluster.InstanceDifficulty or nil}) do
		Keep(sign)
		sign:SetParent(map)
		SetStrata(sign, self.frame:GetFrameStrata())
	end
	local expansion = _G.ExpansionLandingPageMinimapButton
	if expansion then Keep(expansion) end
	clusterShown = cluster:IsShown()
	cluster:Hide()
	self:PlaceSigns()
	ShowMail()

	SetMask()
	SetHybridMask()
	self:ShowTrackingArea(true)
	return true
end

--- Bring the map of the game back as it was. Only outside of combat.
function Map:GiveBack()
	local cluster = _G.MinimapCluster
	self.taken = nil
	self:UpdateMover()
	self:ShowTrackingArea(false)
	self:HideTexts()
	self.art:Hide()
	if clusterShown then cluster:Show() end
	RestoreAll()
	LUIm.ResizeMap(width, height)
	self.frame:Hide()
	ShowMail()
	SetCompassShown(true)
	SetMask()
	SetHybridMask()
end

-- ####################################################################################################################
-- ##### Tracking #####################################################################################################
-- ####################################################################################################################

local area -- takes the right clicks
local menu -- while it is open

-- The menu of the game's own button, opened under the mouse. The button is only read.
local function OpenTracking()
	local tracking = _G.MinimapCluster.Tracking
	local button = tracking and tracking.Button
	if not (button and button.menuGenerator and _G.MenuUtil) then return end
	local opened = _G.MenuUtil.CreateContextMenu(area, button.menuGenerator)
	menu = opened
	if opened and opened.SetClosedCallback then
		opened:SetClosedCallback(function()
			if menu == opened then menu = nil end
		end)
	end
end

--- Turning one kind of tracking on can turn off another one. The menu shows that, but only after the game has noticed.
function Map:RefreshTrackingMenu()
	if not menu then return end
	C_Timer.After(0, function()
		if menu and menu.ReinitializeAll then menu:ReinitializeAll() end
	end)
end

--- The right button opens the menu for the tracking. All other buttons, the wheel and the movement of the mouse go through to the map.
--- Only outside of combat.
---@param shown boolean
function Map:ShowTrackingArea(shown)
	if not area then
		if not shown then return end
		area = CreateFrame("Button", nil, _G.Minimap)
		area:SetAllPoints(_G.Minimap)
		area:SetPassThroughButtons("LeftButton", "MiddleButton", "Button4", "Button5")
		area:SetMouseClickEnabled(true)
		area:SetMouseMotionEnabled(false)
		area:RegisterForClicks("RightButtonUp")
		area:SetScript("OnClick", OpenTracking)
		self.trackingArea = area
	end
	area:SetFrameLevel(_G.Minimap:GetFrameLevel() + 1) -- the buttons of addons are usually in a higher strata
	area:SetShown(shown)
end
