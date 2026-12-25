--- Drag frames and cast bars with the mouse while the preview shows them.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames

local CreateFrame, floor, format, GetCursorPosition, ipairs, pairs = CreateFrame, math.floor, string.format, GetCursorPosition, ipairs, pairs

local movers = {} -- by "unit" or "unit castbar"

-- ####################################################################################################################
-- ##### Dragging #####################################################################################################
-- ####################################################################################################################

local function GetSettings(mover)
	local settings = UnitFrames.db.profile.units[mover.info.key]
	return mover.castbar and settings.castbar or settings
end

local function GetCursor(region)
	local x, y = GetCursorPosition()
	local scale = region:GetEffectiveScale()
	return x / scale, y / scale
end

local function PlaceTarget(mover)
	if mover.castbar then
		for _, frame in ipairs(UnitFrames.frames[mover.info.key]) do
			local settings = frame.settings.castbar
			UnitFrames.Place(frame.Castbar, settings, not settings.screen and frame or nil)
		end
	else
		UnitFrames:PlaceUnit(mover.info)
		UnitFrames:UpdateLines()
	end
end

local function ShowPosition(mover)
	local settings = GetSettings(mover)
	GameTooltip:SetOwner(mover, "ANCHOR_TOP")
	GameTooltip:SetText(mover.title)
	GameTooltip:AddLine(format("%d, %d", settings.x, settings.y), 1, 1, 1)
	GameTooltip:Show()
end

-- Only the distance to the anchor changes. What a frame is tied to, and by which corners, stays.
local function OnUpdate(mover)
	local x, y = GetCursor(mover.space)
	local settings = GetSettings(mover)
	local newX, newY = floor(mover.startX + x - mover.cursorX + 0.5), floor(mover.startY + y - mover.cursorY + 0.5)
	if newX == settings.x and newY == settings.y then return end
	settings.x, settings.y = newX, newY
	PlaceTarget(mover)
	ShowPosition(mover)
end

local function OnDragStart(mover)
	local settings = GetSettings(mover)
	mover.startX, mover.startY = settings.x, settings.y
	-- The place of a cast bar is scaled with its frame, and so is that of a frame tied to the one of its parent. That of all others is not.
	mover.space = (mover.castbar or mover.info.parent) and UnitFrames.frames[mover.info.key][1] or UIParent
	mover.cursorX, mover.cursorY = GetCursor(mover.space)
	mover:SetScript("OnUpdate", OnUpdate)
end

local function OnDragStop(mover)
	if not mover:GetScript("OnUpdate") then return end
	mover:SetScript("OnUpdate", nil)
	LUIm.callbacks:Fire("OptionsChanged")
end

-- ####################################################################################################################
-- ##### Movers #######################################################################################################
-- ####################################################################################################################

local function CreateMover(info, castbar)
	local mover = CreateFrame("Button", nil, UIParent)
	mover.info, mover.castbar = info, castbar
	mover.title = castbar and format(L["%s: cast bar"], info.title) or info.title
	mover:SetFrameStrata("HIGH") -- below the settings window
	mover:EnableMouse(true)
	mover:RegisterForDrag("LeftButton")
	local light = mover:CreateTexture(nil, "OVERLAY")
	light:SetAllPoints(mover)
	light:Hide()
	mover:SetScript("OnEnter", function(self)
		local r, g, b = LUIm:GetAccent()
		light:SetColorTexture(r, g, b, 0.35)
		light:Show()
		ShowPosition(self)
	end)
	mover:SetScript("OnLeave", function()
		light:Hide()
		GameTooltip:Hide()
	end)
	mover:SetScript("OnDragStart", OnDragStart)
	mover:SetScript("OnDragStop", OnDragStop)
	mover:SetScript("OnHide", OnDragStop)
	return mover
end

local function ShowMover(id, info, region, castbar)
	local mover = movers[id] or CreateMover(info, castbar)
	movers[id] = mover
	mover:ClearAllPoints()
	mover:SetAllPoints(region)
	mover:Show()
end

function UnitFrames:HideMovers()
	for _, mover in pairs(movers) do mover:Hide() end
end

--- Of several frames of a unit the first one is dragged, and the others follow.
function UnitFrames:ShowMovers()
	for _, info in ipairs(self.units) do
		local key = info.key
		local wanted = self.frames[key] and self:IsUnitWanted(key)
		if wanted then
			ShowMover(key, info, key == "raid" and self.raidHolder or info.group and self.headers[key][1] or self.frames[key][1])
		elseif movers[key] then
			movers[key]:Hide()
		end
		local castbar = self.db.profile.units[key].castbar
		if wanted and castbar and castbar.enabled then
			ShowMover(key .. " castbar", info, self.frames[key][1].Castbar, true)
		elseif movers[key .. " castbar"] then
			movers[key .. " castbar"]:Hide()
		end
	end
end
