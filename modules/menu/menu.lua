--- The menu: the buttons of the game's micro menu, on the dock or on a bar of its own that stands where the player likes, as a row or a column.
--- What is in it is in buttons.lua. On the dock it is the dock that draws it; this file has the bar of its own, which works without the dock too.
---
--- As on the dock, the bar is an ordinary frame. The protected buttons over its icons belong to a frame of their own, which is tied to the screen by the
--- same numbers and is neither parent nor anchor of the bar: either would protect it. Both change outside of combat only.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Dock = LUIm:GetModule("Dock") ---@type LUImDock

local CreateFrame, ipairs, max, pairs, floor = CreateFrame, ipairs, math.max, pairs, math.floor
local InCombatLockdown, tremove = InCombatLockdown, table.remove

local CELL, HEIGHT = 24, 26 -- of one button in a row; in a column they are turned around
local OPACITY = 0.92
local EXPECTED = 12 -- buttons, for the picture of the installer while there is no bar

local DIRECTIONS = {{value = "auto", text = L["Automatic"]}, {value = "row", text = L["Row"]}, {value = "column", text = L["Column"]}}

---@class LUImMenu : LUImModule
local Menu = LUIm:NewModule("Menu", {
	title = L["Menu"], desc = L["The buttons of the game's menu, on the dock or on a bar of their own."],
	-- At the top left, below the handle of the group menu; the map and the player's buffs are at the top right.
	defaults = {profile = {detached = false, hideGameMenu = true, direction = "auto", scale = 1, opacity = OPACITY,
		point = "TOPLEFT", x = 6, y = -44, unlocked = false}},
	sharing = {direction = LUIm.Sharing.OneOf("auto", "row", "column")},
	options = function(self) return self:CreateSections() end,
})

local cells = {} -- of the bar of its own, by id
local shown = {} -- those that are on it, in their order
local buttons = {} -- the protected ones, by id

-- ####################################################################################################################
-- ##### Where It Is ##################################################################################################
-- ####################################################################################################################

--- Whether the menu is meant to be on the dock. That is asked while the dock is made at the login, which is before this module is turned on.
---@return boolean
function Menu:IsOnDock() return self:IsWanted() and not self.db.profile.detached end

--- Whether the buttons can be seen: on a bar of their own, or on the dock while that is there.
---@return boolean
function Menu:IsShownSomewhere() return self.enabled and (self.db.profile.detached or Dock.enabled) end

--- The icons of the menu wherever they are, for the notices of the game.
---@return Button[]
function Menu:GetCells()
	if self:IsOnDock() then return Dock.enabled and Dock.menu or {} end
	return self.enabled and shown or {}
end

local function IsColumn(settings)
	if settings.direction ~= "auto" then return settings.direction == "column" end
	return settings.x == 0 and (settings.point:find("LEFT") or settings.point:find("RIGHT")) ~= nil
end

local function GetSize(count, column)
	if column then return HEIGHT, max(1, count) * CELL end
	return max(1, count) * CELL, HEIGHT
end

-- Where the bar would be: left, bottom, right, top.
local function GetExpectedArea(settings, count)
	local width, height = GetSize(count, IsColumn(settings))
	local scale = Dock.FitScale(settings.scale, width, height)
	width, height = width * scale, height * scale
	local x, y = LUIm.KeepOnScreen(settings.point, settings.x, settings.y, width, height)
	local fromX, fromY = LUIm.GetFractions(settings.point)
	local left, bottom = fromX * (UIParent:GetWidth() - width) + x, fromY * (UIParent:GetHeight() - height) + y
	return left, bottom, left + width, bottom + height
end

-- ####################################################################################################################
-- ##### The Bar ######################################################################################################
-- ####################################################################################################################

local function Enter(cell)
	if not Menu.enabled then return end -- a button may outlive the bar until the end of a fight
	cell.hover:Show()
	Dock.PaintMenuCell(cell)
	if cell.entry.panel then return cell.entry.panel:enter(cell) end
	GameTooltip:SetOwner(cell, Dock.GetTooltipAnchor(Menu.frame))
	cell.entry:tooltip()
	GameTooltip:Show()
