--- One size for the windows of the game. Only their scale is set, and only outside of fights; the game itself takes it into account when it puts windows
--- side by side. No field of a window is written.
---
--- Large windows, such as the one with the spells, are made to fit the screen by the game each time they open, which sets their scale anew. A secure hook
--- on SetScale puts the one of the player back, as far as it fits. That way the place is right too, because the game asks for it afterwards.

---@class LUIm
local LUIm = select(2, ...)
local Extras = LUIm:GetModule("Extras") ---@type LUImExtras

local abs, hooksecurefunc, InCombatLockdown, ipairs, issecretvalue, min, next = math.abs, hooksecurefunc, InCombatLockdown, ipairs, issecretvalue, math.min, next

-- By name, because most of them are loaded when they are first opened. Not here: the map, which calculates with its own size, what has its size in the
-- Edit Mode (looting), and the bank, see the head of modules/bank/bank.lua.
local WINDOWS = {
	"AchievementFrame", "AddonList", "ArchaeologyFrame", "AuctionHouseFrame", "CalendarFrame", "ChannelFrame", "CharacterFrame", "ClassTrainerFrame",
	"CollectionsJournal", "CommunitiesFrame", "DressUpFrame", "EncounterJournal", "FriendsFrame", "GameMenuFrame", "GossipFrame", "GuildBankFrame",
	"GuildRegistrarFrame", "HelpFrame", "InspectFrame", "ItemSocketingFrame", "ItemTextFrame", "ItemUpgradeFrame", "LFGParentFrame", "MacroFrame", "MailFrame",
	"MerchantFrame", "OpenMailFrame", "PetitionFrame", "PlayerSpellsFrame", "ProfessionsBookFrame", "ProfessionsFrame", "PVEFrame", "QuestFrame",
	"QuestLogPopupDetailFrame", "RaidParentFrame", "SettingsPanel", "SocialUIFrame", "StableFrame", "TabardFrame", "TaxiFrame", "TradeFrame", "TransmogFrame",
	"WeeklyRewardsFrame",
}

local EDGE = 20 -- what the game leaves free around a window that it makes fit

local scales = {} -- window -> the scale the game wants
local busy = false -- the scale is being set by LUIm

local function GetScale() return Extras.enabled and Extras.db.profile.windowScale or 1 end

-- How large a window can be on this screen.
local function GetLimit(window)
	local width, height = window:GetWidth(), window:GetHeight()
	if issecretvalue(width) or issecretvalue(height) or width <= 0 or height <= 0 then return 1 end
	local panel = _G.UIPanelWindows and _G.UIPanelWindows[window:GetName()] or {}
	return min(UIParent:GetWidth() / (width + (panel.checkFitExtraWidth or EDGE)), UIParent:GetHeight() / (height + (panel.checkFitExtraHeight or EDGE)))
end

-- Returns whether it changed.
local function Apply(window)
	local scale = GetScale()
	-- The scale of the game may already be less than 1, so that the window fits.
	scale = scale == 1 and scales[window] or min(scale, GetLimit(window))
	if abs(window:GetScale() - scale) < 0.0001 then return false end
	busy = true
	window:SetScale(scale)
	busy = false
	return true
end

-- In a fight windows open as the game wants them. They are changed after it.
function Extras:UpdateWindows()
	if InCombatLockdown() or GetScale() == 1 and not next(scales) then return end
	local moved = false
	for _, name in ipairs(WINDOWS) do
		local window = _G[name]
		if window and window.IsForbidden and not window:IsForbidden() then
			if not scales[window] and GetScale() ~= 1 then
				local scale = window:GetScale()
				if not issecretvalue(scale) then
					scales[window] = scale
					hooksecurefunc(window, "SetScale", function(_, new)
						if busy or issecretvalue(new) then return end
						scales[window] = new
						if GetScale() ~= 1 and not InCombatLockdown() then Apply(window) end
					end)
				end
			end
			if scales[window] and Apply(window) and window:IsShown() then moved = true end
		end
	end
	-- Places are counted in the scale of the window, so the game has to put the open ones side by side again. It does that in its own, secure code.
	if moved and _G.UpdateUIPanelPositions then _G.UpdateUIPanelPositions() end
end

-- A window has to have its size before the game opens it, which is right after this.
function Extras:OnAddonLoaded(_, name)
	if not issecretvalue(name) and name:find("^Blizzard_") then self:UpdateWindows() end
end

Extras:AddPart(function(self)
	local on = GetScale() ~= 1
	for _, event in ipairs({"UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "PLAYER_REGEN_ENABLED"}) do
		if on then self:RegisterEvent(event, "UpdateWindows") else self:UnregisterEvent(event) end
	end
	if on then self:RegisterEvent("ADDON_LOADED", "OnAddonLoaded") else self:UnregisterEvent("ADDON_LOADED") end
	-- Turned off in a fight, there is no event that would do it later.
	LUIm:RunOutOfCombat(self.UpdateWindows, self)
end)
