--- The dock in the shape of an arrow, the other choice for `shape`: a strip along the top of the screen, a bar that hangs from it with the buttons, and
--- in the middle a head like a slim diamond with a fire of small sparks in it, in place of the clock. The time is at the right end of the strip.
---
--- The frame of the dock is only the row with the buttons, as it is with the other shape, so whatever stands on it knows nothing of the arrow. What is
--- drawn here lies behind it and is not protected. The head is the button of the clock: it only got a larger area for the mouse.
---
--- All measures are in units of the dock, from the top of the screen and from its middle. The textures have them too, see tools/textures.lua.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local Dock = LUIm:GetModule("Dock") ---@type LUImDock

local CreateFrame, abs, floor, ipairs, max, min, pairs, sin, sqrt = CreateFrame, math.abs, math.floor, ipairs, math.max, math.min, pairs, math.sin, math.sqrt

local MEDIA = "Interface\\AddOns\\" .. LUIm.name .. "\\media\\dock\\"

local STRIP = 17 -- height of the strip beside the bar
local ROW = 5 -- where the buttons begin; above them is only the thin line of the experience
local TIP_SIZE, END_SIZE = 96, 64 -- of the two textures the lower edge is made of
local END_START = 6 -- so much of the end is still straight and lies below the buttons
local BOTTOM = 36 -- lower edge of the bar beside the head
local HEAD_WIDTH, HEAD_HEIGHT = 56, 68
local HEAD_BOTTOM, HEAD_HALF = 64, 24 -- where the tip ends, and half of the width there is something to see
local CLOCK_EDGE, CLOCK_FONT = 12, 11 -- space beside the time
local DROP = 3 -- so much lower is what is written on the strip while the line of the experience is above it
local GAP = 6

local FILL = {0.078, 0.102, 0.125} -- where it is brightest
local HEAD_FILL = {0.027, 0.039, 0.051}

-- The fire: every part rises from the tip and winds slowly around the middle of the head, like the stars of a galaxy. The sizes are of the
-- textures, which are mostly glow.
local TIP = 60 -- where the fire begins
local STEPS = 6 -- straight pieces of the way of a part
local WISPS = {count = 14, file = "wisp", least = 12, most = 22, short = 15, long = 24, bright = 0.45, white = 0, lowest = 22, highest = 46, edge = 0.3}
local SPARKS = {count = 64, file = "spark", least = 2.4, most = 6.5, short = 12, long = 22, bright = 1, white = 0.7, lowest = 20, highest = 54, edge = 0.15}
-- Half of the width of the head, by the height above the tip.
local INSIDE = {{0, 0}, {6, 3}, {14, 10}, {22, 16}, {28, 20.5}, {32, 20.5}, {40, 13}, {48, 6}, {55, 0}}

-- The bands in the lower corners: parts of two textures that are 192 wide and high in these units.
local CORNERS = 192
local HOOK_WIDTH, HOOK_HEIGHT, HOOK_TOP = 32, 64, 256 -- the last one: from the bottom of the screen
local BEND, BEND_LEFT, BEND_TOP = 72, 66, 84 -- the second one: in the texture; on the screen it begins at the edge
local STEP_WIDTH, STEP_HEIGHT, STEP_LEFT, STEP_TOP, STEP_FROM = 96, 45, 392, 45, 96 -- the last one: in the texture
local TAIL = 640 -- where the band has faded, at the latest in the middle of the screen
local LINE_X, LINE_Y = 17.25, 30.75 -- edges of the line beside the screen and above its bottom, which are to be sharp

--- The least width of a side of the dock, so that the pieces of the arrow have room; the width of its middle; and how far the row is below the edge.
Dock.ARROW_SIDE, Dock.ARROW_MIDDLE, Dock.ARROW_TOP = 64, 76, ROW
--- How much wider than its row the arrow is, both sides together.
Dock.ARROW_ENDS = 2 * (END_SIZE - END_START)

-- ####################################################################################################################
-- ##### Drawing ######################################################################################################
-- ####################################################################################################################

local function CreatePart(parent, file, layer, coord)
	local part = parent:CreateTexture(nil, layer)
	part:SetTexture(MEDIA .. file .. ".tga")
	-- The pieces have to meet: without this the client moves each of them to whole pixels by itself, which makes steps in the lines.
	part:SetSnapToPixelGrid(false)
	part:SetTexelSnappingBias(0)
	if coord then part:SetTexCoord(coord[1], coord[2], coord[3], coord[4]) end
	return part
