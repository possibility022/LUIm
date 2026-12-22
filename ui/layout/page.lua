--- A page of settings: sections of rows on cards, in two columns where there is room.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Pixel, Rows = UI.Pixel, UI.Rows
local Call, Resolve = Rows.Call, Rows.Resolve

local ipairs, max, min, pcall, remove, select, tostring, type, unpack =
	ipairs, math.max, math.min, pcall, table.remove, select, tostring, type, unpack

-- A note with less room than this is left out.
local LEAST_NOTE = 24

---@class UIPage
---@field frame Frame
---@field scroll UIScroll
---@field emptyText string? @ shown while there is nothing else
---@field onChanged function? @ called after a setting was changed on the page
local Page = {}
Page.__index = Page

-- ####################################################################################################################
-- ##### Creation #####################################################################################################
-- ####################################################################################################################

--- An empty page. The owner places `frame` and gives it its size.
---@param parent Frame
---@return UIPage
function UI:CreatePage(parent)
	local frame = CreateFrame("Frame", nil, parent)
	local page = setmetatable({
		frame = frame, blocks = {}, pool = {}, customs = setmetatable({}, {__mode = "k"}),
		titles = {}, notes = {}, cards = {}, lines = {}, actions = {},
	}, Page)
	page.scroll = UI:CreateScroll(frame)
	page.scroll.frame:SetAllPoints(frame)
	page.empty = UI:CreateText(page.scroll.child, "Body")
	page.empty:SetWordWrap(true)
	page.empty:Hide()
	frame:SetScript("OnSizeChanged", function()
		if frame:GetWidth() ~= page.layoutWidth then page:Layout() end
	end)
	-- Values may have changed while nobody was looking, and what was broken may work now.
	frame:SetScript("OnShow", function()
		if page.wasHidden then page:Retry() end
		page:Refresh()
	end)
	frame:SetScript("OnHide", function() page.wasHidden = true end)
	UI:Register(page, UI.ORDER_WINDOW)
	return page
end

-- The i-th title, card or line; made when it is first needed.
local function Part(list, i, create)
	local part = list[i]
	if not part then
		part = create()
		list[i] = part
	end
	return part
end

local function HideFrom(list, first)
	for i = first, #list do (list[i].frame or list[i]):Hide() end
end

-- ####################################################################################################################
-- ##### Content ######################################################################################################
-- ####################################################################################################################

