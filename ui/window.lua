--- Windows: a sidebar with pages, a header, the content and a footer. The window draws the shell; what is in `content` is up
-- to its owner.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Pixel, Tween, Dialog = UI.Pixel, UI.Tween, UI.Dialog

local ipairs, max, min, pcall, pi, type = ipairs, math.max, math.min, pcall, math.pi, type

---@class UIWindow
---@field frame Frame
---@field content Frame @ host of the page
---@field searchHost Frame @ room under the brand, shown with ShowSearchHost
---@field tabsHost Frame @ room under the header, shown with ShowTabsHost
local Window = {}
Window.__index = Window
UI.Window = Window

--- Capitals for headings. Texts with other than ASCII letters stay as they are: string.upper would only change half of them.
---@param text string
---@return string
function UI:Capitals(text)
	return text:find("[\128-\255]") and text or text:upper()
end

-- ####################################################################################################################
-- ##### Creation #####################################################################################################
-- ####################################################################################################################

-- Drag the window by one of its parts.
local function MakeHandle(window, handle)
	handle:EnableMouse(true)
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function() window:BeginMove() end)
	handle:SetScript("OnDragStop", function() window:EndMove() end)
end

--- Create a window. It starts hidden and without a chosen page; Show picks the first one.
---@param options table @ {name, title, icon?, version?, width?, height?, nav = {{title, items = {{id, text}}}}, onSelect = function(id, window), onShow?, onHide?, footer = {left = {button options}, right = {...}}}, `hidden = function(window)` in those is asked by RefreshFooter, and so is `text` when it is a function
---@return UIWindow
function UI:CreateWindow(options)
	local frame = CreateFrame("Frame", UI.addonName .. options.name, UIParent)
	frame:Hide()
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)

	local window = setmetatable({
		frame = frame, options = options, nav = {}, navRows = {}, navTitles = {}, footerLeft = {}, footerRight = {},
	}, Window)
	-- First of all: everything inside is rounded to the pixels of this scale.
	window:Rescale()
	UI:RegisterRoot(frame)

	window.fill = frame:CreateTexture(nil, "BACKGROUND", nil, 0)
	window.fill:SetAllPoints(frame)
	window.wash = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
	window.edge = UI:CreateEdge(frame, "OVERLAY")
	window.outline = UI:CreateEdge(frame, "BACKGROUND")

	local sidebar = CreateFrame("Frame", nil, frame)
	window.sidebar = sidebar
	window.sidebarFill = sidebar:CreateTexture(nil, "BACKGROUND")
	window.sidebarFill:SetAllPoints(sidebar)
	window.sidebarLine = sidebar:CreateTexture(nil, "BORDER")

	local brand = CreateFrame("Frame", nil, sidebar)
	window.brand = brand
	window.brandIcon = brand:CreateTexture(nil, "ARTWORK")
	window.brandText = UI:CreateText(brand, "WindowTitle")
	window.brandText:SetText(options.title or "")
	window.brandLine = brand:CreateTexture(nil, "ARTWORK")
	window.searchHost = CreateFrame("Frame", nil, sidebar)
	window.searchHost:Hide()
	window.navScroll = UI:CreateScroll(sidebar)
	window.version = UI:CreateText(sidebar, "WindowVersion")
	window.version:SetText(options.version or "")

	local header = CreateFrame("Frame", nil, frame)
	window.header = header
	window.title = UI:CreateText(header, "PageTitle")
	window.description = UI:CreateText(header, "PageDescription")
	local close = UI:Token("Window", "Close")
	window.close = UI:CreateIconButton(header, {
		icon = "close", size = close.Size, glyph = close.Glyph, onClick = function() window:Hide() end,
	})
	window.tabsHost = CreateFrame("Frame", nil, frame)
	window.tabsHost:Hide()
	window.content = CreateFrame("Frame", nil, frame)

	local footer = CreateFrame("Frame", nil, frame)
	window.footer = footer
	window.footerFill = footer:CreateTexture(nil, "BACKGROUND")
	window.footerFill:SetAllPoints(footer)
	window.footerLine = footer:CreateTexture(nil, "BORDER")
	local buttons = options.footer or {}
	local function AddButtons(list, specs)
		for _, spec in ipairs(specs or {}) do
			-- A text that can change waits for RefreshFooter.
			local getText = type(spec.text) == "function" and spec.text or nil
			local button = UI:CreateButton(footer, {text = not getText and spec.text or "", style = spec.style, width = spec.width, onClick = spec.onClick, tooltip = spec.tooltip})
			button.isHidden, button.getText = spec.hidden, getText
			list[#list + 1] = button
		end
	end
	AddButtons(window.footerLeft, buttons.left)
	AddButtons(window.footerRight, buttons.right)

	MakeHandle(window, header)
	MakeHandle(window, brand)
	frame:SetScript("OnShow", function() UI:Wake(frame) end)
	frame:SetScript("OnHide", function() window:OnHidden() end)

	UI:Register(window, UI.ORDER_WINDOW)
	window:SetNav(options.nav or {})
	window:Style()
	return window
end

-- ####################################################################################################################
-- ##### Layout #######################################################################################################
-- ####################################################################################################################

function Window:WantedSize()
	local theme = UI:Token("Window")
	return self.options.width or theme.Width, self.options.height or theme.Height
end

--- Scale the window down when the screen is too small for it. The toolkit calls this before it draws what is inside.
function Window:Rescale()
	local width, height = self:WantedSize()
	local share = UI:Token("Window", "ScreenShare")
	self.frame:SetScale(min(1, UIParent:GetWidth() * share / width, UIParent:GetHeight() * share / height))
end

function Window:Style()
	local theme = UI:Token("Window")
	local frame = self.frame
	Pixel:Size(frame, self:WantedSize())
	local width, height = frame:GetWidth(), frame:GetHeight()

	UI:Paint(self.fill, theme.Fill)
	self.wash:ClearAllPoints()
	self.wash:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	self.wash:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	self.wash:SetHeight(Pixel:Length(frame, theme.Wash and theme.Wash.Height or 1))
	UI:Paint(self.wash, theme.Wash)
	UI:PaintEdge(self.edge, theme.Edge)
	UI:PaintEdge(self.outline, theme.Outline)

	local side = Pixel:Length(frame, theme.Sidebar.Width)
	local headerHeight = Pixel:Length(frame, theme.Header.Height)
	local footerHeight = Pixel:Length(frame, theme.Footer.Height)
	self:StyleSidebar(theme, side, height)
	self:StyleHeader(theme, side, width - side, headerHeight)
	self:StyleFooter(theme, width - side, footerHeight)

	local top = headerHeight
	local tabsHost = self.tabsHost
	tabsHost:ClearAllPoints()
	tabsHost:SetPoint("TOPLEFT", frame, "TOPLEFT", side, -top)
	tabsHost:SetSize(width - side, Pixel:Length(frame, theme.Tabs.Height))
	if tabsHost:IsShown() then top = top + tabsHost:GetHeight() end

	-- Inside the window's edge.
	local line = Pixel:Unit(frame)
	self.content:ClearAllPoints()
	self.content:SetPoint("TOPLEFT", frame, "TOPLEFT", side, -top)
	self.content:SetSize(width - side - line, max(line, height - top - footerHeight))
	self:Anchor()
end

function Window:StyleSidebar(theme, width, height)
	local frame, sidebar, brand = self.frame, self.sidebar, self.brand
	local pad = Pixel:Snap(frame, theme.Sidebar.Pad)
	sidebar:ClearAllPoints()
	sidebar:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	sidebar:SetSize(width, height)
	UI:Paint(self.sidebarFill, theme.Sidebar.Fill)
	self.sidebarLine:ClearAllPoints()
	self.sidebarLine:SetPoint("TOPRIGHT", sidebar, "TOPRIGHT", 0, 0)
	self.sidebarLine:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", 0, 0)
	self.sidebarLine:SetWidth(Pixel:Length(frame, theme.Sidebar.Line and theme.Sidebar.Line.Size or 1))
	UI:Paint(self.sidebarLine, theme.Sidebar.Line)

	local brandHeight = Pixel:Length(frame, theme.Brand.Height)
	brand:ClearAllPoints()
	brand:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 0, 0)
	brand:SetSize(width, brandHeight)
	local textLeft = pad
	if self.options.icon then
		Pixel:Size(self.brandIcon, theme.Brand.IconSize)
		local iconSize = self.brandIcon:GetWidth()
		self.brandIcon:ClearAllPoints()
		self.brandIcon:SetPoint("TOPLEFT", brand, "TOPLEFT", pad, -Pixel:Center(frame, brandHeight, iconSize))
		UI:Paint(self.brandIcon, {Texture = self.options.icon, Color = self.options.iconColor or theme.Brand.IconColor})
		textLeft = pad + iconSize + Pixel:Snap(frame, theme.Brand.Gap)
	else
		self.brandIcon:Hide()
	end
	self.brandText:ClearAllPoints()
	self.brandText:SetWidth(width - textLeft - pad)
	self.brandText:SetPoint("TOPLEFT", brand, "TOPLEFT", textLeft,
		-Pixel:Center(frame, brandHeight, Pixel:Ceil(frame, self.brandText:GetStringHeight())))
	self.brandLine:ClearAllPoints()
	self.brandLine:SetPoint("BOTTOMLEFT", brand, "BOTTOMLEFT", pad, 0)
	self.brandLine:SetSize(width - 2 * pad, Pixel:Length(frame, theme.Brand.Line and theme.Brand.Line.Size or 1))
	UI:Paint(self.brandLine, theme.Brand.Line)

	local top = brandHeight
	local searchHost = self.searchHost
	searchHost:ClearAllPoints()
	searchHost:SetPoint("TOPLEFT", sidebar, "TOPLEFT", pad, -(top + Pixel:Snap(frame, theme.Search.Top)))
	searchHost:SetSize(width - 2 * pad, Pixel:Length(frame, theme.Search.Height))
	if searchHost:IsShown() then
		top = top + Pixel:Snap(frame, theme.Search.Top) + searchHost:GetHeight()
	end
	top = top + Pixel:Snap(frame, theme.Nav.Top)

	local navFrame = self.navScroll.frame
	navFrame:ClearAllPoints()
	navFrame:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 0, -top)
	navFrame:SetSize(width - Pixel:Unit(frame), max(1, height - top - Pixel:Snap(frame, theme.Nav.Bottom)))
	self.version:ClearAllPoints()
	self.version:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMLEFT", pad, Pixel:Snap(frame, theme.Version.Bottom))
	self:LayoutNav()
