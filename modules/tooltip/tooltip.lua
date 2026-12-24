--- The tooltips of the game: a black background with a thin edge and a neon line at the top, and a place of their own on the screen.
--- What stands in them comes from the game and from other addons. This file has the look, the place and the settings; unit.lua draws the
--- head for characters and creatures.
---
--- The size of a tooltip can be secret. Everything here is tied to it with anchors, and no size or place of a tooltip is ever read. The
--- background of the game is only made invisible: its own functions calculate with the size, and called from here they would fail.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UI = LUIm.UI

local C_Timer, CreateFrame, floor, hooksecurefunc, ipairs = C_Timer, CreateFrame, math.floor, hooksecurefunc, ipairs
local KeepOnScreen, type = LUIm.KeepOnScreen, type

-- By name, because many of them come with parts of the game that are loaded later. Those of the shop are not for addons.
local TOOLTIPS = {
	"GameTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefTooltip", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2",
	"EmbeddedItemTooltip", "GameNoHeaderTooltip", "GameSmallHeaderTooltip", "BuffFrameTooltip", "PartyMemberBuffTooltip", "FriendsTooltip",
	"QueueStatusFrame", "QuickKeybindTooltip", "SettingsTooltip", "LootHistoryExtraTooltip", "LFGBrowseSearchEntryTooltip",
	"BattlePetTooltip", "FloatingBattlePetTooltip", "FloatingPetBattleAbilityTooltip", "PetBattlePrimaryAbilityTooltip",
	"PetBattlePrimaryUnitTooltip", "PetJournalPrimaryAbilityTooltip", "PetJournalSecondaryAbilityTooltip", "EncounterJournalTooltip",
	"ConquestTooltip", "ContributionBuffTooltip", "GarrisonBonusAreaTooltip", "GarrisonFollowerTooltip", "GarrisonFollowerAbilityTooltip",
	"GarrisonMissionMechanicTooltip", "GarrisonMissionMechanicFollowerCounterTooltip", "GarrisonShipyardFollowerTooltip",
	"GarrisonShipyardMapMissionTooltip", "FloatingGarrisonFollowerTooltip", "FloatingGarrisonFollowerAbilityTooltip",
	"FloatingGarrisonMissionTooltip", "FloatingGarrisonShipyardFollowerTooltip",
	"LibDBIconTooltip", -- the one many addons use for their button at the minimap
}

---@class LUImTooltip : LUImModule
---@field box Frame @ marks the place on the screen; tooltips hang from its top left corner
---@field unit string? @ who the head of the GameTooltip is about, see unit.lua
---@field hasSpell boolean? @ the GameTooltip is about a spell or a macro
---@field isCreature boolean? @ that one is certainly not a player
local Tooltip = LUIm:NewModule("Tooltip", {
	title = L["Tooltip"], desc = L["Tooltips in the look of LUIm. The one of a character or creature always has everything in the same place."],
	defaults = {profile = {point = "RIGHT", x = -280, y = 40, unlocked = false, scale = 1, atMouse = false, hideInCombat = false, markFaction = true,
		hideFrames = false, hideSpells = false, opacity = 0.8, neon = true, texture = "LUIm Flat",
		width = 220}}, -- of the head of a unit, see unit.lua
	sharing = {width = LUIm.Sharing.Range(180, 400)},
	options = function(self) return self:CreateSections() end,
	layouts = {
		-- About where it was in the settings of LUI.
		compact = {x = -550, y = 330},
	},
	choices = { -- for the installer, see installer/steps.lua
		{kind = "slider", key = "scale", name = L["Scale"], min = 0.5, max = 2, step = 0.05, percent = true},
		{kind = "toggle", key = "hideInCombat", name = L["Hide units in combat"], desc = L["No tooltips of characters and creatures during a fight."]},
	},
	drawLayout = function(canvas, settings)
		if settings.atMouse then return end
		local module = LUIm:GetModule("Tooltip")
		local width, height = module:GetBoxSize(settings)
		local scale = canvas.scale
		local x, y = KeepOnScreen(settings.point, settings.x, settings.y, width, height)
		local box = canvas:Box(3, 0.04, 0.04, 0.04)
		box:SetSize(width * scale, height * scale)
		box:SetPoint(settings.point, canvas, settings.point, x * scale, y * scale)
		if settings.neon then
			local line = canvas:Box(4, LUIm:GetAccent())
			line:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
			line:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, 0)
			line:SetHeight(1)
		end
		local health = canvas:Box(4, LUIm:GetColor("Standing5"))
		health:SetPoint("LEFT", box, "LEFT", 2, 0)
		health:SetPoint("RIGHT", box, "RIGHT", -2, 0)
		health:SetHeight(module.BAR_HEIGHT * settings.scale * scale)
	end,
})

