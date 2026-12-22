--- The dock: one slim bar with the menu of the game, a clock in the exact middle, and switches that show and hide parts of the
--- interface. What the switches do is in features.lua, the menu in menu.lua.
---
--- The bar and all that is drawn on it are ordinary frames, so colors, the clock and the switches work in combat. Only the buttons
--- that open windows of the game are protected. They are invisible, lie above their icons and belong to a frame of their own, which
--- is neither parent nor anchor of the bar: either would protect the bar too.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Pixel = LUIm.UI.Pixel

local CreateFrame, floor, format, ipairs, max, min, pcall, tonumber = CreateFrame, math.floor, string.format, ipairs, math.max, math.min, pcall, tonumber
local GetCursorPosition, InCombatLockdown = GetCursorPosition, InCombatLockdown

local MEDIA = "Interface\\AddOns\\" .. LUIm.name .. "\\media\\icons\\"

local HEIGHT = 26
local MENU_WIDTH, MENU_ICON = 24, 14 -- at least; both sides are as wide as the wider one
local SWITCH_WIDTH, SWITCH_ICON, SWITCH_FONT = 72, 13, 11
local CLOCK_WIDTH, CLOCK_FONT = 66, 16
local SPACE = 5 -- between the icon and the label of a switch
local PADDING = 4 -- at both ends of what is written on a cell
local SMALLEST = 8 -- font size a long text is shrunk to, at most
local STATE = 2 -- height of the line that shows whether something is on

local WHITE = {1, 1, 1}
local MENU_COLOR = {0.68, 0.725, 0.765}
local MENU_OFF = {0.36, 0.39, 0.42}
local SWITCH_OFF = {0.576, 0.627, 0.675}

---@class LUImDock : LUImModule
local Dock = LUIm:NewModule("Dock", {
	title = L["Dock"], desc = L["A slim bar with the menu of the game, a clock, and switches for the chat, the damage meter and the group frames."],
	defaults = {profile = {scale = 1, x = 0, y = -6, unlocked = false, hideGameMenu = true,
		progressStyle = "below", hideGameBars = true}},
	options = function(self) return self:CreateSections() end,
})

--- The switches in their order; filled by features.lua.
--- {id, title, desc, icon, available(), isOn(), set(on), restore()?}
Dock.features = {}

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

-- A font file that is missing is an error in some clients and a `false` in others.
local function SetFont(text, size, flags)
	flags = flags or ""
	local ok, loaded = pcall(text.SetFont, text, LUIm:GetMedia("font", "LUIm Noto Sans"), size, flags)
	if not ok or loaded == false then text:SetFont(_G.STANDARD_TEXT_FONT, size, flags) end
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

local function CreateIcon(cell, name, size)
	local icon = cell:CreateTexture(nil, "OVERLAY")
	icon:SetTexture(MEDIA .. name)
	icon:SetSize(size, size)
	return icon
end

-- The surface of the bar: fill, shadow, a black line around it and a hairline of light at the top.
local function CreateSurface(bar)
	local backdrop = LUIm:CreateBackdrop(bar, {padding = 5, edge = 5, inset = 5})
	backdrop:SetFillColor(0.051, 0.067, 0.086, 0.92)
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

-- For progress.lua, which draws its bars the same way.
Dock.SetFont, Dock.CreateSurface, Dock.ArrangeSurface = SetFont, CreateSurface, ArrangeSurface

-- ####################################################################################################################
-- ##### Cells ########################################################################################################
-- ####################################################################################################################

-- Light the cell and show what its `tooltip` writes, on the side where there is room.
local function Enter(cell)
	if not Dock.enabled then return end -- a button of the menu may outlive the bar until the end of a fight
	cell.hover:Show()
	if cell.entry then Dock:PaintMenu() end
	local scale = Dock.frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local upperHalf = (Dock.frame:GetBottom() or 0) * scale > UIParent:GetHeight() / 2
	GameTooltip:SetOwner(cell, upperHalf and "ANCHOR_BOTTOM" or "ANCHOR_TOP")
	cell:tooltip()
	GameTooltip:Show()
end

local function Leave(cell)
	cell.hover:Hide()
	if cell.entry then Dock:PaintMenu() end
	if GameTooltip:IsOwned(cell) then GameTooltip:Hide() end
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

