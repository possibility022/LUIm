--- The button to land early on a flight path, or to leave a vehicle. The one of the game is a child of its main bar, which is put away, and it is not
--- moved out of there: the Edit Mode places it, maybe in a fight. This one is not protected, so it can come and go in fights.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bars = LUIm:GetModule("ActionBars") ---@type LUImActionBars

local CreateFrame, floor = CreateFrame, math.floor
local KeepOnScreen = LUIm.KeepOnScreen

local SIZE = 32
local TEXTURE = "Interface\\Vehicles\\UI-Vehicles-Button-Exit-"

local button, requested

local function Place()
	local place = Bars.db.profile.leave
	local x, y = KeepOnScreen(place.point, place.x, place.y, SIZE, SIZE)
	button:ClearAllPoints()
	button:SetPoint(place.point, UIParent, place.point, x, y)
end

-- A landing that was asked for cannot be taken back, so the button stays pressed until the flight is over.
local function ShowRequest()
	button:SetEnabled(not requested)
	if requested then button:LockHighlight() else button:UnlockHighlight() end
end

local function OnClick()
	if UnitOnTaxi("player") then
		TaxiRequestEarlyLanding()
		requested = true
		ShowRequest()
	else
		VehicleExit()
	end
end

local function OnEnter(self)
	local taxi = UnitOnTaxi("player")
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(taxi and _G.TAXI_CANCEL or _G.LEAVE_VEHICLE or L["Leave"])
	if taxi and _G.TAXI_CANCEL_DESCRIPTION then GameTooltip:AddLine(_G.TAXI_CANCEL_DESCRIPTION, 1, 0.82, 0, true) end
	GameTooltip:Show()
end

local function Create()
	button = CreateFrame("Button", "LUImLeaveVehicleButton", Bars.GetHolder())
	button:SetSize(SIZE, SIZE)
	button:SetFrameStrata("MEDIUM")
	button:SetNormalTexture(TEXTURE .. "Up")
	button:SetPushedTexture(TEXTURE .. "Down")
	button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	-- The picture of the game has an empty rim.
	for _, texture in ipairs({button:GetNormalTexture(), button:GetPushedTexture()}) do
		texture:SetTexCoord(0.140625, 0.859375, 0.140625, 0.859375)
	end
	button:SetScript("OnClick", OnClick)
	button:SetScript("OnEnter", OnEnter)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button:Hide()
	button.mover = LUIm:CreateMover(button, function()
		local place = Bars.db.profile.leave
		return KeepOnScreen(place.point, place.x, place.y, SIZE, SIZE)
	end, function(x, y)
		local place = Bars.db.profile.leave
		x, y = KeepOnScreen(place.point, x, y, SIZE, SIZE)
		place.x, place.y = floor(x + 0.5), floor(y + 0.5)
		Place()
	end)
end

--- Show the button while there is something to leave, or while the bars are unlocked. Also in fights.
function Bars:UpdateLeave()
	if not button then return end
	local can = self.enabled and CanExitVehicle()
	if not can then requested = false end
	ShowRequest()
	button:SetShown(self.enabled and (can or not self.db.profile.locked) or false)
end

--- Make and place it, with the bars. Outside of combat.
function Bars:ArrangeLeave()
	if not button then Create() end
	Place()
	button.mover:Update(not self.db.profile.locked)
	self:UpdateLeave()
end

function Bars:EnableLeave()
	for _, event in ipairs({"UPDATE_BONUS_ACTIONBAR", "UPDATE_MULTI_CAST_ACTIONBAR", "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE", "VEHICLE_UPDATE"}) do
		self:RegisterEvent(event, "UpdateLeave")
	end
end
