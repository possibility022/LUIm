--- The dock: one slim bar with the menu of the game, a clock in the exact middle, and switches that show and hide parts of the
--- interface, and entries with information at its right end. arrow.lua draws it in the shape of an arrow, if the player wants that. What the switches do is in features.lua, the menu in menu.lua. The entries are in
--- info.lua; bars.lua puts them on the dock and on bars of their own, arrange.lua moves them with the mouse.
---
--- The bar and all that is drawn on it are ordinary frames, so colors, the clock and the switches work in combat. Only the buttons
--- that open windows of the game are protected. They are invisible, lie above their icons and belong to a frame of their own, which
--- is neither parent nor anchor of the bar: either would protect the bar too. An entry can have such a button as well, see bars.lua.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Pixel, SetFont = LUIm.UI.Pixel, LUIm.SetFont

local CreateFrame, floor, format, ipairs, max, min, tonumber = CreateFrame, math.floor, string.format, ipairs, math.max, math.min, tonumber
local InCombatLockdown = InCombatLockdown

local MEDIA = "Interface\\AddOns\\" .. LUIm.name .. "\\media\\icons\\"

local HEIGHT = 26
local MENU_WIDTH, MENU_ICON = 24, 14 -- at least; both sides are as wide as the wider one
local SWITCH_WIDTH, SWITCH_ICON, SWITCH_FONT = 72, 13, 11
local BARE_WIDTH = 30 -- of a switch without its name
local CLOCK_WIDTH, CLOCK_FONT = 66, 16
local SPACE = 5 -- between the icon and the label of a switch
local PADDING = 4 -- at both ends of what is written on a cell
local SMALLEST = 8 -- font size a long text is shrunk to, at most
local STATE = 2 -- height of the line that shows whether something is on
local MARK, MENU_MARK = 44, 14 -- its width on the arrow, and the one of the line under an icon the mouse is on
local OPACITY = 0.92 -- by default; from here on down the edge and the shadow of a bar get fainter with it

local WHITE = {1, 1, 1}
local MENU_COLOR = {0.68, 0.725, 0.765}
local MENU_OFF = {0.36, 0.39, 0.42}
local SWITCH_OFF = {0.576, 0.627, 0.675}

---@class LUImDock : LUImModule
local Dock = LUIm:NewModule("Dock", {
	title = L["Dock"], desc = L["A slim bar with the menu of the game, a clock, and switches for the chat, the damage meter and the group frames."],
	defaults = {profile = {scale = 1, x = 0, y = -6, unlocked = false, 
		shape = "bar", corners = true, -- the last one: the lines in the lower corners of the screen, with the arrow only
		opacity = OPACITY, -- of all bars that have a background
		switchNames = true, switchesOff = {}, -- the last one: ids of the switches that are not wanted
		clockFormat = "game", clockSource = "game",
		progressStyle = "below", hideGameBars = true,
		progressExperience = true, progressHonor = true, progressReputation = true, experienceColor = "own",
		progressHeight = 9, progressText = "percent", progressFontSize = 8, -- the last three: below the dock, and in it under the mouse
		valueColor = "accent", goldWhole = false, performanceShows = "both",
		durabilityPulse = true, durabilityLimit = 30, -- percent
		peopleByClick = false, peopleNotes = true, peopleRanks = true, peopleOthers = true, peopleRows = 25, guildOrder = "rank",
		buttonsCollect = true, buttonsByClick = false, buttonsHidden = true, buttonsSize = 28, buttonsRows = 2, buttonsOut = {}, -- the last one: buttons of addons that are not in the panel, see buttons.lua
		buttonsStyle = "icons", buttonsSpace = 5, buttonsPadding = 10, buttonsFontSize = 11,
		threatMeter = "omen", -- whose window the switch "Threat" shows and hides, see features.lua
		arrangement = false}}, -- the entries and their bars once the player changed something, see bars.lua
	sharing = {shape = LUIm.Sharing.OneOf("bar", "arrow"), buttonsOut = LUIm.Sharing.Map(LUIm.Sharing.Word, LUIm.Sharing.Yes), durabilityLimit = LUIm.Sharing.Range(1, 100),
		threatMeter = LUIm.Sharing.OneOf("omen", "forevermeter"), switchesOff = LUIm.Sharing.Map(LUIm.Sharing.Word, LUIm.Sharing.Yes),
		clockFormat = LUIm.Sharing.OneOf("game", "24", "12"), clockSource = LUIm.Sharing.OneOf("game", "local", "realm"),
		progressStyle = LUIm.Sharing.OneOf("below", "inside", "off"), experienceColor = LUIm.Sharing.OneOf("own", "accent"),
		progressHeight = LUIm.Sharing.Range(4, 24), progressText = LUIm.Sharing.OneOf("percent", "numbers", "none"), progressFontSize = LUIm.Sharing.Range(6, 16),
		valueColor = LUIm.Sharing.OneOf("accent", "white"), performanceShows = LUIm.Sharing.OneOf("both", "frames", "latency"),
		peopleRows = LUIm.Sharing.Range(5, 40), guildOrder = LUIm.Sharing.OneOf("rank", "name", "level", "zone"),
		buttonsSize = LUIm.Sharing.Range(16, 48), buttonsRows = LUIm.Sharing.Range(1, 8),
		buttonsStyle = LUIm.Sharing.OneOf("icons", "list"), buttonsSpace = LUIm.Sharing.Range(0, 30), buttonsPadding = LUIm.Sharing.Range(2, 30),
		buttonsFontSize = LUIm.Sharing.Range(8, 18)}, -- bars.lua adds the arrangement
	options = function(self) return self:CreateSections() end,
	pages = function(self) return self:CreatePages() end,
})

