--- The window: a title with buttons, the items in their groups, the search and a line for the money. It shows any list of items that have a button;
--- what is in it, and when it opens, is decided by whoever made it.
---
--- It is dragged by every empty place: the frame itself is the handle. So nothing that only lies there may take clicks, see LetClicksThrough, and what
--- is there to be clicked lies above the frame.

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
local HEAD, GAP = 19, 7 -- the title of a group, the space between two lines of groups
local TOOL = 20
local ABOVE = 10 -- levels of the buttons above the window. On the same level as something else it is left open who gets a click
local MARGIN = 10 -- what stays free of the screen above and below
local BAR, EDGE = 16, 3 -- of a window that scrolls: the bar at the right, and the shadow of the icons, which the area would cut off

---@class LUImItemWindow
---@field frame Frame
---@field content Frame @ the buttons are in it
---@field view Frame @ the part of the content that can be seen, which is all of it in a window that does not scroll
---@field scroll table? @ see UI:CreateScroll
---@field strip number @ how much room there is between the title and the items
---@field info table @ see Bags.CreateWindow
---@field sections LUImItemSection[]
---@field shown table<Button, boolean>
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
---@param info table @ {icon, title, text?, active?, onClick}; all but the last may be functions. An active one is lit. `icon` is a file of media/icons
---@return Button
function Window:AddTool(info)
	local tool = CreateFrame("Button", nil, self.frame)
	tool.info = info
	tool:SetSize(TOOL, TOOL)
	tool:SetFrameLevel(self.frame:GetFrameLevel() + ABOVE)
	tool:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", -PAD - #self.tools * (TOOL + 4), -PAD)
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
	return tool
end

-- ####################################################################################################################
-- ##### Groups #######################################################################################################
-- ####################################################################################################################

local function CreateHeader(window)
	local header = CreateFrame("Button", nil, window.content)
	header:SetHeight(HEAD)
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
	local step = settings.size + settings.space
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
		height = max(height, HEAD + (rows > 0 and rows * step - settings.space or 0))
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
	Bags.PaintButton(button, settings.size, settings.fontSize)
	Bags.PaintMatch(button, Bags.Matches(item, window.search))
	window.shown[button] = true
	button:Show()
end

--- Arrange everything anew.
---@param sections LUImItemSection[]
---@param own number? @ how high something else is that the owner of a window that scrolls puts there, when there are no items
function Window:Draw(sections, own)
	local settings = self.info.getSettings()
	local step = settings.size + settings.space
	self.late, self.sections = nil, sections
	for i, section in ipairs(sections) do PrepareHeader(self, i, section, settings) end
	for i = #sections + 1, #self.headers do self.headers[i]:Hide() end

	-- What does not fit on the screen gets longer rows, or can be scrolled in a window that is made for that.
	local columns, edge = settings.columns, self.edge
	local most = max(columns, floor((UIParent:GetWidth() - 2 * (MARGIN + PAD) + settings.space) / step))
	local around = 2 * PAD + TITLE + FOOT + self.strip + edge
	local room = UIParent:GetHeight() - 2 * MARGIN - around
	local height = LayOut(self.headers, sections, columns, settings)
	while not self.scroll and height > room and columns < most do
		columns = columns + 1
		height = LayOut(self.headers, sections, columns, settings)
	end
	local width = columns * step - settings.space
	self.columns = columns
	if self.scroll then
		if #sections == 0 then height = own or 2 * step end -- room to say why
		self.frame:SetSize(width + 2 * PAD + BAR, min(height, room, settings.height) + around)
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
				PlaceButton(self, item, header.left + index % columns, header.top + HEAD + floor(index / columns) * step)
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
	self.lastTop = last and last.top + HEAD + max(last.rows - 1, 0) * step or 0
	Bags.PlaceMarks(self)
end

--- Show what has changed without moving anything: what is gone leaves an empty place, and what is new comes into the free room of the last line.
--- What finds none is shown as soon as the mouse is gone.
---@param sections LUImItemSection[] @ as they would be
function Window:Keep(sections)
	local settings = self.info.getSettings()
	self.late = true
	for button in pairs(self.shown) do
		Bags.PaintButton(button, settings.size, settings.fontSize)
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

--- How wide the buttons at the top right are, with the room to their left.
---@return number
function Window:GetToolWidth() return #self.tools * (TOOL + 4) end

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
	for button in pairs(self.shown) do Bags.PaintMatch(button, Bags.Matches(Bags.GetItemOf(button), self.search)) end
end

-- ####################################################################################################################
-- ##### Window #######################################################################################################
-- ####################################################################################################################

local function GetPlace(window)
	local settings, frame = window.info.getSettings(), window.frame
	return LUIm.KeepOnScreen(settings.point, settings.x, settings.y, frame:GetWidth(), frame:GetHeight())
end

--- Put the window where the settings say, but never off the screen. What is saved stays.
function Window:Place()
	local point = self.info.getSettings().point
	self.frame:ClearAllPoints()
	self.frame:SetPoint(point, UIParent, point, GetPlace(self))
end

--- Let the window be dragged by a part of it that needs the mouse for something else as well. All other empty places do it already.
---@param handle Frame
function Window:MakeMovable(handle)
	LUIm.MakeDraggable(handle, function()
		-- With an item in the hand the player wants to lay it down.
		if not self.info.getSettings().locked and not _G.CursorHasItem() then return GetPlace(self) end
	end, function(x, y)
		local settings, frame = self.info.getSettings(), self.frame
		x, y = LUIm.KeepOnScreen(settings.point, x, y, frame:GetWidth(), frame:GetHeight())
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

--- Make room between the title and the items. It counts from the next `Draw` on.
---@param height number
function Window:SetStrip(height)
	if self.strip == height then return end
	self.strip = height
	self.view:ClearAllPoints()
	self.view:SetPoint("TOPLEFT", self.frame, "TOPLEFT", PAD - self.edge, -PAD - TITLE - height + self.edge)
	self.view:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMRIGHT", -PAD, PAD + FOOT)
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
	LUIm.SetFont(self.title, settings.fontSize + 2)
	LUIm.SetFont(self.status, settings.fontSize)
	LUIm.SetFont(self.money, settings.fontSize)
end

function Window:SetStatus(text) self.status:SetText(text) end
function Window:SetInfo(text) self.money:SetText(text) end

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

---@param info {name: string, title: string?, getSettings: function, close: function, change: function, search: function?, scroll: boolean?} @ name: global, starts with LUIm; getSettings: () returns the table with columns, size, space, fontSize, opacity, neon, folded, point, x, y and locked; close: the player wants it closed; change: () arrange it again; search: () `window.search` has changed, for a window that draws its content by itself; scroll: too many items are scrolled instead of longer rows, up to `height` of the settings
---@return LUImItemWindow
function Bags.CreateWindow(info)
	local frame = CreateFrame("Frame", info.name, UIParent)
	local window = setmetatable({frame = frame, info = info, tools = {}, headers = {}, shown = {}, lines = {}, search = ""}, Window)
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

	window.edge = info.scroll and EDGE or 0
	if info.scroll then
		window.scroll = UI:CreateScroll(frame)
		window.view, window.content = window.scroll.frame, window.scroll.child
	else
		window.content = CreateFrame("Frame", nil, frame)
		window.view = window.content
	end
	LetClicksThrough(window, window.view)
	window:SetStrip(0)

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
