--- The rows of a page: a name at the left and a control at the right, bound to a description of a setting.
-- Rows are reused for other settings, so a row never keeps anything of a description: it asks row.spec when it needs it.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Pixel, Tween = UI.Pixel, UI.Tween

local error, format, ipairs, max, min, pcall, select, tostring, type =
	error, string.format, ipairs, math.max, math.min, pcall, select, tostring, type

---@class UIRows
local Rows = {}
UI.Rows = Rows

---@class UIRow
---@field frame Frame
---@field spec table? @ what it shows now
---@field page UIPage
local Row = {}
Row.__index = Row

local Kinds = {}

-- The kind that stands in for a setting with an error in it.
Rows.BROKEN = "broken"
-- Not a row: the next one starts a new line.
Rows.BREAK = "break"

local function Pack(ok, ...)
	if not ok then
		geterrorhandler()((...))
		return
	end
	return ...
end

--- Call a function of a description for something the player did. An error in it is reported and stops nothing else.
--- What a row needs to show itself is asked with Row:Ask instead.
function Rows.Call(func, ...)
	return Pack(pcall(func, ...))
end
local Call = Rows.Call

--- A field of a description that may be a function.
function Rows.Resolve(value, ...)
	if type(value) == "function" then return Call(value, ...) end
	return value
end
local Resolve = Rows.Resolve

--- The same without a report, for those who only look at a setting that others show.
function Rows.Peek(value, ...)
	if type(value) ~= "function" then return value end
	local ok, result = pcall(value, ...)
	return ok and result or nil
end

--- Whether a row takes the whole width by itself.
function Rows.IsWide(spec)
	if spec.wide ~= nil then return spec.wide end
	local kind = spec.kind
	return kind == "text" or kind == "textarea" or ((kind == "buttons" or kind == "custom") and spec.name == nil)
end

-- ####################################################################################################################
-- ##### Creation #####################################################################################################
-- ####################################################################################################################

---@return boolean
function Rows.Exists(kind)
	return Kinds[kind] ~= nil or kind == Rows.BREAK
end

---@param page UIPage
---@param kind string
---@return UIRow
function Rows:Create(page, kind)
	local definition = Kinds[kind]
	local frame = CreateFrame("Frame", nil, page.scroll.child)
	frame:Hide()
	frame:EnableMouse(true)
	local row = setmetatable({page = page, kind = kind, definition = definition, frame = frame, options = {}}, Row)
	row.hover = frame:CreateTexture(nil, "BACKGROUND", nil, 0)
	row.hover:SetAllPoints(frame)
	row.hover:Hide()
	row.flash = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
	row.flash:SetAllPoints(frame)
	row.flash:Hide()
	row.label = UI:CreateText(frame, kind == "text" and "Body" or "Label")
	row.label:SetWordWrap(true)
	frame:SetScript("OnEnter", function() row:Enter(true) end)
	frame:SetScript("OnLeave", function() row:CheckHover() end)
	frame:SetScript("OnHide", function() row:EndHover() end)
	if definition.Create then definition.Create(row, frame) end
	return row
end

-- Parts above the row take the pointer from it; the row stays lit while the pointer is on them.
function Row:Watch(...)
	for i = 1, select("#", ...) do
		local part = select(i, ...)
		part:HookScript("OnEnter", function() self:Enter(true) end)
		part:HookScript("OnLeave", function() self:CheckHover() end)
	end
end

-- ####################################################################################################################
-- ##### Errors #######################################################################################################
-- ####################################################################################################################
-- A row whose setting has an error is replaced by one that says so. It remembers its first error for the page, which runs
-- every step of a row with Guard, reports the error once and puts the other row in its place.

---@param err any
function Row:Fail(err)
	if self.failed then return end
	self.failed = err or "unknown error"
	if self.guarded then return end
	-- It happened while the player used the control. The page finds it with the next refresh.
	C_Timer.After(0, function()
		if self.failed and self.spec then self.page:Refresh() end
	end)
end

local function Keep(row, ok, ...)
	if ok then return ... end
	row:Fail((...))
end