--- The switches in their order; filled by features.lua.
--- {id, title, desc, icon, available(), isOn(), set(on), restore()?}
Dock.features = {}

--- What the dock and the installer let the player choose.
Dock.SHAPES = {{value = "bar", text = L["Slim bar"]}, {value = "arrow", text = L["Arrow"]}}

--- What can be shown on the dock and the other bars, in the order it has there at first; and the same by id. See Dock:AddEntry.
Dock.entries, Dock.entriesById = {}, {}

-- ####################################################################################################################
-- ##### Drawing ######################################################################################################
-- ####################################################################################################################

local function CreateText(parent)
	local text = parent:CreateFontString(nil, "OVERLAY")
	text:SetWordWrap(false)
	text:SetShadowColor(0, 0, 0, 1)
	text:SetShadowOffset(1, -1)
	return text
end

-- Set a text in the font of LUIm and make it smaller, or cut it off, where it does not fit. Returns its width.
local function Fit(text, value, size, space)
	text:SetWidth(0)
	SetFont(text, size)
	text:SetText(value)
	while size > SMALLEST and text:GetUnboundedStringWidth() > space do
		size = size - 1
		SetFont(text, size)
	end
	local width = min(space, floor(text:GetUnboundedStringWidth() + 1.5))
	text:SetWidth(width)
	return width
end

local function SetIcon(icon, name) icon:SetTexture(MEDIA .. name) end

local function CreateIcon(cell, name, size)
	local icon = cell:CreateTexture(nil, "OVERLAY")
	SetIcon(icon, name)
	icon:SetSize(size, size)
	return icon
end

-- The surface of the bar: fill, shadow, a black line around it and a hairline of light at the top.
local function CreateSurface(bar)
	local backdrop = LUIm:CreateBackdrop(bar, {padding = 5, edge = 5, inset = 5})
	backdrop:SetFillColor(0.051, 0.067, 0.086, OPACITY)
	backdrop:SetBorderColor(0, 0, 0, 0.6)
	bar.backdrop = backdrop
	bar.outline = {}
	for i = 1, 4 do
		bar.outline[i] = bar:CreateTexture(nil, "BORDER")
		bar.outline[i]:SetColorTexture(0, 0, 0, 1)
	end
	bar.light = bar:CreateTexture(nil, "BORDER")
	bar.light:SetColorTexture(1, 1, 1, 0.07)
end

-- How dark the surface is, as the settings say. Without one its edge would stand there like an empty frame, so that goes with it.
local function PaintSurface(bar, opacity)
	opacity = opacity or Dock.db.profile.opacity
	local share = min(1, opacity / OPACITY)
	bar.backdrop:SetFillColor(0.051, 0.067, 0.086, opacity)
	bar.backdrop:SetBorderColor(0, 0, 0, 0.6 * share)
	for _, line in ipairs(bar.outline) do line:SetColorTexture(0, 0, 0, share) end
	bar.light:SetColorTexture(1, 1, 1, 0.07 * share)
end

-- Show a bar with its surface, or only what is on it.
local function ShowSurface(bar, shown)
	bar.backdrop:SetShown(shown)
	bar.light:SetShown(shown)
	for _, line in ipairs(bar.outline) do line:SetShown(shown) end
end

