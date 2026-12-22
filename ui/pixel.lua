--- Pixel grid: sizes and offsets rounded to whole screen pixels, so lines stay sharp at every UI scale.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI

---@class UIPixel
local Pixel = {}
UI.Pixel = Pixel

local floor, ceil, max = math.floor, math.ceil, math.max

-- The UI is 768 units high at scale 1, whatever the resolution.
local REFERENCE_HEIGHT = 768
-- Absorbs float noise, so 3.0000001 pixels are not rounded up to 4.
local EPSILON = 0.001

-- ####################################################################################################################
-- ##### Rounding #####################################################################################################
-- ####################################################################################################################

--- The size of one screen pixel in the units of a region.
---@param region Region
---@return number
function Pixel:Unit(region)
	local _, height = GetPhysicalScreenSize()
	local scale = region:GetEffectiveScale()
	if not height or height <= 0 or not scale or scale <= 0 then return 1 end
	return REFERENCE_HEIGHT / height / scale
end

--- Round an offset to whole pixels. Small offsets may become 0.
function Pixel:Snap(region, value)
	local unit = self:Unit(region)
	return floor(value / unit + 0.5) * unit
end

--- Round a size to whole pixels. Anything above 0 keeps at least one pixel.
function Pixel:Length(region, value)
	if value <= 0 then return 0 end
	local unit = self:Unit(region)
	return max(1, floor(value / unit + 0.5)) * unit
end

--- Round down: the space something has.
function Pixel:Floor(region, value)
	local unit = self:Unit(region)
	return floor(value / unit + EPSILON) * unit
end

--- Round up: the space something needs, a measured text for example.
function Pixel:Ceil(region, value)
	local unit = self:Unit(region)
	return ceil(value / unit - EPSILON) * unit
end

--- The offset that centers `inner` inside `outer`, on a whole pixel.
function Pixel:Center(region, outer, inner)
	return self:Floor(region, (outer - inner) / 2)
end

-- ####################################################################################################################
-- ##### Placement ####################################################################################################
-- ####################################################################################################################

function Pixel:Size(region, width, height)
	region:SetSize(self:Length(region, width), self:Length(region, height or width))
end

function Pixel:Point(region, point, relativeTo, relativePoint, x, y)
	region:SetPoint(point, relativeTo, relativePoint, self:Snap(region, x or 0), self:Snap(region, y or 0))
end

--- A font height that is a whole number of pixels. Fonts are shared by all frames, so UIParent's grid is used.
function Pixel:FontSize(size)
	return self:Length(UIParent, size)
end

-- ####################################################################################################################
-- ##### Scale Changes ################################################################################################
-- ####################################################################################################################

-- Dragging the UI scale slider fires these many times; draw once when it has settled.
local DELAY = 0.1
local pending = false
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("UI_SCALE_CHANGED")
watcher:RegisterEvent("DISPLAY_SIZE_CHANGED")
watcher:SetScript("OnEvent", function()
	if pending then return end
	pending = true
	C_Timer.After(DELAY, function()
		pending = false
		UI:RefreshTheme()
	end)
end)