end

function Window:StyleHeader(theme, left, width, height)
	local frame, header = self.frame, self.header
	local pad = Pixel:Snap(frame, theme.Header.Pad)
	header:ClearAllPoints()
	header:SetPoint("TOPLEFT", frame, "TOPLEFT", left, 0)
	header:SetSize(width, height)

	local inset = Pixel:Snap(frame, theme.Close.Inset)
	self.close:SetSize(theme.Close.Size, theme.Close.Glyph)
	self.close.frame:ClearAllPoints()
	self.close.frame:SetPoint("TOPRIGHT", header, "TOPRIGHT", -inset, -inset)

	local room = width - 2 * pad - self.close.frame:GetWidth()
	self.title:SetWidth(room)
	self.description:SetWidth(room)
	self:LayoutHeader()
end

-- The description hangs under the title, so it moves when the title gets its text.
function Window:LayoutHeader()
	local theme = UI:Token("Window", "Header")
	local header = self.header
	local pad, top = Pixel:Snap(header, theme.Pad), Pixel:Snap(header, theme.TitleTop)
	self.title:ClearAllPoints()
	self.title:SetPoint("TOPLEFT", header, "TOPLEFT", pad, -top)
	top = top + Pixel:Ceil(header, self.title:GetStringHeight()) + Pixel:Snap(header, theme.DescriptionGap)
	self.description:ClearAllPoints()
	self.description:SetPoint("TOPLEFT", header, "TOPLEFT", pad, -top)
