--- A scrolling area with a thin bar that hides when everything fits.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Pixel, Tween = UI.Pixel, UI.Tween

local abs, max, min = math.abs, math.max, math.min

-- A range this small is rounding, not content that does not fit.
local MIN_RANGE = 0.5
-- The bar sits above the content, however deep its frames are nested.
local BAR_LEVEL = 100

---@class UIScroll
---@field frame Frame @ the area to place
---@field child Frame @ the content's parent, as wide as the area
---@field onScroll function? @ called with the position whenever the area moves or changes its size
---@field passWheel boolean? @ while everything fits, the wheel is for what is around the area
local Scroll = {}
Scroll.__index = Scroll

-- ####################################################################################################################
-- ##### Creation #####################################################################################################
-- ####################################################################################################################

---@param parent Frame
---@return UIScroll
function UI:CreateScroll(parent)
	local frame = CreateFrame("Frame", nil, parent)
	local clip = CreateFrame("ScrollFrame", nil, frame)
	clip:SetAllPoints(frame)
	local child = CreateFrame("Frame", nil, clip)
	child:SetSize(1, 1)
	clip:SetScrollChild(child)

	local bar = CreateFrame("Frame", nil, frame)
	bar:EnableMouse(true)
	local thumb = CreateFrame("Frame", nil, bar)
	thumb:EnableMouse(true)

	local scroll = setmetatable({
		frame = frame, clip = clip, child = child, bar = bar, thumb = thumb,
		offset = 0, contentHeight = 0, barAlpha = 0,
		-- Keys for the two animations, which can run at the same time.
		moveKey = {frame = frame}, fadeKey = {frame = frame},
	}, Scroll)
	scroll.track = bar:CreateTexture(nil, "BACKGROUND")
	scroll.mark = thumb:CreateTexture(nil, "ARTWORK")

	frame:EnableMouseWheel(true)
	frame:SetScript("OnMouseWheel", function(_, delta) scroll:Step(-delta) end)
	frame:SetScript("OnSizeChanged", function() scroll:Layout() end)
	frame:SetScript("OnHide", function() scroll:EndDrag() end)

	bar:SetScript("OnEnter", function() scroll:SetHovered(true) end)
	bar:SetScript("OnLeave", function() scroll:SetHovered(false) end)
	bar:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then scroll:PageTowardsCursor() end
	end)
	thumb:SetScript("OnEnter", function() scroll:SetHovered(true) end)
	thumb:SetScript("OnLeave", function() scroll:SetHovered(false) end)
	thumb:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then scroll:BeginDrag() end
	end)
	thumb:SetScript("OnMouseUp", function() scroll:EndDrag() end)

	UI:Register(scroll, UI.ORDER_LAYOUT)
	scroll:Style()
	return scroll
end

-- ####################################################################################################################
-- ##### Content and Position #########################################################################################
-- ####################################################################################################################

--- How far the content can scroll; 0 when it fits.
---@return number
function Scroll:GetRange()
	local range = self.contentHeight - self.frame:GetHeight()
	return range > MIN_RANGE and range or 0
end

--- Tell the area how tall its content is. Call it after every layout of the content.
---@param height number
function Scroll:SetContentHeight(height)
	self.contentHeight = height
	self:Layout()
end

---@return number
function Scroll:GetOffset()
	return self.offset
end

function Scroll:Apply(offset)
	self.offset = max(0, min(offset, self:GetRange()))
	self.clip:SetVerticalScroll(Pixel:Snap(self.clip, self.offset))
	self:PlaceThumb()
	if self.onScroll then self.onScroll(self.offset) end
end

---@param offset number
---@param animate boolean?
function Scroll:ScrollTo(offset, animate)
	offset = max(0, min(offset, self:GetRange()))
	self.target = offset
	if not animate then
		Tween:Stop(self.moveKey)
		return self:Apply(offset)
	end
	Tween:Play(self.moveKey, {
		from = self.offset, to = offset, duration = UI:Token("Time", "Scroll"),
		onUpdate = function(value) self:Apply(value) end,
	})
end

--- Scroll by wheel steps; positive is down. Fast steps add up instead of cutting each other short.
---@param steps number
function Scroll:Step(steps)
	if self:GetRange() == 0 then return end
	local from = Tween:IsPlaying(self.moveKey) and self.target or self.offset
	self:ScrollTo(from + steps * UI:Token("Controls", "Scroll", "Step"), true)
	self:Flash()
end

--- Scroll just far enough to show a part of the content.
---@param top number @ distance from the top of the content
---@param height number
function Scroll:Reveal(top, height)
	local view = self.frame:GetHeight()
	if top < self.offset then
		self:ScrollTo(top)
	elseif top + height > self.offset + view then
		self:ScrollTo(top + height - view)
	end
end

-- ####################################################################################################################
-- ##### Bar ##########################################################################################################
-- ####################################################################################################################

function Scroll:Style()
	local theme = UI:Token("Controls", "Scroll")
	local bar, frame = self.bar, self.frame
	bar:SetFrameLevel(frame:GetFrameLevel() + BAR_LEVEL)
	self.thumb:SetFrameLevel(bar:GetFrameLevel() + 1)
	bar:ClearAllPoints()
	bar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	bar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	bar:SetWidth(Pixel:Length(bar, theme.Zone))
	self:PaintBar()
	self:SetBarAlpha(self:IsActive() and 1 or theme.IdleAlpha)
	self:Layout()
