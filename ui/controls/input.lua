--- Text fields: a single line, optionally for numbers, and a multi-line area that scrolls.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Pixel = UI.Pixel

local format, max, min, tonumber, tostring, type = string.format, math.max, math.min, tonumber, tostring, type

--- Read a number a player typed: spaces and units around it are ignored. A comma is a decimal point, as in many languages, and
--- never separates thousands: "1,5" is one and a half, "1,000" is one.
---@param text string
---@return number?
function UI:ParseNumber(text)
	return tonumber(text:gsub(",", "."):match("%-?%d*%.?%d+"))
end

--- A number without float noise and without trailing zeros.
---@param value number
---@return string
function UI:FormatNumber(value)
	local text = format("%.4f", value):gsub("0+$", ""):gsub("%.$", "")
	return text == "-0" and "0" or text
end

-- What both kinds share: the box's fill and edge follow the pointer and the focus.
local function PaintBox(control)
	local theme = UI:Token("Controls", "Input")
	local focused, hovered = control.focused, control.hovered and control.enabled
	UI:Paint(control.fill, focused and theme.FocusFill or theme.Fill)
	UI:PaintEdge(control.edge, (focused and theme.FocusEdge) or (hovered and theme.HoverEdge) or theme.Edge)
	control.frame:SetAlpha(control.enabled and 1 or UI:Token("Controls", "DisabledAlpha"))
end

local function AttachHover(control, region)
	region:HookScript("OnEnter", function()
		control.hovered = true
		PaintBox(control)
		if control.tooltip then UI:ShowTooltip(control.frame, nil, control.tooltip) end
	end)
	region:HookScript("OnLeave", function()
		control.hovered = false
		PaintBox(control)
		UI:HideTooltip(control.frame)
	end)
end

-- ####################################################################################################################
-- ##### Single Line ##################################################################################################
-- ####################################################################################################################

---@class UIInput
---@field frame Frame
---@field box EditBox
local Input = {}
Input.__index = Input

--- Enter or leaving the field commits what was typed, Escape brings the last value back.
--- With `numeric` the value is a number: onCommit gets it within min and max, and a text that is no number is refused.
---@param parent Frame
---@param options table @ {value?, help?, width?, icon?, maxLetters?, align?, numeric?, min?, max?, format = function(value), parse = function(text), onChange = function(text), onCommit = function(value), onEnter?, onEscape?, onArrow?, tooltip?}
---@return UIInput
function UI:CreateInput(parent, options)
	local frame = CreateFrame("Frame", nil, parent)
	frame:EnableMouse(true)
	local box = CreateFrame("EditBox", nil, frame)
	box:SetAutoFocus(false)
	box:SetTextInsets(0, 0, 0, 0)
	box:SetMultiLine(false)
	if options.maxLetters then box:SetMaxLetters(options.maxLetters) end

	local input = setmetatable({
		frame = frame, box = box, options = options, enabled = true, width = options.width, tooltip = options.tooltip,
	}, Input)
	input.fill = frame:CreateTexture(nil, "BACKGROUND")
	input.fill:SetAllPoints(frame)
	input.edge = UI:CreateEdge(frame)
	if options.icon then input.icon = frame:CreateTexture(nil, "ARTWORK") end
	UI:SetFont(box, "Input", options.align)
	input.help = UI:CreateText(frame, "InputHelp")
	input.help:SetText(options.help or "")

	box:SetScript("OnEditFocusGained", function()
		input.focused = true
		UI:FocusGained(input)
		box:HighlightText()
		PaintBox(input)
	end)
	box:SetScript("OnEditFocusLost", function() input:OnFocusLost() end)
	box:SetScript("OnEnterPressed", function()
		box:ClearFocus()
		if options.onEnter then options.onEnter(input) end
	end)
	box:SetScript("OnEscapePressed", function()
		input:Revert()
		if options.onEscape then options.onEscape(input) end
	end)
	box:SetScript("OnTextChanged", function(_, byPlayer)
		input:PaintHelp()
		if byPlayer and options.onChange then options.onChange(box:GetText()) end
	end)
	if options.onArrow then
		box:SetScript("OnArrowPressed", function(_, key) options.onArrow(key) end)
	end
	-- The room around the text belongs to the field too. A field that was clicked is one the player wants.
	frame:SetScript("OnMouseDown", function()
		input:Focus()
		input.selfFocused = false
	end)
	box:SetScript("OnMouseDown", function() input.selfFocused = false end)
	frame:SetScript("OnHide", function()
		input.hovered = false
		box:ClearFocus()
		PaintBox(input)
	end)
	AttachHover(input, frame)
	AttachHover(input, box)

	input:SetValue(options.value)
	UI:Register(input)
	input:Style()
	return input
end

-- The text that shows a value.
function Input:Display(value)
	if value == nil then return "" end
	if self.options.format then return self.options.format(value) end
	if type(value) == "number" then return UI:FormatNumber(value) end
	return tostring(value)