--- Call a function of the description. Returns nothing when it fails.
function Row:Ask(func, ...)
	return Keep(self, pcall(func, ...))
end

--- A field of the description that may be a function.
function Row:Field(value)
	if type(value) == "function" then return self:Ask(value) end
	return value
end

--- Run one of the row's methods.
---@param method string
---@return any result, any? err
function Row:Guard(method, ...)
	self.guarded = true
	local ok, result = pcall(self[method], self, ...)
	self.guarded = false
	if not ok then self.failed = self.failed or result or "unknown error" end
	return result, self.failed
end

-- ####################################################################################################################
-- ##### Pointer ######################################################################################################
-- ####################################################################################################################

function Row:Enter(tooltip)
	local spec = self.spec
	if not spec then return end
	if not self.hovered then
		self.hovered = true
		if self.definition.lit ~= false then UI:Paint(self.hover, UI:Token("Page", "Hover")) end
		-- Something may open above the row and close when the pointer is long gone, without an OnLeave.
		self.frame:SetScript("OnUpdate", function() self:CheckHover() end)
	end
	if tooltip then
		local desc = Resolve(spec.desc)
		if desc and desc ~= "" then UI:ShowTooltip(self.frame, Resolve(spec.name), desc) end
	end
end

function Row:CheckHover()
	if self.hovered and not self.frame:IsMouseOver() then self:EndHover() end
end

function Row:EndHover()
	self.frame:SetScript("OnUpdate", nil)
	if not self.hovered then return end
	self.hovered = false
	self.hover:Hide()
	UI:HideTooltip(self.frame)
end

--- Draw attention to the row for a moment.
function Row:Flash()
	local fill = UI:Token("Page", "Flash")
	if not fill then return end
	local _, _, _, strength = UI:Color(fill)
	local function Glow(share) UI:Paint(self.flash, share > 0 and fill, strength * share) end
	Glow(1)
	Tween:Play(self, {from = 1, to = 0, duration = UI:Token("Time", "Flash"), ease = "inOutQuad", onUpdate = Glow})
end

-- ####################################################################################################################
-- ##### Binding ######################################################################################################
-- ####################################################################################################################

--- Show a setting.
---@param spec table
function Row:Bind(spec)
	self.spec, self.failed = spec, nil
	-- Unknown until the first refresh, which then sets them whatever they are.
	self.enabled, self.nameText = nil, nil
	if self.definition.Bind then self.definition.Bind(self, spec) end
	self:Refresh(false, true)
end

--- Let go of the setting. What the player was typing is still kept by it, because hiding commits.
function Row:Unbind()
	local control = self.control
	if control and UI.Menu:IsOpen(control.frame) then UI.Menu:Close() end
	if control and control.ClosePicker then control:ClosePicker() end
	self.frame:Hide()
	Tween:Stop(self)
	self.flash:Hide()
	if self.definition.Unbind then self.definition.Unbind(self) end
	self.spec = nil
end

--- Show the current name, state and value.
---@param quick boolean? @ skip lists that would have to be asked for: while a slider is dragged this runs all the time
---@param first boolean?
---@return boolean @ true when the row may need another height
function Row:Refresh(quick, first)
	local spec, definition = self.spec, self.definition
	local name
	if definition.Name then name = definition.Name(self, spec) else name = self:Field(spec.name) end
	name = name or ""
	local resized = name ~= self.nameText
	if resized then
		self.nameText = name
		self.label:SetText(name)
	end
	local enabled = not definition.disabled and not self:Field(spec.disabled)
	if enabled ~= self.enabled then
		self.enabled = enabled
		self.label:SetAlpha(enabled and 1 or UI:Token("Page", "DisabledAlpha"))
		if self.control and self.control.SetEnabled then self.control:SetEnabled(enabled) end
	end
	if definition.Refresh and definition.Refresh(self, spec, quick, first) then resized = true end
	return resized
end

-- What the player did, for the page to pass on.
function Row:Write(...)
	if self.spec then self.page:Apply(self.spec, ...) end
end

-- ####################################################################################################################
-- ##### Layout #######################################################################################################
-- ####################################################################################################################

