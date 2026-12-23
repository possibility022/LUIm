--- The window of the game's bank where there is no bank of the warband. It stays open while the player is at the bank, because a click on an item asks it
--- whether to put the item into the bank or to use it. But it lies under a hidden frame, and LUIm's window is the only one. The owner allowed this for
--- clients without a bank of the warband, and for nothing else.
---
--- - No field of it is written. A click on an item reads `BankPanel.bankType`: by the code of the game that is the own bank from the start, because the
---   window chooses its first tab as it is made, long before any addon. Nothing changes it here, so a right click puts things into the own bank, and away
---   from the bank it uses them.
--- - Below a hidden frame it runs neither its OnShow nor its OnHide. The first one opens the bags and takes the first place, which is free; the second one
---   ends the visit. LUIm does the first and the last, and the player takes the free place with a click, see places.lua.
--- - It is only moved while it is closed, and never in a fight. Moved while it is open, its scripts would run, and what they write would count as written
---   by an addon. So the setting counts from the next visit on.
--- - LUIm never hides or shows it. The game does that, also after LUIm has ended the visit.
---
--- While another addon for bags is on nothing of this happens, not even the hook.

---@class LUIm
local LUIm = select(2, ...)
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local Bank = LUIm:GetModule("Bank") ---@type LUImBank

local C_Timer, CreateFrame, hooksecurefunc, InCombatLockdown = C_Timer, CreateFrame, hooksecurefunc, InCombatLockdown

local ALONE = 16 -- from the left edge, where the window of the game would be

local hidden -- what is below it cannot be seen
local place -- where the window was
local warband = false -- the client has said at the bank that there is a bank of the warband after all

--- Whether the player can choose between one window at the bank and two.
---@return boolean
function Bank:HasChoice() return not warband and self:HasBank() and not self:HasWarbandBank() end

--- Whether LUIm's window is to be the only one. What is now says `taken`.
---@return boolean
function Bank:IsAlone() return self:HasChoice() and self.db.profile.window == "luim" end

--- Where the window stands until it is moved: in the place of the one of the game, or to the right of it.
function Bank:GetDefaultPlace()
	local usual = self.info.defaults.profile
	return {point = usual.point, x = self.taken and ALONE or usual.x, y = usual.y}
end

--- Bring a window that was never moved from the one of these places to the other.
function Bank:FitPlace()
	local settings, usual, now = self.db.profile, self.info.defaults.profile, self:GetDefaultPlace()
	if settings.point == usual.point and settings.y == usual.y and (settings.x == usual.x or settings.x == ALONE) then settings.x = now.x end
end

-- ####################################################################################################################
-- ##### Visit ########################################################################################################
-- ####################################################################################################################

--- The player has come to the bank, and sees nothing of the window of the game.
function Bank:BeginVisit()
	-- Here the client knows. If it has this bank, the window of the game is back at the next visit.
	if self:HasWarbandBank() then warband = true end
	Bags:OpenFor(self)
end

--- The visit is over, however it came to that. The hidden window of the game cannot tell the client, so LUIm does, once.
function Bank:EndVisit()
	Bags:CloseFor(self)
	-- The game closes its window at this. Until then it still looks like a visit.
	self.left = _G.BankFrame:IsShown() or nil
	_G.C_Bank.CloseBankFrame()
end

-- The game has closed it: Escape, another window that needs the room, walking away, or because LUIm has ended the visit. The code of the game is still
-- running, so everything else follows in the next picture.
local function OnHide()
	if not Bank.taken then return end
	-- A visit LUIm has never shown, because it was turned off in a fight or everything went too fast. It has to be ended all the same.
	local unseen = not Bank.kind and not Bank.left
	Bank.left = nil
	C_Timer.After(0, function()
		if unseen and not _G.BankFrame:IsShown() then _G.C_Bank.CloseBankFrame() end
		Bank:FollowAll()
	end)
end

-- ####################################################################################################################
-- ##### Taking and Giving Back #######################################################################################
-- ####################################################################################################################

local hooked = false

local function Take(frame)
	if not hooked then
		hooked = true
		hooksecurefunc(frame, "Hide", OnHide)
	end
	if not hidden then
		hidden = CreateFrame("Frame", nil, UIParent) -- with its scale: the game asks how wide the window is
		hidden:Hide()
	end
	place = {parent = frame:GetParent(), strata = frame:GetFrameStrata(), level = frame:GetFrameLevel()}
	frame:SetParent(hidden)
	Bank.taken = true
end

local function GiveBack(frame)
	frame:SetParent(place.parent)
	frame:SetFrameStrata(place.strata)
	frame:SetFrameLevel(place.level)
	Bank.taken = nil
end

--- Take the window of the game or give it back, whichever is due. At the bank that waits for the end of the visit, and in a fight for the end of that.
function Bank:UpdateGame()
	if not self:HasBank() then return end
	local take = self.enabled == true and Bags.taken == true and self:IsAlone()
	if take == (self.taken or false) then return end
	local frame = _G.BankFrame
	if self.kind or frame:IsShown() then
		-- Turned off in a fight, LUIm shows nothing, and the window of the game could not be given back yet. The next visit has it.
		if self.taken and not self.enabled and not self.left and not InCombatLockdown() then
			self.left = true
			_G.C_Bank.CloseBankFrame()
		end
		return
	end
	if InCombatLockdown() then return LUIm:RunOutOfCombat(self.UpdateGame, self) end
	if take then Take(frame) else GiveBack(frame) end
	self:FitPlace()
	LUIm.callbacks:Fire("OptionsChanged")
end