end

function Input:Style()
	local theme = UI:Token("Controls", "Input")
	local frame, box = self.frame, self.box
	local width = Pixel:Length(frame, self.width or theme.Width)
	local height = Pixel:Length(frame, theme.Height)
	local pad = Pixel:Snap(frame, self.options.pad or theme.Pad)
	frame:SetSize(width, height)
	local left = pad
	if self.icon then
		Pixel:Size(self.icon, theme.IconSize)
		self.icon:ClearAllPoints()
		self.icon:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -Pixel:Center(frame, height, self.icon:GetHeight()))
		UI:Paint(self.icon, {Icon = self.options.icon, Color = theme.IconColor})
		left = pad + self.icon:GetWidth() + Pixel:Snap(frame, theme.IconGap)
	end
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", frame, "TOPLEFT", left, 0)
	box:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -pad, 0)
	self.help:SetWidth(max(1, width - left - pad))
	self.help:ClearAllPoints()
	-- An empty help text has no height to center by; its line has the size of the font.
	local _, lineHeight = self.help:GetFont()
	self.help:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -Pixel:Center(frame, height, Pixel:Ceil(frame, max(self.help:GetStringHeight(), lineHeight or 0))))
	self:Paint()
end

function Input:Paint()
	PaintBox(self)
	self:PaintHelp()
end

function Input:PaintHelp()
	-- While a long text is pasted this runs very often, so it does not ask for the text itself.
	self.help:SetShown(self.box:GetNumLetters() == 0)
end

---@return any @ the committed value: a number with `numeric`, else a text
function Input:GetValue()
	return self.value
end

---@return string @ what is in the field now
function Input:GetText()
	return self.box:GetText()
end

--- Show a value. What a player is typing right now stays, unless `force` is set; Escape then brings back the new value.
---@param value any
---@param force boolean?
function Input:SetValue(value, force)
	local typing = self.focused and self.box:GetText() ~= self:Display(self.value)
	if value == nil and not self.options.numeric then value = "" end
	self.value = value
	if typing and not force then return end
	self:ShowValue()
end

function Input:ShowValue()
	self.box:SetText(self:Display(self.value))
	-- A text longer than the field is shown from its start.
	if not self.focused then self.box:SetCursorPosition(0) end
	self:PaintHelp()
end

function Input:Commit()
	local text = self.box:GetText()
	if text == self:Display(self.value) then return end
	local value = text
	if self.options.numeric then
		value = self.options.parse and self.options.parse(text) or not self.options.parse and UI:ParseNumber(text) or nil
		if not value then return self:ShowValue() end
		if self.options.min then value = max(self.options.min, value) end
		if self.options.max then value = min(self.options.max, value) end
	end
	local changed = value ~= self.value
	self.value = value
	self:ShowValue()
	if changed and self.options.onCommit then self.options.onCommit(value) end
end

--- Forget what was typed and leave the field.
function Input:Revert()
	self:ShowValue()
	self.box:ClearFocus()
end

function Input:OnFocusLost()
	self.focused, self.selfFocused = false, false
	UI:FocusLost(self)
	self.box:HighlightText(0, 0)
	PaintBox(self)
	self:Commit()
end

---@param byItself boolean? @ the player did not ask for it: the keyboard is given back when a fight begins
function Input:Focus(byItself)
	if not self.enabled or self.focused then return end
	self.box:SetFocus()
	self.selfFocused = self.focused and byItself == true
end

function Input:ClearFocus()
	self.box:ClearFocus()
end

---@param width number
function Input:SetWidth(width)
	self.width = width
	self:Style()
end

---@param enabled boolean
function Input:SetEnabled(enabled)
	self.enabled = enabled and true or false
	if not self.enabled then self.box:ClearFocus() end
	self.box:SetEnabled(self.enabled)
	self:Paint()
end

-- ####################################################################################################################
-- ##### Multi-line Area ##############################################################################################
-- ####################################################################################################################

---@class UITextArea
---@field frame Frame
---@field box EditBox
local TextArea = {}
TextArea.__index = TextArea

