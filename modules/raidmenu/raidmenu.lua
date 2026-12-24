--- The menu for groups: a small handle that is on the screen while the player is in a group, and a menu that a click on it unfolds. This file has the
--- settings, the handle and the place; menu.lua has what is in the menu, options.lua the page in the settings.
---
--- What the game allows (12.1 and Forever, read in its code and its documentation):
---   - Marks on a target and on the ground may only be set by the game, so their buttons are its secure ones, with the types "raidtarget" and
---     "worldmarker". They work in fights too.
---   - The ready check, the countdown, a change between party and raid and making everyone an assistant are closed to addons in fights, some of them only in
---     certain ones. The game's own raid manager has buttons for all but the change, and secure buttons click those. The change is made from here, outside
---     of fights.
---
--- With secure buttons in it the menu cannot be shown, folded, moved or arranged by LUIm in a fight. That it comes and goes with the group is done by a state
--- driver of the game, which can do it at any time. Folding would need restricted code, which does not work in Forever, so in a fight the menu stays as it
--- was when it began.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local CreateFrame, floor, InCombatLockdown, ipairs, KeepOnScreen, min = CreateFrame, math.floor, InCombatLockdown, ipairs, LUIm.KeepOnScreen, math.min
local RegisterAttributeDriver, UnregisterAttributeDriver = RegisterAttributeDriver, UnregisterAttributeDriver

local MEDIA = "Interface\\AddOns\\" .. LUIm.name .. "\\media\\icons\\"
local HANDLE, HANDLE_ICON = 28, 14
local GAP = 7 -- between the handle and the menu

---@class LUImRaidMenu : LUImModule
---@field frame Frame @ the handle has its size; shown and hidden by the game
---@field handle Button
---@field menu Frame
---@field unfoldsLeft boolean @ the menu is at the left of the handle
---@field unfoldsDown boolean @ and reaches down from it
---@field previewing boolean? @ shown without a group, until the next fight
local RaidMenu = LUIm:NewModule("RaidMenu", {
	title = L["Group Menu"], desc = L["Marks, ready check and other commands behind a small handle, while you are in a group."],
	defaults = {profile = {
		unfolded = false, locked = false, scale = 1, point = "TOPLEFT", x = 6, y = -6,
		opacity = 1, neon = "top", handleAlpha = 1, tooltips = true,
		targets = true, ground = true, commands = true,
		hideGameManager = false,
	}},
	sharing = {handleAlpha = LUIm.Sharing.Range(0, 1)},
	options = function(self) return self:CreateSections() end,
	getAreas = function(add, settings)
		local size = HANDLE * settings.scale
		local x, y = KeepOnScreen(settings.point, settings.x, settings.y, size, size)
		local fromLeft, fromBottom = LUIm.GetFractions(settings.point)
		local left, bottom = fromLeft * (UIParent:GetWidth() - size) + x, fromBottom * (UIParent:GetHeight() - size) + y
		add(L["Group Menu"], left, bottom, left + size, bottom + size)
	end,
})

-- ####################################################################################################################
-- ##### Place ########################################################################################################
-- ####################################################################################################################

local function GetPlace()
	local settings = RaidMenu.db.profile
	local size = HANDLE * settings.scale
	return KeepOnScreen(settings.point, settings.x, settings.y, size, size)
end

-- The menu unfolds beside the handle, towards the middle of the screen, where there is room for it. At the place it comes with it ends just above the frames
-- of the party. A handle in the middle of a small screen can leave less room than a large menu needs; the menu is smaller then.
local function PlaceMenu()
	local settings = RaidMenu.db.profile
	local x, y = GetPlace()
	local fromLeft, fromBottom = LUIm.GetFractions(settings.point)
	local toLeft, down = (fromLeft - 0.5) * UIParent:GetWidth() + x > 0, (fromBottom - 0.5) * UIParent:GetHeight() + y > 0
	local side = down and "TOP" or "BOTTOM"
	RaidMenu.unfoldsLeft, RaidMenu.unfoldsDown = toLeft, down
	local size = HANDLE * settings.scale
	local left = fromLeft * (UIParent:GetWidth() - size) + x
	local room = (toLeft and left or UIParent:GetWidth() - left - size) / settings.scale - GAP
	local scale = min(1, room / RaidMenu.menu:GetWidth())
	RaidMenu.menu:SetScale(scale)
	RaidMenu.menu:ClearAllPoints()
	RaidMenu.menu:SetPoint(side .. (toLeft and "RIGHT" or "LEFT"), RaidMenu.frame, side .. (toLeft and "LEFT" or "RIGHT"), (toLeft and -GAP or GAP) / scale, 0)
end