--- The height the row needs at a width. Also fits the control and the name into it.
---@param width number
---@return number
function Row:Measure(width)
	local theme = UI:Token("Page")
	local frame, spec, definition = self.frame, self.spec, self.definition
	local pad, around = Pixel:Snap(frame, theme.RowPad), 2 * Pixel:Snap(frame, theme.RowSpace)
	local least = Pixel:Length(frame, theme.RowHeight)
	self.width = width
	if definition.Measure then
		local height = definition.Measure(self, spec, width - 2 * pad, width)
		if height then return max(self.kind == "text" and 0 or least, height + around) end
	end

	-- A name keeps some room beside its control, which gives way in a narrow column.
	local labelRoom = width - 2 * pad
	local controlHeight = 0
	local control = self.control
	if control then
		if definition.Width then
			local target = min(spec.width or definition.Width(), max(theme.MinControl, labelRoom - pad - theme.MinLabel))
			if control.width ~= target then control:SetWidth(target) end
		end
		labelRoom = labelRoom - control.frame:GetWidth() - pad
		controlHeight = control.frame:GetHeight()
	end
	self.label:SetWidth(max(1, Pixel:Floor(frame, labelRoom)))
	return max(least, Pixel:Ceil(frame, self.label:GetStringHeight()) + around, controlHeight + around)
end

--- Put the row on the page. Measure comes first.
function Row:Place(x, y, width, height)
	local frame, label = self.frame, self.label
	local pad = Pixel:Snap(frame, UI:Token("Page", "RowPad"))
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", self.page.scroll.child, "TOPLEFT", x, -y)
	frame:SetSize(width, height)
	if self.hovered and self.definition.lit ~= false then UI:Paint(self.hover, UI:Token("Page", "Hover")) end
	if not (self.definition.Place and self.definition.Place(self, self.spec, pad, height)) then
		label:ClearAllPoints()
		label:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -Pixel:Center(frame, height, Pixel:Ceil(frame, label:GetStringHeight())))
		local control = self.control
		if control then
			control.frame:ClearAllPoints()
			control.frame:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -pad, -Pixel:Center(frame, height, control.frame:GetHeight()))
		end
	end
	label:SetShown((self.nameText or "") ~= "")
	frame:Show()
end

-- ####################################################################################################################
-- ##### Simple Kinds #################################################################################################
-- ####################################################################################################################

-- Controls keep the table of options they were made with. It belongs to the row, which fills in what the setting says.
local function Fill(row, spec, ...)
	for i = 1, select("#", ...) do
		local key = select(i, ...)
		row.options[key] = spec[key]
	end
end

-- The same for `format` and `parse`. Controls call them at any time, so an error in them must not reach the control.
local function FillFormat(row, spec)
	local style, parse = spec.format, spec.parse
	row.options.format = style and function(value)
		local text
		if type(style) == "function" then text = row:Ask(style, value) else text = row:Ask(format, style, value) end
		return tostring(text == nil and value or text)
	end or nil
	row.options.parse = parse and function(text) return row:Ask(parse, text) end or nil
end

-- A control that was given something it cannot draw would go on failing for the next setting, so values are looked at first.
local function Expect(kind, what, ...)
	for i = 1, select("#", ...) do
		local value = select(i, ...)
		if value ~= nil and type(value) ~= kind then
			error(format("UI page: %s has to be a %s, not a %s", what, kind, type(value)), 0)
		end
	end
end

Kinds.toggle = {
	Create = function(row, frame)
		row.options.onChange = function(value) row:Write(value) end
		row.control = UI:CreateToggle(frame, row.options)
		row:Watch(row.control.frame)
	end,
	Refresh = function(row, spec, _, first)
		row.control:SetValue(row:Ask(spec.get), not first and row.frame:IsVisible())
	end,
}