--- A box for long texts. Enter starts a new line; leaving the area, also with Escape, commits. The owner gives the frame
--- its width; `height` is the frame's.
---@param parent Frame
---@param options table @ {value?, height?, width?, help?, readOnly?, selectAll? = a click selects everything, for a text to be copied, onEscape?, onChange = function(text), onCommit = function(text)}
---@return UITextArea
function UI:CreateTextArea(parent, options)
	local frame = CreateFrame("Frame", nil, parent)
	frame:EnableMouse(true)
	local scroll = UI:CreateScroll(frame)
	scroll.passWheel = true
	local box = CreateFrame("EditBox", nil, scroll.child)
	box:SetAutoFocus(false)
	box:SetTextInsets(0, 0, 0, 0)
	box:SetMultiLine(true)
	box:SetMaxLetters(0)

	local area = setmetatable({
		frame = frame, box = box, scroll = scroll, options = options, enabled = true, value = "", readOnly = options.readOnly,
		width = options.width, height = options.height,
	}, TextArea)
	area.fill = frame:CreateTexture(nil, "BACKGROUND")
	area.fill:SetAllPoints(frame)
	area.edge = UI:CreateEdge(frame)
	UI:SetFont(box, "Input")
	area.help = UI:CreateText(frame, "InputHelp")
	area.help:SetText(options.help or "")

	box:SetScript("OnEditFocusGained", function()
		area.focused = true
		UI:FocusGained(area)
		PaintBox(area)
	end)
	box:SetScript("OnEditFocusLost", function()
		area.focused = false
		UI:FocusLost(area)
		PaintBox(area)
		area:Commit()
	end)
	box:SetScript("OnEscapePressed", function()
		box:ClearFocus()
		if options.onEscape then options.onEscape() end
	end)
	-- When the button goes down the client puts the cursor there, which ends a selection.
	if options.selectAll then box:SetScript("OnMouseUp", function() area:SelectAll() end) end
	box:SetScript("OnTextChanged", function(_, byPlayer)
		if byPlayer and area.readOnly and box:GetText() ~= area.value then
			-- Still selectable and copyable, which a disabled box is not.
			box:SetText(area.value)
			return
		end
		area:Fit()
		if byPlayer and options.onChange then options.onChange(box:GetText()) end
	end)
	-- The box grows with its text; keep the line with the cursor in view.
	box:SetScript("OnCursorChanged", function(_, _, y, _, height)
		if area.focused then area:Fit() scroll:Reveal(-y, height + 2 * area.pad) end
	end)
	box:SetScript("OnSizeChanged", function() area:Fit() end)
	local function Focus() area:Focus() end
	frame:SetScript("OnMouseDown", Focus)
	scroll.frame:EnableMouse(true)
	scroll.frame:SetScript("OnMouseDown", Focus)
	frame:SetScript("OnSizeChanged", function() area:Layout() end)
	frame:HookScript("OnHide", function()
		area.hovered = false
		box:ClearFocus()
		PaintBox(area)
	end)
	AttachHover(area, frame)
	AttachHover(area, scroll.frame)
	AttachHover(area, box)

	area.pad = 0
	UI:Register(area, UI.ORDER_LAYOUT)
	area:Style()
	area:SetValue(options.value)
	return area
end

function TextArea:Style()
	local theme = UI:Token("Controls", "TextArea")
	self.frame:SetSize(Pixel:Length(self.frame, self.width or theme.Width), Pixel:Length(self.frame, self.height or theme.Height))
	self:Layout()
	PaintBox(self)
end

function TextArea:Layout()
	local frame, box = self.frame, self.box
	local pad = Pixel:Snap(frame, UI:Token("Controls", "TextArea", "Pad"))
	local line = Pixel:Unit(frame)
	self.pad = pad
	local area = self.scroll.frame
	area:ClearAllPoints()
	area:SetPoint("TOPLEFT", frame, "TOPLEFT", line, -line)
	area:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -line, line)
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", self.scroll.child, "TOPLEFT", pad, -pad)
	local bar = UI:Token("Controls", "Scroll", "Zone")
	box:SetWidth(max(1, frame:GetWidth() - pad - max(pad, Pixel:Snap(frame, bar)) - 2 * line))
	self.help:ClearAllPoints()
	self.help:SetPoint("TOPLEFT", frame, "TOPLEFT", pad + line, -pad - line)
	self:Fit()
end

function TextArea:Fit()
	self.scroll:SetContentHeight(self.box:GetHeight() + 2 * self.pad)
	self.help:SetShown(self.box:GetText() == "")
end

---@return string
function TextArea:GetValue()
	return self.value
end

---@return string @ what is in the area now
function TextArea:GetText()
	return self.box:GetText()
end

--- Show a text. What a player is typing right now stays, unless `force` is set.
---@param value string?
---@param force boolean?
function TextArea:SetValue(value, force)
	local typing = self.focused and self.box:GetText() ~= self.value
	if typing and not force then return end
	self.value = value or ""
	self.box:SetText(self.value)
	if not self.focused then
		self.box:SetCursorPosition(0)
		self.scroll:ScrollTo(0)
	end
	self:Fit()
end

function TextArea:Commit()
	local text = self.box:GetText()
	if self.readOnly or text == self.value then return end
	self.value = text
	if self.options.onCommit then self.options.onCommit(text) end
end

function TextArea:Focus()
	if self.enabled then self.box:SetFocus() end
end

--- Select everything, ready to be copied.
function TextArea:SelectAll()
	self:Focus()
	self.box:HighlightText()
end

---@param enabled boolean
function TextArea:SetEnabled(enabled)
	self.enabled = enabled and true or false
	if not self.enabled then self.box:ClearFocus() end
	self.box:SetEnabled(self.enabled)
	PaintBox(self)
end