local function ArrangeSurface(bar)
	local unit = Pixel:Length(bar, 1)
	local top, bottom, left, right = bar.outline[1], bar.outline[2], bar.outline[3], bar.outline[4]
	for _, line in ipairs(bar.outline) do line:ClearAllPoints() end
	top:SetPoint("TOPLEFT", bar, "TOPLEFT", -unit, unit)
	top:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", unit, 0)
	bottom:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", -unit, 0)
	bottom:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", unit, -unit)
	left:SetPoint("TOPLEFT", bar, "TOPLEFT", -unit, 0)
	left:SetPoint("BOTTOMRIGHT", bar, "BOTTOMLEFT", 0, 0)
	right:SetPoint("TOPLEFT", bar, "TOPRIGHT", 0, 0)
	right:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", unit, 0)
	bar.light:ClearAllPoints()
	bar.light:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
	bar.light:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, -unit)
end

-- For progress.lua and bars.lua, which draw their bars the same way.
Dock.CreateSurface, Dock.ArrangeSurface, Dock.CreateText = CreateSurface, ArrangeSurface, CreateText
Dock.CreateIcon, Dock.SetIcon, Dock.ShowSurface, Dock.PaintSurface = CreateIcon, SetIcon, ShowSurface, PaintSurface

--- The button of the game that opens and closes the bags, whichever addon shows them. Nothing if there is none, or the rules of the game forbid it.
---@return Button?
function Dock.GetBagButton()
	local rules = _G.Enum.GameRule
	if rules and rules.BagsUIDisabled and _G.C_GameRules.IsGameRuleActive(rules.BagsUIDisabled) then return end
	return _G.MainMenuBarBackpackButton
end

--- Where a tooltip has room beside something on a bar.
---@param bar Frame @ with `column` for one that stands upright
---@return string anchor
function Dock.GetTooltipAnchor(bar)
	local scale = bar:GetEffectiveScale() / UIParent:GetEffectiveScale()
	if bar.column then return (bar:GetLeft() or 0) * scale > UIParent:GetWidth() / 2 and "ANCHOR_LEFT" or "ANCHOR_RIGHT" end
	return (bar:GetBottom() or 0) * scale > UIParent:GetHeight() / 2 and "ANCHOR_BOTTOM" or "ANCHOR_TOP"
end

-- ####################################################################################################################
-- ##### Cells ########################################################################################################
-- ####################################################################################################################

-- The head of the arrow reaches below its cell, and the tooltip must not cover it.
local function GetTooltipOwner(cell) return cell == Dock.clock and Dock:IsArrow() and Dock.head or cell end

-- Light the cell and show what its `tooltip` writes, on the side where there is room.
local function Enter(cell)
	if not Dock.enabled then return end -- a button of the menu may outlive the bar until the end of a fight
	cell.hover:Show()
	cell.hovered = true
	if cell.entry then Dock:PaintMenu() elseif cell == Dock.clock then Dock:PaintHead() end
	if cell.entry and cell.entry.panel then return cell.entry.panel:enter(cell) end
	GameTooltip:SetOwner(GetTooltipOwner(cell), Dock.GetTooltipAnchor(Dock.frame))
	cell:tooltip()
	GameTooltip:Show()
end

local function Leave(cell)
	cell.hover:Hide()
	cell.hovered = false
	if cell.entry then Dock:PaintMenu() elseif cell == Dock.clock then Dock:PaintHead() end
	if GameTooltip:IsOwned(GetTooltipOwner(cell)) then GameTooltip:Hide() end
	if cell.entry and cell.entry.panel then cell.entry.panel:leave(cell) end
end

local function CreateCell(tooltip)
	local cell = CreateFrame("Button", nil, Dock.frame)
	cell.tooltip = tooltip
	cell.hover = cell:CreateTexture(nil, "BACKGROUND")
	cell.hover:SetAllPoints(cell)
	cell.hover:SetColorTexture(1, 1, 1, 0.1)
	cell.hover:Hide()
	cell:SetScript("OnEnter", Enter)
	cell:SetScript("OnLeave", Leave)
	return cell
end
Dock.CreateCell = CreateCell
Dock.MENU_ICON = MENU_ICON

--- What shows that the mouse is on a cell: a light on all of it, or on the arrow, which has no cells to be seen, a short line below it.
---@param cell Button
---@param onArrow boolean
function Dock.ArrangeHover(cell, onArrow)
	local hover = cell.hover
	hover:ClearAllPoints()
	if onArrow then
		hover:SetPoint("BOTTOM", cell, "BOTTOM", 0, 0)
		hover:SetSize(MENU_MARK, Pixel:Length(cell, STATE))
		hover:SetColorTexture(1, 1, 1, cell == Dock.clock and 0 or 0.5)
	else
		hover:SetAllPoints(cell)
		hover:SetColorTexture(1, 1, 1, 0.1)
	end
