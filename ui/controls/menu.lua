--- The menu of choices that dropdowns open. There is one menu; opening it somewhere else moves it there.
-- Only the rows in view exist as frames, so a list of a thousand fonts opens as fast as one of three.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Pixel = UI.Pixel

local ceil, floor, ipairs, max, min, tostring, type = math.ceil, math.floor, ipairs, math.max, math.min, tostring, type

-- Longer lists get a field to filter them.
local FILTER_FROM = 15
-- Measuring every text of a long list would take longer than drawing it.
local MEASURE_UP_TO = 60

---@class UIMenu
---@field frame Frame
local Menu = {rows = {}, shown = {}}
UI.Menu = Menu

--- One entry of a list: {value, text, font?, texture?, color?, disabled?, header?}. A plain value stands for itself.
---@return table
local function Normalize(item)
	if type(item) ~= "table" then return {value = item, text = tostring(item)} end
	return item
end

--- The entries of a list that may be a function and may hold plain values.
---@param items table|function
---@return table[]
function UI:ResolveItems(items)
	if type(items) == "function" then items = items() end
	local list = {}
	for i, item in ipairs(items or {}) do list[i] = Normalize(item) end
	return list
end

-- ####################################################################################################################
-- ##### Creation #####################################################################################################
-- ####################################################################################################################

function Menu:Create()
	-- Covers the screen: a click anywhere else closes the menu and does nothing more.
	local catcher = CreateFrame("Frame", nil, UIParent)
	catcher:Hide()
	catcher:SetFrameStrata("FULLSCREEN_DIALOG")
	catcher:SetAllPoints(UIParent)
	catcher:EnableMouse(true)
	catcher:EnableMouseWheel(true)
	catcher:SetScript("OnMouseDown", function() self:Close() end)
	catcher:SetScript("OnMouseWheel", function() end)
	catcher:SetScript("OnHide", function() self:Close() end)
	catcher:SetScript("OnUpdate", function()
		if self.anchor and not self.anchor:IsVisible() then self:Close() end
	end)

	local frame = CreateFrame("Frame", nil, catcher)
	frame:EnableMouse(true)
	frame:SetClampedToScreen(true)
	self.catcher, self.frame = catcher, frame
	UI:RegisterRoot(catcher)
	self.fill = frame:CreateTexture(nil, "BACKGROUND")
	self.fill:SetAllPoints(frame)
	self.edge = UI:CreateEdge(frame, "OVERLAY")
	self.outline = UI:CreateEdge(frame, "BACKGROUND")
	self.empty = UI:CreateText(frame, "MenuHeader")
	self.scroll = UI:CreateScroll(frame)
	self.scroll.onScroll = function() self:DrawRows() end
	self.filter = UI:CreateInput(frame, {
		icon = "search", help = UI:String("Search"),
		-- The client can report a text when the menu is closed already.
		onChange = function(text) if self.anchor then self:ApplyFilter(text) end end,
		onEnter = function()
			local item = self.shown[self.cursor]
			-- Without a match the player goes on typing.
			if item then self:Pick(item) else self.filter:Focus() end
		end,
		onEscape = function() self:Close() end,
		onArrow = function(key)
			if key == "UP" then self:MoveCursor(-1) elseif key == "DOWN" then self:MoveCursor(1) end
		end,
	})
	-- Choosing one of several entries leaves the field ready for the next search.
	self.filter.focusArea = frame
	UI:Register(self, UI.ORDER_WINDOW)
end

local function CreateRow(menu)
	local frame = CreateFrame("Button", nil, menu.scroll.child)
	frame:RegisterForClicks("LeftButtonUp")
	local row = {frame = frame}
	row.fill = frame:CreateTexture(nil, "BACKGROUND", nil, 0)
	row.fill:SetAllPoints(frame)
	row.preview = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
	row.dot = frame:CreateTexture(nil, "ARTWORK")
	row.check = frame:CreateTexture(nil, "ARTWORK")
	row.label = UI:CreateText(frame, "MenuItem")
	frame:SetScript("OnEnter", function()
		-- Rows also slide under a resting pointer while the arrow keys scroll; that is not a choice.
		local x, y = GetCursorPosition()
		if x == menu.keyX and y == menu.keyY then return end
		menu:SetCursor(row.index)
	end)
	frame:SetScript("OnClick", function() menu:Pick(row.item) end)
	return row
