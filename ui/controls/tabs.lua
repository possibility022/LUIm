--- Tabs in a row, with a marker that glides under the chosen one.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Pixel, Tween = UI.Pixel, UI.Tween

local ipairs, max, sort = ipairs, math.max, table.sort

---@class UITabs
---@field frame Frame @ as wide as its owner makes it
local Tabs = {}
Tabs.__index = Tabs

-- ####################################################################################################################
-- ##### Creation #####################################################################################################
-- ####################################################################################################################

---@param parent Frame
---@param options table @ {tabs = {{id, text}}, selected?, pad?, onSelect = function(id)}
---@return UITabs
function UI:CreateTabs(parent, options)
	local frame = CreateFrame("Frame", nil, parent)
	local tabs = setmetatable({
		frame = frame, tabs = {}, buttons = {}, pad = options.pad or 0, onSelect = options.onSelect, enabled = true,
		-- Key for the glide, so the frame decides whether anyone sees it.
		glide = {frame = frame},
	}, Tabs)
	tabs.line = frame:CreateTexture(nil, "BORDER")
	tabs.marker = frame:CreateTexture(nil, "ARTWORK")
	frame:SetScript("OnSizeChanged", function() tabs:Layout() end)
	UI:Register(tabs, UI.ORDER_LAYOUT)
	tabs:SetTabs(options.tabs or {}, options.selected)
	tabs:Style()
	return tabs
end

local function CreateTab(tabs)
	local frame = CreateFrame("Button", nil, tabs.frame)
	local tab = {frame = frame}
	tab.label = UI:CreateText(frame, "Tab")
	function tab:Paint()
		local selected = self.id ~= nil and self.id == tabs.selected
		UI:SetFont(self.label, (selected and "TabSelected") or (self.hovered and tabs.enabled and "TabHover") or "Tab")
	end
	function tab:onClick()
		if self.id == tabs.selected then return end
		tabs:Select(self.id, true)
		if tabs.onSelect then tabs.onSelect(self.id) end
	end
	UI:AttachStates(tab)
	return tab
end

-- ####################################################################################################################
-- ##### Layout #######################################################################################################
-- ####################################################################################################################

function Tabs:Style()
	local theme = UI:Token("Controls", "Tabs")
	local frame = self.frame
	frame:SetHeight(Pixel:Length(frame, theme.Height))
	self.line:ClearAllPoints()
	self.line:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
	self.line:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	self.line:SetHeight(Pixel:Length(frame, theme.Line and theme.Line.Size or 1))
	UI:Paint(self.line, theme.Line)
	UI:Paint(self.marker, theme.Marker)
	self.frame:SetAlpha(self.enabled and 1 or UI:Token("Controls", "DisabledAlpha"))
	self:Layout()
end