end

-- A piece of a texture from `left` to `right`, or turned around for the other side.
local function Cut(side, left, right, top, bottom)
	if side > 0 then return {left, right, top or 0, bottom or 1} end
	return {right, left, top or 0, bottom or 1}
end

local function Fade(texture, side, r, g, b, inner, outer)
	local low, high = CreateColor(r, g, b, inner), CreateColor(r, g, b, outer)
	if side < 0 then low, high = high, low end
	texture:SetGradient("HORIZONTAL", low, high)
end

-- Half of the arrow in two layers: its surface, and the line along its lower edge. What is stretched has one column of the texture beside it.
local function CreateSide(arrow, side)
	local parts = {side = side}
	for name, layer in pairs({fill = "BACKGROUND", line = "BORDER"}) do
		local file = "end" .. name
		local column = name == "fill" and 0.5 / 64 or 0.5 / 128
		parts[name] = {
			tip = CreatePart(arrow, "tip" .. name, layer, Cut(side, 0, 1)),
			middle = CreatePart(arrow, file, layer, Cut(side, column, column)),
			rise = CreatePart(arrow, file, layer, Cut(side, 0, 1)),
			strip = CreatePart(arrow, file, layer, Cut(side, 1 - column, 1 - column)),
		}
	end
	return parts
end

local function PlaceSide(arrow, parts, half)
	local side, rise = parts.side, half - END_START
	local function Place(part, from, to, height)
		part:ClearAllPoints()
		part:SetPoint(side > 0 and "TOPLEFT" or "TOPRIGHT", arrow, "TOP", side * from, 0)
		if to then
			part:SetSize(max(1, to - from), height)
		else
			part:SetPoint(side > 0 and "TOPRIGHT" or "TOPLEFT", arrow, side > 0 and "TOPRIGHT" or "TOPLEFT", 0, 0)
			part:SetHeight(height)
		end
	end
	for _, name in ipairs({"fill", "line"}) do
		Place(parts[name].tip, 0, TIP_SIZE, TIP_SIZE)
		Place(parts[name].middle, TIP_SIZE, rise, END_SIZE)
		Place(parts[name].rise, rise, rise + END_SIZE, END_SIZE)
		Place(parts[name].strip, rise + END_SIZE, nil, END_SIZE)
	end
end

-- ##### Fire #########################################################################################################

local function GetInside(height)
	for i = 2, #INSIDE do
		local from, to = INSIDE[i - 1], INSIDE[i]
		if height <= to[1] then return from[2] + (to[2] - from[2]) * (height - from[1]) / (to[1] - from[1]) end
	end
	return 0
end

-- One part of the fire. The client moves it without any code of LUIm; it is dark at both ends of its way, so the jump back is not seen.
local function CreateEmber(head, kind, random)
	local size = kind.least + (kind.most - kind.least) * random() ^ 2 -- mostly small ones
	local ember = CreatePart(head, kind.file, "ARTWORK")
	ember:SetBlendMode("ADD")
	ember:SetSize(size, size)
	ember.bright, ember.white = kind.bright * (0.55 + 0.45 * random()), kind.white * random() ^ 2

	-- Those in the middle rise higher, which gives the fire its shape.
	local aside, turn, twist = sqrt(random()), random() * 6.28, (0.7 + 0.6 * random()) * 6.28
	local start = size * 0.5 + 6 * random()
	local top = kind.lowest + (kind.highest - kind.lowest) * random() ^ 0.7 * (1 - 0.3 * aside)
	local function GetPlace(step)
		local height = start + (top - start) * (step / STEPS) ^ 0.8 -- it slows down on its way
		local room = max(0, GetInside(height) - size * kind.edge)
		return room * aside * sin(turn + twist * height / TIP), height
	end
	local x, y = GetPlace(0)
	ember:SetPoint("CENTER", head, "TOP", x, y - TIP)

	local group = ember:CreateAnimationGroup()
	local time = kind.short + (kind.long - kind.short) * random()
	for step = 1, STEPS do
		local move = group:CreateAnimation("Translation")
		local nextX, nextY = GetPlace(step)
		move:SetOffset(nextX - x, nextY - y)
		move:SetDuration(time / STEPS)
		move:SetOrder(step)
		x, y = nextX, nextY
		if step == 1 or step == STEPS then
			local fade = group:CreateAnimation("Alpha")
			fade:SetFromAlpha(step == 1 and 0 or 1)
			fade:SetToAlpha(step == 1 and 1 or 0)
			fade:SetDuration(time / STEPS)
			fade:SetOrder(step)
		end
	end
	group:SetLooping("REPEAT")
	ember.group, ember.offset = group, time * random() -- all of them are on their way when the fire is first seen
	return ember
