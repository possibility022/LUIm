--- Shows all frames at once, filled with the player, so that they can be set up without a group or a boss.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames

local InCombatLockdown, ipairs, pairs = InCombatLockdown, ipairs, pairs
local RegisterAttributeDriver, UnregisterAttributeDriver = RegisterAttributeDriver, UnregisterAttributeDriver

UnitFrames.previewing = false

-- ####################################################################################################################
-- ##### Units ########################################################################################################
-- ####################################################################################################################

local BORROWED = {"unit", "unitsuffix", "useparent-unit"}

-- Frames are shown while their unit exists, and the player always does.
local function Borrow(frame)
	if not frame.borrowed then
		frame.borrowed = {}
		for _, name in ipairs(BORROWED) do frame.borrowed[name] = frame:GetAttribute(name) end
	end
	frame:SetAttribute("unitsuffix", nil)
	frame:SetAttribute("useparent-unit", nil)
	frame:SetAttribute("unit", "player")
	-- The game would show it too, but only with its next look at all units.
	frame:SetAttribute("statehidden", nil)
	frame:Show()
end

local function GiveBack(frame)
	local borrowed = frame.borrowed
	if not borrowed then return end
	frame.borrowed = nil
	frame:SetAttribute("useparent-unit", borrowed["useparent-unit"])
	frame:SetAttribute("unitsuffix", borrowed.unitsuffix)
	frame:SetAttribute("unit", borrowed.unit)
end

-- ####################################################################################################################
-- ##### Preview ######################################################################################################
-- ####################################################################################################################

local function ShowHeader(header)
	UnregisterAttributeDriver(header, "state-visibility")
	UnitFrames:FillHeader(header, true)
	header:Show()
end

--- Show the frames of units that were turned on or changed meanwhile.
function UnitFrames:RefreshPreview()
	if not self.previewing or InCombatLockdown() then return end
	self:ForEachHeader(ShowHeader)
	for key, frames in pairs(self.frames) do
		if self:IsUnitWanted(key) and key ~= "player" then
			for _, frame in ipairs(frames) do Borrow(frame) end
		end
	end
	self:ShowMovers()
end

function UnitFrames:StartPreview()
	if self.previewing or not self.enabled then return end
	if InCombatLockdown() then
		LUIm:Print(L["This is not possible in combat."])
		return
	end
	self.previewing = true
	self:Update()
	LUIm.callbacks:Fire("OptionsChanged")
end

function UnitFrames:StopPreview()
	if not self.previewing then return end
	self.previewing = false
	self:HideMovers()
	for _, headers in pairs(self.headers) do
		for _, header in ipairs(headers) do
			self:FillHeader(header, false)
			if header.visibility then RegisterAttributeDriver(header, "state-visibility", header.visibility) end
		end
	end
	for _, frames in pairs(self.frames) do
		for _, frame in ipairs(frames) do GiveBack(frame) end
	end
	self:UpdateNow()
	LUIm.callbacks:Fire("OptionsChanged")
end