Kinds.color = {
	Create = function(row, frame)
		row.options.onChange = function(r, g, b, a) row:Write(r, g, b, a) end
		-- What was skipped while the player was looking for the color.
		row.options.onClose = function() if row.spec then row.page:Refresh() end end
		row.control = UI:CreateSwatch(frame, row.options)
		row:Watch(row.control.frame)
	end,
	Bind = function(row, spec) row.control.hasAlpha = spec.hasAlpha end,
	Refresh = function(row, spec)
		local r, g, b, a = row:Ask(spec.get)
		local color = type(r) == "table" and r or {r, g, b, a}
		Expect("number", "each part of a color", color[1], color[2], color[3], color[4], color.r, color.g, color.b, color.a)
		row.control:SetValue(color)
	end,
}

Kinds.input = {
	Create = function(row, frame)
		row.options.onCommit = function(value) row:Write(value) end
		row.control = UI:CreateInput(frame, row.options)
		row:Watch(row.control.frame, row.control.box)
	end,
	Bind = function(row, spec)
		Expect("number", "the range of a field", spec.min, spec.max)
		Fill(row, spec, "numeric", "min", "max")
		FillFormat(row, spec)
		row.control.box:SetMaxLetters(spec.maxLetters or 0)
		row.control.help:SetText(row:Field(spec.help) or "")
	end,
	Width = function() return UI:Token("Controls", "Input", "Width") end,
	Refresh = function(row, spec, _, first) row.control:SetValue(row:Ask(spec.get), first) end,
}

Kinds.slider = {
	Create = function(row, frame)
		local options = row.options
		options.onChange = function(value)
			if not Rows.OnRelease(row.spec) then row:Write(value) end
		end
		options.onCommit = function(value)
			-- A value the setting refused while it was dragged is put right now that the thumb is free.
			if Rows.OnRelease(row.spec) then row:Write(value) elseif row.spec then row.page:Refresh() end
		end
		row.control = UI:CreateSlider(frame, options)
		row:Watch(row.control.zone, row.control.field.frame, row.control.field.box)
	end,
	Bind = function(row, spec)
		Expect("number", "the range of a slider", spec.min, spec.max, spec.step, spec.dragStep, spec.bigMin, spec.bigMax)
		Fill(row, spec, "dragStep", "bigMin", "bigMax", "percent")
		FillFormat(row, spec)
		row.control:SetRange(spec.min or 0, spec.max or 1, spec.step)
	end,
	Width = function()
		local theme = UI:Token("Controls", "Slider")
		return theme.TrackWidth + theme.Gap + theme.FieldWidth
	end,
	Refresh = function(row, spec)
		local value = row:Ask(spec.get) or spec.min or 0
		Expect("number", "the value of a slider", value)
		row.control:SetValue(value)
	end,
}

--- A slider that asks first cannot do so at every step.
function Rows.OnRelease(spec)
	return spec ~= nil and (spec.setOnRelease or spec.confirm ~= nil)
end

-- The entries of a dropdown, always a list.
local function ItemsOf(row, spec)
	local items = row:Field(spec.items)
	if items ~= nil and type(items) ~= "table" then
		row:Fail("UI page: the items of a dropdown have to be a list, not a " .. type(items))
		items = nil
	end
	return items or {}
end

Kinds.dropdown = {
	Create = function(row, frame)
		row.options.onChange = function(value, checked)
			if row.options.multi then row:Write(value, checked) else row:Write(value) end
		end
		row.options.items = {}
		row.control = UI:CreateDropdown(frame, row.options)
		row:Watch(row.control.frame)
	end,
	Bind = function(row, spec)
		Fill(row, spec, "multi", "placeholder", "menuWidth", "filter")
		row.control.items = function() return ItemsOf(row, spec) end
	end,
	Width = function() return UI:Token("Controls", "Dropdown", "Width") end,
	Refresh = function(row, spec, quick, first)
		local control = row.control
		if spec.multi then
			if quick then return end
			local chosen = {}
			for _, item in ipairs(UI:ResolveItems(ItemsOf(row, spec))) do
				if not item.header and row:Ask(spec.get, item.value) then chosen[item.value] = true end
			end
			control:SetValue(chosen)
			return
		end
		local value = row:Ask(spec.get)
		-- A list that is a function may have other texts by now.
		if first or value ~= control:GetValue() or (not quick and type(spec.items) == "function") then control:SetValue(value) end
	end,
}

