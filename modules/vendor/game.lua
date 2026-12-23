--- The window of the game's vendor. It stays open while the player is at one, because a click on an item in the bags asks it whether to sell or to
--- use. But it lies under a hidden frame, and LUIm draws its own. The owner allowed this for this window only.
---
--- - No field of it is written and its tab is not changed: every click on an item reads both.
--- - Below a hidden frame it runs neither its OnShow nor its OnHide. The first one opens the bags, the second one ends the visit. LUIm does both,
---   see OpenWindow and Vendor:Leave.
--- - It is only moved while it is closed. Moved while it is open, its scripts would run, and what they write would count as written by an addon.
---
--- While another addon for bags is on nothing of this happens, not even the hook.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local Vendor = LUIm:GetModule("Vendor") ---@type LUImVendor

local C_Timer, CreateFrame, hooksecurefunc, InCombatLockdown = C_Timer, CreateFrame, hooksecurefunc, InCombatLockdown

local hidden -- what is below it cannot be seen
local place -- where the window was

--- Why the window of the game is used.
---@return string? reason @ for the player
function Vendor:GetObstacle()
	if not self:HasVendor() then return L["This game has another vendor than the one this module is made for."] end
	if Bags.taken then return end
	return L["Vendors have the window of the game, or of another addon: the one of LUIm needs the bags of LUIm."]
		.. " " .. (Bags:GetObstacle() or L["They are turned off."])
end

-- Something of the game has closed it: Escape, another window that needs the room, walking away. The code of the game is still running, so the visit
-- is ended in the next picture, if it is not over by then.
local function OnHide()
	if not Vendor.taken then return end
	local visit = Vendor.visit
	C_Timer.After(0, function()
		if visit and Vendor.visit == visit then Vendor:Leave() end
		Vendor:UpdateGame()
	end)
end

local hooked = false

local function Take(frame)
	if not hooked then
		hooked = true
		hooksecurefunc(frame, "Hide", OnHide)
	end
	if not hidden then
		hidden = CreateFrame("Frame")
		hidden:Hide()
	end
	place = {parent = frame:GetParent(), strata = frame:GetFrameStrata(), level = frame:GetFrameLevel()}
	frame:SetParent(hidden)
	Vendor.taken = true
end

local function GiveBack(frame)
	frame:SetParent(place.parent)
	frame:SetFrameStrata(place.strata)
	frame:SetFrameLevel(place.level)
	Vendor.taken = nil
end

--- Take the window of the game or give it back, whichever is due. While a vendor is open that waits for the end of the visit.
function Vendor:UpdateGame()
	if not self:HasVendor() then return end
	local frame = _G.MerchantFrame
	local take = self.enabled and self.db.profile.window == "luim" and not self:GetObstacle()
	if take == (self.taken or false) then return end
	if not take then self:Leave() end
	if self.visit or frame:IsShown() then return end
	-- The game does not protect it. Should a client do so, it waits for the end of the fight.
	if InCombatLockdown() and frame:IsProtected() then return LUIm:RunOutOfCombat(self.UpdateGame, self) end
	-- Left with the sold items open, it goes back to the goods when it is next opened by the game. Until then a click would sell nothing.
	if take and frame.selectedTab ~= 1 then return end
	if take then Take(frame) else GiveBack(frame) end
	LUIm.callbacks:Fire("OptionsChanged")
end
