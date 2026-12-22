--- A color field that opens the client's color picker.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Pixel = UI.Pixel

local abs, ipairs = math.abs, ipairs

---@class UISwatch
---@field frame Button
local Swatch = {}
Swatch.__index = Swatch

-- What the picker is open for: {swatch, cancel}.
local active

local function Same(a, b)
	for i = 1, 4 do
		if abs(a[i] - b[i]) > 0.001 then return false end
	end
	return true
end

-- ####################################################################################################################
-- ##### Creation #####################################################################################################
-- ####################################################################################################################

--- onChange is called while the player moves through the picker, and with the old color when they cancel. onClose is called
--- when the player is done with the picker. `picking` is true until then.
---@param parent Frame
---@param options table @ {value = {r, g, b, a?}, hasAlpha?, onChange = function(r, g, b, a), onClose?, tooltip?}
---@return UISwatch
function UI:CreateSwatch(parent, options)
	local frame = CreateFrame("Button", nil, parent)
	local swatch = setmetatable({
		frame = frame, hasAlpha = options.hasAlpha, onChange = options.onChange, onClose = options.onClose, tooltip = options.tooltip,
		value = {1, 1, 1, 1},
	}, Swatch)
	-- A checkerboard shows through a color that is not solid.
	swatch.board = frame:CreateTexture(nil, "BACKGROUND", nil, 0)
	swatch.board:SetAllPoints(frame)
	swatch.squares = {frame:CreateTexture(nil, "BACKGROUND", nil, 1), frame:CreateTexture(nil, "BACKGROUND", nil, 1)}
	swatch.color = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
	swatch.color:SetAllPoints(frame)
	swatch.edge = UI:CreateEdge(frame)
	UI:AttachStates(swatch)
	if options.value then swatch:Store(options.value) end
	UI:Register(swatch)
	swatch:Style()
	return swatch
end

-- ####################################################################################################################
-- ##### Drawing ######################################################################################################
-- ####################################################################################################################

function Swatch:Style()
	local theme = UI:Token("Controls", "Swatch")
	local frame = self.frame
	Pixel:Size(frame, theme.Width, theme.Height)
	local halfWidth, halfHeight = Pixel:Floor(frame, frame:GetWidth() / 2), Pixel:Floor(frame, frame:GetHeight() / 2)
	for i, point in ipairs({"TOPLEFT", "BOTTOMRIGHT"}) do
		local square = self.squares[i]
		square:ClearAllPoints()
		square:SetPoint(point, frame, point, 0, 0)
		square:SetSize(halfWidth, halfHeight)
	end
	self:Paint()
end

function Swatch:Paint()
	local theme = UI:Token("Controls", "Swatch")
	local enabled = self.frame:IsEnabled()
	local seeThrough = self.hasAlpha and self.value[4] < 1
	UI:Paint(self.board, seeThrough and theme.BoardDark)
	for _, square in ipairs(self.squares) do UI:Paint(square, seeThrough and theme.BoardLight) end
	UI:Paint(self.color, self.value)
	UI:PaintEdge(self.edge, self.hovered and enabled and theme.HoverEdge or theme.Edge)
	self.frame:SetAlpha(enabled and 1 or UI:Token("Controls", "DisabledAlpha"))
end

-- ####################################################################################################################
-- ##### Value ########################################################################################################
-- ####################################################################################################################

function Swatch:Store(color)
	self.value = {color[1] or color.r or 1, color[2] or color.g or 1, color[3] or color.b or 1,
		self.hasAlpha and (color[4] or color.a) or 1}
end

---@return table @ {r, g, b, a}
function Swatch:GetValue()
	local value = self.value
	return {value[1], value[2], value[3], value[4]}
end

---@param color table @ {r, g, b, a?} as a list or with names
function Swatch:SetValue(color)
	self:Store(color)
	self:Paint()
end

function Swatch:Change(color)
	local before = self.value
	self:Store(color)
	if Same(before, self.value) then
		self.value = before
		return
	end
	self:Paint()
	if self.onChange then self.onChange(self.value[1], self.value[2], self.value[3], self.value[4]) end
end

---@param enabled boolean
function Swatch:SetEnabled(enabled)
	if not enabled then self:ClosePicker() end
	UI.SetControlEnabled(self, enabled)
end

-- ####################################################################################################################
-- ##### Color Picker #################################################################################################
-- ####################################################################################################################

-- The picker takes Escape itself and cancels, unless an addon took the keyboard from it. Then the client closes
-- it like any window in UISpecialFrames: it only hides it, and in the same go it hides the toolkit's frame, which would
-- close the window below. So a session keeps its place in the Escape stack until the next frame: an Escape that comes with the
-- hiding ends there and brings the old color back. After OK none comes, and the color stays.

-- Nothing of a session may reach the swatch any more: its row can belong to another setting.
local function Forget(session)
	session.over = true
	session.swatch.picking = false
	if session.swatch.session == session then session.swatch.session = nil end
	if active == session then active = nil end
	UI:ReleaseEscape(session)
end

local hooked = false
local function OnPickerHidden()
	-- Hiding the whole UI (Alt-Z) hides the picker only until the UI is back.
	if not active or ColorPickerFrame:IsShown() then return end
	local session = active
	active = nil
	session.swatch.picking = false
	C_Timer.After(0, function()
		if not session.over then Forget(session) end
	end)
	if session.swatch.onClose then session.swatch.onClose() end
end

--- Close the color picker if it is open for this field. The color stays.
function Swatch:ClosePicker()
	local session = self.session
	if not session then return end
	local open = active == session
	Forget(session)
	if open then ColorPickerFrame:Hide() end
end

-- Called by the button's OnClick.
function Swatch:onClick()
	local picker = ColorPickerFrame
	if not picker or not picker.SetupColorPickerAndShow then return end
	if not hooked then
		hooked = true
		picker:HookScript("OnHide", OnPickerHidden)
	end
	-- Whoever used the picker before is done with it.
	if active then active.swatch:ClosePicker() end
	picker:Hide()
	self:ClosePicker()
	local before = self:GetValue()
	local session = {swatch = self}
	active, self.session, self.picking = session, session, true
	-- The picker reports its color once while it opens and may round it, which is not a choice of the player.
	local opening = true
	local function Picked()
		if opening or active ~= session then return end
		local r, g, b = picker:GetColorRGB()
		self:Change({r, g, b, self.hasAlpha and picker:GetColorAlpha() or 1})
	end
	local function Cancel()
		if not session.over then self:Change(before) end
	end
	picker:SetupColorPickerAndShow({
		r = before[1], g = before[2], b = before[3], opacity = before[4], hasOpacity = self.hasAlpha and true or false,
		swatchFunc = Picked, opacityFunc = Picked, cancelFunc = Cancel,
	})
	opening = false
	-- The picker lies above our windows, so Escape belongs to it first.
	UI:PushEscape(session, function()
		Cancel()
		if active == session then picker:Hide() end
	end)
end