end

local function Leave(cell)
	cell.hover:Hide()
	Dock.PaintMenuCell(cell)
	if GameTooltip:IsOwned(cell) then GameTooltip:Hide() end
	if cell.entry.panel then cell.entry.panel:leave(cell) end
end

local function CreateCell(entry)
	local cell = CreateFrame("Button", nil, Menu.frame)
	cell.entry = entry
	cell.hover = cell:CreateTexture(nil, "BACKGROUND")
	cell.hover:SetAllPoints(cell)
	cell.hover:SetColorTexture(1, 1, 1, 0.1)
	cell.hover:Hide()
	cell.icon = Dock.CreateIcon(cell, entry.icon, Dock.MENU_ICON)
	cell.icon:SetPoint("CENTER", cell, "CENTER", 0, 0)
	cell:SetScript("OnEnter", Enter)
	cell:SetScript("OnLeave", Leave)
	if entry.onClick then
		cell:RegisterForClicks("AnyUp")
		cell:SetScript("OnClick", entry.onClick)
	end
	if entry.panel then Dock.SetUpPanelCell(cell, entry.panel, Menu.frame) end
	return cell
end

local function PlaceFrame(frame, settings, scale, x, y)
	frame:SetScale(scale)
	frame:ClearAllPoints()
	frame:SetPoint(settings.point, UIParent, settings.point, x / scale, y / scale)
end