end

-- Spread cells evenly over a stretch of the bar, on whole units.
local function Spread(cells, start, length)
	for i, cell in ipairs(cells) do
		local from, to = floor(length * (i - 1) / #cells + 0.5), floor(length * i / #cells + 0.5)
		cell:ClearAllPoints()
		cell:SetPoint("TOPLEFT", Dock.frame, "TOPLEFT", start + from, 0)
		cell:SetSize(to - from, HEIGHT)
		cell.x = start + from
		Dock.ArrangeHover(cell, Dock:IsArrow())
	end
end

-- ##### Menu #########################################################################################################

local function CreateMenuCell(entry)
	local cell = CreateCell(function() entry:tooltip() end)
	cell.entry = entry
	cell.icon = CreateIcon(cell, entry.icon, MENU_ICON)
	cell.icon:SetPoint("CENTER", cell, "CENTER", 0, 0)
	if entry.onClick then
		cell:RegisterForClicks("AnyUp")
		cell:SetScript("OnClick", entry.onClick)
	end
	if entry.panel then Dock.SetUpPanelCell(cell, entry.panel, Dock.frame) end
	return cell
end

--- The protected button above an icon. It clicks a button of the game, which then opens its window by itself. For the mouse it stands in for the
--- cell. Only outside of combat.
---@param holder Frame @ it is placed on
---@param cell Button
---@param native Button @ of the game
---@return Button
function Dock.CreateNativeButton(holder, cell, native)
	local button = CreateFrame("Button", nil, holder, "SecureActionButtonTemplate")
	button:RegisterForClicks("AnyUp")
	button:SetAttribute("useOnKeyDown", false) -- otherwise a setting of the game makes it wait for the press, which it never gets
	button:SetAttribute("type", "click")
	button:SetAttribute("clickbutton", native)
	button:SetScript("OnEnter", function() cell:GetScript("OnEnter")(cell) end)
	button:SetScript("OnLeave", function() cell:GetScript("OnLeave")(cell) end)
	return button
end

--- What cannot be used right now is darker, as in the menu of the game.
function Dock.PaintMenuCell(cell)
	local usable = not cell.entry.native or cell.entry.native:IsEnabled()
	local color = not usable and MENU_OFF or cell.hover:IsShown() and WHITE or MENU_COLOR
	cell.icon:SetVertexColor(color[1], color[2], color[3])
end

function Dock:PaintMenu()
	for _, cell in ipairs(self.menu) do self.PaintMenuCell(cell) end
end

-- ##### Switches #####################################################################################################

local function CreateSwitch(feature)
	local switch = CreateCell(function()
		GameTooltip:SetText(feature.title, 1, 1, 1)
		GameTooltip:AddLine(feature.desc, nil, nil, nil, true)
	end)
	switch.feature = feature
	switch.icon = CreateIcon(switch, feature.icon, SWITCH_ICON)
	switch.label = CreateText(switch)
	switch.separator = switch:CreateTexture(nil, "BORDER")
	switch.separator:SetColorTexture(1, 1, 1, 0.12)
	switch.state = CreateFrame("Frame", nil, switch)
	switch.line = switch.state:CreateTexture(nil, "ARTWORK")
	switch.line:SetAllPoints(switch.state)
	switch.glow = LUIm:CreateBackdrop(switch.state, {border = "LUIm Neon", padding = 6, edge = 6, inset = 6})
	switch.glow:SetFillColor(0, 0, 0, 0)
	switch:SetScript("OnClick", function() Dock:Toggle(feature) end)
	return switch
end

local function ArrangeSwitch(switch, first)
	local width, named = switch:GetWidth(), Dock.db.profile.switchNames
	local text = named and Fit(switch.label, switch.feature.title, SWITCH_FONT, width - SWITCH_ICON - SPACE - 2 * PADDING) + SPACE or 0
	local left = floor((width - SWITCH_ICON - text) / 2)
	switch.label:SetShown(named)
	switch.icon:ClearAllPoints()
	switch.icon:SetPoint("LEFT", switch, "LEFT", left, 0)
	switch.label:ClearAllPoints()
	switch.label:SetPoint("LEFT", switch, "LEFT", left + SWITCH_ICON + SPACE, 0)

	local unit = Pixel:Length(switch, 1)
	switch.separator:ClearAllPoints()
	switch.separator:SetPoint("LEFT", switch, "LEFT", 0, 0)
	switch.separator:SetSize(unit, 14)
	switch.separator:SetShown(not first and not Dock:IsArrow())
	switch.state:ClearAllPoints()
	if Dock:IsArrow() then
		switch.state:SetPoint("BOTTOM", switch, "BOTTOM", 0, 0)
		switch.state:SetSize(min(MARK, width - 2 * PADDING), Pixel:Length(switch, STATE))
	else
		switch.state:SetPoint("BOTTOMLEFT", switch, "BOTTOMLEFT", unit, 0)
		switch.state:SetPoint("TOPRIGHT", switch, "BOTTOMRIGHT", 0, Pixel:Length(switch, STATE))
	end
end

local function PaintSwitch(switch)
	local on = switch.feature.isOn()
	local color = on and WHITE or SWITCH_OFF
	switch.icon:SetVertexColor(color[1], color[2], color[3])
	switch.label:SetTextColor(color[1], color[2], color[3])
	if on then
		local r, g, b = LUIm:GetAccent()
		switch.line:SetColorTexture(r, g, b, 1)
		switch.glow:SetBorderColor(r, g, b, 0.6)
	else
		switch.line:SetColorTexture(1, 1, 1, Dock:IsArrow() and 0 or 0.1)
	end
	switch.glow:SetShown(on)
	switch.on = on
end

-- ##### Clock ########################################################################################################

-- The time as the player set it here or for the clock of the game, and the seconds until it changes.
local function ReadClock()
	local settings = Dock.db.profile
	local hour, minute, second
	if settings.clockSource == "local" or settings.clockSource == "game" and GetCVarBool("timeMgrUseLocalTime") then
		hour, minute, second = tonumber(date("%H")), tonumber(date("%M")), tonumber(date("%S"))
	else
		hour, minute = GetGameTime()
		second = GetServerTime() % 60 -- time zones differ by whole minutes
	end
	local text
	if settings.clockFormat == "24" or settings.clockFormat == "game" and GetCVarBool("timeMgrUseMilitaryTime") then
		text = format("%02d:%02d", hour, minute)
	else
		text = format("%d:%02d", (hour - 1) % 12 + 1, minute)
	end
	-- A little late rather than early: a timer that fires before the minute does would show the old one for another minute.
	return text, 61 - second
end

function Dock:StopClock()
	if self.timer then self.timer:Cancel() end
	self.timer = nil
end

--- Show the time now, and again when the next minute starts.
function Dock:UpdateClock()
	self:StopClock()
	local text, wait = ReadClock()
	Fit(self.clock.time, text, self:IsArrow() and self.ARROW_FONT or CLOCK_FONT, CLOCK_WIDTH - 2 * PADDING)
	self.timer = C_Timer.NewTimer(wait, function()
		self.timer = nil
		if self.enabled then self:UpdateClock() end
	end)
end

local function CreateClock()
	local clock = CreateCell(function()
		GameTooltip:SetText(L["Clock"], 1, 1, 1)
		GameTooltip:AddLine(L["Click to hide everything the switches show, or to bring it back."], nil, nil, nil, true)
	end)
	clock.tint = clock:CreateTexture(nil, "BACKGROUND", nil, -1)
	clock.tint:SetAllPoints(clock)
	clock.time = CreateText(clock)
	clock.time:SetPoint("CENTER", clock, "CENTER", 0, 0)
	clock:SetScript("OnClick", function() Dock:ToggleAll() end)
	return clock
end

-- ####################################################################################################################
-- ##### Dragging #####################################################################################################
-- ####################################################################################################################

-- x and y that keep the whole bar on the screen, with the progress bars below it: of its top middle, from the one of the screen.
local function Clamp(x, y)
	local frame = Dock.frame
	local scale = frame:GetScale()
	local width, height = frame:GetWidth() * scale, frame:GetHeight() * scale
	local side = max(0, (UIParent:GetWidth() - width) / 2)
	local lowest = min(0, height + Dock:GetProgressDepth() * scale - UIParent:GetHeight())
	return max(-side, min(side, x)), max(lowest, min(0, y))
end

local function GetPlace()
	local settings = Dock.db.profile
	if Dock:IsArrow() then return 0, -Dock.ARROW_TOP * Dock.frame:GetScale() end
	return Clamp(settings.x, settings.y)
end

local function Move(x, y)
	local settings = Dock.db.profile
	x, y = Clamp(x, y)
	x, y = floor(x + 0.5), floor(y + 0.5)
	if x == settings.x and y == settings.y then return end
	settings.x, settings.y = x, y
	Dock:Place()
end

--- Show the overlay while the bar can be moved: unlocked, and not in combat.
function Dock:UpdateOverlay(event)
	local unlocked = self.db.profile.unlocked and not self:IsArrow() -- that one belongs to the edge of the screen
	if unlocked and not self.overlay then self.overlay = LUIm:CreateMover(self.frame, GetPlace, Move) end
	if self.overlay then
		self:PlaceOverlay()
		self.overlay:Update(unlocked, event)
	end
end

function Dock:OnFight(event)
	self:SetArranging(false)
	self:UpdateOverlay(event)
end

--- The place of the dock on the screen, from its top middle to the one of the screen.
---@return number x, number y
function Dock:GetPlace() return GetPlace() end

-- ####################################################################################################################
-- ##### Arrangement ##################################################################################################
-- ####################################################################################################################

--- A scale at which something is not larger than the screen: the one that is wanted, or a smaller one.
---@param wanted number
---@param width number @ in units of its own
---@param height number
---@return number
function Dock.FitScale(wanted, width, height)
	return min(wanted, UIParent:GetWidth() / max(1, width), UIParent:GetHeight() / max(1, height))
end

--- The scale of the dock: the one of the settings, or a smaller one where it would not fit on the screen.
---@param settings table
---@return number
function Dock.GetFittingScale(settings)
	local width, height = Dock.frame:GetSize()
	return Dock.FitScale(settings.scale, width + (settings.shape == "arrow" and Dock.ARROW_ENDS or 0), height)
end

local function PlaceFrame(frame, scale, x, y)
	frame:SetScale(scale)
	frame:ClearAllPoints()
	frame:SetPoint("TOP", UIParent, "TOP", x / scale, y / scale)
end

--- Put the bar where the settings say, but never off the screen. What is saved stays. In combat only while there is no menu.
function Dock:Place()
	local scale = self.GetFittingScale(self.db.profile)
	self.frame:SetScale(scale)
	local x, y = GetPlace()
	PlaceFrame(self.frame, scale, x, y)
	if self.holder then PlaceFrame(self.holder, scale, x, y) end
	self:PlaceBars()
end

-- Cells for what there is, in the order of `list`; those of what is gone are hidden and kept.
local function Collect(cells, list, create)
	local shown, wanted = {}, {}
	for _, item in ipairs(list) do
		local cell = cells[item.id] or create(item)
		cells[item.id], wanted[item.id] = cell, true
		shown[#shown + 1] = cell
		cell:Show()
	end
	for id, cell in pairs(cells) do
		if not wanted[id] then cell:Hide() end
	end
	return shown
end

-- Everything that can be seen. Both sides are equally wide, so that the clock is in the middle. The entries have the width they need, at the
-- right end; the switches share the rest. While the menu is not on the dock, the switches take its side, so that no half of the bar is empty.
local function ArrangeBar(self)
	local available, settings = {}, self.db.profile
	local before = self.shape
	self.shape = settings.shape
	local arrow = self:IsArrow()
	for _, feature in ipairs(self.features) do
		if settings.switchesOff[feature.id] then
			if feature.restore then LUIm.Call(feature.restore) end -- nothing else could show it
		elseif feature.available() then
			available[#available + 1] = feature
		end
	end
	local Menu = LUIm:GetModule("Menu")
	self.menu = Collect(self.menuCells, Menu:IsOnDock() and Menu:GetButtons() or {}, CreateMenuCell)
	self.shown = Collect(self.switches, available, CreateSwitch)
	local entries = self:CollectEntries()

	-- The switches on each side of the clock.
	local onLeft = 0
	if #self.menu == 0 then onLeft = entries > 0 and #self.shown or math.ceil(#self.shown / 2) end
	local onRight = #self.shown - onLeft
	local switchWidth = settings.switchNames and SWITCH_WIDTH or BARE_WIDTH
	local side = max(#self.menu * MENU_WIDTH, onLeft * switchWidth, onRight * switchWidth + entries)
	if arrow then side = max(side, self.ARROW_SIDE) end
	local middle = arrow and self.ARROW_MIDDLE or CLOCK_WIDTH
	local rightSwitches = onRight > 0 and side - entries or 0
	self.frame:SetSize(2 * side + middle, HEIGHT)
	self:Place()
	ArrangeSurface(self.frame)
	ShowSurface(self.frame, not arrow)
	local left, right = {}, {}
	for i, switch in ipairs(self.shown) do
		local half = i <= onLeft and left or right
		half[#half + 1] = switch
	end
	Spread(self.menu, 0, side)
	Spread(left, 0, side)
	Spread({self.clock}, side, middle)
	self.clock.tint:SetShown(not arrow)
	self:ArrangeArrow()
	Spread(right, side + middle, rightSwitches)
	for i, switch in ipairs(self.shown) do ArrangeSwitch(switch, i == 1 or i == onLeft + 1) end
	self:ArrangeDockEntries(side + middle + rightSwitches, side - rightSwitches, onRight > 0)
	if before ~= self.shape then self:UpdateClock() end
	self:FollowShape() -- the progress bars
	self:ArrangeBars()
	self.arranged = true
	LUIm.callbacks:Fire("DockChanged")
end

-- The protected buttons above the icons.
local function ArrangeMenu(self)
	local holder, menuButtons = self.holder, self.menuButtons
	holder:SetSize(self.frame:GetWidth(), HEIGHT)
	for _, button in pairs(menuButtons) do button:Hide() end
	for _, cell in ipairs(self.menu) do
		if cell.entry.native then
			local button = menuButtons[cell.entry.id] or self.CreateNativeButton(holder, cell, cell.entry.native)
			menuButtons[cell.entry.id] = button
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", holder, "TOPLEFT", cell.x, 0)
			button:SetSize(cell:GetWidth(), HEIGHT)
			button:Show()
		end
	end
	holder:Show()
end

-- Runs outside of combat only, where the module may be off again by now.
local function Arrange()
	local self = Dock
	self.waiting = nil
	if not self.enabled then
		if self.holder then self.holder:Hide() end
		self:HideBars()
		return
	end
	if not self.holder then
		self.holder = CreateFrame("Frame", "LUImDockMenu", UIParent)
		self.holder:SetFrameLevel(self.frame:GetFrameLevel() + 20) -- above the cells
	end
	ArrangeBar(self)
	ArrangeMenu(self)
	self:Paint()
	self:UpdateNotices()
end

--- Arrange everything anew, now or at the end of a fight.
local function ArrangeOutOfCombat(self)
	if self.waiting then return end
	self.waiting = true
	LUIm:RunOutOfCombat(Arrange)
end
Dock.ArrangeOutOfCombat = ArrangeOutOfCombat

--- Bring everything up to date. In combat the bar keeps its form until the end of it, because the buttons of the menu could not
--- follow. Only after a login or a reload in combat it is drawn at once; then its menu cannot be clicked before the end.
function Dock:Update()
	if not self.arranged and InCombatLockdown() then ArrangeBar(self) end
	ArrangeOutOfCombat(self)
	self:UpdateOverlay()
	self:UpdateClock()
	self:Paint()
	self:UpdateProgress()
end

--- Colors and states; nothing moves and nothing here is protected.
function Dock:Paint()
	local r, g, b = LUIm:GetAccent()
	self.clock.tint:SetColorTexture(r, g, b, 0.16)
	self.clock.time:SetTextColor(1, 1, 1)
	self:PaintMenu()
	for _, bar in ipairs(self.bars) do PaintSurface(bar) end
	for _, switch in ipairs(self.shown) do PaintSwitch(switch) end
	self:PaintEntries()
	self:PaintArrow()
end

-- ####################################################################################################################
-- ##### Switching ####################################################################################################
-- ####################################################################################################################

function Dock:Toggle(feature)
	if not self.enabled or not feature.available() then return end
	feature.set(not feature.isOn())
	self:Paint()
end

--- Hide everything that is on, or show everything if nothing is.
function Dock:ToggleAll()
	if not self.enabled then return end
	local anyOn = false
	for _, switch in ipairs(self.shown) do
		if switch.feature.isOn() then anyOn = true end
	end
	for _, switch in ipairs(self.shown) do
		if switch.feature.isOn() == anyOn then LUIm.Call(switch.feature.set, not anyOn) end
	end
	self:Paint()
end

-- ####################################################################################################################
-- ##### Module #######################################################################################################
-- ####################################################################################################################

local function CreateDock(self)
	self.frame = CreateFrame("Frame", "LUImDock", UIParent)
	self.switches, self.shown = {}, {} -- the switches by id, and those that are there
	self.menuCells, self.menu = {}, {} -- the same for the icons of the menu
	self.menuButtons = {} -- the protected ones, by id
	self.entryCells, self.bars = {}, {self.frame} -- the entries by id, and the frames they are on; the dock is the first one
	CreateSurface(self.frame)
	self.clock = CreateClock()
end

function Dock:OnCVarUpdate(_, name)
	if name == "timeMgrUseLocalTime" or name == "timeMgrUseMilitaryTime" then
		self:UpdateClock()
	elseif name == "damageMeterEnabled" then
		self:Paint()
	end
end

function Dock:OnColorsChanged()
	self:Paint()
	self:UpdateOverlay()
	self:UpdateArranging()
	self:RefreshProgress()
end

function Dock:OnEnable()
	if not self.frame then CreateDock(self) end
	-- The game shows and hides buttons of its menu with the level and with its shop.
	for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_CHANGED", "STORE_STATUS_CHANGED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED"}) do
		self:RegisterEvent(event, "Update")
	end
	self:RegisterEvent("PLAYER_REGEN_DISABLED", "OnFight")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", "UpdateOverlay")
	self:RegisterEvent("CVAR_UPDATE", "OnCVarUpdate")
	self:WatchPeople()
	LUIm.RegisterCallback(self, "ColorsChanged", "OnColorsChanged")
	LUIm.RegisterCallback(self, "ModulesChanged", "Update")
	LUIm.RegisterCallback(self, "MinimapChanged", "OnMinimapChanged")
	self.frame:Show()
	if self.arranged then self:SetBarsShown(true) end -- in combat they have their old form until the end
	self:Update()
end

function Dock:OnDisable()
	self:SetArranging(false)
	self:StopClock()
	-- What the dock hid comes back, because nothing else could show it.
	for _, feature in ipairs(self.features) do
		if feature.restore then LUIm.Call(feature.restore) end
	end
	self.frame:Hide()
	self:SetBarsShown(false)
	ArrangeOutOfCombat(self)
	self:UpdateNotices()
	self:UpdateProgress()
	LUIm.callbacks:Fire("DockChanged")
end

function Dock:OnProfileChanged()
	self:SetArranging(false)
	self:Update()
end

-- ####################################################################################################################
-- ##### Settings #####################################################################################################
-- ####################################################################################################################

--- Makes rows for settings of the dock, see core/rows.lua.
---@param update function? @ shows a change; without it everything is brought up to date
---@param find function? @ (profile) returns the table with the settings
---@return LUImRows
function Dock:CreateRows(update, find)
	return LUIm.CreateRows({module = self, find = find, update = update or function()
		if self.enabled then self:Update() end
	end})
end

local function CreateSwitchItems()
	local items = {}
	for _, feature in ipairs(Dock.features) do
		if feature.available() then items[#items + 1] = {value = feature.id, text = feature.title} end
	end
	return items
end

function Dock:CreateSections()
	local rows = self:CreateRows()
	local function HasNoSwitches()
		for _, feature in ipairs(self.features) do
			if not self.db.profile.switchesOff[feature.id] and feature.available() then return false end
		end
		return true
	end
	local function IsBar() return self.db.profile.shape ~= "arrow" end
	return {
		LUIm.CreateSection(L["Look"], {
			rows.Dropdown(L["Shape"], "shape", self.SHAPES, {
				desc = L["The arrow hangs from a strip along the top of the screen. Its head has the place of the clock and does the same on a click; the time is at the right end of the strip."],
			}),
			rows.Toggle(L["Lines in the lower corners"], "corners", {desc = L["Bands in both lower corners of the screen, which belong to the arrow."], disabled = IsBar}),
			rows.Scale("scale"), rows.Background("opacity", {desc = L["For the dock and for the other bars that have one."]}),
		}),
		LUIm.CreateSection(L["Clock and switches"], {
			rows.Dropdown(L["Format of the time"], "clockFormat", {{value = "game", text = L["As in the game"]}, {value = "24", text = L["24 hours"]}, {value = "12", text = L["12 hours"]}}),
			rows.Dropdown(L["Which time"], "clockSource",
				{{value = "game", text = L["As in the game"]}, {value = "local", text = L["Of the computer"]}, {value = "realm", text = L["Of the realm"]}}),
			rows.Dropdown(L["Switches"], "switchesOff", CreateSwitchItems, {
				desc = L["A chat or groups that a switch has hidden come back when it is taken off."], multi = true,
				get = function(id) return not self.db.profile.switchesOff[id] end,
				set = function(id, checked)
					self.db.profile.switchesOff[id] = not checked or nil
					if self.enabled then self:Update() end
				end,
			}),
			rows.Toggle(L["Names of the switches"], "switchNames", {desc = L["Without them the dock gets narrower. The tooltip says what a switch does."], disabled = HasNoSwitches}),
			self:CreateThreatRow(rows),
		}),
		self:CreateProgressSection(rows),
		rows.CreatePositionSection({unlock = "unlocked", isOff = function() return not IsBar() end,
			note = function() return not IsBar() and L["the arrow is always at the top"] or nil end,
			desc = L["Unlocked, the bar can be dragged anywhere with the mouse, outside of combat. Its buttons do not react then."]}),
	}
end