--- Replace what the page shows and go to its top.
---   section = {title?, note?, hidden?, action = {text, onClick}?, rows = {row...}}
---   row     = {kind, name?, desc?, get, set, disabled?, hidden?, wide?, confirm?, ...}
--- The kinds and their fields are listed in ui/README.md. Titles, names, `disabled` and `hidden` may be functions.
---@param sections table[]
function Page:SetSections(sections)
	-- What is typed is kept first. That can change the page, also by coming here again.
	UI:ClearFocus(self.frame)
	self.busy, self.wasHidden = true, false
	repeat
		local old = self.blocks
		self.blocks = {}
		for _, block in ipairs(old) do
			for _, entry in ipairs(block.entries) do self:Release(entry) end
		end
	until #self.blocks == 0
	local blocks = {}
	for i, section in ipairs(sections) do
		local block = {section = section, entries = {}}
		for _, spec in ipairs(section.rows or {}) do
			local kind = type(spec) == "table" and spec.kind
			if kind and Rows.Exists(kind) then
				block.entries[#block.entries + 1] = {spec = spec}
			else
				geterrorhandler()("UI page: there is no row of the kind " .. tostring(kind or spec))
			end
		end
		blocks[i] = block
	end
	self.blocks = blocks
	-- Scrolling asks for sizes, and the client may answer with OnSizeChanged. The page cannot be laid out before CheckHidden.
	self.scroll:ScrollTo(0)
	self:CheckHidden()
	self.busy = false
	self:Layout()
end

function Page:Acquire(entry)
	local kind = entry.broken and Rows.BROKEN or entry.spec.kind
	local pool = self.pool[kind]
	local row = pool and remove(pool)
	if not row then
		local ok, result = pcall(Rows.Create, Rows, self, kind)
		if not ok then
			self:Break(entry, result)
			return self:Acquire(entry)
		end
		row = result
	end
	entry.row = row
	self:Try(entry, "Bind", entry.spec)
end

-- Report the error of a setting, once. From now on another row stands in for it, until the page is described or shown anew.
function Page:Break(entry, err)
	geterrorhandler()(err)
	local busy = self.busy
	self.busy = true
	self:Release(entry)
	self.busy = busy
	entry.broken = true
end

-- Run a method of an entry's row. Returns its result, and whether the entry has another row now because this one failed.
function Page:Try(entry, method, ...)
	local row = entry.row
	local result, err
	if row.failed and method ~= "Bind" then err = row.failed else result, err = row:Guard(method, ...) end
	-- The description may have changed the page on the way.
	if not err or entry.row ~= row then return result, false end
	if entry.broken then
		row.failed = nil
		geterrorhandler()(err)
		return nil, false
	end
	self:Break(entry, err)
	self:Acquire(entry)
	return nil, true
end

-- Give settings that failed another chance.
function Page:Retry()
	if self.busy then return end
	self.wasHidden = false
	local found = false
	for _, block in ipairs(self.blocks) do
		block.reported = nil
		for _, entry in ipairs(block.entries) do
			if entry.broken then
				self:Release(entry)
				entry.broken = nil
				found = true
			end
		end
	end
	if found then
		self:CheckHidden()
		self:Layout()
	end
end

function Page:Release(entry)
	local row = entry.row
	if not row then return end
	entry.row = nil
	local ok, err = pcall(row.Unbind, row)
	if not ok then
		geterrorhandler()(err)
		row.frame:Hide()
		row.spec = nil
	end
	local pool = self.pool[row.kind]
	if not pool then
		pool = {}
		self.pool[row.kind] = pool
	end
	pool[#pool + 1] = row
end

-- A field of a section. Its error is reported once; the section goes on without it.
local function Ask(block, value)
	if type(value) ~= "function" then return value end
	local ok, result = pcall(value)
	if ok then return result end
	if not block.reported then
		block.reported = true
		geterrorhandler()(result)
	end
end

local function IsRowHidden(spec)
	local hidden = spec.hidden
	if type(hidden) == "function" then hidden = hidden() end
	return hidden and true or false
end

-- Ask every row and section whether it is hidden, and the headings for their texts; true when an answer changed.
function Page:CheckHidden()
	local changed = false
	for _, block in ipairs(self.blocks) do
		local section = block.section
		local blockHidden = Ask(block, section.hidden) and true or false
		local title, note = tostring(Ask(block, section.title) or ""), tostring(Ask(block, section.note) or "")
		if title ~= block.title or note ~= block.note then
			block.title, block.note = title, note
			changed = true
		end
		for _, entry in ipairs(block.entries) do
			local hidden = blockHidden
			if not hidden then
				local ok, result = pcall(IsRowHidden, entry.spec)
				if ok then
					hidden = result
				elseif not entry.broken then
					self:Break(entry, result)
					changed = true
				end
			end
			if hidden ~= entry.hidden then
				entry.hidden = hidden
				changed = true
			end
		end
	end
	return changed
end

--- Show the current values and states of every setting. Frames, focus, an open menu and a drag stay as they are.
---@param quick boolean? @ for changes that come in quick succession
function Page:Refresh(quick)
	-- A setting that is changed while the rows are being laid out is shown right after.
	if self.busy then
		self.again = true
		return
	end
	local changed = self:CheckHidden()
	for _, block in ipairs(self.blocks) do
		for _, entry in ipairs(block.entries) do
			if entry.row and not entry.hidden then
				local resized, replaced = self:Try(entry, "Refresh", quick)
				if resized or replaced then changed = true end
			end
		end
	end
	if changed then self:Layout() end
end

-- ####################################################################################################################
-- ##### Changes ######################################################################################################
-- ####################################################################################################################

-- The question to ask before a change, if there is one.
local function Question(confirm, ...)
	if type(confirm) == "function" then confirm = Call(confirm, ...) end
	if confirm == true then return UI:String("Are you sure?") end
	return confirm or nil
end

function Page:Ask(title, question, style, accept)
	UI:ShowDialog(self.dialogOwner or self.frame, {
		title = title, text = question, onCancel = function() self:Refresh() end,
		buttons = {
			{text = UI:String("Cancel"), onClick = function() self:Refresh() end},
			{text = UI:String("OK"), style = style or "Primary", onClick = accept},
		},
	})
end

function Page:Changed()
	self:Refresh(self:IsAdjusting())
	if self.onChanged then self.onChanged() end
end

-- While a thumb is dragged or the color picker is open, changes come many times a second. The control asks for a full
-- refresh when the player is done.
function Page:IsAdjusting()
	for _, block in ipairs(self.blocks) do
		for _, entry in ipairs(block.entries) do
			local control = entry.row and entry.row.control
			if control and (control.dragging or control.picking) then return true end
		end
	end
	return false
end

--- Pass a change of the player on to the setting, after asking when it wants that. `set` returning false refuses it.
---@param spec table
function Page:Apply(spec, ...)
	local question = spec.kind ~= "color" and Question(spec.confirm, ...)
	if question then
		local values, count = {...}, select("#", ...)
		return self:Ask(Resolve(spec.name), question, spec.confirmStyle, function()
			Call(spec.set, unpack(values, 1, count))
			self:Changed()
		end)
	end
	Call(spec.set, ...)
	self:Changed()
end

--- A button of a row was pressed.
function Page:Press(action, spec)
	local question = Question(action.confirm)
	local function Run()
		if action.onClick then Call(action.onClick) end
		self:Changed()
	end
	if not question then return Run() end
	self:Ask(Resolve(spec.name) or Resolve(action.text), question, action.style == "Danger" and "Danger" or "Primary", Run)
end

-- ####################################################################################################################
-- ##### Layout #######################################################################################################
-- ####################################################################################################################

function Page:Style()
	self:Layout()
end

-- The heading of a section: its title, a note after it and a link at the right, which both of them make room for.
function Page:PlaceHeading(index, block, pad, y, inner, titleHeight)
	local child = self.scroll.child
	local theme = UI:Token("Page")
	local gap = Pixel:Snap(child, theme.NoteGap)
	local bottom = y + titleHeight - Pixel:Snap(child, theme.TitleGap)
	local room = inner
	local action, button = block.section.action, nil
	-- Its text ends where the card does.
	local reach = Pixel:Snap(child, UI:Token("Controls", "Button", "Link").Pad or 0)
	if action then
		local actions = self.actions
		actions.count = actions.count + 1
		button = Part(actions, actions.count, function()
			return UI:CreateButton(child, {text = "", style = "Link", onClick = function(control) Call(control.action.onClick) end})
		end)
		button.action = action
		button:SetText(tostring(Ask(block, action.text) or ""))
		room = max(1, inner + reach - button.frame:GetWidth() - gap)
	end

	local title = Part(self.titles, index, function() return UI:CreateText(child, "Section") end)
	title:SetWidth(0)
	title:SetText(UI:Capitals(block.title))
	if title:GetStringWidth() > room then title:SetWidth(Pixel:Floor(child, room)) end
	title:ClearAllPoints()
	title:SetPoint("TOPLEFT", child, "TOPLEFT", pad, -(bottom - Pixel:Ceil(child, title:GetStringHeight())))
	title:Show()

	local note = Part(self.notes, index, function() return UI:CreateText(child, "Muted") end)
	local left = Pixel:Ceil(child, title:GetStringWidth()) + gap
	-- A long title leaves a note nothing but its dots.
	local noteShown = block.note ~= "" and room - left >= LEAST_NOTE
	note:SetText(block.note)
	note:SetShown(noteShown)
	if noteShown then
		note:ClearAllPoints()
		note:SetWidth(Pixel:Floor(child, min(room - left, inner - left)))
		note:SetPoint("TOPLEFT", child, "TOPLEFT", pad + left, -(bottom - Pixel:Ceil(child, note:GetStringHeight())))
	end

	if button then
		-- On the line of the title.
		local middle = bottom - Pixel:Ceil(child, title:GetStringHeight()) / 2
		button.frame:ClearAllPoints()
		button.frame:SetPoint("TOPRIGHT", child, "TOPLEFT", pad + inner + reach,
			-Pixel:Snap(child, middle - button.frame:GetHeight() / 2))
		button.frame:Show()
	end
end

--- Put everything in its place. Rows that are hidden leave no gap.
function Page:Layout()
	if self.busy then return end
	local width = self.frame:GetWidth()
	if width <= 1 then return end
	self.busy, self.layoutWidth = true, width
	local ok, err = pcall(self.Arrange, self, width)
	-- Whatever happened, the page must go on working.
	self.busy = false
	if not ok then geterrorhandler()(err) end
	if self.again then
		self.again = false
		C_Timer.After(0, function() self:Refresh() end)
	end
end

-- A row that fails to be measured or placed has another one in its place by then, which starts over.
function Page:Measure(entry, width)
	local height, replaced = self:Try(entry, "Measure", width)
	if replaced then height = self:Try(entry, "Measure", width) end
	return height or 1
end

function Page:Place(entry, x, y, width, height)
	local _, replaced = self:Try(entry, "Place", x, y, width, height)
	if replaced then
		self:Try(entry, "Measure", width)
		self:Try(entry, "Place", x, y, width, height)
	end
	entry.top, entry.height = y, height
end

function Page:Arrange(width)
	local child, scroll = self.scroll.child, self.scroll
	local theme = UI:Token("Page")
	local pad = Pixel:Snap(child, theme.Pad)
	local inner = Pixel:Floor(child, width - 2 * pad)
	local columns = inner >= 2 * Pixel:Length(child, theme.MinColumn) and 2 or 1
	local left = columns == 2 and Pixel:Floor(child, inner / 2) or inner
	local titleHeight, thickness = Pixel:Snap(child, theme.TitleHeight), Pixel:Length(child, theme.Divider and theme.Divider.Size or 1)
	local y, shown, titles, lines = Pixel:Snap(child, theme.Top), 0, 0, 0
	self.actions.count = 0

	local function Line(x, top, lineWidth, height)
		lines = lines + 1
		local line = Part(self.lines, lines, function() return child:CreateTexture(nil, "BORDER") end)
		line:ClearAllPoints()
		line:SetPoint("TOPLEFT", child, "TOPLEFT", x, -top)
		line:SetSize(lineWidth, height)
		UI:Paint(line, theme.Divider)
	end

	-- Rows that went away come first, so the ones that appear can reuse their frames.
	for _, block in ipairs(self.blocks) do
		for _, entry in ipairs(block.entries) do
			if entry.hidden then self:Release(entry) end
		end
	end

	for _, block in ipairs(self.blocks) do
		local visible, fresh = {}, false
		for _, entry in ipairs(block.entries) do
			if entry.hidden then
				-- Takes no room and breaks no line.
			elseif entry.spec.kind == Rows.BREAK then
				fresh = true
			else
				if not entry.row then self:Acquire(entry) end
				entry.fresh, fresh = fresh, false
				visible[#visible + 1] = entry
			end
		end
		if #visible > 0 then
			if shown > 0 then y = y + Pixel:Snap(child, theme.SectionGap) end
			shown = shown + 1
			if block.title ~= "" then
				titles = titles + 1
				self:PlaceHeading(titles, block, pad, y, inner, titleHeight)
				y = y + titleHeight
			end
			local top = y
			local i = 1
			while i <= #visible do
				local first, second = visible[i], visible[i + 1]
				if columns == 1 or Rows.IsWide(first.spec) or (second and (second.fresh or Rows.IsWide(second.spec))) then second = nil end
				if y > top then Line(pad, y, inner, thickness) end
				local firstWidth = (columns == 2 and not Rows.IsWide(first.spec)) and left or inner
				local height = self:Measure(first, firstWidth)
				if second then height = max(height, self:Measure(second, inner - left)) end
				height = Pixel:Ceil(child, height)
				self:Place(first, pad, y, firstWidth, height)
				if second then
					self:Place(second, pad + left, y, inner - left, height)
					Line(pad + left, y, thickness, height)
				end
				y = y + height
				i = i + (second and 2 or 1)
			end
			local card = Part(self.cards, shown, function() return child:CreateTexture(nil, "BACKGROUND") end)
			card:ClearAllPoints()
			card:SetPoint("TOPLEFT", child, "TOPLEFT", pad, -top)
			card:SetSize(inner, max(Pixel:Unit(child), y - top))
			UI:Paint(card, y > top and theme.Card)
		end
	end
	HideFrom(self.titles, titles + 1)
	HideFrom(self.notes, titles + 1)
	HideFrom(self.cards, shown + 1)
	HideFrom(self.lines, lines + 1)
	HideFrom(self.actions, self.actions.count + 1)

	self.empty:SetShown(shown == 0)
	if shown == 0 then
		self.empty:SetText(self.emptyText or UI:String("Nothing to show"))
		self.empty:SetWidth(inner)
		self.empty:ClearAllPoints()
		self.empty:SetPoint("TOPLEFT", child, "TOPLEFT", pad, -y)
		y = y + Pixel:Ceil(child, self.empty:GetStringHeight())
	end
	scroll:SetContentHeight(y + Pixel:Snap(child, theme.Bottom))
end

--- Scroll to a setting and light it up.
---@param spec table
---@return boolean found
function Page:Reveal(spec)
	for _, block in ipairs(self.blocks) do
		for _, entry in ipairs(block.entries) do
			if entry.spec == spec and entry.row and entry.top then
				local view = self.scroll.frame:GetHeight()
				self.scroll:ScrollTo(entry.top - (view - entry.height) / 3)
				entry.row:Flash()
				return true
			end
		end
	end
	return false
end

--- Light up a setting where it is.
---@param spec table
function Page:Flash(spec)
	for _, block in ipairs(self.blocks) do
		for _, entry in ipairs(block.entries) do
			if entry.spec == spec and entry.row then entry.row:Flash() end
		end
	end
end
