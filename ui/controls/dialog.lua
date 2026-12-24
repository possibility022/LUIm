--- A question or a message over a window. There is one dialog; showing it again replaces what it showed.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Pixel = UI.Pixel

local ipairs, max = ipairs, math.max

-- Above everything in the window it covers.
local LEVEL = 500

---@class UIDialog
local Dialog = {buttons = {}}
UI.Dialog = Dialog

-- ####################################################################################################################
-- ##### Creation #####################################################################################################
-- ####################################################################################################################

function Dialog:Create(parent)
	-- Covers the owner and takes its clicks.
	local scrim = CreateFrame("Frame", nil, parent)
	scrim:Hide()
	scrim:EnableMouse(true)
	scrim:EnableMouseWheel(true)
	scrim:SetScript("OnMouseWheel", function() end)
	scrim:SetScript("OnHide", function() self:OnHidden() end)
	local frame = CreateFrame("Frame", nil, scrim)
	frame:EnableMouse(true)
	frame:SetClampedToScreen(true) -- the window below can be narrower than the question, and at the edge of the screen
	self.scrim, self.frame = scrim, frame
	UI:RegisterRoot(scrim)
	self.scrimFill = scrim:CreateTexture(nil, "BACKGROUND")
	self.scrimFill:SetAllPoints(scrim)
	self.fill = frame:CreateTexture(nil, "BACKGROUND")
	self.fill:SetAllPoints(frame)
	self.edge = UI:CreateEdge(frame, "OVERLAY")
	self.outline = UI:CreateEdge(frame, "BACKGROUND")
	self.title = UI:CreateText(frame, "DialogTitle")
	self.title:SetWordWrap(true)
	self.text = UI:CreateText(frame, "DialogText")
	self.text:SetWordWrap(true)
	self.input = UI:CreateInput(frame, {
		onEnter = function() self:Press(self:PrimaryButton()) end,
		onEscape = function() self:Cancel() end,
	})
	self.input.focusArea = frame
	UI:Register(self, UI.ORDER_WINDOW)
end

function Dialog:CreateArea()
	self.area = UI:CreateTextArea(self.frame, {readOnly = true, selectAll = true, onEscape = function() self:Cancel() end})
end

-- ####################################################################################################################
-- ##### Showing ######################################################################################################
-- ####################################################################################################################

--- Ask something. Buttons stand at the right in the order given; one whose onClick returns false keeps the dialog open.
--- With `input` there is a field, its text goes to onClick and Enter presses the Primary button. Escape cancels, and so does
--- closing the owner. `area` is a long text for the player to copy; it is selected already. An owner that is not on the screen cannot ask: the dialog counts as cancelled at once.
---@param owner table @ a window of the toolkit or a frame
---@param options table @ {title?, text?, input = {value?, help?, maxLetters?}?, area = {value}?, buttons = {{text, style?, onClick = function(inputText)}}?, onCancel?}
function UI:ShowDialog(owner, options)
	Dialog:Show(owner, options)
end

function UI:HideDialog()
	Dialog:Hide()
end

function Dialog:PushEscape()
	UI:PushEscape(self, function() self:Cancel() end)
end

function Dialog:Show(owner, options)
	-- Keeping what is typed elsewhere can ask a question of its own, which this dialog leaves no room for.
	local before = self.open and self.options
	UI:ClearFocus()
	if self.open and self.options ~= before then self:Cancel() end
	-- One dialog may open the next: the first one is over, and nobody cancelled it.
	self:Hide()
	-- A window that fades out is still visible, but no longer shown.
	local shown = owner:IsShown()
	owner = owner.frame or owner
	if not shown or not owner:IsVisible() then
		if options.onCancel then options.onCancel() end
		return
	end
	if not self.scrim then self:Create(owner) end
	UI:Wake(self.scrim)
	self.owner, self.options = owner, options
	self.specs = options.buttons or {{text = UI:String("OK"), style = "Primary"}}
	local scrim = self.scrim
	scrim:SetParent(owner)
	scrim:SetFrameStrata(owner:GetFrameStrata())
	scrim:SetFrameLevel(owner:GetFrameLevel() + LEVEL)
	scrim:ClearAllPoints()
	scrim:SetAllPoints(owner)
	self.frame:SetFrameLevel(scrim:GetFrameLevel() + 1)

	self.title:SetText(options.title or "")
	self.text:SetText(options.text or "")
	self.input.frame:SetShown(options.input ~= nil)
	if options.input then
		self.input.help:SetText(options.input.help or "")
		self.input.box:SetMaxLetters(options.input.maxLetters or 0)
		self.input:SetValue(options.input.value or "", true)
	end
	if options.area and not self.area then self:CreateArea() end
	if self.area then
		self.area.frame:SetShown(options.area ~= nil)
		self.area:SetValue(options.area and options.area.value, true)
	end
	for i, spec in ipairs(self.specs) do
		local button = self.buttons[i]
		if not button then
			button = UI:CreateButton(self.frame, {text = "", onClick = function(control) self:Press(control) end})
			self.buttons[i] = button
		end
		button.spec, button.style = spec, spec.style or "Plain"
		button:SetText(spec.text)
		button.frame:Show()
	end
	for i = #self.specs + 1, #self.buttons do self.buttons[i].frame:Hide() end

	self.open = true
	scrim:Show()
	-- Moving to another owner can change the scale, so the parts are drawn for it now.
	self.input:Style()
	for i = 1, #self.specs do self.buttons[i]:Style() end
	self:Style()
	self:PushEscape()
	if options.input then self.input:Focus() elseif options.area then self.area:SelectAll() end