-- Spread cells evenly over a stretch of the bar, on whole units.
local function Spread(cells, start, length)
	for i, cell in ipairs(cells) do
		local from, to = floor(length * (i - 1) / #cells + 0.5), floor(length * i / #cells + 0.5)
		cell:ClearAllPoints()
		cell:SetPoint("TOPLEFT", Dock.frame, "TOPLEFT", start + from, 0)
		cell:SetSize(to - from, HEIGHT)
		cell.x = start + from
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
	return cell
end

-- The protected button above an icon of the menu. It clicks the button of the game, which then opens its window by itself. Only
-- outside of combat.
local function CreateMenuButton(cell)
	local button = CreateFrame("Button", nil, Dock.holder, "SecureActionButtonTemplate")
	button:RegisterForClicks("AnyUp")
	button:SetAttribute("useOnKeyDown", false) -- otherwise a setting of the game makes it wait for the press, which it never gets
	button:SetAttribute("type", "click")
	button:SetAttribute("clickbutton", cell.entry.native)
	button:SetScript("OnEnter", function() Enter(cell) end)
	button:SetScript("OnLeave", function() Leave(cell) end)
	return button
end

--- What cannot be used right now is darker, as in the menu of the game.
function Dock:PaintMenu()
	for _, cell in ipairs(self.menu) do
		local usable = not cell.entry.native or cell.entry.native:IsEnabled()
		local color = not usable and MENU_OFF or cell.hover:IsShown() and WHITE or MENU_COLOR
		cell.icon:SetVertexColor(color[1], color[2], color[3])
	end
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
	local width = switch:GetWidth()
	local text = Fit(switch.label, switch.feature.title, SWITCH_FONT, width - SWITCH_ICON - SPACE - 2 * PADDING)
	local left = floor((width - SWITCH_ICON - SPACE - text) / 2)
	switch.icon:ClearAllPoints()
	switch.icon:SetPoint("LEFT", switch, "LEFT", left, 0)
	switch.label:ClearAllPoints()
	switch.label:SetPoint("LEFT", switch, "LEFT", left + SWITCH_ICON + SPACE, 0)

	local unit = Pixel:Length(switch, 1)
	switch.separator:ClearAllPoints()
	switch.separator:SetPoint("LEFT", switch, "LEFT", 0, 0)
	switch.separator:SetSize(unit, 14)
	switch.separator:SetShown(not first)
	switch.state:ClearAllPoints()
	switch.state:SetPoint("BOTTOMLEFT", switch, "BOTTOMLEFT", unit, 0)
	switch.state:SetPoint("TOPRIGHT", switch, "BOTTOMRIGHT", 0, Pixel:Length(switch, STATE))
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
		switch.line:SetColorTexture(1, 1, 1, 0.1)
	end
	switch.glow:SetShown(on)
	switch.on = on
end

-- ##### Clock ########################################################################################################

-- The time as the player set it for the clock of the game, and the seconds until it changes.
local function ReadClock()
	local hour, minute, second
	if GetCVarBool("timeMgrUseLocalTime") then
		hour, minute, second = tonumber(date("%H")), tonumber(date("%M")), tonumber(date("%S"))
	else
		hour, minute = GetGameTime()
		second = GetServerTime() % 60 -- time zones differ by whole minutes
	end
	local text
	if GetCVarBool("timeMgrUseMilitaryTime") then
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
	Fit(self.clock.time, text, CLOCK_FONT, CLOCK_WIDTH - 2 * PADDING)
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

local function GetCursor()
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	return x / scale, y / scale
end

-- x and y that keep the whole bar on the screen, with the progress bars below it: of its top middle, from the one of the screen.
local function Clamp(x, y)
	local frame = Dock.frame
	local scale = frame:GetScale()
	local width, height = frame:GetWidth() * scale, frame:GetHeight() * scale
	local side = max(0, (UIParent:GetWidth() - width) / 2)
	local lowest = min(0, height + Dock:GetProgressDepth() * scale - UIParent:GetHeight())
	return max(-side, min(side, x)), max(lowest, min(0, y))
end

local function OnUpdate(overlay)
	if InCombatLockdown() then return overlay:Hide() end
	local x, y = GetCursor()
	local settings = Dock.db.profile
	local newX, newY = Clamp(overlay.startX + x - overlay.cursorX, overlay.startY + y - overlay.cursorY)
	newX, newY = floor(newX + 0.5), floor(newY + 0.5)
	if newX == settings.x and newY == settings.y then return end
	settings.x, settings.y = newX, newY
	Dock:Place()
end

local function OnDragStart(overlay)
	if InCombatLockdown() then return end
	local settings = Dock.db.profile
	overlay.startX, overlay.startY = Clamp(settings.x, settings.y)
	overlay.cursorX, overlay.cursorY = GetCursor()
	overlay:SetScript("OnUpdate", OnUpdate)
end

local function OnDragStop(overlay)
	if not overlay:GetScript("OnUpdate") then return end
	overlay:SetScript("OnUpdate", nil)
	LUIm.callbacks:Fire("OptionsChanged")
end

-- Covers the whole bar, so that nothing on it can be clicked by accident while it is dragged.
local function CreateOverlay()
	local overlay = CreateFrame("Button", nil, Dock.frame)
	overlay:SetAllPoints(Dock.frame)
	overlay:SetFrameStrata("HIGH") -- the buttons of the menu do not belong to the bar
	overlay.fill = overlay:CreateTexture(nil, "BACKGROUND")
	overlay.fill:SetAllPoints(overlay)
	overlay.text = CreateText(overlay)
	overlay.text:SetPoint("CENTER", overlay, "CENTER", 0, 0)
	overlay.text:SetTextColor(1, 1, 1)
	SetFont(overlay.text, 12)
	overlay.text:SetText(L["Drag to move"])
	overlay:RegisterForDrag("LeftButton")
	overlay:SetScript("OnDragStart", OnDragStart)
	overlay:SetScript("OnDragStop", OnDragStop)
	overlay:SetScript("OnHide", OnDragStop)
	overlay:Hide()
	return overlay
end

--- Show the overlay while the bar can be moved: unlocked, and not in combat.
function Dock:UpdateOverlay(event)
	-- The event comes shortly before the lockdown.
	local fighting = event == "PLAYER_REGEN_DISABLED" or InCombatLockdown()
	if self.db.profile.unlocked and not fighting then
		self.overlay = self.overlay or CreateOverlay()
		local r, g, b = LUIm:GetAccent()
		self.overlay.fill:SetColorTexture(r * 0.55, g * 0.55, b * 0.55, 1) -- dark enough for white letters
		self.overlay:Show()
	elseif self.overlay then
		self.overlay:Hide()
	end
end

-- ####################################################################################################################
-- ##### Arrangement ##################################################################################################
-- ####################################################################################################################

local function PlaceFrame(frame, scale, x, y)
	frame:SetScale(scale)
	frame:ClearAllPoints()
	frame:SetPoint("TOP", UIParent, "TOP", x / scale, y / scale)
end

--- Put the bar where the settings say, but never off the screen. What is saved stays. In combat only while there is no menu.
function Dock:Place()
	local settings = self.db.profile
	self.frame:SetScale(settings.scale)
	local x, y = Clamp(settings.x, settings.y)
	PlaceFrame(self.frame, settings.scale, x, y)
	if self.holder then PlaceFrame(self.holder, settings.scale, x, y) end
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

-- Everything that can be seen. Both sides are equally wide, so that the clock is in the middle.
local function ArrangeBar(self)
	local available = {}
	for _, feature in ipairs(self.features) do
		if feature.available() then available[#available + 1] = feature end
	end
	self.menu = Collect(self.menuCells, self:GetMenu(), CreateMenuCell)
	self.shown = Collect(self.switches, available, CreateSwitch)

	local side = max(#self.menu * MENU_WIDTH, #self.shown * SWITCH_WIDTH)
	self.frame:SetSize(2 * side + CLOCK_WIDTH, HEIGHT)
	self:Place()
	ArrangeSurface(self.frame)
	Spread(self.menu, 0, side)
	Spread({self.clock}, side, CLOCK_WIDTH)
	Spread(self.shown, side + CLOCK_WIDTH, side)
	for i, switch in ipairs(self.shown) do ArrangeSwitch(switch, i == 1) end
	self.arranged = true
end

-- The protected buttons above the icons.
local function ArrangeMenu(self)
	local holder, menuButtons = self.holder, self.menuButtons
	holder:SetSize(self.frame:GetWidth(), HEIGHT)
	for _, button in pairs(menuButtons) do button:Hide() end
	for _, cell in ipairs(self.menu) do
		if cell.entry.native then
			local button = menuButtons[cell.entry.id] or CreateMenuButton(cell)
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
		return
	end
	if not self.holder then
		self.holder = CreateFrame("Frame", "LUImDockMenu", UIParent)
		self.holder:SetFrameLevel(self.frame:GetFrameLevel() + 20) -- above the cells
	end
	ArrangeBar(self)
	ArrangeMenu(self)
	self:Paint()
end

local function ArrangeOutOfCombat(self)
	if self.waiting then return end
	self.waiting = true
	LUIm:RunOutOfCombat(Arrange)
end

--- Bring everything up to date. In combat the bar keeps its form until the end of it, because the buttons of the menu could not
--- follow. Only after a login or a reload in combat it is drawn at once; then its menu cannot be clicked before the end.
function Dock:Update()
	if not self.arranged and InCombatLockdown() then ArrangeBar(self) end
	ArrangeOutOfCombat(self)
	self:UpdateOverlay()
	self:UpdateClock()
	self:Paint()
	self:UpdateGameMenu()
	self:UpdateProgress()
end

--- Colors and states; nothing moves and nothing here is protected.
function Dock:Paint()
	local r, g, b = LUIm:GetAccent()
	self.clock.tint:SetColorTexture(r, g, b, 0.16)
	self.clock.time:SetTextColor(1, 1, 1)
	self:PaintMenu()
	for _, switch in ipairs(self.shown) do PaintSwitch(switch) end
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
	self:RefreshProgress()
end

function Dock:OnEnable()
	if not self.frame then CreateDock(self) end
	-- The game shows and hides buttons of its menu with the level and with its shop.
	for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_CHANGED", "STORE_STATUS_CHANGED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED"}) do
		self:RegisterEvent(event, "Update")
	end
	self:RegisterEvent("PLAYER_REGEN_DISABLED", "UpdateOverlay")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", "UpdateOverlay")
	self:RegisterEvent("CVAR_UPDATE", "OnCVarUpdate")
	LUIm.RegisterCallback(self, "ColorsChanged", "OnColorsChanged")
	LUIm.RegisterCallback(self, "ModulesChanged", "Update")
	self.frame:Show()
	self:Update()
end

function Dock:OnDisable()
	self:StopClock()
	-- What the dock hid comes back, because nothing else could show it.
	for _, feature in ipairs(self.features) do
		if feature.restore then LUIm.Call(feature.restore) end
	end
	self.frame:Hide()
	ArrangeOutOfCombat(self)
	self:UpdateGameMenu()
	self:UpdateProgress()
end

function Dock:OnProfileChanged()
	self:Update()
end

-- ####################################################################################################################
-- ##### Settings #####################################################################################################
-- ####################################################################################################################

function Dock:CreateSections()
	local function Get(key) return function() return self.db.profile[key] end end
	local function Set(key)
		return function(value)
			self.db.profile[key] = value
			if self.enabled then self:Update() end
		end
	end
	return {
		{title = L["Look"], rows = {
			{kind = "slider", name = L["Scale"], min = 0.5, max = 2, step = 0.05, percent = true, get = Get("scale"), set = Set("scale")},
			{kind = "toggle", name = L["Hide the game's menu"], desc = L["The dock has the same buttons. Only the game's menu itself is left out: press Escape for it."],
				get = Get("hideGameMenu"), set = Set("hideGameMenu")},
		}},
		{title = L["Position"], rows = {
			{kind = "toggle", name = L["Lock position"], desc = L["Unlocked, the bar can be dragged anywhere with the mouse, outside of combat. Its buttons do not react then."],
				get = function() return not self.db.profile.unlocked end,
				set = function(value) return Set("unlocked")(not value) end},
			{kind = "slider", name = L["Horizontal"], min = -1500, max = 1500, step = 1, get = Get("x"), set = Set("x")},
			{kind = "slider", name = L["Vertical"], min = -1500, max = 0, step = 1, get = Get("y"), set = Set("y")},
			{kind = "buttons", buttons = {{text = L["Reset Position"], onClick = function()
				local defaults = self.info.defaults.profile
				self.db.profile.x, self.db.profile.y = defaults.x, defaults.y
				if self.enabled then self:Update() end
				LUIm.callbacks:Fire("OptionsChanged")
			end}}},
		}},
		self:CreateProgressSection(),
	}
end