end

-- ####################################################################################################################
-- ##### Opening and Closing ##########################################################################################
-- ####################################################################################################################

---@param anchor Frame @ the menu opens under it, and closes when it hides
---@param options table @ {items, isSelected = function(value), onPick = function(value, checked, item), onClose?, multi?, filter?, width?}
function Menu:Open(anchor, options)
	if not self.frame then self:Create() end
	if self.anchor then self:Close() end
	-- Both may run code of the host, so they come before anything is opened.
	UI:ClearFocus()
	local items = UI:ResolveItems(options.items)
	if not anchor:IsVisible() then return end
	UI:Wake(self.catcher)
	self.anchor, self.options, self.items = anchor, options, items
	self.filtered = options.filter
	if self.filtered == nil then self.filtered = #self.items > FILTER_FROM end
	self.filter:SetValue("", true)
	self.filter.frame:SetShown(self.filtered)
	self.shown, self.cursor = self.items, nil
	self.keyX, self.keyY = nil, nil
	-- Not where the last list was left.
	self.scroll:ScrollTo(0)

	local scale = anchor:GetEffectiveScale() / UIParent:GetEffectiveScale()
	self.frame:SetScale(scale)
	self.catcher:Show()
	UI:PushEscape(self, function() self:Close() end)
	-- The size of what does not depend on the list: the menu may have been drawn at another scale.
	self:Style()

	-- Start at the selected entry, in the middle of the list, with whole rows in view.
	for i, item in ipairs(self.shown) do
		if self:IsSelected(item) then
			self.cursor = i
			self.scroll:ScrollTo((i - 1 - floor(self.maxRows / 2)) * self.itemHeight)
			break
		end
	end
	self:DrawRows()
	-- In combat the field would take the keys the player fights with; it can still be clicked.
	if self.filtered and not InCombatLockdown() then
		self.filter:Focus(true)
		-- A field of someone else may have closed the menu when it lost the keyboard.
		if not self:IsOpen(anchor) then self.filter:ClearFocus() end
	end
end

function Menu:Close()
	if not self.anchor or self.closing then return end
	self.closing = true
	local options = self.options
	self.anchor = nil
	UI:ReleaseEscape(self)
	self.catcher:Hide()
	self.items, self.shown, self.options = nil, {}, nil
	self.closing = false
	if options.onClose then options.onClose() end
end

---@param anchor Frame?
---@return boolean
function Menu:IsOpen(anchor)
	return self.anchor ~= nil and (anchor == nil or self.anchor == anchor)
end

-- ####################################################################################################################
-- ##### Layout #######################################################################################################
-- ####################################################################################################################

function Menu:MeasureWidth()
	local theme = UI:Token("Controls", "Menu")
	local width = max(self.anchor:GetWidth(), Pixel:Length(self.frame, self.options.width or theme.MinWidth))
	if #self.items > MEASURE_UP_TO then return max(width, Pixel:Length(self.frame, theme.LongWidth)) end
	local probe = self.empty
	local widest = 0
	probe:SetWidth(0)
	for _, item in ipairs(self.items) do
		UI:SetFont(probe, "MenuItem", nil, item.font)
		probe:SetText(item.text or tostring(item.value))
		widest = max(widest, probe:GetStringWidth())
	end
	UI:SetFont(probe, "MenuHeader")
	local around = 2 * theme.Pad + 2 * theme.TextPad + theme.CheckSize + theme.CheckGap
	return min(Pixel:Length(self.frame, theme.MaxWidth), max(width, Pixel:Ceil(self.frame, widest) + Pixel:Snap(self.frame, around)))
end

