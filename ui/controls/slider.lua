--- A slider with a field that shows its value and takes a typed one.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Pixel = UI.Pixel

local floor, format, max, min, tonumber, type = math.floor, string.format, math.max, math.min, tonumber, type

---@class UISlider
---@field frame Frame
---@field field UIInput
local Slider = {}
Slider.__index = Slider

-- How many decimals a step needs: 0.05 needs two.
local function Decimals(step)
	if not step then return 2 end
	for decimals = 0, 4 do
		local scaled = step * 10 ^ decimals
		if math.abs(scaled - floor(scaled + 0.5)) < 1e-6 then return decimals end
	end
	return 4
end

-- ####################################################################################################################
-- ##### Creation #####################################################################################################
-- ####################################################################################################################

--- onChange is called for every new value, also while dragging. onCommit is called once the player is done: the thumb was
--- released, or a number was typed. The track covers min to max; a typed value may go as far as bigMin and bigMax.
--- With `dragStep` the thumb moves in larger steps than a typed value is rounded to.
--- The mouse wheel is left alone, so scrolling a page never changes a value.
---@param parent Frame
---@param options table @ {min, max, step?, dragStep?, value?, bigMin?, bigMax?, percent?, format = string|function(value), width?, onChange = function(value), onCommit = function(value)}
---@return UISlider
function UI:CreateSlider(parent, options)
	local frame = CreateFrame("Frame", nil, parent)
	local zone = CreateFrame("Frame", nil, frame)
	zone:EnableMouse(true)
	local slider = setmetatable({
		frame = frame, zone = zone, options = options, enabled = true, width = options.width,
		min = options.min or 0, max = options.max or 1, step = options.step,
	}, Slider)
	slider.track = zone:CreateTexture(nil, "BACKGROUND")
	slider.filled = zone:CreateTexture(nil, "BORDER")
	slider.thumb = zone:CreateTexture(nil, "ARTWORK")
	slider.field = UI:CreateInput(frame, {
		numeric = true, align = "CENTER", width = UI:Token("Controls", "Slider", "FieldWidth"), pad = 4,
		format = function(value) return slider:Format(value) end,
		parse = function(text)
			local value = UI:ParseNumber(text)
			return value and slider:Round(options.percent and value / 100 or value, true)
		end,
		onCommit = function(value) slider:Typed(value) end,
	})

	zone:SetScript("OnEnter", function() slider.hovered = true slider:Paint() end)
	zone:SetScript("OnLeave", function() slider.hovered = false slider:Paint() end)
	zone:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then slider:BeginDrag() end
	end)
	zone:SetScript("OnMouseUp", function() slider:EndDrag() end)
	zone:SetScript("OnHide", function()
		slider.hovered = false
		slider:EndDrag()
		slider:Paint()
	end)

	slider:SetValue(options.value or slider.min)
	-- After the field, so it is restyled before the slider measures it.
	UI:Register(slider)
	slider:Style()
	return slider
end

-- ####################################################################################################################
-- ##### Drawing ######################################################################################################
-- ####################################################################################################################

function Slider:Style()
	local theme = UI:Token("Controls", "Slider")
	local frame, zone = self.frame, self.zone
	self.field:SetWidth(theme.FieldWidth)
	local fieldFrame = self.field.frame
	local gap = Pixel:Snap(frame, theme.Gap)
	local trackWidth = Pixel:Length(frame, self.width and (self.width - theme.FieldWidth - theme.Gap) or theme.TrackWidth)
	local height = fieldFrame:GetHeight()
	frame:SetSize(trackWidth + gap + fieldFrame:GetWidth(), height)
	zone:ClearAllPoints()
	zone:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	zone:SetSize(trackWidth, height)
	fieldFrame:ClearAllPoints()
	fieldFrame:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)

	local size = Pixel:Length(frame, theme.TrackSize)
	local top = Pixel:Center(frame, height, size)
	self.track:ClearAllPoints()
	self.track:SetPoint("TOPLEFT", zone, "TOPLEFT", 0, -top)
	self.track:SetSize(trackWidth, size)
	self.filled:ClearAllPoints()
	self.filled:SetPoint("TOPLEFT", zone, "TOPLEFT", 0, -top)
	self.filled:SetHeight(size)
	Pixel:Size(self.thumb, theme.ThumbSize)
	self:Paint()
	self:Place()
end

function Slider:Paint()
	local theme = UI:Token("Controls", "Slider")
	local active = self.enabled and (self.hovered or self.dragging)
	UI:Paint(self.track, theme.Track)
	UI:Paint(self.thumb, active and theme.ThumbHover or theme.Thumb)
	self.zone:SetAlpha(self.enabled and 1 or UI:Token("Controls", "DisabledAlpha"))
end

