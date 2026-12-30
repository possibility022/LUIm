--- The window: a title with buttons, the items in their groups, the search and a line for the money. It shows any list of items that have a button;
--- what is in it, and when it opens, is decided by whoever made it.
---
--- It is dragged by every empty place: the frame itself is the handle. So nothing that only lies there may take clicks, see LetClicksThrough, and what
--- is there to be clicked lies above the frame.
---
--- A window can have more than one area for items, of which one is shown, see Window:UseArea. The window of the bags has its second one for items that are
--- only remembered, so that they never come near the buttons of the game.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local UI = LUIm.UI

local ceil, CreateFrame, floor, ipairs, max, min, pairs, setmetatable, type =
	math.ceil, CreateFrame, math.floor, ipairs, math.max, math.min, pairs, setmetatable, type

local ICONS = "Interface\\AddOns\\" .. LUIm.name .. "\\media\\icons\\"
local PAD, TITLE, FOOT = 10, 26, 34 -- around everything, the line with the title, the line with the search
local HEAD, GAP = 19, 7 -- the title of a group, at least, and the space between two lines of groups
local LARGEST = 18 -- font at the top, where the line has room for no more
local TOOL = 20
local ABOVE = 10 -- levels of the buttons above the window. On the same level as something else it is left open who gets a click
local MARGIN = 10 -- what stays free of the screen around the window
local LEAST, STEP = 0.3, 0.05 -- how small the window may get to fit on the screen, and by how much at a time
local BAR, EDGE = 16, 3 -- of a window that scrolls: the bar at the right, and the shadow of the icons, which the area would cut off

---@class LUImItemArea
---@field content Frame @ the buttons are in it
---@field view Frame @ the part of the content that can be seen, which is all of it in an area that does not scroll
---@field scroll table? @ see UI:CreateScroll
---@field edge number @ room around the content for the shadow of the icons
---@field bar number @ what an area that scrolls adds to the width for its bar; without it the bar is in the space at the edge of the window
---@field size {columns: number, height: number, scale: number}? @ always that large, instead of what the settings say
---@field columns number @ as it was drawn last
---@field height number @ of all items, as they were drawn last
---@field wanted number @ the columns of the settings at that time
---@field step number @ from one icon to the next at that time
---@field scale number? @ of the window at that time
---@field headers Button[]
---@field shown table<Button, boolean>

---@class LUImItemWindow : LUImItemArea @ what is in the shown area is in the window too
---@field frame Frame
---@field main LUImItemArea @ the buttons of the game are in this one
---@field area LUImItemArea @ the shown one
---@field areas LUImItemArea[]
---@field strip number @ how much room there is between the title and the items
---@field below number @ and between the items and the search
---@field foot number @ from the bottom of the window to the top of the line with the search
---@field currencies Frame[]? @ see currencies.lua
---@field ownBelow number? @ `below` while the own bags were shown last
---@field scale number @ smaller than 1 when the window would not fit on the screen otherwise
---@field info table @ see Bags.CreateWindow
---@field sections LUImItemSection[]
---@field search string
---@field marking boolean? @ a click marks favorites, see favorites.lua
---@field late boolean? @ something changed under the mouse, and waits to be arranged
local Window = {}
Window.__index = Window

-- ####################################################################################################################
-- ##### Buttons of the Window ########################################################################################
-- ####################################################################################################################

local function Value(value)
	if type(value) == "function" then return value() end
	return value
end

local function PaintTool(tool, hovered)
	local icon = Value(tool.info.icon)
	tool.icon:SetTexture(icon == "close" and UI:Icon("close") or ICONS .. icon .. ".tga")
	if hovered or Value(tool.info.active) then
		tool.icon:SetVertexColor(LUIm:GetAccent())
	else
		tool.icon:SetVertexColor(0.75, 0.75, 0.75)
	end
end