local function Place()
	local settings = RaidMenu.db.profile
	local x, y = GetPlace()
	RaidMenu.frame:SetScale(settings.scale)
	RaidMenu.frame:ClearAllPoints()
	RaidMenu.frame:SetPoint(settings.point, UIParent, settings.point, x / settings.scale, y / settings.scale)
	PlaceMenu()
end

-- For the handle and the background of the menu.
local function GetDragPlace()
	if not RaidMenu.db.profile.locked then return GetPlace() end
end

local function Move(x, y)
	local settings = RaidMenu.db.profile
	local size = HANDLE * settings.scale
	x, y = KeepOnScreen(settings.point, x, y, size, size)
	settings.x, settings.y = floor(x + 0.5), floor(y + 0.5)
	Place()
end

-- ####################################################################################################################
-- ##### Handle #######################################################################################################
-- ####################################################################################################################

-- The handle can be faint while nobody needs it. That is no change to anything protected, so it works in fights too.
local function PaintHandle()
	local handle = RaidMenu.handle
	handle:SetAlpha((handle.hovered or RaidMenu.menu:IsShown()) and 1 or RaidMenu.db.profile.handleAlpha)
	if handle.hovered then handle.icon:SetVertexColor(LUIm:GetAccent()) else handle.icon:SetVertexColor(0.85, 0.85, 0.85) end
	handle.neon:SetColor(LUIm:GetAccent())
end

--- Show a tooltip above or below the menu, so that it covers nothing of it: a title and lines, which can be nil.
---@param owner Frame
function RaidMenu.ShowTooltip(owner, title, ...)
	if not RaidMenu.db.profile.tooltips then return end
	local anchor = RaidMenu.menu:IsShown() and RaidMenu.menu or RaidMenu.handle
	local below = RaidMenu.unfoldsDown
	local side = RaidMenu.unfoldsLeft and "RIGHT" or "LEFT"
	GameTooltip:SetOwner(owner, "ANCHOR_NONE")
	GameTooltip:ClearAllPoints()
	GameTooltip:SetPoint((below and "TOP" or "BOTTOM") .. side, anchor, (below and "BOTTOM" or "TOP") .. side, 0, below and -GAP or GAP)
	GameTooltip:SetText(title, 1, 1, 1)
	for i = 1, select("#", ...) do
		local line = select(i, ...)
		if line then GameTooltip:AddLine(line, nil, nil, nil, true) end
	end
	GameTooltip:Show()
end

---@param owner Frame
function RaidMenu.HideTooltip(owner)
	if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

local function OnEnter(handle)
	handle.hovered = true
	PaintHandle()
	local settings = RaidMenu.db.profile
	RaidMenu.ShowTooltip(handle, L["Group Menu"],
		InCombatLockdown() and L["In a fight it stays as it is. The game does not let it be folded or unfolded until the fight is over."]
			or settings.unfolded and L["Click to fold it."] or L["Click to unfold it."],
		not settings.locked and L["Drag it to move it, outside of fights."] or nil)
end

local function OnLeave(handle)
	handle.hovered = false
	PaintHandle()
	RaidMenu.HideTooltip(handle)
end

local function OnClick(handle)
	if handle.dragged or InCombatLockdown() then return end
	RaidMenu.db.profile.unfolded = not RaidMenu.db.profile.unfolded
	LUIm.PlaySound("IG_MAINMENU_OPTION_CHECKBOX_ON")
	RaidMenu:Update()
	LUIm.callbacks:Fire("OptionsChanged")
	if handle.hovered then OnEnter(handle) end
end

local function Create(self)
	local frame = CreateFrame("Frame", "LUImRaidMenu", UIParent, "SecureFrameTemplate")
	frame:SetFrameStrata("MEDIUM")
	frame:SetSize(HANDLE, HANDLE)
	frame:Hide()
	self.frame = frame

	local handle = CreateFrame("Button", nil, frame)
	handle:SetAllPoints(frame)
	handle.backdrop = LUIm:CreateBackdrop(handle)
	handle.icon = handle:CreateTexture(nil, "ARTWORK")
	handle.icon:SetTexture(MEDIA .. "raid")
	handle.icon:SetSize(HANDLE_ICON, HANDLE_ICON)
	handle.icon:SetPoint("CENTER", handle, "CENTER", 0, 0)
	handle.neon = LUIm:CreateNeonSides(handle)
	handle:SetScript("OnEnter", OnEnter)
	handle:SetScript("OnLeave", OnLeave)
	handle:SetScript("OnClick", OnClick)
	LUIm.MakeDraggable(handle, GetDragPlace, Move)
	-- The handle stays under the mouse while it is dragged, so letting go of it can count as a click.
	handle:SetScript("OnMouseDown", function() handle.dragged = false end)
	handle:HookScript("OnDragStart", function() handle.dragged = handle:GetScript("OnUpdate") ~= nil end)
	self.handle = handle

	self.menu = self:CreateMenu(frame)
	LUIm.MakeDraggable(self.menu, GetDragPlace, Move)
