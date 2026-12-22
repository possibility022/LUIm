--- How visible a frame is: less outside of fights, if that is wanted, and less when its unit is too far away.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames

local InCombatLockdown, pairs, UnitExists = InCombatLockdown, pairs, UnitExists

local fading = {} -- the frames that fade
local fighting = false

-- ####################################################################################################################
-- ##### Opacity ######################################################################################################
-- ####################################################################################################################

local function GetOpacity(frame)
	local settings = frame.settings.fading
	if not fading[frame] or fighting or frame.hovered or UnitFrames.previewing or (settings.target and UnitExists("target")) then return 1 end
	return settings.alpha
end

local function UpdateOpacity(frame)
	local opacity, range = GetOpacity(frame), frame.Range
	if not range then
		frame:SetAlpha(opacity)
		return
	end
	-- oUF uses these the next time the distance changes. Whether the unit is near can be a secret, which only the game can use.
	range.insideAlpha, range.outsideAlpha = opacity, opacity * frame.settings.fade
	if range.known then
		frame:SetAlphaFromBoolean(range.near, range.insideAlpha, range.outsideAlpha)
	else
		frame:SetAlpha(opacity)
	end
end

local function RememberRange(range, _, near, known)
	range.near, range.known = near, known
end

-- ####################################################################################################################
-- ##### API ##########################################################################################################
-- ####################################################################################################################

local function OnEnter(frame)
	frame.hovered = true
	if fading[frame] then UpdateOpacity(frame) end
end

local function OnLeave(frame)
	frame.hovered = false
	if fading[frame] then UpdateOpacity(frame) end
end

function UnitFrames:CreateFading(frame)
	if frame.settings.fade then frame.Range = {insideAlpha = 1, outsideAlpha = frame.settings.fade, PostUpdate = RememberRange} end
	frame:HookScript("OnEnter", OnEnter)
	frame:HookScript("OnLeave", OnLeave)
end

function UnitFrames:ApplyFading(frame)
	fighting = fighting or InCombatLockdown()
	-- Pets and targets of a group are inside of its frames and fade with them.
	fading[frame] = frame.settings.fading.enabled and not self.unitInfo[frame.key].suffix or nil
	UpdateOpacity(frame)
end

--- Something changed that decides about the opacity.
---@param state string? @ "fight" or "peace" when that has just begun
function UnitFrames:UpdateFading(state)
	if state then fighting = state == "fight" end
	for frame in pairs(fading) do UpdateOpacity(frame) end
end