--- Add a button at the top right, to the left of those before it.
---@param info table @ {icon, title, text?, active?, hidden?, onClick}; all but the last may be functions. An active one is lit. `icon` is a file of media/icons
---@return Button
function Window:AddTool(info)
	local tool = CreateFrame("Button", nil, self.frame)
	tool.info = info
	tool:SetSize(TOOL, TOOL)
	tool:SetFrameLevel(self.frame:GetFrameLevel() + ABOVE)
	tool.icon = tool:CreateTexture(nil, "ARTWORK")
	tool.icon:SetSize(TOOL - 4, TOOL - 4)
	tool.icon:SetPoint("CENTER", tool, "CENTER", 0, 0)
	local function ShowTip() UI:ShowTooltip(tool, Value(info.title), info.text) end
	tool:SetScript("OnEnter", function()
		PaintTool(tool, true)
		ShowTip()
	end)
	tool:SetScript("OnLeave", function()
		PaintTool(tool)
		UI:HideTooltip(tool)
		self:CheckMouse()
	end)
	tool:SetScript("OnClick", function()
		info.onClick()
		PaintTool(tool, tool:IsMouseOver())
		if tool:IsMouseOver() and self.frame:IsShown() then ShowTip() end
	end)
	self.tools[#self.tools + 1] = tool
	PaintTool(tool)
	self:PlaceTools()
	return tool
end

--- Show the buttons that are wanted now, without gaps.
function Window:PlaceTools()
	local count = 0
	for _, tool in ipairs(self.tools) do
		local hidden = Value(tool.info.hidden) or false
		if tool.info.hidden then tool:SetShown(not hidden) end
		if not hidden then
			tool:ClearAllPoints()
			tool:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", -PAD - count * (TOOL + 4), -PAD)
			count = count + 1
		end
	end
	self.toolWidth = count * (TOOL + 4)
end

-- ####################################################################################################################
-- ##### Groups #######################################################################################################
-- ####################################################################################################################

-- The line below a title is as high as the letters need.
local function GetHeadHeight(settings) return max(HEAD, ceil(settings.fontSize * 1.3) + 3) end

local function CreateHeader(window)
	local header = CreateFrame("Button", nil, window.content)
	header.text = header:CreateFontString(nil, "ARTWORK")
	header.text:SetPoint("TOPLEFT", header, "TOPLEFT", 0, 0)
	header.text:SetJustifyH("LEFT")
	header.text:SetWordWrap(false)
	header.line = header:CreateTexture(nil, "ARTWORK")
	header.line:SetHeight(1)
	header.line:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, 3)
	header.line:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 3)
	header:SetScript("OnClick", function()
		local folded = window.info.getSettings().folded
		folded[header.id] = not folded[header.id] or nil
		window.info.change()
	end)
	header:SetScript("OnEnter", function()
		header.text:SetTextColor(LUIm:GetAccent())
		UI:ShowTooltip(header, header.title, window.info.getSettings().folded[header.id] and L["Click to unfold."] or L["Click to fold."])
	end)
	header:SetScript("OnLeave", function()
		window.PaintHeader(header)
		UI:HideTooltip(header)
		window:CheckMouse()
	end)
	return header
end

function Window.PaintHeader(header)
	if header.folded then
		header.text:SetTextColor(0.55, 0.55, 0.55)
	else
		header.text:SetTextColor(0.9, 0.9, 0.9)
	end
	local r, g, b = LUIm:GetAccent()
	header.line:SetColorTexture(r, g, b, header.folded and 0.2 or 0.5)
end

-- One free place may stand for many.
local function Count(section)
	local count = 0
	for _, item in ipairs(section.items) do count = count + (item.free or 1) end
	return count
end

-- Write the title and find out how many icons it is wide.
local function PrepareHeader(window, index, section, settings)
	local header = window.headers[index] or CreateHeader(window)
	window.headers[index] = header
	header.id, header.title, header.folded = section.id, section.title, settings.folded[section.id] == true
	header:SetHeight(GetHeadHeight(settings))
	header.text:SetWidth(0)
	LUIm.SetFont(header.text, settings.fontSize)
	header.text:SetText(header.folded and ("%s (%d)"):format(section.title, Count(section)) or section.title)
	header.needed = ceil((header.text:GetStringWidth() + settings.space) / (settings.size + settings.space))
	window.PaintHeader(header)
	return header
end

