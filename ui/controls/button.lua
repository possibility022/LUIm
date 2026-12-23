--- Push buttons with a text, and small buttons with a glyph.
-- No Blizzard button template: addons that skin those would repaint ours.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Pixel = UI.Pixel

local max = math.max

-- ####################################################################################################################
-- ##### Text Button ##################################################################################################
-- ####################################################################################################################

---@class UIButton
---@field frame Button
local Button = {}
Button.__index = Button
Button.SetEnabled = UI.SetControlEnabled

---@param parent Frame
---@param options table @ {text, style = "Plain"|"Primary"|"Danger"|"Link", width?, height?, onClick, tooltip?}
---@return UIButton
function UI:CreateButton(parent, options)
	local frame = CreateFrame("Button", nil, parent)
	local button = setmetatable({
		frame = frame, style = options.style or "Plain", width = options.width, height = options.height,
		onClick = options.onClick, tooltip = options.tooltip,
	}, Button)
	button.fill = frame:CreateTexture(nil, "BACKGROUND")
	button.fill:SetAllPoints(frame)
	button.edge = UI:CreateEdge(frame)
	button.label = UI:CreateText(frame, UI:Token("Controls", "Button", button.style).Font)
	button.label:SetText(options.text or "")
	UI:AttachStates(button)
	UI:Register(button)
	button:Style()
	return button
end

--- Size the button to its text, or to the width it was given, and draw it.
function Button:Style()
	local theme = UI:Token("Controls", "Button")
	local style = theme[self.style]
	local frame, label = self.frame, self.label
	local pad = Pixel:Snap(frame, style.Pad or theme.Pad)
	local height = Pixel:Length(frame, self.height or theme.Height)
	UI:SetFont(label, style.Font)

	label:SetWidth(0) -- the natural width, not the one of the last layout
	local textWidth = Pixel:Ceil(frame, label:GetStringWidth())
	local width
	if self.width then
		width = Pixel:Length(frame, self.width)
		local room = max(Pixel:Unit(frame), width - 2 * Pixel:Snap(frame, 6))
		if textWidth > room then textWidth = room end
	else
		width = max(Pixel:Length(frame, style.MinWidth or theme.MinWidth), textWidth + 2 * pad)
	end
	frame:SetSize(width, height)
	label:SetWidth(textWidth)
	label:ClearAllPoints()
	label:SetPoint("TOPLEFT", frame, "TOPLEFT", Pixel:Center(frame, width, textWidth),
		-Pixel:Center(frame, height, Pixel:Ceil(frame, label:GetStringHeight())))
	self:Paint()
end

--- Draw the state only; the size stays.
function Button:Paint()
	local style = UI:Token("Controls", "Button", self.style)
	local enabled = self.frame:IsEnabled()
	local hovered = self.hovered and enabled
	local fill = style.Fill
	if self.pressed and enabled then
		fill = style.Pressed
	elseif hovered then
		fill = style.Hover
	end
	UI:Paint(self.fill, fill)
	UI:PaintEdge(self.edge, hovered and style.HoverEdge or style.Edge)
	UI:SetFont(self.label, hovered and style.HoverFont or style.Font)
	self.frame:SetAlpha(enabled and 1 or UI:Token("Controls", "DisabledAlpha"))
end

function Button:SetText(text)
	self.label:SetText(text or "")
	self:Style()
end

---@return string
function Button:GetText()
	return self.label:GetText()
end

---@param width number? @ nil sizes the button to its text
function Button:SetWidth(width)
	self.width = width
	self:Style()
end

---@param style string
function Button:SetStyle(style)
	self.style = style
	self:Style()
end

-- ####################################################################################################################
-- ##### Icon Button ##################################################################################################
-- ####################################################################################################################

---@class UIIconButton
---@field frame Button
local IconButton = {}
IconButton.__index = IconButton
IconButton.SetEnabled = UI.SetControlEnabled

--- A square button with one of the toolkit's glyphs.
---@param parent Frame
---@param options table @ {icon, size, glyph, onClick, tooltip?}
---@return UIIconButton
function UI:CreateIconButton(parent, options)
	local frame = CreateFrame("Button", nil, parent)
	local button = setmetatable({
		frame = frame, icon = options.icon, size = options.size, glyphSize = options.glyph,
		onClick = options.onClick, tooltip = options.tooltip,
	}, IconButton)
	button.fill = frame:CreateTexture(nil, "BACKGROUND")
	button.fill:SetAllPoints(frame)
	button.glyph = frame:CreateTexture(nil, "ARTWORK")
	UI:AttachStates(button)
	UI:Register(button)
	button:Style()
	return button
end

function IconButton:Style()
	local frame, glyph = self.frame, self.glyph
	Pixel:Size(frame, self.size)
	Pixel:Size(glyph, self.glyphSize)
	local offset = Pixel:Center(frame, frame:GetWidth(), glyph:GetWidth())
	glyph:ClearAllPoints()
	glyph:SetPoint("TOPLEFT", frame, "TOPLEFT", offset, -offset)
	self:Paint()
end

function IconButton:SetSize(size, glyph)
	self.size, self.glyphSize = size, glyph
	self:Style()
end

function IconButton:Paint()
	local style = UI:Token("Controls", "IconButton")
	local enabled = self.frame:IsEnabled()
	local hovered = self.hovered and enabled
	UI:Paint(self.fill, enabled and ((self.pressed and style.Pressed) or (hovered and style.Hover)) or false)
	UI:Paint(self.glyph, {Icon = self.icon, Color = hovered and style.HoverColor or style.Color})
	self.frame:SetAlpha(enabled and 1 or UI:Token("Controls", "DisabledAlpha"))
end