end

function Window:StyleFooter(theme, width, height)
	local frame, footer = self.frame, self.footer
	footer:ClearAllPoints()
	footer:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	footer:SetSize(width, height)
	UI:Paint(self.footerFill, theme.Footer.Fill)
	self.footerLine:ClearAllPoints()
	self.footerLine:SetPoint("TOPLEFT", footer, "TOPLEFT", 0, 0)
	self.footerLine:SetPoint("TOPRIGHT", footer, "TOPRIGHT", 0, 0)
	self.footerLine:SetHeight(Pixel:Length(frame, theme.Footer.Line and theme.Footer.Line.Size or 1))
	UI:Paint(self.footerLine, theme.Footer.Line)
	self:PlaceFooterButtons(theme, height)
end

function Window:PlaceFooterButtons(theme, height)
	local frame, footer = self.frame, self.footer
	local pad, gap = Pixel:Snap(frame, theme.Footer.Pad), Pixel:Snap(frame, theme.Footer.Gap)
	local function Place(buttons, point, direction)
		local x = pad
		for _, button in ipairs(buttons) do
			if button.frame:IsShown() then
				local y = -Pixel:Center(frame, height, button.frame:GetHeight())
				button.frame:ClearAllPoints()
				button.frame:SetPoint(point, footer, point, direction * x, y)
				x = x + button.frame:GetWidth() + gap
			end
		end
	end
	Place(self.footerLeft, "TOPLEFT", 1)
	Place(self.footerRight, "TOPRIGHT", -1)