end

--- Close it without calling anything.
function Dialog:Hide()
	if not self.open then return end
	self.open = false
	UI:ReleaseEscape(self)
	self.scrim:Hide()
	self.owner = nil
end

function Dialog:Cancel()
	if not self.open then return end
	local onCancel = self.options.onCancel
	self:Hide()
	if onCancel then onCancel() end
end

-- Hiding the owner cancels. Hiding the whole UI (Alt-Z) hides the owner too, but not by itself, and changes nothing.
function Dialog:OnHidden()
	if self.open and not self.owner:IsShown() then self:Cancel() end
end

---@param owner Frame? @ only when it covers this one
---@return boolean
function Dialog:IsShown(owner)
	return self.open == true and (owner == nil or self.owner == owner)
end

function Dialog:PrimaryButton()
	for i, spec in ipairs(self.specs) do
		if spec.style == "Primary" then return self.buttons[i] end
	end
	return self.buttons[#self.specs]
end

function Dialog:Press(button)
	if not self.open then return end
	local options, spec = self.options, button.spec
	local text = options.input and self.input:GetText() or nil
	if spec.onClick and spec.onClick(text) == false then
		if options.input and self.open then self.input:Focus() end
		return
	end
	-- The button may have shown another dialog, which must stay.
	if self.options == options then self:Hide() end
end

-- ####################################################################################################################
-- ##### Layout #######################################################################################################
-- ####################################################################################################################

function Dialog:Style()
	if not self.open then return end
	local theme = UI:Token("Controls", "Dialog")
	local frame, scrim = self.frame, self.scrim
	UI:Paint(self.scrimFill, theme.Scrim)
	UI:Paint(self.fill, theme.Fill)
	UI:PaintEdge(self.edge, theme.Edge)
	UI:PaintEdge(self.outline, theme.Outline)
	local pad, gap = Pixel:Snap(frame, theme.Pad), Pixel:Snap(frame, theme.Gap)
	local width = Pixel:Length(frame, self.options.area and theme.AreaWidth or theme.Width)
	local y = pad

	local function PlaceText(text)
		local filled = (text:GetText() or "") ~= ""
		text:SetShown(filled)
		if not filled then return end
		text:ClearAllPoints()
		text:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -y)
		text:SetWidth(width - 2 * pad)
		y = y + Pixel:Ceil(frame, text:GetStringHeight()) + gap
	end
	PlaceText(self.title)
	PlaceText(self.text)
	if self.options.input then
		self.input:SetWidth(width - 2 * pad)
		self.input.frame:ClearAllPoints()
		self.input.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -y)
		y = y + self.input.frame:GetHeight() + gap
	end
	if self.options.area then
		local area = self.area
		area.width, area.height = width - 2 * pad, theme.AreaHeight
		area:Style()
		area.frame:ClearAllPoints()
		area.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -y)
		y = y + area.frame:GetHeight() + gap
	end

	y = y + Pixel:Snap(frame, theme.ButtonTop)
	local x, height = pad, 0
	for i = #self.specs, 1, -1 do
		local button = self.buttons[i].frame
		button:ClearAllPoints()
		button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -x, -y)
		x = x + button:GetWidth() + Pixel:Snap(frame, theme.ButtonGap)
		height = max(height, button:GetHeight())
	end
	frame:SetSize(width, y + height + pad)
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", scrim, "TOPLEFT", Pixel:Center(frame, scrim:GetWidth(), width),
		-Pixel:Center(frame, scrim:GetHeight(), frame:GetHeight()))
end