--- Size and place the menu. Does nothing while it is closed; opening draws it.
function Menu:Style()
	if not self.anchor then return end
	local theme = UI:Token("Controls", "Menu")
	local frame = self.frame
	UI:Paint(self.fill, theme.Fill)
	UI:PaintEdge(self.edge, theme.Edge)
	UI:PaintEdge(self.outline, theme.Outline)
	self.itemHeight = Pixel:Length(frame, theme.ItemHeight)
	self.pad = Pixel:Snap(frame, theme.Pad)
	self.menuWidth = self:MeasureWidth()
	self.scroll:Style()

	local top = self.pad
	if self.filtered then
		local field = self.filter
		field.options.help = UI:String("Search")
		field.help:SetText(field.options.help)
		field:SetWidth(self.menuWidth - 2 * self.pad)
		field.frame:ClearAllPoints()
		field.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", self.pad, -self.pad)
		top = top + field.frame:GetHeight() + self.pad
	end
	self.listTop = top
	self:Place()
	self:Layout()
end

-- Choose the side with room, once: a menu that jumped to the other side while filtering would be hard to follow.
function Menu:Place()
	local theme = UI:Token("Controls", "Menu")
	local frame, anchor = self.frame, self.anchor
	-- Everything in the menu's units, which are the anchor's.
	local screen = UIParent:GetHeight() * UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
	local gap = Pixel:Snap(frame, theme.Gap)
	local margin = Pixel:Snap(frame, theme.Margin)
	local around = self.listTop + self.pad
	local below = (anchor:GetBottom() or 0) - gap - margin - around
	local above = screen - (anchor:GetTop() or 0) - gap - margin - around
	local wanted = min(#self.items, theme.MaxRows) * self.itemHeight
	local up = below < wanted and above > below
	self.maxRows = max(1, min(theme.MaxRows, floor((up and above or below) / self.itemHeight)))
	frame:ClearAllPoints()
	if up then
		frame:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, gap)
	else
		frame:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -gap)
	end
end

function Menu:Layout()
	local frame, list = self.frame, self.scroll.frame
	local rows = max(1, min(#self.shown, self.maxRows))
	local height = rows * self.itemHeight
	frame:SetSize(self.menuWidth, self.listTop + height + self.pad)
	list:ClearAllPoints()
	list:SetPoint("TOPLEFT", frame, "TOPLEFT", self.pad, -self.listTop)
	list:SetSize(self.menuWidth - 2 * self.pad, height)

	local empty = #self.shown == 0
	if empty then
		local inset = self.pad + Pixel:Snap(frame, UI:Token("Controls", "Menu", "TextPad"))
		self.empty:SetText(UI:String("Nothing found"))
		self.empty:SetWidth(self.menuWidth - 2 * inset)
		self.empty:ClearAllPoints()
		self.empty:SetPoint("TOPLEFT", frame, "TOPLEFT", inset,
			-(self.listTop + Pixel:Center(frame, height, Pixel:Ceil(frame, self.empty:GetStringHeight()))))
	end
	self.empty:SetShown(empty)
	self.scroll:SetContentHeight(#self.shown * self.itemHeight)
	self:DrawRows()
end

-- ####################################################################################################################
-- ##### Rows #########################################################################################################
-- ####################################################################################################################

function Menu:IsSelected(item)
	return not item.header and self.options.isSelected ~= nil and self.options.isSelected(item.value) == true
end

-- Fill the row frames with the entries in view.
function Menu:DrawRows()
	if not self.anchor or not self.itemHeight then return end
	local view = self.scroll.frame:GetHeight()
	local first = floor(self.scroll:GetOffset() / self.itemHeight)
	local count = ceil(view / self.itemHeight) + 1
	for slot = 1, max(count, #self.rows) do
		local index = first + slot
		local item = slot <= count and self.shown[index]
		local row = self.rows[slot]
		if item then
			if not row then
				row = CreateRow(self)
				self.rows[slot] = row
			end
			row.item, row.index = item, index
			self:DrawRow(row)
			row.frame:Show()
		elseif row then
			row.item, row.index = nil, nil
			row.frame:Hide()
		end
	end
end

function Menu:DrawRow(row)
	local theme = UI:Token("Controls", "Menu")
	local frame, item = row.frame, row.item
	local width, height = self.scroll.frame:GetWidth(), self.itemHeight
	-- Stay clear of the scroll bar.
	if self.scroll:GetRange() > 0 then width = width - Pixel:Snap(frame, UI:Token("Controls", "Scroll", "Zone")) end
	local usable = not item.header and not item.disabled
	local selected = self:IsSelected(item)
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", self.scroll.child, "TOPLEFT", 0, -(row.index - 1) * height)
	frame:SetSize(width, height)
	frame:SetEnabled(usable)
	UI:Paint(row.fill, usable and row.index == self.cursor and theme.Hover or false)

	local textPad = Pixel:Snap(frame, theme.TextPad)
	local checkRoom = Pixel:Snap(frame, theme.CheckSize + theme.CheckGap)
	local left = textPad
	if item.color then
		Pixel:Size(row.dot, theme.DotSize)
		row.dot:ClearAllPoints()
		row.dot:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -Pixel:Center(frame, height, row.dot:GetHeight()))
		left = left + row.dot:GetWidth() + Pixel:Snap(frame, theme.DotGap)
	end
	UI:Paint(row.dot, item.color or false)
	if item.texture then
		local inset = Pixel:Snap(frame, theme.PreviewInset)
		row.preview:ClearAllPoints()
		row.preview:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
		row.preview:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset - checkRoom, inset)
		UI:Paint(row.preview, {Texture = item.texture, Color = theme.PreviewColor})
	else
		row.preview:Hide()
	end

	if selected then
		Pixel:Size(row.check, theme.CheckSize)
		row.check:ClearAllPoints()
		row.check:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -textPad, -Pixel:Center(frame, height, row.check:GetHeight()))
	end
	UI:Paint(row.check, selected and {Icon = "check", Color = theme.CheckColor})

	-- Over a texture, which has the accent color itself, the check alone marks the chosen entry.
	local role = (item.header and "MenuHeader") or (item.disabled and "MenuItemDisabled")
		or (selected and not item.texture and "MenuItemSelected") or "MenuItem"
	UI:SetFont(row.label, role, nil, item.font)
	row.label:SetText(item.text or tostring(item.value))
	row.label:SetWidth(max(1, width - left - textPad - checkRoom))
	row.label:ClearAllPoints()
	row.label:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -Pixel:Center(frame, height, Pixel:Ceil(frame, row.label:GetStringHeight())))