end

--- Ask the buttons in the footer again whether they are hidden, and for texts that can change. A window with pages does so whenever a page opens.
function Window:RefreshFooter()
	for _, buttons in ipairs({self.footerLeft, self.footerRight}) do
		for _, button in ipairs(buttons) do
			if button.isHidden then button.frame:SetShown(not button.isHidden(self)) end
			if button.getText and button.frame:IsShown() then button:SetText(button.getText(self)) end
		end
	end
	self:PlaceFooterButtons(UI:Token("Window"), self.footer:GetHeight())
end

--- Make or take back the room under the brand.
---@param shown boolean
function Window:ShowSearchHost(shown)
	self.searchHost:SetShown(shown)
	self:Style()
end

--- Make or take back the room between the header and the content.
---@param shown boolean
function Window:ShowTabsHost(shown)
	if self.tabsHost:IsShown() == shown then return end
	self.tabsHost:SetShown(shown)
	self:Style()
end

--- Show tabs under the header. No tabs, or an empty list, gives the room back to the content.
---@param list table? @ {{id, text}}
---@param selected any? @ the first one by default
---@param onSelect function? @ called with the id of the tab a player chooses
function Window:SetTabs(list, selected, onSelect)
	local shown = list ~= nil and #list > 0
	if shown then
		if not self.tabs then
			self.tabs = UI:CreateTabs(self.tabsHost, {pad = UI:Token("Window", "Header", "Pad")})
			self.tabs.frame:SetPoint("TOPLEFT", self.tabsHost, "TOPLEFT", 0, 0)
			self.tabs.frame:SetPoint("TOPRIGHT", self.tabsHost, "TOPRIGHT", 0, 0)
		end
		self.tabs.onSelect = onSelect
		-- These are another page's tabs: what was chosen before means nothing here.
		self.tabs.selected = nil
		self.tabs:SetTabs(list, selected)
	end
	self:ShowTabsHost(shown)
end

---@param title string?
---@param description string?
function Window:SetHeader(title, description)
	self.title:SetText(title or "")
	self.description:SetText(description or "")
	self:LayoutHeader()
end

-- ####################################################################################################################
-- ##### Page List ####################################################################################################
-- ####################################################################################################################

local function CreateNavRow(window)
	local frame = CreateFrame("Button", nil, window.navScroll.child)
	frame:RegisterForClicks("LeftButtonUp")
	local row = {frame = frame}
	row.fill = frame:CreateTexture(nil, "BACKGROUND")
	row.fill:SetAllPoints(frame)
	row.marker = frame:CreateTexture(nil, "ARTWORK")
	row.label = UI:CreateText(frame, "NavItem")
	row.icon = frame:CreateTexture(nil, "ARTWORK")
	row.arrow = frame:CreateTexture(nil, "ARTWORK")
	-- The chevron points down; this one points to the right.
	row.arrow:SetRotation(pi / 2)
	frame:SetScript("OnEnter", function()
		row.hovered = true
		window:PaintNavRow(row)
	end)
	local function Leave()
		row.hovered = false
		window:PaintNavRow(row)
	end
	frame:SetScript("OnLeave", Leave)
	frame:SetScript("OnHide", Leave)
	frame:SetScript("OnClick", function()
		if row.onClick then row.onClick() else window:Select(row.id) end
	end)
	return row
end

function Window:PaintNavRow(row)
	local theme = UI:Token("Window", "Nav")
	local selected = row.id ~= nil and row.id == self.selected and not self.unmarked
	local glyph = (selected or row.hovered) and theme.IconActive or theme.Icon
	UI:Paint(row.icon, row.glyph and {Icon = row.glyph, Color = glyph})
	UI:Paint(row.arrow, row.leads and {Icon = "chevron", Color = glyph})
	UI:Paint(row.fill, (selected and theme.Selected) or (row.hovered and theme.Hover) or false)
	UI:Paint(row.marker, selected and theme.Marker or false)
	UI:SetFont(row.label, (selected and "NavItemSelected") or (row.hovered and "NavItemHover") or "NavItem")