-- ####################################################################################################################
-- ##### Texts, Buttons and Custom Content ############################################################################
-- ####################################################################################################################

Kinds.text = {
	lit = false,
	Bind = function(row, spec) UI:SetFont(row.label, spec.font or "Body") end,
	Name = function(row, spec) return row:Field(spec.text or spec.name) end,
	Measure = function(row, _, room)
		row.label:SetWidth(max(1, Pixel:Floor(row.frame, room)))
		return Pixel:Ceil(row.frame, row.label:GetStringHeight())
	end,
}

-- A name above the area, which takes the width of the row.
Kinds.textarea = {
	lit = false,
	Create = function(row, frame)
		row.options.onCommit = function(value) row:Write(value) end
		row.control = UI:CreateTextArea(frame, row.options)
	end,
	Bind = function(row, spec)
		row.control.readOnly = spec.readOnly
		row.control.box:SetMaxLetters(spec.maxLetters or 0)
		row.control.help:SetText(row:Field(spec.help) or "")
	end,
	Refresh = function(row, spec, _, first) row.control:SetValue(row:Ask(spec.get), first) end,
	Measure = function(row, spec, room)
		local control, frame = row.control, row.frame
		local height = spec.height or UI:Token("Controls", "TextArea", "Height")
		if control.width ~= room or control.height ~= height then
			control.width, control.height = room, height
			control:Style()
		end
		row.nameHeight = 0
		if row.nameText ~= "" then
			row.label:SetWidth(max(1, room))
			row.nameHeight = Pixel:Ceil(frame, row.label:GetStringHeight()) + Pixel:Snap(frame, UI:Token("Page", "RowSpace"))
		end
		return row.nameHeight + control.frame:GetHeight()
	end,
	Place = function(row, _, pad)
		local frame, top = row.frame, Pixel:Snap(row.frame, UI:Token("Page", "RowSpace"))
		row.label:ClearAllPoints()
		row.label:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -top)
		row.control.frame:ClearAllPoints()
		row.control.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -(top + row.nameHeight))
		return true
	end,
}

local function CreateRowButton(row, index)
	local button = UI:CreateButton(row.frame, {text = "", onClick = function()
		local spec = row.spec
		local action = spec and spec.buttons[index]
		if action then row.page:Press(action, spec) end
	end})
	button.frame:HookScript("OnEnter", function() row:Enter(not button.tooltip) end)
	button.frame:HookScript("OnLeave", function() row:CheckHover() end)
	row.buttons[index] = button
	return button
end

-- Buttons from the left; after a name they stand at the right like any control.
Kinds.buttons = {
	Create = function(row) row.buttons = {} end,
	Bind = function(row, spec)
		local styles = UI:Token("Controls", "Button")
		for i, action in ipairs(spec.buttons) do
			if action.style and type(styles[action.style]) ~= "table" then
				error("UI page: there is no button style " .. tostring(action.style), 0)
			end
			local button = row.buttons[i] or CreateRowButton(row, i)
			button.style, button.tooltip, button.width = action.style or "Plain", action.tooltip, action.width
			button.shownText = nil
			button.frame:Show()
		end
		for i = #spec.buttons + 1, #row.buttons do row.buttons[i].frame:Hide() end
	end,
	Refresh = function(row, spec)
		local resized = false
		for i, action in ipairs(spec.buttons) do
			local button = row.buttons[i]
			local text = row:Field(action.text) or ""
			if text ~= button.shownText then
				button.shownText = text
				button:SetText(text)
				resized = true
			end
			button:SetEnabled(row.enabled and not row:Field(action.disabled))
		end
		return resized
	end,
	Measure = function(row, spec, room)
		local frame = row.frame
		local gap = Pixel:Snap(frame, UI:Token("Page", "ButtonGap"))
		local total = -gap
		for i = 1, #spec.buttons do total = total + row.buttons[i].frame:GetWidth() + gap end
		row.beside = row.nameText ~= "" and total + UI:Token("Page", "MinLabel") <= room
		row.nameHeight = 0
		if row.nameText ~= "" then
			row.label:SetWidth(max(1, row.beside and Pixel:Floor(frame, room - total - gap) or room))
			row.nameHeight = Pixel:Ceil(frame, row.label:GetStringHeight())
		end
		-- Lines of buttons; too many for one line go on below.
		local x, y, line = 0, row.nameText ~= "" and not row.beside and row.nameHeight + gap or 0, 0
		if row.beside then x = room - total end
		for i = 1, #spec.buttons do
			local button = row.buttons[i]
			local width = button.frame:GetWidth()
			if not row.beside and x > 0 and x + width > room then x, y, line = 0, y + line + gap, 0 end
			button.left, button.top = x, y
			x, line = x + width + gap, max(line, button.frame:GetHeight())
		end
		row.contentHeight = max(y + line, row.nameHeight)
		return row.contentHeight
	end,
	Place = function(row, spec, pad, height)
		local frame = row.frame
		local top = Pixel:Center(frame, height, row.contentHeight)
		row.label:ClearAllPoints()
		row.label:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, row.beside and -Pixel:Center(frame, height, row.nameHeight) or -top)
		for i = 1, #spec.buttons do
			local button = row.buttons[i]
			button.frame:ClearAllPoints()
			button.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", pad + button.left, -(top + button.top))
		end
		return true
	end,
}