--- Where the groups are, in icons from the left and in units from the top. Groups of one row stand beside each other as long as there is room.
---@return number height
local function LayOut(headers, sections, columns, settings)
	local step, head = settings.size + settings.space, GetHeadHeight(settings)
	local top, used, height = 0, 0, 0
	local open = false -- the line has groups of one row only
	for i, section in ipairs(sections) do
		local header = headers[i]
		local count = header.folded and 0 or #section.items
		local width, rows = min(columns, max(count, header.needed)), ceil(count / columns)
		if not open or rows > 1 or used + width > columns then
			if height > 0 then top = top + height + GAP end
			used, height, open = 0, 0, rows <= 1
		end
		header.left, header.top, header.columns, header.rows = used, top, width, rows
		used = used + width
		height = max(height, head + (rows > 0 and rows * step - settings.space or 0))
	end
	return top + height
end

-- ####################################################################################################################
-- ##### Drawing ######################################################################################################
-- ####################################################################################################################

local function PlaceButton(window, item, column, top)
	local button = Bags.GetButton(item)
	if not button then return end
	local settings = window.info.getSettings()
	button:ClearAllPoints()
	button:SetPoint("TOPLEFT", window.content, "TOPLEFT", window.edge + column * (settings.size + settings.space), -window.edge - top)
	Bags.PaintButton(button, settings)
	Bags.PaintMatch(button, Bags.Matches(item, window.search))
	window.shown[button] = true
	button:Show()
end

--- How many icons a row can have before the window is wider than the screen.
---@param settings table @ size and space
---@param more number? @ what else the window needs in its width
---@param scale number? @ of the window
---@return number
function Bags.GetMostColumns(settings, more, scale)
	return max(1, floor((UIParent:GetWidth() / (scale or 1) - 2 * (MARGIN + PAD) - (more or 0) + settings.space) / (settings.size + settings.space)))
end

--- How wide the items are by the settings, as far as the screen allows.
---@return number
function Window:GetWantedWidth()
	local settings = self.info.getSettings()
	return min(settings.columns, Bags.GetMostColumns(settings, self.main.bar)) * (settings.size + settings.space) - settings.space
end

