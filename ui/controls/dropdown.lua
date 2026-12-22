--- A field that shows the chosen entry of a list and opens the menu to choose another.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Pixel = UI.Pixel

local concat, ipairs, max, tostring = table.concat, ipairs, math.max, tostring

---@class UIDropdown
---@field frame Button
local Dropdown = {}
Dropdown.__index = Dropdown

-- ####################################################################################################################
-- ##### Creation #####################################################################################################
-- ####################################################################################################################

--- `items` is a list of {value, text, font?, texture?, color?, disabled?, header?} or of plain values, or a function that
--- returns one; it is asked again whenever the menu opens. With `multi` the value is a set, {[value] = true}: the dropdown
--- keeps its own copy, and onChange gets the entry and whether it is now chosen.
---@param parent Frame
---@param options table @ {items, value?, multi?, placeholder?, width?, menuWidth?, filter?, onChange = function(value, checked), tooltip?}
---@return UIDropdown
function UI:CreateDropdown(parent, options)
	local frame = CreateFrame("Button", nil, parent)
	local dropdown = setmetatable({
		frame = frame, options = options, items = options.items, width = options.width, tooltip = options.tooltip,
	}, Dropdown)
	dropdown.fill = frame:CreateTexture(nil, "BACKGROUND", nil, 0)
	dropdown.fill:SetAllPoints(frame)
	dropdown.preview = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
	dropdown.edge = UI:CreateEdge(frame)
	dropdown.label = UI:CreateText(frame, "Input")
	dropdown.chevron = frame:CreateTexture(nil, "ARTWORK")
	UI:AttachStates(dropdown)
	dropdown:SetValue(options.value)
	UI:Register(dropdown)
	return dropdown
end

-- ####################################################################################################################
-- ##### Drawing ######################################################################################################
-- ####################################################################################################################

function Dropdown:Style()
	local theme = UI:Token("Controls", "Dropdown")
	local frame, label, chevron = self.frame, self.label, self.chevron
	local width, height = Pixel:Length(frame, self.width or theme.Width), Pixel:Length(frame, theme.Height)
	local pad = Pixel:Snap(frame, theme.Pad)
	frame:SetSize(width, height)
	Pixel:Size(chevron, theme.ChevronSize)
	chevron:ClearAllPoints()
	chevron:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -pad, -Pixel:Center(frame, height, chevron:GetHeight()))
	local room = chevron:GetWidth() + Pixel:Snap(frame, theme.ChevronGap)

	local item = self.item
	UI:SetFont(label, item and "Input" or "InputHelp", nil, item and item.font)
	label:SetWidth(max(1, width - 2 * pad - room))
	label:ClearAllPoints()
	label:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -Pixel:Center(frame, height, Pixel:Ceil(frame, label:GetStringHeight())))
	if item and item.texture then
		local inset = Pixel:Snap(frame, theme.PreviewInset)
		self.preview:ClearAllPoints()
		self.preview:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
		self.preview:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -pad - room, inset)
		UI:Paint(self.preview, {Texture = item.texture, Color = UI:Token("Controls", "Menu", "PreviewColor")})
	else
		self.preview:Hide()
	end
	self:Paint()
end

function Dropdown:Paint()
	local theme = UI:Token("Controls", "Dropdown")
	local enabled = self.frame:IsEnabled()
	local open = UI.Menu:IsOpen(self.frame)
	local hovered = self.hovered and enabled
	UI:Paint(self.fill, (open and theme.OpenFill) or (self.pressed and theme.Pressed) or (hovered and theme.Hover) or theme.Fill)
	UI:PaintEdge(self.edge, (open and theme.OpenEdge) or (hovered and theme.HoverEdge) or theme.Edge)
	UI:Paint(self.chevron, {Icon = "chevron", Color = (open or hovered) and theme.ChevronHover or theme.Chevron})
	self.frame:SetAlpha(enabled and 1 or UI:Token("Controls", "DisabledAlpha"))
end

-- ####################################################################################################################
-- ##### Value ########################################################################################################
-- ####################################################################################################################

---@return any @ with `multi` the set of chosen values
function Dropdown:GetValue()
	return self.value
end

---@param value any
function Dropdown:SetValue(value)
	if self.options.multi then
		local copy = {}
		for key, chosen in pairs(value or {}) do copy[key] = chosen and true or nil end
		value = copy
	end
	self.value = value
	self:Refresh()
end

---@param items table|function
function Dropdown:SetItems(items)
	self.items = items
	self:Refresh()
end

function Dropdown:Translate()
	self:Refresh()
end

--- Show the value again, with the current texts of the list.
function Dropdown:Refresh()
	local list = UI:ResolveItems(self.items)
	local text
	self.item = nil
	if self.options.multi then
		local names = {}
		for _, item in ipairs(list) do
			if not item.header and self.value[item.value] then names[#names + 1] = item.text or tostring(item.value) end
		end
		if #names > 0 then
			text = concat(names, ", ")
			self.item = {}
		end
	elseif self.value ~= nil then
		for _, item in ipairs(list) do
			if not item.header and item.value == self.value then self.item = item break end
		end
		-- A value the list does not have, a font of a missing addon for example, still says what it is.
		self.item = self.item or {value = self.value}
		text = self.item.text or tostring(self.value)
	end
	self.label:SetText(text or self.options.placeholder or UI:String("None"))
	self:Style()
end

-- ####################################################################################################################
-- ##### Menu #########################################################################################################
-- ####################################################################################################################

-- Called by the button's OnClick. While the menu is open its click catcher is above the dropdown, so this only opens it.
function Dropdown:onClick()
	-- What is typed elsewhere is kept first: it can change this list, or take the dropdown away.
	UI:ClearFocus()
	if not self.frame:IsVisible() or not self.frame:IsEnabled() then return end
	UI.Menu:Open(self.frame, {
		items = self.items, multi = self.options.multi, width = self.options.menuWidth, filter = self.options.filter,
		isSelected = function(value)
			if self.options.multi then return self.value[value] == true end
			return value == self.value
		end,
		onPick = function(value, checked) self:Picked(value, checked) end,
		onClose = function() self:Paint() end,
	})
	self:Paint()
end

function Dropdown:Picked(value, checked)
	local onChange = self.options.onChange
	if self.options.multi then
		self.value[value] = checked or nil
		self:Refresh()
		if onChange then onChange(value, checked) end
	elseif value ~= self.value then
		self:SetValue(value)
		if onChange then onChange(value) end
	end
end

---@param width number
function Dropdown:SetWidth(width)
	self.width = width
	self:Style()
end

---@param enabled boolean
function Dropdown:SetEnabled(enabled)
	if not enabled and UI.Menu:IsOpen(self.frame) then UI.Menu:Close() end
	UI.SetControlEnabled(self, enabled)
end