-- Put the thumb where the value is. A typed value outside the track's range rests at its end.
function Slider:Place()
	local zone, thumb = self.zone, self.thumb
	local span = self.max - self.min
	local share = span > 0 and max(0, min(1, (self.value - self.min) / span)) or 0
	local left = Pixel:Snap(zone, (zone:GetWidth() - thumb:GetWidth()) * share)
	thumb:ClearAllPoints()
	thumb:SetPoint("TOPLEFT", zone, "TOPLEFT", left, -Pixel:Center(zone, zone:GetHeight(), thumb:GetHeight()))
	self.filled:SetWidth(max(Pixel:Unit(zone), left))
	UI:Paint(self.filled, left > 0 and UI:Token("Controls", "Slider", "Fill"))
end

-- ####################################################################################################################
-- ##### Value ########################################################################################################
-- ####################################################################################################################

-- The nearest step counted from min, within the range. The ends are always reachable, even if no step falls on them.
function Slider:Round(value, typed)
	local low = typed and self.options.bigMin or self.min
	local high = typed and self.options.bigMax or self.max
	if value <= low then return low end
	if value >= high then return high end
	local step = not typed and self.options.dragStep or self.step
	if step and step > 0 then
		value = self.min + floor((value - self.min) / step + 0.5) * step
		value = max(low, min(high, value))
	end
	-- 0.1 + 0.2 is not 0.3; ten digits are plenty and drop the noise.
	return tonumber(format("%.10g", value))
end

function Slider:Format(value)
	local style = self.options.format
	if type(style) == "function" then return style(value) or UI:FormatNumber(value) end
	if style then return format(style, value) end
	if self.options.percent then
		return format("%." .. Decimals((self.step or 0.01) * 100) .. "f%%", value * 100)
	end
	local decimals = Decimals(self.step)
	-- A value from elsewhere may be finer than the step; showing it rounded would hide that.
	if self.step and format("%.4f", value) ~= format("%.4f", tonumber(format("%." .. decimals .. "f", value))) then
		return UI:FormatNumber(value)
	end
	return format("%." .. decimals .. "f", value)
end

---@return number
function Slider:GetValue()
	return self.value
end

--- Show a value as it is, also one between steps or outside the range. Ignored while the player drags.
---@param value number
function Slider:SetValue(value)
	if self.dragging then return end
	self.value = value
	self.field:SetValue(value)
	if self.track:GetWidth() > 0 then self:Place() end
end

--- Change the range; the value stays.
---@param low number
---@param high number
---@param step number?
function Slider:SetRange(low, high, step)
	self.min, self.max, self.step = low, high, step
	self:Style()
end

--- The width of the track and the field together.
---@param width number
function Slider:SetWidth(width)
	self.width = width
	self:Style()
end

function Slider:Change(value)
	if value == self.value then return end
	self.value = value
	self.field:SetValue(value, true)
	self:Place()
	if self.options.onChange then self.options.onChange(value) end
end

function Slider:Typed(value)
	self.value = value
	self:Place()
	if self.options.onChange then self.options.onChange(value) end
	if self.options.onCommit then self.options.onCommit(value) end
end

-- ####################################################################################################################
-- ##### Dragging #####################################################################################################
-- ####################################################################################################################

-- The pointer's distance from the left end of the track.
function Slider:CursorInZone()
	local zone = self.zone
	return GetCursorPosition() / zone:GetEffectiveScale() - (zone:GetLeft() or 0)
end

function Slider:FollowCursor()
	local x = self:CursorInZone()
	-- Taking hold of the thumb changes nothing yet, wherever it was taken.
	if x == self.grabbedAt then return end
	self.grabbedAt = nil
	local half = self.thumb:GetWidth() / 2
	local share = (x - self.grabOffset - half) / max(1, self.zone:GetWidth() - 2 * half)
	self:Change(self:Round(self.min + max(0, min(1, share)) * (self.max - self.min)))
end

function Slider:BeginDrag()
	if not self.enabled or self.dragging then return end
	-- A half-typed number is committed first, or it would come back over the dragged one.
	self.field:ClearFocus()
	self.dragging = true
	self.dragStart = self.value
	-- On the thumb the pointer keeps its place on it; anywhere else the thumb jumps under the pointer.
	local x, thumb = self:CursorInZone(), self.thumb
	local left = (thumb:GetLeft() or 0) - (self.zone:GetLeft() or 0)
	local onThumb = x >= left and x <= left + thumb:GetWidth()
	self.grabOffset = onThumb and x - left - thumb:GetWidth() / 2 or 0
	self.grabbedAt = onThumb and x or nil
	self.zone:SetScript("OnUpdate", function()
		-- The button can be released outside the game window, where no OnMouseUp arrives.
		if not IsMouseButtonDown("LeftButton") then return self:EndDrag() end
		self:FollowCursor()
	end)
	self:Paint()
	self:FollowCursor()
end

function Slider:EndDrag()
	if not self.dragging then return end
	self.dragging = false
	self.zone:SetScript("OnUpdate", nil)
	self:Paint()
	if self.value ~= self.dragStart and self.options.onCommit then self.options.onCommit(self.value) end
end

---@param enabled boolean
function Slider:SetEnabled(enabled)
	self.enabled = enabled and true or false
	if not self.enabled then self:EndDrag() end
	self.field:SetEnabled(self.enabled)
	self:Paint()
end