--- Arrange everything anew.
---@param sections LUImItemSection[]
---@param own number? @ how high something else is that the owner of a window that scrolls puts there, when there are no items
function Window:Draw(sections, own)
	local settings = self.info.getSettings()
	local step, head = settings.size + settings.space, GetHeadHeight(settings)
	self.late, self.sections = nil, sections
	for i, section in ipairs(sections) do PrepareHeader(self, i, section, settings) end
	for i = #sections + 1, #self.headers do self.headers[i]:Hide() end

	-- What does not fit on the screen gets longer rows, or can be scrolled in an area that is made for that. When longer rows do not help either, the
	-- whole window gets smaller.
	local size, edge = self.area.size, self.edge
	local around = 2 * PAD + TITLE + FOOT + self.strip + self.below + edge
	local scale = size and size.scale or 1
	local columns, room, height
	local function Fit()
		local most = Bags.GetMostColumns(settings, self.bar, scale)
		columns = min(size and size.columns or settings.columns, most)
		room = UIParent:GetHeight() / scale - 2 * MARGIN - around
		height = LayOut(self.headers, sections, columns, settings)
		while not self.scroll and height > room and columns < most do
			columns = columns + 1
			height = LayOut(self.headers, sections, columns, settings)
		end
		return self.scroll ~= nil or height <= room
	end
	while not Fit() and scale > LEAST do scale = scale - STEP end
	if scale ~= self.scale then
		self.scale = scale
		self.frame:SetScale(scale)
	end
	local width = columns * step - settings.space
	local area = self.area
	self.columns, area.columns, area.height, area.wanted, area.step, area.scale = columns, columns, height, settings.columns, step, scale
	if self.scroll then
		if #sections == 0 then height = max(own or 0, 2 * step) end -- room to say why
		self.frame:SetSize(width + 2 * PAD + self.bar, min(size and size.height or min(height, settings.height), room) + around)
		self.scroll:SetContentHeight(height + 2 * edge)
	else
		self.frame:SetSize(width + 2 * PAD, height + around)
	end
	self.input:SetWidth(floor(width * 0.45))
	self:Place()

	local before = self.shown
	self.shown = {}
	for i, section in ipairs(sections) do
		local header = self.headers[i]
		header:ClearAllPoints()
		header:SetPoint("TOPLEFT", self.content, "TOPLEFT", edge + header.left * step, -edge - header.top)
		header:SetWidth(header.columns * step - settings.space)
		header.text:SetWidth(header.columns * step - settings.space)
		header:Show()
		if not header.folded then
			for place, item in ipairs(section.items) do
				local index = place - 1
				PlaceButton(self, item, header.left + index % columns, header.top + head + floor(index / columns) * step)
			end
		end
	end
	for button in pairs(before) do
		if not self.shown[button] then button:Hide() end
	end
	-- Where the last line has room for what comes while the mouse is here.
	local last = self.headers[#sections]
	self.nextColumn = last and last.rows > 0 and last.left + max(last.columns, 1) or columns
	if last and last.rows > 1 then self.nextColumn = #sections[#sections].items % columns end
	if self.nextColumn == 0 then self.nextColumn = columns end
	self.lastTop = last and last.top + head + max(last.rows - 1, 0) * step or 0
	Bags.PlaceMarks(self)
end

--- Show what has changed without moving anything: what is gone leaves an empty place, and what is new comes into the free room of the last line.
--- What finds none is shown as soon as the mouse is gone.
---@param sections LUImItemSection[] @ as they would be
function Window:Keep(sections)
	local settings = self.info.getSettings()
	self.late = true
	for button in pairs(self.shown) do
		Bags.PaintButton(button, settings)
		Bags.PaintMatch(button, Bags.Matches(Bags.GetItemOf(button), self.search))
	end
	for _, section in ipairs(sections) do
		if section.id ~= "free" and not settings.folded[section.id] then
			for _, item in ipairs(section.items) do
				local button = Bags.GetButton(item)
				if button and not self.shown[button] and self.nextColumn < self.columns then
					PlaceButton(self, item, self.nextColumn, self.lastTop)
					self.nextColumn = self.nextColumn + 1
				end
			end
		end
	end
	Bags.PlaceMarks(self)
end

--- Whether everything has to keep its place now. Over the title and the search there is nothing to hit by mistake.
function Window:IsHeld() return self.sections ~= nil and self.view:IsMouseOver() end

--- The mouse has left something of the window. If it is gone from the items, what has waited for that is done.
function Window:CheckMouse()
	if self.late and self.frame:IsShown() and not self.view:IsMouseOver() then self.info.change() end
end

---@param text string
function Window:Search(text)
	self.search = UI:Fold(text)
	if self.info.search then return self.info.search() end
	self:PaintMatches()
end

--- Darken what is not searched for.
function Window:PaintMatches()
	for button in pairs(self.shown) do Bags.PaintMatch(button, Bags.Matches(Bags.GetItemOf(button), self.search)) end
end

-- ####################################################################################################################
-- ##### Window #######################################################################################################
-- ####################################################################################################################

local function GetPlace(window)
	local settings, frame, scale = window.info.getSettings(), window.frame, window.scale
	return LUIm.KeepOnScreen(settings.point, settings.x, settings.y, frame:GetWidth() * scale, frame:GetHeight() * scale)
end

--- Put the window where the settings say, but never off the screen. What is saved stays.
function Window:Place()
	local point, x, y = self.info.getSettings().point, GetPlace(self)
	self.frame:ClearAllPoints()
	self.frame:SetPoint(point, UIParent, point, x / self.scale, y / self.scale)
end

--- Let the window be dragged by a part of it that needs the mouse for something else as well. All other empty places do it already.
---@param handle Frame
function Window:MakeMovable(handle)
	LUIm.MakeDraggable(handle, function()
		-- With an item in the hand the player wants to lay it down.
		if not self.info.getSettings().locked and not _G.CursorHasItem() then return GetPlace(self) end
	end, function(x, y)
		local settings, frame, scale = self.info.getSettings(), self.frame, self.scale
		x, y = LUIm.KeepOnScreen(settings.point, x, y, frame:GetWidth() * scale, frame:GetHeight() * scale)
		settings.x, settings.y = floor(x + 0.5), floor(y + 0.5)
		self:Place()
	end)
end

-- The area with the items has to notice when the mouse leaves it, but a click on it is one on the window.
local function LetClicksThrough(window, area)
	area:SetScript("OnLeave", function() window:CheckMouse() end)
	area:SetMouseClickEnabled(false)
	area:SetMouseMotionEnabled(true)
end

-- ####################################################################################################################
-- ##### Areas ########################################################################################################
-- ####################################################################################################################

local function PlaceArea(window, area)
	area.view:ClearAllPoints()
	area.view:SetPoint("TOPLEFT", window.frame, "TOPLEFT", PAD - area.edge, -PAD - TITLE - window.strip + area.edge)
	area.view:SetPoint("BOTTOMRIGHT", window.frame, "BOTTOMRIGHT", (area.scroll and area.bar == 0) and 0 or -PAD, PAD + FOOT + window.below)
end

--- Make an area for items. It is hidden until `UseArea`.
---@param scrolls boolean? @ too many items are scrolled instead of longer rows
---@param bar number? @ see LUImItemArea
---@return LUImItemArea
function Window:CreateArea(scrolls, bar)
	local area = {headers = {}, shown = {}, edge = scrolls and EDGE or 0, bar = bar or 0}
	if scrolls then
		area.scroll = UI:CreateScroll(self.frame)
		area.view, area.content = area.scroll.frame, area.scroll.child
	else
		area.content = CreateFrame("Frame", nil, self.frame)
		area.view = area.content
	end
	LetClicksThrough(self, area.view)
	self.areas[#self.areas + 1] = area
	PlaceArea(self, area)
	area.view:Hide()
	return area
end

--- Show another area. Its items have to be drawn anew. What is in the other one is hidden with it: nothing is done to the buttons themselves, as when the
--- window closes.
---@param area LUImItemArea
function Window:UseArea(area)
	if area == self.area then return end
	if self.area then
		self.area.shown = self.shown
		self.area.view:Hide()
	end
	self.area = area
	self.view, self.content, self.scroll, self.edge, self.bar = area.view, area.content, area.scroll, area.edge, area.bar
	self.headers, self.shown = area.headers, area.shown
	self.sections, self.late = nil, nil
	area.view:Show()
	self:PlaceTools()
end

--- Make room between the title and the items. It counts from the next `Draw` on.
---@param height number
function Window:SetStrip(height)
	if self.strip == height then return end
	self.strip = height
	for _, area in ipairs(self.areas) do PlaceArea(self, area) end
end

--- Make room between the items and the search. It counts from the next `Draw` on.
---@param height number
function Window:SetBelow(height)
	if self.below == height then return end
	self.below = height
	for _, area in ipairs(self.areas) do PlaceArea(self, area) end
end

--- Colors and what depends on the settings only.
function Window:Paint()
	local settings = self.info.getSettings()
	self.panel:SetOpacity(settings.opacity)
	for side, line in pairs(self.lines) do
		line:SetShown(settings.neon == side or settings.neon == "both")
		line:SetColor(LUIm:GetAccent())
	end
	for _, header in ipairs(self.headers) do self.PaintHeader(header) end
	for _, tool in ipairs(self.tools) do PaintTool(tool, tool:IsMouseOver()) end
	LUIm.SetFont(self.title, min(settings.fontSize + 2, LARGEST))
	LUIm.SetFont(self.status, min(settings.fontSize, LARGEST))
	LUIm.SetFont(self.money, settings.fontSize)
	self:PlaceTools()
end

function Window:SetStatus(text) self.status:SetText(text) end

--- What stands at the right of the search.
---@param text string
---@param short string? @ where there is no room for all of it
function Window:SetInfo(text, short)
	self.money.full, self.money.short = text, short or text
	self:FitInfo()
end

--- Shorten that text where it would run into the search, or leave it out.
---@param taken number? @ what else stands beside the search
function Window:FitInfo(taken)
	local money = self.money
	local room = self.frame:GetWidth() - 2 * PAD - self.input.frame:GetWidth() - PAD - (taken or 0)
	money:SetText(money.full or "")
	if money:GetStringWidth() > room then money:SetText(money.short) end
	money:SetShown(money:GetStringWidth() <= room)
end

--- Leave the title out while it does not fit beside the status and the buttons. The status goes when there is no room for it alone.
function Window:FitTitle()
	local title, status = self.title, self.status
	local room = self.frame:GetWidth() - 2 * PAD - self.toolWidth
	local first, second = title:GetStringWidth(), status:GetStringWidth()
	local both = first + (second > 0 and second + 10 or 0) <= room
	title:SetShown(both or second > room and first <= room)
	status:SetShown(both or second <= room)
	status:ClearAllPoints()
	if both then status:SetPoint("LEFT", title, "RIGHT", 10, 0) else status:SetPoint("LEFT", title, "LEFT", 0, 0) end
end

function Window:Show()
	self:Paint()
	self.frame:Show()
	self.frame:Raise()
end

function Window:Hide()
	Bags.SetMarking(self, false)
	self.input:SetValue("", true) -- also what is being typed right now
	self:Search("")
	self.frame:Hide()
end

---@param info {name: string, title: string?, getSettings: function, close: function, change: function, search: function?, scroll: boolean?} @ name: global, starts with LUIm; getSettings: () returns the table with columns, size, space, fontSize, opacity, neon, edges, itemLevel, paleJunk, folded, point, x, y and locked; close: the player wants it closed; change: () arrange it again; search: () `window.search` has changed, for a window that draws its content by itself; scroll: too many items are scrolled instead of longer rows, up to `height` of the settings
---@return LUImItemWindow
function Bags.CreateWindow(info)
	local frame = CreateFrame("Frame", info.name, UIParent)
	local window = setmetatable({frame = frame, info = info, tools = {}, areas = {}, lines = {}, strip = 0, below = 0, foot = PAD + FOOT, scale = 1, search = ""}, Window)
	frame:Hide()
	frame:SetFrameStrata("MEDIUM") -- as the bags of the game
	frame:SetToplevel(true)
	frame:SetSize(200, 200)
	frame:SetScript("OnLeave", function() window:CheckMouse() end)
	window:MakeMovable(frame)
	window.panel = LUIm:CreatePanel(frame)
	window.panel:SetAllPoints(frame)
	for _, side in ipairs({"top", "bottom"}) do
		local line = LUIm:CreateNeonLine(frame)
		line:SetPoint(side:upper() .. "LEFT", frame, side:upper() .. "LEFT", 0, 0)
		line:SetPoint(side:upper() .. "RIGHT", frame, side:upper() .. "RIGHT", 0, 0)
		window.lines[side] = line
	end

	window.title = frame:CreateFontString(nil, "ARTWORK")
	window.title:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -PAD - 1)
	window.title:SetTextColor(1, 1, 1)
	window.status = frame:CreateFontString(nil, "ARTWORK")
	window.status:SetPoint("LEFT", window.title, "RIGHT", 10, 0)
	window.status:SetTextColor(0.6, 0.6, 0.6)
	window.money = frame:CreateFontString(nil, "ARTWORK")
	window.money:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PAD, PAD + 6)
	window.money:SetJustifyH("RIGHT")
	window.money:SetTextColor(0.9, 0.9, 0.9)

	window.main = window:CreateArea(info.scroll, info.scroll and BAR)
	window:UseArea(window.main)

	window.input = UI:CreateInput(frame, {
		help = L["Search"], icon = "search", maxLetters = 40,
		onChange = function(text) window:Search(text) end,
		onEscape = function(input)
			input:SetValue("")
			window:Search("")
		end,
	})
	window.input.frame:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PAD, PAD)
	window.input.frame:HookScript("OnLeave", function() window:CheckMouse() end)

	window:Paint()
	window.title:SetText(info.title or "")
	window:AddTool({icon = "close", title = _G.CLOSE or L["Close"], onClick = info.close})
	return window
end