-- The width above which texts must be cut so that all of them fit: short texts keep theirs, only the longest give way.
local function LargestWidth(widths, room)
	local sorted = {}
	for i, width in ipairs(widths) do sorted[i] = width end
	sort(sorted)
	local left = room
	for i, width in ipairs(sorted) do
		local share = left / (#sorted - i + 1)
		if width > share then return share end
		left = left - width
	end
end

function Tabs:Layout()
	local theme = UI:Token("Controls", "Tabs")
	local frame = self.frame
	local count = #self.tabs
	local widths, total = {}, 0
	for i = 1, count do
		local tab = self.buttons[i]
		tab:Paint()
		tab.label:SetWidth(0)
		widths[i] = Pixel:Ceil(frame, tab.label:GetStringWidth())
		total = total + widths[i]
	end

	local pad = Pixel:Snap(frame, self.pad)
	local room = frame:GetWidth() - 2 * pad
	local gap = Pixel:Snap(frame, theme.Gap)
	self.natural = total + gap * max(0, count - 1) + 2 * pad
	if count > 1 and total + gap * (count - 1) > room then
		gap = max(Pixel:Snap(frame, theme.MinGap), Pixel:Floor(frame, (room - total) / (count - 1)))
	end
	local largest = LargestWidth(widths, max(1, room - gap * (count - 1)))

	local height = frame:GetHeight()
	local x = pad
	for i = 1, count do
		local tab = self.buttons[i]
		local width = widths[i]
		if largest and width > largest then width = max(Pixel:Unit(frame), Pixel:Floor(frame, largest)) end
		tab.left, tab.width = x, width
		tab.frame:ClearAllPoints()
		-- Half of the gaps belongs to the tabs, so there is no dead space between them.
		local reach = Pixel:Floor(frame, gap / 2)
		tab.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", x - reach, 0)
		tab.frame:SetSize(width + 2 * reach, max(1, height))
		tab.label:SetWidth(width)
		tab.label:ClearAllPoints()
		tab.label:SetPoint("TOPLEFT", tab.frame, "TOPLEFT", reach,
			-Pixel:Center(frame, height, Pixel:Ceil(frame, tab.label:GetStringHeight())))
		x = x + width + gap
	end
	Tween:Stop(self.glide)
	self:PlaceMarker()
end

--- How wide the tabs are with their usual gaps and no text cut, however wide the frame is now.
---@return number
function Tabs:GetNaturalWidth()
	return self.natural
end

function Tabs:SelectedTab()
	for i = 1, #self.tabs do
		if self.buttons[i].id == self.selected then return self.buttons[i] end
	end
end

function Tabs:PlaceMarker(left, width)
	local tab = self:SelectedTab()
	self.marker:SetShown(tab ~= nil)
	if not tab then return end
	left, width = left or tab.left, width or tab.width
	self.markerLeft, self.markerWidth = left, width
	self.marker:ClearAllPoints()
	self.marker:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", left, 0)
	self.marker:SetSize(max(1, width), Pixel:Length(self.frame, UI:Token("Controls", "Tabs", "MarkerHeight")))
end

-- ####################################################################################################################
-- ##### Value ########################################################################################################
-- ####################################################################################################################

--- Replace the tabs. Without `selected` the chosen tab stays if it is still there, else the first one is chosen.
---@param list table @ {{id, text}}
---@param selected any?
function Tabs:SetTabs(list, selected)
	self.tabs = list
	if selected == nil then selected = self.selected end
	local found = false
	for i, entry in ipairs(list) do
		local tab = self.buttons[i]
		if not tab then
			tab = CreateTab(self)
			self.buttons[i] = tab
		end
		tab.id = entry.id
		tab.label:SetText(entry.text)
		tab.frame:SetEnabled(self.enabled)
		tab.frame:Show()
		found = found or entry.id == selected
	end
	for i = #list + 1, #self.buttons do
		self.buttons[i].id = nil
		self.buttons[i].frame:Hide()
	end
	self.selected = found and selected or (list[1] and list[1].id)
	self:Layout()
end

---@return any
function Tabs:GetValue()
	return self.selected
end

--- Choose a tab without calling onSelect.
---@param id any
---@param animate boolean?
function Tabs:Select(id, animate)
	local fromLeft, fromWidth = self.markerLeft, self.markerWidth
	self.selected = id
	for i = 1, #self.tabs do self.buttons[i]:Paint() end
	local tab = self:SelectedTab()
	if not animate or not tab or not fromLeft then
		Tween:Stop(self.glide)
		return self:PlaceMarker()
	end
	local toLeft, toWidth = tab.left, tab.width
	Tween:Play(self.glide, {
		from = 0, to = 1, duration = UI:Token("Time", "Tabs"),
		onUpdate = function(share)
			self:PlaceMarker(fromLeft + (toLeft - fromLeft) * share, fromWidth + (toWidth - fromWidth) * share)
		end,
	})
end

Tabs.SetValue = Tabs.Select

---@param enabled boolean
function Tabs:SetEnabled(enabled)
	self.enabled = enabled and true or false
	for _, tab in ipairs(self.buttons) do UI.SetControlEnabled(tab, self.enabled) end
	self.frame:SetAlpha(self.enabled and 1 or UI:Token("Controls", "DisabledAlpha"))
end