end

-- The background and the neon lines, which are the same for both. See-through, the surface ends where the shadow begins: it would be darker where the two
-- lie on each other.
local function Dress(self)
	local settings = self.db.profile
	for _, frame in ipairs({self.handle, self.menu}) do
		frame.backdrop:SetStyle(settings.opacity < 1 and {inset = 5} or nil)
		frame.backdrop:SetFillColor(0, 0, 0, settings.opacity)
		frame.backdrop:SetBorderColor(0, 0, 0, settings.opacity)
		frame.neon:Show(settings.neon)
	end
end

-- ####################################################################################################################
-- ##### The Raid Manager of the Game #################################################################################
-- ####################################################################################################################

local hooked, hiding, wanted, queued = false, false, false, false

local function IsManagerUnwanted() return RaidMenu.enabled and RaidMenu.db.profile.hideGameManager end

local function UpdateManager()
	queued = false
	local manager = _G.CompactRaidFrameManager
	if not manager then return end
	if IsManagerUnwanted() then
		if not hooked and type(_G.CompactRaidFrameManager_UpdateShown) == "function" then
			hooked = true
			-- The game shows it again whenever the group changes.
			hooksecurefunc("CompactRaidFrameManager_UpdateShown", function()
				local unwanted = IsManagerUnwanted()
				-- Turned off in a fight, it is given back after it, as the game wants it by then.
				if unwanted or hiding then hiding, wanted = true, manager:IsShown() end
				if not unwanted or not wanted or queued then return end
				queued = true
				LUIm:RunOutOfCombat(UpdateManager)
			end)
		end
		if not hiding then hiding, wanted = true, manager:IsShown() end
		-- The Edit Mode ties the raid frames of the game to it, which protects it in fights.
		if manager:IsShown() then manager:Hide() end
	elseif hiding then
		hiding = false
		manager:SetShown(wanted)
	end
end

-- ####################################################################################################################
-- ##### Module #######################################################################################################
-- ####################################################################################################################

local waiting = false

-- Runs outside of combat only, where the module may be off again by now.
local function Arrange()
	local self = RaidMenu
	waiting = false
	LUIm.Call(UpdateManager)
	if not self.enabled then
		if self.frame then
			UnregisterAttributeDriver(self.frame, "state-visibility")
			self.frame:Hide()
		end
		return
	end
	if not self.frame then Create(self) end
	local filled = self:ArrangeMenu()
	Place()
	Dress(self)
	self.menu:SetShown(filled and self.db.profile.unfolded)
	PaintHandle()
	RegisterAttributeDriver(self.frame, "state-visibility", self.previewing and "show" or "[group] show; hide")
end

--- Bring everything up to date, after the fight if there is one.
function RaidMenu:Update()
	if waiting then return end
	waiting = true
	LUIm:RunOutOfCombat(Arrange)
end

--- Show the menu although the player is in no group, to see it and to drag it. Until the next fight.
---@param previewing boolean
function RaidMenu:SetPreview(previewing)
	self.previewing = previewing or nil
	self:Update()
end

--- Whether the menu is shown without a group. Everything is there then, and the commands do nothing.
---@return boolean
function RaidMenu:IsPreview() return self.previewing == true and not self.Is(_G.IsInGroup) end

function RaidMenu:OnColorsChanged()
	if not self.frame then return end
	PaintHandle()
	self:PaintMenu()
end

-- In a fight only what is painted can follow.
function RaidMenu:OnGroup()
	self:Update()
	if self.frame and InCombatLockdown() then self:PaintMenu() end
end

-- The first of the two events comes shortly before the lockdown.
function RaidMenu:OnFight(event)
	self.fighting = event == "PLAYER_REGEN_DISABLED"
	-- The commands do nothing in the preview, and a group could be joined in the fight.
	if self.fighting and self.previewing then
		self:SetPreview(false)
		LUIm.callbacks:Fire("OptionsChanged")
	end
	if self.frame then self:PaintMenu() end
end

function RaidMenu:OnEnable()
	for _, event in ipairs({"GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED", "PARTY_LFG_RESTRICTED", "PLAYER_ENTERING_WORLD"}) do self:RegisterEvent(event, "OnGroup") end
	for _, event in ipairs({"UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED"}) do self:RegisterEvent(event, "Update") end
	self:RegisterEvent("PLAYER_REGEN_DISABLED", "OnFight")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", "OnFight")
	self.fighting = InCombatLockdown()
	LUIm.RegisterCallback(self, "ColorsChanged", "OnColorsChanged")
	self:Update()
end

function RaidMenu:OnDisable()
	self.previewing = nil
	self:Update()
end

function RaidMenu:OnProfileChanged() self:Update() end