-- ####################################################################################################################
-- ##### Look #########################################################################################################
-- ####################################################################################################################

local skins = {} -- tooltip -> what was laid on it
local tint = {0, 0, 0} -- of the background of the GameTooltip

-- The label above a tooltip that shows what the player wears. Its picture is the only texture.
local function SkinLabel(skin, label)
	skin.label = label
	skin.labelFill = label:CreateTexture(nil, "BACKGROUND", nil, -1)
	skin.labelFill:SetAllPoints(label)
	skin.labelPictures = {}
	for _, region in ipairs({label:GetRegions()}) do
		if region ~= skin.labelFill and region:IsObjectType("Texture") then skin.labelPictures[#skin.labelPictures + 1] = region end
	end
end

local function CreateSkin(tooltip)
	local skin = CreateFrame("Frame", nil, tooltip)
	skin:SetAllPoints(tooltip)
	skin:SetFrameLevel(tooltip:GetFrameLevel()) -- as the background of the game
	skin.fill = tooltip:CreateTexture(nil, "BACKGROUND") -- of the tooltip itself: that is always below its text
	skin.fill:SetAllPoints(tooltip)
	skin.edge = UI:CreateEdge(skin)
	skin.neon = LUIm:CreateNeonLine(skin)
	skin.neon:SetPoint("TOPLEFT", skin, "TOPLEFT", 0, 0)
	skin.neon:SetPoint("TOPRIGHT", skin, "TOPRIGHT", 0, 0)
	if tooltip.CompareHeader then SkinLabel(skin, tooltip.CompareHeader) end
	skins[tooltip] = skin
	return skin
end

local function ShowSkin(tooltip, skin, shown)
	skin:SetShown(shown)
	skin.fill:SetShown(shown)
	tooltip.NineSlice:SetAlpha(shown and 0 or 1) -- the game sets everything else about it anew, but not this
	if not skin.label then return end
	skin.labelFill:SetShown(shown)
	for _, picture in ipairs(skin.labelPictures) do picture:SetAlpha(shown and 0 or 1) end
end

--- Give the GameTooltip another background, as dark as before.
function Tooltip:SetBackground(r, g, b)
	local skin = skins[_G.GameTooltip]
	tint[1], tint[2], tint[3] = r, g, b
	if skin then skin.fill:SetColorTexture(r, g, b, self.db.profile.opacity) end
end

local function PaintFill(tooltip, skin)
	local opacity = Tooltip.db.profile.opacity
	if tooltip == _G.GameTooltip then
		skin.fill:SetColorTexture(tint[1], tint[2], tint[3], opacity)
	else
		skin.fill:SetColorTexture(0, 0, 0, opacity)
	end
	if skin.labelFill then skin.labelFill:SetColorTexture(0, 0, 0, opacity) end
end

-- The game scales some tooltips itself, so nothing is touched until the player wants another size.
local function SetTooltipScale(tooltip, skin, scale)
	if scale == 1 and not skin.scale then return end
	skin.scale = skin.scale or tooltip:GetScale()
	tooltip:SetScale(skin.scale * scale)
end

--- Give all tooltips there are by now the look of LUIm, or bring the one of the game back.
function Tooltip:PaintAll()
	local r, g, b = LUIm:GetAccent()
	for _, name in ipairs(TOOLTIPS) do
		local tooltip = _G[name]
		-- Some are only a mark in tables of old addons, and one that is forbidden may not even be asked for its parts.
		if tooltip and tooltip.IsForbidden and not tooltip:IsForbidden() and tooltip.NineSlice then
			local skin = skins[tooltip] or self.enabled and CreateSkin(tooltip)
			if skin then
				ShowSkin(tooltip, skin, self.enabled)
				SetTooltipScale(tooltip, skin, self.enabled and self.db.profile.scale or 1)
				PaintFill(tooltip, skin)
				skin.neon:SetColor(r, g, b)
				skin.neon:SetShown(self.db.profile.neon)
				UI:PaintEdge(skin.edge, {Color = {0, 0, 0}, Size = 1})
			end
		end
	end
end

-- ####################################################################################################################
-- ##### Place ########################################################################################################
-- ####################################################################################################################

--- The space a tooltip of a unit takes, in units of the screen.
---@param settings table
function Tooltip:GetBoxSize(settings)
	return settings.width * settings.scale, self.HEAD_HEIGHT * settings.scale
end

local function GetPlace()
	local settings = Tooltip.db.profile
	return KeepOnScreen(settings.point, settings.x, settings.y, Tooltip:GetBoxSize(settings))
end

--- Put the box where the settings say, but never off the screen. What is saved stays.
function Tooltip:Place()
	local settings = self.db.profile
	self.box:SetSize(self:GetBoxSize(settings))
	self.box:ClearAllPoints()
	self.box:SetPoint(settings.point, UIParent, settings.point, GetPlace())
end

local function Move(x, y)
	local settings = Tooltip.db.profile
	x, y = KeepOnScreen(settings.point, x, y, Tooltip:GetBoxSize(settings))
	x, y = floor(x + 0.5), floor(y + 0.5)
	if x == settings.x and y == settings.y then return end
	settings.x, settings.y = x, y
	Tooltip:Place()
end

--- Show the cover the place is dragged with while it is unlocked, and not in combat.
function Tooltip:UpdateMover(event)
	local settings = self.db.profile
	local unlocked = self.enabled and settings.unlocked and not settings.atMouse
	if unlocked and not self.mover then self.mover = LUIm:CreateMover(self.box, GetPlace, Move) end
	if self.mover then self.mover:Update(unlocked, event) end
end

-- Runs after the game has put a tooltip at its default place. One that is too tall for the space below is pushed up by the client.
local function OnDefaultPlace(tooltip, parent)
	if not Tooltip.enabled or tooltip:IsForbidden() then return end
	-- The game has set the owner itself right before this, and has written nothing yet.
	if Tooltip.db.profile.atMouse and parent then return tooltip:SetOwner(parent, "ANCHOR_CURSOR") end
	tooltip:ClearAllPoints()
	tooltip:SetPoint("TOPLEFT", Tooltip.box, "TOPLEFT", 0, 0)
end

-- ####################################################################################################################
-- ##### Module #######################################################################################################
-- ####################################################################################################################

-- LUI writes the name into the first line and more below, right through the head. It is only asked, never changed.
local function WarnOfLUI()
	local other = _G.LUI
	other = type(other) == "table" and type(other.GetModule) == "function" and other:GetModule("Tooltip", true)
	if other and other.IsEnabled and other:IsEnabled() then
		LUIm:Print(L["The tooltips of LUI are on too, and both write into the same ones. Turn off one of the two modules, then type /reload."])
	end
end

--- Bring everything up to date. No tooltip is protected, so this works in combat too.
function Tooltip:Update()
	self:Place()
	self:PaintAll()
	self:ArrangeHead()
	self:UpdateMover()
end

function Tooltip:OnAddonLoaded()
	-- Once in a while many of them are loaded at once.
	if self.waiting then return end
	self.waiting = true
	C_Timer.After(0, function()
		self.waiting = nil
		if self.enabled then self:PaintAll() end
	end)
end

function Tooltip:OnFight(event)
	self:UpdateMover(event)
	self:HideForFight()
end

function Tooltip:OnEnable()
	if not self.box then
		self.box = CreateFrame("Frame", "LUImTooltip", UIParent)
		hooksecurefunc("GameTooltip_SetDefaultAnchor", OnDefaultPlace)
		self:HookGameTooltip()
		C_Timer.After(0, WarnOfLUI) -- after the login, when its modules have started
	end
	self:RegisterEvent("ADDON_LOADED", "OnAddonLoaded")
	self:RegisterEvent("UI_SCALE_CHANGED", "Update")
	self:RegisterEvent("DISPLAY_SIZE_CHANGED", "Update")
	self:RegisterEvent("PLAYER_REGEN_DISABLED", "OnFight")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", "UpdateMover")
	for _, event in ipairs({"UNIT_TARGET", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED"}) do self:RegisterEvent(event, "OnTargetChanged") end
	LUIm.RegisterCallback(self, "ColorsChanged", "Update")
	self:Update()
end

function Tooltip:OnDisable()
	self:HideHead()
	self:PaintAll()
	self:UpdateMover()
end

function Tooltip:OnProfileChanged() self:Update() end

-- ####################################################################################################################
-- ##### Settings #####################################################################################################
-- ####################################################################################################################

function Tooltip:CreateSections()
	local function Get(key) return function() return self.db.profile[key] end end
	local function Set(key)
		return function(value)
			self.db.profile[key] = value
			if self.enabled then self:Update() end
		end
	end
	local function IsAtMouse() return self.db.profile.atMouse end
	return {
		{title = L["Look"], rows = {
			{kind = "slider", name = L["Scale"], min = 0.5, max = 2, step = 0.05, percent = true, get = Get("scale"), set = Set("scale")},
			{kind = "slider", name = L["Background"], min = 0, max = 1, step = 0.05, percent = true, get = Get("opacity"), set = Set("opacity")},
			{kind = "toggle", name = L["Neon line"], desc = L["The line in the accent color at the top."], get = Get("neon"), set = Set("neon")},
		}},
		{title = L["Characters and creatures"], rows = {
			{kind = "slider", name = L["Width"], min = 180, max = 400, step = 5, desc = L["At least. A longer line of the game makes it wider."], get = Get("width"), set = Set("width")},
			{kind = "dropdown", name = L["Texture"], desc = L["For the bar with the health."], preview = "texture", items = function() return LUIm:GetMediaItems("statusbar") end,
				get = Get("texture"), set = Set("texture")},
			{kind = "toggle", name = L["Mark the other faction"], desc = L["A slightly red background for players of the other faction. The color of the race shows the faction in any case."],
				get = Get("markFaction"), set = Set("markFaction")},
			{kind = "toggle", name = L["Hide units in combat"], desc = L["No tooltips of characters and creatures during a fight."],
				get = Get("hideInCombat"), set = Set("hideInCombat")},
			{kind = "toggle", name = L["Hide on unit frames"], desc = L["No tooltips for the frames of units. Characters and creatures in the world still have one."],
				get = Get("hideFrames"), set = Set("hideFrames")},
		}},
		{title = L["Spells"], rows = {
			{kind = "toggle", name = L["Hide spells in combat"], desc = L["No tooltips of spells and macros during a fight, such as those on the action bars."],
				get = Get("hideSpells"), set = Set("hideSpells")},
		}},
		{title = L["Position"], note = L["For tooltips without a place of their own, such as those of units. The ones of buttons stay beside them."], rows = {
			{kind = "toggle", name = L["At the mouse"], desc = L["They follow the mouse instead of having a place on the screen."], get = Get("atMouse"), set = Set("atMouse")},
			{kind = "toggle", name = L["Lock position"], desc = L["Unlocked, the place can be dragged anywhere with the mouse, outside of combat."],
				disabled = IsAtMouse, get = function() return not self.db.profile.unlocked end,
				set = function(value) return Set("unlocked")(not value) end},
			{kind = "slider", name = L["Horizontal"], min = -2500, max = 2500, step = 1, disabled = IsAtMouse, get = Get("x"), set = Set("x")},
			{kind = "slider", name = L["Vertical"], min = -1500, max = 1500, step = 1, disabled = IsAtMouse, get = Get("y"), set = Set("y")},
			{kind = "buttons", buttons = {{text = L["Reset Position"], disabled = IsAtMouse, onClick = function()
				-- The place in the layout that was installed, or else the default.
				local place = LUIm:GetLayoutSettings(self, LUIm.db.profile.layout or "")
				local settings = self.db.profile
				settings.point, settings.x, settings.y = place.point, place.x, place.y
				if self.enabled then self:Update() end
				LUIm.callbacks:Fire("OptionsChanged")
			end}}},
		}},
	}
end