end

local function CreateFlame(head)
	local seed = 11
	local function Random() -- the same fire for everybody
		seed = (seed * 16807) % 2147483647
		return seed / 2147483647
	end
	local flame = {}
	for _, kind in ipairs({WISPS, SPARKS}) do
		for _ = 1, kind.count do flame[#flame + 1] = CreateEmber(head, kind, Random) end
	end
	local function Play()
		for _, ember in ipairs(flame) do ember.group:Play(false, ember.offset) end
	end
	-- Nothing runs while it cannot be seen.
	head:SetScript("OnShow", Play)
	head:SetScript("OnHide", function()
		for _, ember in ipairs(flame) do ember.group:Stop() end
	end)
	if head:IsVisible() then Play() end
	return flame
end

local function CreateHead(clock)
	local head = CreateFrame("Frame", nil, clock)
	head:SetFrameLevel(Dock.frame:GetFrameLevel() + 10) -- above the progress bars, which go through behind it
	head:SetSize(HEAD_WIDTH, HEAD_HEIGHT)
	head:SetPoint("TOP", clock, "TOP", 0, ROW)
	head.fill = CreatePart(head, "headfill", "BACKGROUND")
	head.fill:SetVertexColor(HEAD_FILL[1], HEAD_FILL[2], HEAD_FILL[3], 1)
	head.glow = CreatePart(head, "headglow", "BORDER")
	head.heat = CreatePart(head, "headheat", "OVERLAY")
	head.heat:SetBlendMode("ADD")
	head.line = CreatePart(head, "headline", "OVERLAY")
	for _, part in ipairs({head.fill, head.glow, head.heat, head.line}) do part:SetAllPoints(head) end
	head.flame = CreateFlame(head)
	return head
end

-- ##### Corners ######################################################################################################

-- Two layers, as the arrow has: a dark band, and the line along its inner edge with a faint one along the outer edge.
local function CreateCorner(corners, side, name, layer)
	local function Part(left, right, top, bottom)
		return CreatePart(corners, "corner" .. name, layer, Cut(side, left / CORNERS, right / CORNERS, top / CORNERS, bottom / CORNERS))
	end
	local texel = CORNERS / 512
	local down, right = HOOK_HEIGHT - texel / 2, BEND_LEFT + BEND - texel / 2
	return {
		side = side, name = name,
		hook = Part(0, HOOK_WIDTH, 0, HOOK_HEIGHT),
		upright = Part(0, HOOK_WIDTH, down, down),
		bend = Part(BEND_LEFT, BEND_LEFT + BEND, 0, BEND),
		flat = Part(right, right, 0, BEND),
		step = Part(0, STEP_WIDTH, STEP_FROM, STEP_FROM + STEP_HEIGHT),
		tail = Part(STEP_WIDTH - texel / 2, STEP_WIDTH - texel / 2, STEP_FROM, STEP_FROM + STEP_HEIGHT),
	}
end

local function PlaceCorner(corners, parts)
	local side = parts.side
	local point = side > 0 and "TOPLEFT" or "TOPRIGHT"
	local corner = side > 0 and "BOTTOMLEFT" or "BOTTOMRIGHT"
	local function Place(part, x, y, width, height)
		part:ClearAllPoints()
		part:SetPoint(point, corners, corner, side * x, y)
		part:SetSize(max(1, width), height)
	end
	-- On a narrow screen the line is shorter, so that both do not meet.
	local shift = max(0, TAIL - UIParent:GetWidth() / 2)
	local step = max(BEND, STEP_LEFT - shift)
	Place(parts.hook, 0, HOOK_TOP, HOOK_WIDTH, HOOK_HEIGHT)
	Place(parts.upright, 0, HOOK_TOP - HOOK_HEIGHT, HOOK_WIDTH, HOOK_TOP - HOOK_HEIGHT - BEND_TOP)
	Place(parts.bend, 0, BEND_TOP, BEND, BEND)
	Place(parts.flat, BEND, BEND_TOP, step - BEND, BEND)
	Place(parts.step, step, STEP_TOP, STEP_WIDTH, STEP_HEIGHT)
	Place(parts.tail, step + STEP_WIDTH, STEP_TOP, TAIL - STEP_LEFT - STEP_WIDTH, STEP_HEIGHT)
end

local function PaintCorner(parts, r, g, b, opacity)
	local side = parts.side
	for _, name in ipairs({"hook", "upright", "bend"}) do parts[name]:SetVertexColor(r, g, b, opacity) end
	Fade(parts.flat, side, r, g, b, opacity, 0.8 * opacity)
	Fade(parts.step, side, r, g, b, 0.8 * opacity, 0.6 * opacity)
	Fade(parts.tail, side, r, g, b, 0.6 * opacity, 0)
end

-- How far something has to be moved so that it begins with a whole pixel.
local function GetNudge(value, pixel) return (floor(value / pixel + 0.5) - value / pixel) * pixel end

-- They have the same size with every scale of the dock, and nothing else on the screen lies below them.
local function UpdateCorners(arrow, shown)
	local corners = arrow.corners
	if not corners then
		if not shown then return end
		corners = CreateFrame("Frame", nil, Dock.frame)
		corners:SetFrameStrata("BACKGROUND")
		corners:SetHeight(HOOK_TOP)
		corners.sides = {}
		for _, side in ipairs({1, -1}) do
			corners.sides[#corners.sides + 1] = CreateCorner(corners, side, "fill", "BACKGROUND")
			corners.sides[#corners.sides + 1] = CreateCorner(corners, side, "line", "BORDER")
		end
		arrow.corners = corners
	end
	corners:SetScale(1 / Dock.frame:GetScale())
	local _, height = GetPhysicalScreenSize()
	local pixel = 768 / height / UIParent:GetEffectiveScale()
	local x, y = GetNudge(LINE_X, pixel), GetNudge(LINE_Y, pixel)
	corners:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
	corners:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -x, y)
	for _, parts in ipairs(corners.sides) do PlaceCorner(corners, parts) end
	corners:SetShown(shown)
end

-- ####################################################################################################################
-- ##### Arrangement ##################################################################################################
-- ####################################################################################################################

--- Whether the dock has the shape of an arrow now. In a fight that can be another one than the settings say.
---@return boolean
function Dock:IsArrow() return self.shape == "arrow" end

--- How much lower what is written on the strip has to be, in units of the dock, so that the line of the experience does not cover it.
---@return number
function Dock:GetArrowDrop()
	local progress = self.progress
	return self:IsArrow() and progress and progress:IsShown() and DROP or 0
end

-- The time stands at the right end of the strip, or beside the map where that is in the way.
local function PlaceTime(arrow)
	local clock, scale = Dock.clock, Dock.frame:GetScale()
	local screen, x = UIParent:GetWidth(), 0
	local left, _, right, top = LUIm:GetModule("Minimap"):GetArea()
	if left and top > UIParent:GetHeight() - STRIP * scale and right > screen - 80 * scale and left > screen / 2 then x = (screen - left) / scale end
	arrow.clockEdge = x + CLOCK_EDGE
	clock.time:ClearAllPoints()
	clock.time:SetPoint("RIGHT", arrow, "TOPRIGHT", -arrow.clockEdge, -STRIP / 2 - Dock:GetArrowDrop())
end

--- Draw the arrow around the row of buttons, or take it away. The row has its size and its scale.
function Dock:ArrangeArrow()
	local arrow, on, clock = self.arrow, self:IsArrow(), self.clock
	if on and not arrow then
		arrow = CreateFrame("Frame", nil, self.frame)
		arrow:SetFrameStrata("BACKGROUND") -- the game and other addons have things at the top of the screen, which lie on the strip
		arrow:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
		arrow:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", 0, 0)
		arrow:SetHeight(TIP_SIZE)
		arrow.sides = {CreateSide(arrow, 1), CreateSide(arrow, -1)}
		self.arrow, self.head = arrow, CreateHead(clock)
	end
	if not arrow then return end
	arrow:SetShown(on)
	self.head:SetShown(on)
	clock.time:SetParent(on and self.head or clock) -- above the line of the experience, which reaches over the time while it is open
	-- The head reaches beyond the row; at its sides nothing is to be seen.
	local aside = on and (self.ARROW_MIDDLE - 2 * HEAD_HALF) / 2 or 0
	clock:SetHitRectInsets(aside, aside, on and -ROW or 0, on and clock:GetHeight() + ROW - HEAD_BOTTOM or 0)
	if on then
		for _, parts in ipairs(arrow.sides) do PlaceSide(arrow, parts, self.frame:GetWidth() / 2) end
		PlaceTime(arrow)
	else
		clock.time:ClearAllPoints()
		clock.time:SetPoint("CENTER", clock, "CENTER", 0, 0)
	end
	UpdateCorners(arrow, on and self.db.profile.corners)
end

--- The map has moved, or the line of the experience has come or gone: the time may have to give way.
function Dock:UpdateArrowTime()
	if self:IsArrow() and self.arrow then PlaceTime(self.arrow) end
end

--- The size of the letters of the time on the strip.
Dock.ARROW_FONT = CLOCK_FONT

--- How far from the right edge of the screen the time begins, in units of the dock, so that nothing else stands there.
---@param width number @ of the time
---@return number
function Dock:GetArrowClockSpace(width) return self.arrow.clockEdge + width + GAP end

--- How far the head reaches below the row of buttons.
---@return number
function Dock.GetHeadDepth() return HEAD_BOTTOM - ROW - Dock.frame:GetHeight() end

--- Where something on the screen has to begin to be below the head of the arrow and the bars that follow it. Everything is in units of UIParent, `x` from the middle.
---@param x number @ its own middle
---@param width number
---@return number? y @ below the upper edge of the screen; nothing when the arrow is not in the way
function Dock:GetClearance(x, width)
	if not self.enabled or not self:IsArrow() then return end
	local scale = self.frame:GetScale()
	if abs(x) - width / 2 >= HEAD_HALF * scale then return end
	return HEAD_BOTTOM * scale + GAP + (self.taken or 0)
end

--- What the arrow needs on the screen, beside the strip: the bar, and the head below it.
---@param add function @ see core/layouts.lua
---@param title string
---@param scale number
function Dock:AddArrowAreas(add, title, scale)
	local middle, top = UIParent:GetWidth() / 2, UIParent:GetHeight()
	local half = (self.frame:GetWidth() + self.ARROW_ENDS) / 2 * scale
	add(title, middle - half, top - BOTTOM * scale, middle + half, top)
	add(title, middle - HEAD_HALF * scale, top - HEAD_BOTTOM * scale, middle + HEAD_HALF * scale, top - BOTTOM * scale)
end

-- ####################################################################################################################
-- ##### Colors #######################################################################################################
-- ####################################################################################################################

--- The head shows whether the switches have something on, and whether the mouse is on it.
function Dock:PaintHead()
	local head = self.head
	if not head or not self:IsArrow() then return end
	local r, g, b = LUIm:GetAccent()
	local hovered, on = self.clock.hovered, #self.shown == 0
	for _, switch in ipairs(self.shown) do on = on or switch.feature.isOn() end
	local lit = hovered or on
	head.line:SetVertexColor(r, g, b, lit and 1 or 0.45)
	head.glow:SetVertexColor(r, g, b, hovered and 0.55 or on and 0.28 or 0.04)
	local heat = hovered and 1 or on and 0.9 or 0.3
	for _, ember in ipairs(head.flame) do
		local white, bright = ember.white, heat * ember.bright
		ember:SetVertexColor(r + (1 - r) * white, g + (1 - g) * white, b + (1 - b) * white, bright)
	end
	head.heat:SetVertexColor((1 + r) / 2, (1 + g) / 2, (1 + b) / 2, hovered and 0.75 or on and 0.45 or 0.12)
end

function Dock:PaintArrow()
	local arrow = self.arrow
	if not arrow or not self:IsArrow() then return end
	local r, g, b = LUIm:GetAccent()
	local opacity = min(1, self.db.profile.opacity)
	for _, parts in ipairs(arrow.sides) do
		local side = parts.side
		for _, part in pairs(parts.fill) do part:SetVertexColor(FILL[1], FILL[2], FILL[3], opacity) end
		parts.line.tip:SetVertexColor(r, g, b, 1)
		Fade(parts.line.middle, side, r, g, b, 1, 0.8)
		Fade(parts.line.rise, side, r, g, b, 0.8, 0.7)
		Fade(parts.line.strip, side, r, g, b, 0.7, 0.15)
	end
	if arrow.corners then
		for _, parts in ipairs(arrow.corners.sides) do
			if parts.name == "fill" then PaintCorner(parts, FILL[1], FILL[2], FILL[3], opacity) else PaintCorner(parts, r, g, b, 1) end
		end
	end
	self:PaintHead()
end