end

--- Replace the page list: groups with a title and their pages. An item with `onClick` is an action instead of a page; `icon`
--- is a glyph before its text and `arrow` tells that it leads to another list.
---@param nav table @ {{title?, items = {{id, text, icon?, arrow?, onClick?}}}}
---@param from number? @ slide in: 1 from the right, -1 from the left
function Window:SetNav(nav, from)
	self.nav = nav
	self:LayoutNav()
	local clip = self.navScroll.clip
	if not from then
		Tween:Stop(clip)
		clip:SetHorizontalScroll(0)
		clip:SetAlpha(1)
		return
	end
	self.navScroll:ScrollTo(0)
	local distance = Pixel:Snap(clip, UI:Token("Window", "Nav", "Slide"))
	local function Move(left)
		clip:SetHorizontalScroll(Pixel:Snap(clip, -from * distance * left))
		clip:SetAlpha(1 - left)
	end
	-- Not one frame of the list at rest before it slides.
	Move(1)
	Tween:Play(clip, {from = 1, to = 0, duration = UI:Token("Time", "Nav"), region = clip, onUpdate = Move})
end

function Window:LayoutNav()
	local theme = UI:Token("Window", "Nav")
	local scroll = self.navScroll
	local child = scroll.child
	local width = scroll.frame:GetWidth()
	local pad = Pixel:Snap(child, UI:Token("Window", "Sidebar", "Pad"))
	local groupHeight, itemHeight = Pixel:Length(child, theme.GroupHeight), Pixel:Length(child, theme.ItemHeight)
	local indent = pad + Pixel:Snap(child, theme.Indent)
	local y, rows, titles = 0, 0, 0

	for _, group in ipairs(self.nav) do
		if y > 0 then y = y + Pixel:Snap(child, theme.GroupGap) end
		if group.title then
			titles = titles + 1
			local title = self.navTitles[titles]
			if not title then
				title = UI:CreateText(child, "NavGroup")
				self.navTitles[titles] = title
			end
			title:SetText(UI:Capitals(group.title))
			title:ClearAllPoints()
			title:SetWidth(max(1, width - 2 * pad))
			title:SetPoint("TOPLEFT", child, "TOPLEFT", pad,
				-(y + Pixel:Center(child, groupHeight, Pixel:Ceil(child, title:GetStringHeight()))))
			title:Show()
			y = y + groupHeight
		end
		for _, item in ipairs(group.items) do
			rows = rows + 1
			local row = self.navRows[rows]
			if not row then
				row = CreateNavRow(self)
				self.navRows[rows] = row
			end
			row.id, row.top = item.id, y
			row.glyph, row.leads, row.onClick = item.icon, item.arrow, item.onClick
			local textLeft, textRight = indent, pad
			if item.icon then
				Pixel:Size(row.icon, theme.IconSize)
				row.icon:ClearAllPoints()
				row.icon:SetPoint("TOPLEFT", row.frame, "TOPLEFT", pad, -Pixel:Center(child, itemHeight, row.icon:GetHeight()))
				textLeft = pad + row.icon:GetWidth() + Pixel:Snap(child, theme.IconGap)
			end
			if item.arrow then
				Pixel:Size(row.arrow, theme.ArrowSize)
				row.arrow:ClearAllPoints()
				row.arrow:SetPoint("TOPRIGHT", row.frame, "TOPRIGHT", -pad, -Pixel:Center(child, itemHeight, row.arrow:GetHeight()))
				textRight = pad + row.arrow:GetWidth() + Pixel:Snap(child, theme.IconGap)
			end
			row.label:SetText(item.text)
			row.frame:ClearAllPoints()
			row.frame:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
			row.frame:SetSize(max(1, width), itemHeight)
			row.marker:ClearAllPoints()
			row.marker:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, 0)
			row.marker:SetSize(Pixel:Length(child, theme.MarkerWidth), itemHeight)
			self:PaintNavRow(row)
			row.label:ClearAllPoints()
			row.label:SetWidth(max(1, width - textLeft - textRight))
			row.label:SetPoint("TOPLEFT", row.frame, "TOPLEFT", textLeft,
				-Pixel:Center(child, itemHeight, Pixel:Ceil(child, row.label:GetStringHeight())))
			row.frame:Show()
			y = y + itemHeight
		end
	end
	for i = rows + 1, #self.navRows do
		self.navRows[i].id = nil
		self.navRows[i].frame:Hide()
	end
	for i = titles + 1, #self.navTitles do self.navTitles[i]:Hide() end
	scroll:SetContentHeight(y)