local function ArrangeBar(self)
	local settings, frame = self.db.profile, self.frame
	local column = IsColumn(settings)
	local wanted = {}
	shown = {}
	for _, entry in ipairs(self:GetButtons()) do
		local cell = cells[entry.id] or CreateCell(entry)
		cells[entry.id], wanted[entry.id] = cell, true
		shown[#shown + 1] = cell
		cell:Show()
	end
	for id, cell in pairs(cells) do
		if not wanted[id] then cell:Hide() end
	end

	local width, height = GetSize(#shown, column)
	frame.column = column
	frame:SetSize(width, height)
	for i, cell in ipairs(shown) do
		cell.x, cell.y = column and 0 or (i - 1) * CELL, column and (i - 1) * CELL or 0
		cell:ClearAllPoints()
		cell:SetPoint("TOPLEFT", frame, "TOPLEFT", cell.x, -cell.y)
		cell:SetSize(column and HEIGHT or CELL, column and CELL or HEIGHT)
	end
	local scale = Dock.FitScale(settings.scale, width, height)
	local x, y = LUIm.KeepOnScreen(settings.point, settings.x, settings.y, width * scale, height * scale)
	PlaceFrame(frame, settings, scale, x, y)
	if self.holder then PlaceFrame(self.holder, settings, scale, x, y) end
	Dock.ArrangeSurface(frame)
	frame:Show()
	self:Paint()
	self.arranged = true
end

-- The protected buttons above the icons. Only outside of combat.
local function ArrangeButtons(self)
	local holder = self.holder
	holder:SetSize(self.frame:GetSize())
	for _, button in pairs(buttons) do button:Hide() end
	for _, cell in ipairs(shown) do
		if cell.entry.native then
			local button = buttons[cell.entry.id] or Dock.CreateNativeButton(holder, cell, cell.entry.native)
			buttons[cell.entry.id] = button
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", holder, "TOPLEFT", cell.x, -cell.y)
			button:SetSize(cell:GetSize())
			button:Show()
		end
	end
	holder:Show()
end

--- The protected button of an entry on the bar of its own.
---@param id string
---@return Button?
function Menu:GetButton(id) return buttons[id] end

-- Runs outside of combat only, where the menu may be somewhere else by now.
local function Arrange()
	local self = Menu
	self.waiting = nil
	if not (self.enabled and self.db.profile.detached) then
		if self.frame then self.frame:Hide() end
		if self.holder then self.holder:Hide() end
		return
	end
	if not self.holder then
		self.holder = CreateFrame("Frame", "LUImMenuButtons", UIParent)
		self.holder:SetFrameLevel(self.frame:GetFrameLevel() + 20) -- above the cells
	end
	ArrangeBar(self)
	ArrangeButtons(self)
	Dock:UpdateNotices()
end

local function ArrangeOutOfCombat(self)
	if self.waiting then return end
	self.waiting = true
	LUIm:RunOutOfCombat(Arrange)
end

-- ##### Dragging #####################################################################################################

local function GetMiddle()
	local left, bottom, right, top = LUIm.GetArea(Menu.frame)
	if left then return (left + right) / 2, (bottom + top) / 2 end
end

-- Put the bar with its middle there, snapping to the edges of the screen.
local function Move(middleX, middleY)
	local settings = Menu.db.profile
	local scale = Menu.frame:GetScale()
	-- Whether it is near an edge is asked for the row, also while it is a column. Otherwise it would change back and forth.
	local width, height = GetSize(#shown, settings.direction == "column")
	width, height = width * scale, height * scale
	local side, x = Dock.Tie(middleX - width / 2, width, UIParent:GetWidth(), "LEFT", "RIGHT")
	if settings.direction == "auto" and side ~= "" and x == 0 then height = #shown * CELL * scale end
	local edge, y = Dock.Tie(middleY - height / 2, height, UIParent:GetHeight(), "BOTTOM", "TOP")
	settings.point = edge .. side == "" and "CENTER" or edge .. side
	settings.x, settings.y = floor(x + 0.5), floor(y + 0.5)
	ArrangeBar(Menu)
	ArrangeButtons(Menu)
end

--- Show the cover for dragging while the bar is there, unlocked, and not in combat.
function Menu:UpdateOverlay(event)
	local settings = self.db.profile
	local unlocked = self.enabled and settings.detached and settings.unlocked and self.frame ~= nil
	if unlocked and not self.overlay then self.overlay = LUIm:CreateMover(self.frame, GetMiddle, Move) end
	if self.overlay then self.overlay:Update(unlocked and true or false, event) end
end

-- ####################################################################################################################
-- ##### Module #######################################################################################################
-- ####################################################################################################################

function Menu:Paint()
	if not self.frame then return end
	Dock.PaintSurface(self.frame, self.db.profile.opacity)
	for _, cell in ipairs(shown) do Dock.PaintMenuCell(cell) end
end

-- "Hide the game's menu" was a setting of the dock before the menu was a module of its own.
local function TakeOverFromDock(self)
	local old = Dock.db.profile
	if old.hideGameMenu == false then self.db.profile.hideGameMenu = false end
	old.hideGameMenu = nil
	-- The buttons of addons were an entry of the dock before they were in the menu.
	local arrangement = old.arrangement
	if not arrangement then return end
	if arrangement.off and arrangement.off.buttons then
		old.buttonsCollect, arrangement.off.buttons = false, nil
	end
	for i = #(arrangement.bars or {}), 1, -1 do
		local entries = arrangement.bars[i].entries or {}
		for j = #entries, 1, -1 do
			if entries[j] == "buttons" then
				tremove(entries, j)
				if i > 1 and #entries == 0 then tremove(arrangement.bars, i) end
			end
		end
	end
end

--- Bring the bar of its own and the menu of the game up to date. The dock takes care of what is on it.
function Menu:Update()
	TakeOverFromDock(self)
	if self.db.profile.detached then
		if not self.frame then
			self.frame = CreateFrame("Frame", "LUImMenu", UIParent)
			Dock.CreateSurface(self.frame)
		end
		if not self.arranged and InCombatLockdown() then ArrangeBar(self) end
	end
	ArrangeOutOfCombat(self)
	self:UpdateOverlay()
	self:UpdateGameMenu()
	Dock.UpdateAddonButtons()
end

-- A setting was changed: the dock may have to take the buttons or give them away.
function Menu:Apply()
	if not self.enabled then return end
	Dock.addonButtons:used() -- a panel that is open would stay at a button that moves away
	if Dock.enabled then Dock:Update() end
	self:Update()
end

function Menu:OnEnable()
	-- The game shows and hides buttons of its menu with the level and with its shop.
	for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_CHANGED", "STORE_STATUS_CHANGED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED"}) do
		self:RegisterEvent(event, "Update")
	end
	self:RegisterEvent("PLAYER_REGEN_DISABLED", "UpdateOverlay")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", "UpdateOverlay")
	LUIm.RegisterCallback(self, "ColorsChanged", "Paint")
	LUIm.RegisterCallback(self, "ModulesChanged", "Update")
	LUIm.RegisterCallback(self, "DockChanged", "Update") -- what is on the dock says whether the bags are in the menu
	self:Update()
end

function Menu:OnDisable()
	if self.overlay then self.overlay:Update(false) end
	if self.frame then self.frame:Hide() end
	ArrangeOutOfCombat(self)
	self:UpdateGameMenu()
	Dock.UpdateAddonButtons()
end

function Menu:OnProfileChanged() self:Update() end

-- ####################################################################################################################
-- ##### Settings #####################################################################################################
-- ####################################################################################################################

function Menu:CreateSections()
	local rows = LUIm.CreateRows({module = self, update = function() self:Apply() end})
	local function IsOnDock() return not self.db.profile.detached end
	return {
		LUIm.CreateSection(L["Look"], {
			rows.Toggle(L["A bar of its own"], "detached", {desc = L["Otherwise the buttons are on the dock. A bar of their own stands where you like, also without the dock."]}),
			rows.Toggle(L["Hide the game's menu"], "hideGameMenu", {desc = L["LUIm has the same buttons. Only the game's menu itself is left out: press Escape for it."]}),
			rows.Dropdown(L["Direction"], "direction", DIRECTIONS, {desc = L["Automatic: a column at the left and right edge of the screen, elsewhere a row."], disabled = IsOnDock}),
			rows.Scale("scale", {disabled = IsOnDock}),
			rows.Background("opacity", {disabled = IsOnDock}),
		}),
		rows.CreatePositionSection({unlock = "unlocked", isOff = IsOnDock,
			note = function() return IsOnDock() and L["on the dock"] or nil end,
			desc = L["Unlocked, the bar can be dragged anywhere with the mouse, outside of combat. Its buttons do not react then."]}),
		Dock:CreateButtonsSection(),
	}
end

-- What the installer asks for, and its picture, see installer/steps.lua.
local function IsChosenOnDock(settings) return not settings.detached end
Menu.info.choices = {
	{kind = "toggle", key = "detached", name = L["A bar of its own"], desc = L["Otherwise the buttons are on the dock. A bar of their own stands where you like, also without the dock."]},
	{kind = "dropdown", key = "direction", name = L["Direction"], items = DIRECTIONS, disabled = IsChosenOnDock},
	{kind = "slider", key = "scale", name = L["Scale"], min = 0.5, max = 2, step = 0.05, percent = true, disabled = IsChosenOnDock},
}

-- On the dock it is part of what the dock needs.
function Menu.info.getAreas(add, settings)
	if settings.detached then add(Menu.info.title, GetExpectedArea(settings, #shown > 0 and #shown or EXPECTED)) end
end

function Menu.info.drawPreview(canvas, settings)
	local left, bottom, right, top = GetExpectedArea(settings, #shown > 0 and #shown or EXPECTED)
	if not settings.detached then -- left of the clock of the dock
		local middle, height = UIParent:GetWidth() / 2, UIParent:GetHeight()
		left, bottom, right, top = middle - 33 - EXPECTED * CELL, height - 6 - HEIGHT, middle - 33, height - 6
	end
	local scale = canvas.scale
	local box = canvas:Box(1, 0.04, 0.04, 0.04)
	box:SetSize((right - left) * scale, (top - bottom) * scale)
	box:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", left * scale, bottom * scale)
end