end

-- ####################################################################################################################
-- ##### Choosing #####################################################################################################
-- ####################################################################################################################

local function Usable(item)
	return item and not item.header and not item.disabled
end

--- Light up an entry: the one under the pointer, or the one the arrow keys reached.
function Menu:SetCursor(index)
	if index == self.cursor then return end
	self.cursor = index
	self:DrawRows()
end

function Menu:MoveCursor(step)
	local index = self.cursor or (step > 0 and 0 or #self.shown + 1)
	repeat index = index + step until index < 1 or index > #self.shown or Usable(self.shown[index])
	if not self.shown[index] then return end
	self.cursor = index
	self.keyX, self.keyY = GetCursorPosition()
	self.scroll:Reveal((index - 1) * self.itemHeight, self.itemHeight)
	self:DrawRows()
end

--- Keep the entries that contain a text. Headers go away while filtering: most of them would stand alone.
---@param text string
function Menu:ApplyFilter(text)
	text = UI:Fold(text:trim())
	if text == "" then
		self.shown, self.cursor = self.items, nil
	else
		local shown = {}
		for _, item in ipairs(self.items) do
			if not item.header and UI:Fold(tostring(item.text or item.value)):find(text, 1, true) then shown[#shown + 1] = item end
		end
		self.shown, self.cursor = shown, nil
		-- Enter takes the first match.
		for i, item in ipairs(shown) do
			if Usable(item) then self.cursor = i break end
		end
	end
	self.scroll:ScrollTo(0)
	self:Layout()
end

function Menu:Pick(item)
	if not self.anchor or not Usable(item) then return end
	local options = self.options
	if options.multi then
		if options.onPick then options.onPick(item.value, not self:IsSelected(item), item) end
		-- The callback may have closed the menu.
		self:DrawRows()
		if self.anchor and self.filtered and not InCombatLockdown() then self.filter:Focus(true) end
		return
	end
	self:Close()
	if options.onPick then options.onPick(item.value, true, item) end
end