end

--- Mark an entry of the list without calling onSelect.
---@param id any
function Window:Mark(id)
	self.selected = id
	for _, row in ipairs(self.navRows) do
		if row.id ~= nil then
			self:PaintNavRow(row)
			if row.id == id then self.navScroll:Reveal(row.top, row.frame:GetHeight()) end
		end
	end
end

--- Choose a page: mark it in the list and call onSelect. Choosing the current page again calls onSelect again.
---@param id any
function Window:Select(id)
	self:Mark(id)
	if self.options.onSelect then self.options.onSelect(id, self) end
end

---@return any
function Window:GetSelected()
	return self.selected
end

-- ####################################################################################################################
-- ##### Showing and Moving ###########################################################################################
-- ####################################################################################################################

---@return boolean
function Window:IsShown()
	return self.open == true
end

function Window:Fade(to, onDone)
	Tween:Play(self, {
		from = self.frame:GetAlpha(), to = to, duration = UI:Token("Time", "Window"),
		onUpdate = function(alpha) self.frame:SetAlpha(alpha) end, onDone = onDone,
	})
end

function Window:PushEscape()
	UI:PushEscape(self, function() self:Hide() end)
end

-- The first entry of the page list.
function Window:FirstItem()
	for _, group in ipairs(self.nav) do
		if group.items[1] then return group.items[1] end
	end
end

function Window:Show()
	if self.open then
		self.frame:Raise()
		return
	end
	if self.opening then return end
	self.opening = true
	UI:Wake(self.frame)
	local first = self.selected == nil and self:FirstItem()
	if first then
		-- A page that cannot be built must not keep the window from opening.
		local ok, err = pcall(self.Select, self, first.id)
		if not ok then geterrorhandler()(err) end
	end
	if not self.frame:IsShown() then self.frame:SetAlpha(0) end
	self.frame:Show()
	self.frame:Raise()
	self.open, self.opening = true, false
	self:PushEscape()
	self:Fade(1)
	if self.options.onShow then self.options.onShow(self) end
end

--- Close the window. What is being typed in it is kept first; if that needs an answer the window stays open for the question.
function Window:Hide()
	if not self.open or not self:KeepTyped() then return end
	self:Closed()
	self:Fade(0, function() self.frame:Hide() end)
end

-- Returns whether the window can go on closing.
function Window:KeepTyped()
	local before = Dialog:IsShown() and Dialog.options
	UI:ClearFocus(self.frame)
	if not self.open then return false end
	if not Dialog:IsShown(self.frame) or Dialog.options == before then return true end
	-- The Escape that closes a window has already taken it off the stack. It goes back below the question.
	if not UI:HasEscape(self) then
		self:PushEscape()
		Dialog:PushEscape()
	end
	return false
end

-- Everything that ends with the window, however it was closed.
function Window:Closed()
	self.open = false
	self:EndMove()
	if Dialog:IsShown(self.frame) then Dialog:Cancel() end
	UI:ReleaseEscape(self)
	if self.pages then self:StopSearch() end
	if self.options.onHide then self.options.onHide(self) end
end

-- Also runs when the whole UI is hidden (Alt-Z), which does not close the window.
function Window:OnHidden()
	if self.open and not self.frame:IsShown() then self:Closed() end
end

function Window:Toggle()
	if self.open then self:Hide() else self:Show() end
end

function Window:BeginMove()
	self.moving = true
	self.frame:StartMoving()
end

function Window:EndMove()
	if not self.moving then return end
	self.moving = false
	local frame = self.frame
	frame:StopMovingOrSizing()
	-- The owner decides about positions; the client must not save this one in its layout cache.
	frame:SetUserPlaced(false)
	self.left, self.top = frame:GetLeft(), frame:GetTop()
	self:Anchor()
end

--- Put the top left corner on a whole pixel: where the window was dragged to, or in the middle of the screen.
function Window:Anchor()
	local frame = self.frame
	local scale = frame:GetScale()
	local left, top = self.left, self.top
	if not left then
		left = (UIParent:GetWidth() / scale - frame:GetWidth()) / 2
		top = (UIParent:GetHeight() / scale + frame:GetHeight()) / 2
	end
	frame:ClearAllPoints()
	Pixel:Point(frame, "TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end