end

-- The visible bar grows towards the content while it is used.
function Scroll:PaintBar()
	local theme = UI:Token("Controls", "Scroll")
	local bar = self.bar
	local active = self.hovered or self.dragging
	local width = Pixel:Length(bar, active and theme.HoverSize or theme.Size)
	local inset = Pixel:Snap(bar, theme.Inset)
	self.track:ClearAllPoints()
	self.track:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -inset, -inset)
	self.track:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -inset, inset)
	self.track:SetWidth(width)
	self.mark:ClearAllPoints()
	self.mark:SetPoint("TOPRIGHT", self.thumb, "TOPRIGHT", -inset, 0)
	self.mark:SetPoint("BOTTOMRIGHT", self.thumb, "BOTTOMRIGHT", -inset, 0)
	self.mark:SetWidth(width)
	UI:Paint(self.track, theme.Track)
	UI:Paint(self.mark, active and theme.ThumbActive or theme.Thumb)
end

--- Fit the content's width, the thumb and the position to the area.
function Scroll:Layout()
	local frame = self.frame
	self.child:SetSize(max(1, frame:GetWidth()), max(1, self.contentHeight))
	local range = self:GetRange()
	self.bar:SetShown(range > 0)
	if self.passWheel then frame:EnableMouseWheel(range > 0) end
	if range > 0 then
		local theme = UI:Token("Controls", "Scroll")
		local inset = Pixel:Snap(frame, theme.Inset)
		self.trackLength = max(1, frame:GetHeight() - 2 * inset)
		self.thumbLength = min(self.trackLength, Pixel:Length(frame,
			max(theme.MinThumb, self.trackLength * frame:GetHeight() / self.contentHeight)))
		self.thumb:SetSize(self.bar:GetWidth(), self.thumbLength)
	end
	self:Apply(self.offset)
end

function Scroll:PlaceThumb()
	local range = self:GetRange()
	if range == 0 or not self.thumbLength then return end
	local bar = self.bar
	local travel = self.trackLength - self.thumbLength
	local top = Pixel:Snap(bar, UI:Token("Controls", "Scroll", "Inset") + travel * self.offset / range)
	self.thumb:ClearAllPoints()
	self.thumb:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, -top)
end

function Scroll:SetBarAlpha(alpha)
	self.barAlpha = alpha
	self.bar:SetAlpha(alpha)
end

function Scroll:FadeBar(alpha)
	if abs(self.barAlpha - alpha) < 0.01 then
		Tween:Stop(self.fadeKey)
		return self:SetBarAlpha(alpha)
	end
	Tween:Play(self.fadeKey, {
		from = self.barAlpha, to = alpha, duration = UI:Token("Time", "Fade"),
		onUpdate = function(value) self:SetBarAlpha(value) end,
	})
end

function Scroll:IsActive()
	return self.hovered or self.dragging or (self.flashes or 0) > 0
end

--- Brighten the bar for a moment, after scrolling with the wheel.
function Scroll:Flash()
	self.flashes = (self.flashes or 0) + 1
	self:FadeBar(1)
	C_Timer.After(UI:Token("Controls", "Scroll", "Linger"), function()
		self.flashes = self.flashes - 1
		self:Settle()
	end)
end

function Scroll:Settle()
	self:FadeBar(self:IsActive() and 1 or UI:Token("Controls", "Scroll", "IdleAlpha"))
end

function Scroll:SetHovered(hovered)
	self.hovered = hovered
	self:PaintBar()
	self:Settle()
end

-- ####################################################################################################################
-- ##### Mouse ########################################################################################################
-- ####################################################################################################################

-- The pointer's distance from the top of the bar, in the bar's units.
function Scroll:CursorInBar()
	local _, y = GetCursorPosition()
	return (self.bar:GetTop() or 0) - y / self.bar:GetEffectiveScale()
end

function Scroll:PageTowardsCursor()
	local view = self.frame:GetHeight()
	local thumbTop = self.bar:GetTop() - self.thumb:GetTop()
	self:ScrollTo(self.offset + (self:CursorInBar() < thumbTop and -view or view), true)
end

function Scroll:BeginDrag()
	local range = self:GetRange()
	if range == 0 then return end
	self.dragging = true
	Tween:Stop(self.moveKey)
	local startCursor, startOffset = self:CursorInBar(), self.offset
	self.thumb:SetScript("OnUpdate", function()
		-- The button can be released outside the game window, where no OnMouseUp arrives.
		if not IsMouseButtonDown("LeftButton") then return self:EndDrag() end
		local travel = self.trackLength - self.thumbLength
		if travel <= 0 then return end
		self:Apply(startOffset + (self:CursorInBar() - startCursor) * self:GetRange() / travel)
	end)
	self:PaintBar()
	self:Settle()
end

function Scroll:EndDrag()
	if not self.dragging then return end
	self.dragging = false
	self.thumb:SetScript("OnUpdate", nil)
	self:PaintBar()
	self:Settle()
end