-- The setting brings its own object, made once per page and kept: {frame, Measure = function(self, width) -> height?,
-- Refresh?, SetEnabled?}. With a name it stands at the right like a control, without one at the left. An object that
-- measures itself gets the whole width.
Kinds.custom = {
	lit = false,
	Bind = function(row, spec)
		local page = row.page
		local object = page.customs[spec]
		if not object then
			object = row:Ask(spec.create, row.frame)
			if type(object) ~= "table" or type(object.frame) ~= "table" then
				error("UI page: create of a custom row has to return a table with a frame", 0)
			end
			page.customs[spec] = object
		end
		object.frame:SetParent(row.frame)
		object.frame:Show()
		row.control = object
	end,
	Unbind = function(row)
		if row.control then row.control.frame:Hide() end
		row.control = nil
	end,
	Refresh = function(row)
		return row.control.Refresh and row:Ask(row.control.Refresh, row.control)
	end,
	Measure = function(row, spec, room, width)
		if spec.name ~= nil then return end
		local object = row.control
		row.fills = object.Measure ~= nil
		if not row.fills then return object.frame:GetHeight() end
		local span = spec.flush and width or room
		local height = row:Ask(object.Measure, object, span) or 1
		object.frame:SetSize(span, height)
		return height
	end,
	Place = function(row, spec, pad, height)
		if spec.name ~= nil then return end
		local object = row.control.frame
		object:ClearAllPoints()
		object:SetPoint("TOPLEFT", row.frame, "TOPLEFT", row.fills and spec.flush and 0 or pad, -Pixel:Center(row.frame, height, object:GetHeight()))
		return true
	end,
}

-- What stands in for a setting with an error in it: its name, and where the control would be a word that says why.
Kinds[Rows.BROKEN] = {
	disabled = true,
	Create = function(row, frame)
		local holder = CreateFrame("Frame", nil, frame)
		row.hint = UI:CreateText(holder, "ButtonDanger")
		row.hint:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
		row.control = {frame = holder}
	end,
	Name = function(_, spec)
		local name = Rows.Peek(spec.name)
		if type(name) == "string" and name ~= "" then return name end
		return tostring(spec.kind)
	end,
	Refresh = function(row) row.hint:SetText(UI:String("Error")) end,
	Measure = function(row)
		local frame, hint = row.control.frame, row.hint
		frame:SetSize(max(1, Pixel:Ceil(frame, hint:GetStringWidth())), max(1, Pixel:Ceil(frame, hint:GetStringHeight())))
	end,
}

--- Add a kind of row, or replace one. Its functions ask the description with row:Ask(func, ...) and row:Field(value), which
--- turn an error in it into a row that says so.
---@param kind string
---@param definition table @ {Create, Bind, Refresh, Name?, Width?, Measure?, Place?, Unbind?, lit?, disabled?}
function UI:RegisterRow(kind, definition)
	Kinds[kind] = definition
end

