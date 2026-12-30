-- Draws the textures in media/. Run from the repository root after changing a formula: luajit tools/textures.lua
-- They are made for LUIm and look like the ones of LUI, whose files are not in here: see docs/dev/plans/unitframes-lui.md. All are grayscale
-- and get their color in the game.
local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt

local function Lerp(from, to, t) return from + (to - from) * t end
local function Byte(value) return string.char(floor(max(0, min(1, value)) * 255 + 0.5)) end
local function Word(value) return string.char(value % 256, floor(value / 256)) end

-- An uncompressed TGA with 32 bits, which every client reads. `shade` gets the column and the row, counted from the top left
-- corner, and returns brightness and alpha from 0 to 1.
local function Write(path, width, height, shade)
	local pixels = {}
	for y = height - 1, 0, -1 do -- the file starts at the bottom
		for x = 0, width - 1 do
			local gray, alpha = shade(x, y)
			pixels[#pixels + 1] = Byte(gray):rep(3) .. Byte(alpha)
		end
	end
	local file = assert(io.open(path, "wb"))
	file:write("\0\0\2" .. ("\0"):rep(9) .. Word(width) .. Word(height) .. "\32\8", table.concat(pixels))
	file:close()
	print(path)
end

-- The soft shadow, in the layout of the game's border files: eight tiles in a row, namely the edges left, right, top, bottom
-- and the corners top left, top right, bottom left, bottom right. The tiles of top and bottom lie on their side: their left
-- is the top of the edge.
local TILE = 16
local function WriteBorder(path, falloff)
	local function Shadow(depth) -- 0 outside, 1 at the frame
		return max(0, min(1, depth)) ^ falloff
	end
	Write(path, TILE * 8, TILE, function(column, y)
		local tile = floor(column / TILE)
		local u, v = (column % TILE + 0.5) / TILE, (y + 0.5) / TILE
		if tile == 0 or tile == 2 then return 1, Shadow(u) end
		if tile == 1 or tile == 3 then return 1, Shadow(1 - u) end
		-- Corners are round: what counts is the distance to the corner of the frame.
		local dx = (tile == 4 or tile == 6) and 1 - u or u
		local dy = (tile == 4 or tile == 5) and 1 - v or v
		return 1, Shadow(1 - sqrt(dx * dx + dy * dy))
	end)
end
WriteBorder("media/borders/glow.tga", 1.15)
-- The light around what is active: it falls off faster, like the one of a neon tube.
WriteBorder("media/borders/neon.tga", 2.2)

-- A neon angle, in the measures of core/style.lua, which also cuts straight lines out of it: two lines that meet at the top left, 2 thick
-- and 44 long, with their light 8 around them. The tube is even, the light starts weaker and falls off like the one above.
local NEON_PIXELS, NEON_SIZE, NEON_GLOW, NEON_THICK, NEON_LENGTH, NEON_LIGHT = 128, 64, 8, 2, 44, 0.7
Write("media/borders/neoncorner.tga", NEON_PIXELS, NEON_PIXELS, function(x, y)
	local pixel = NEON_SIZE / NEON_PIXELS
	local u, v = (x + 0.5) * pixel - NEON_GLOW, (y + 0.5) * pixel - NEON_GLOW
	local function Distance(width, height)
		local dx, dy = max(-u, u - width, 0), max(-v, v - height, 0)
		return sqrt(dx * dx + dy * dy)
	end
	local distance = min(Distance(NEON_LENGTH, NEON_THICK), Distance(NEON_THICK, NEON_LENGTH))
	if distance == 0 then return 1, 1 end
	return 1, NEON_LIGHT * max(0, 1 - distance / NEON_GLOW) ^ 2.2
end)

-- The edges of icons for the skin of Masque, in the measures of LUIm:CreateIcon: an edge of 2, around it a line of 1 and the shadow.
-- A skin is stretched to the button, so there is one for action buttons and one for auras. "iconframe" is the black part and
-- reaches beyond the button; "iconedge" is what gets a color and ends with it.
local EDGE, LINE, REACH = 2, 1, 3
local function WriteIconFrame(name, button, pixels)
	-- How much of a pixel lies between two borders, both measured outwards from the border of the button.
	local function Cover(depth, from, to, pixel)
		return max(0, min(1, (depth - from) / pixel + 0.5)) * max(0, min(1, (to - depth) / pixel + 0.5))
	end
	local function WritePart(part, size, alpha)
		local pixel = size / pixels
		Write("media/borders/" .. part .. name .. ".tga", pixels, pixels, function(x, y)
			local dx = math.abs((x + 0.5) * pixel - size / 2) - button / 2
			local dy = math.abs((y + 0.5) * pixel - size / 2) - button / 2
			return 1, alpha(dx, dy, pixel)
		end)
	end
	WritePart("iconedge", button, function(dx, dy, pixel) return Cover(max(dx, dy), -EDGE, pixel, pixel) end)
	WritePart("iconframe", button + 2 * REACH, function(dx, dy, pixel)
		-- The shadow is the one of glow.tga, 4 thick, of which 1 lies below the edge.
		local thick = REACH + 1
		local x, y = max(0, dx + 1), max(0, dy + 1)
		local shadow = max(0, 1 - sqrt(x * x + y * y) / thick) ^ 1.15
		return max(Cover(max(dx, dy), -EDGE, LINE, pixel), max(dx, dy) > -1 and shadow or 0)
	end)
end
WriteIconFrame("action", 45, 128)
WriteIconFrame("aura", 30, 64)

-- The icons of the dock: white strokes on a grid of 24, smoothed at their edges. A line is a list of corners. It is as wide as 2 of
-- the grid, or twice `half`, and has square ends, so that corners are full; with `round` they are round, for curves and dots.
local ICON, GRID = 32, 24
local function WriteIcon(name, lines)
	Write("media/icons/" .. name .. ".tga", ICON, ICON, function(x, y)
		local u, v = (x + 0.5) * GRID / ICON, (y + 0.5) * GRID / ICON
		local alpha = 0
		for _, line in ipairs(lines) do
			for i = 1, #line - 3, 2 do
				local fromX, fromY = line[i], line[i + 1]
				local dx, dy = line[i + 2] - fromX, line[i + 3] - fromY
				local length = sqrt(dx * dx + dy * dy)
				local along = ((u - fromX) * dx + (v - fromY) * dy) / length
				local across = math.abs((u - fromX) * dy - (v - fromY) * dx) / length
				local beyond = max(-along, along - length)
				local outside = max(across, beyond)
				if line.round and beyond > 0 then outside = sqrt(across * across + beyond * beyond) end
				outside = outside - (line.half or 1)
				alpha = max(alpha, min(1, 0.5 - outside * ICON / GRID))
			end
		end
		return 1, alpha
	end)
end

local CURVE = 24 -- pieces a curve is made of
-- Part of an ellipse. Angles are in degrees, clockwise from the right.
local function Arc(x, y, radiusX, radiusY, from, to)
	local line = {round = true}
	for i = 0, CURVE do
		local angle = math.rad(Lerp(from, to, i / CURVE))
		line[#line + 1] = x + radiusX * math.cos(angle)
		line[#line + 1] = y + radiusY * math.sin(angle)
	end
	return line
end
local function Dot(x, y, radius) return {x, y, x + 0.01, y, round = true, half = radius} end
local function Square(x, y) return {x, y, x + 6, y, x + 6, y + 6, x, y + 6, x, y} end

-- The switches.
WriteIcon("chat", {{3, 4, 21, 4, 21, 16, 11, 16, 6, 20, 6, 16, 3, 16, 3, 4}})
WriteIcon("damage", {{4, 20, 4, 12}, {10, 20, 10, 5}, {16, 20, 16, 9}, {3, 20, 21, 20}})
WriteIcon("raid", {Square(4, 4), Square(14, 4), Square(4, 14), Square(14, 14)})
WriteIcon("none", {{5, 5, 19, 19}, {5, 19, 19, 5}})
-- The play button at a quest: full, as it is drawn small.
WriteIcon("play", {{7, 4.5, 19, 12, 7, 19.5, 7, 4.5, round = true}, {9.5, 9, 9.5, 15, half = 2.3}, {13.5, 11.5, 13.5, 12.5, half = 2.2}, {15.5, 12, 15.51, 12, half = 1.3}})
WriteIcon("stop", {{12, 12, 12.01, 12, half = 6}})
-- A warning: who has the enemy's attention.
WriteIcon("threat", {{12, 3.5, 21.5, 20, 2.5, 20, 12, 3.5, round = true}, {12, 9.5, 12, 13.5, round = true, half = 1.2}, Dot(12, 17, 1.3)})
-- The menu.
WriteIcon("character", {Arc(12, 8, 4, 4, 0, 360), Arc(12, 21, 8, 7, 180, 360)})
WriteIcon("professions", {{10.5, 5.5, 18.5, 13.5, half = 2.6}, {4.5, 19.5, 13, 11, half = 1.3}})
WriteIcon("talents", {{10, 2, 14, 2, 14, 6, 10, 6, 10, 2}, {12, 6, 12, 10}, {5, 15, 12, 10, 19, 15, round = true},
	{3, 15, 7, 15, 7, 19, 3, 19, 3, 15}, {17, 15, 21, 15, 21, 19, 17, 19, 17, 15}})
WriteIcon("spellbook", {{12, 20, 9.5, 18.4, 7, 18.2, 4, 19, 4, 5, 7, 4.2, 9.5, 4.6, 12, 7, 14.5, 4.6, 17, 4.2, 20, 5, 20, 19, 17, 18.2, 14.5, 18.4, 12, 20,
	round = true}, {12, 7, 12, 20}})
WriteIcon("legacy", {{7, 10, 7, 4, 17, 4, 17, 10}, Arc(12, 10, 5, 5, 0, 180), {12, 15, 12, 20}, {9, 20, 15, 20}, Arc(7, 6, 4, 5, 90, 180), Arc(17, 6, 4, 5, 0, 90)})
WriteIcon("quests", {{12, 5.5, 12, 12.5, half = 2}, {12, 19, 12.01, 19, half = 2}})
WriteIcon("housing", {{3, 12, 12, 4, 21, 12, round = true}, {6, 11, 6, 20, 18, 20, 18, 11}, {12, 15, 12, 20}})
WriteIcon("guild", {{5, 3, 5, 21}, {5, 4, 19, 4, 16, 9, 19, 14, 5, 14}})
WriteIcon("finder", {Arc(12, 12, 8, 8, 0, 360), {12, 4, 12, 8}, {12, 16, 12, 20}, {4, 12, 8, 12}, {16, 12, 20, 12}})
WriteIcon("collections", {Dot(4.5, 11, 2.2), Dot(9, 5.5, 2.4), Dot(15, 5.5, 2.4), Dot(19.5, 11, 2.2),
	{9.5, 17.5, 12, 14.5, 14.5, 17.5, 9.5, 17.5, round = true, half = 2.8}})
WriteIcon("guide", {{6, 17, 6, 4, 19, 4, 19, 20, 6, 20}, Arc(6.5, 18.5, 1.5, 1.5, 90, 270), {7, 17, 19, 17}})
WriteIcon("shop", {{3, 4, 5.5, 4, 8, 15, 18, 15, 20, 8, 7, 8, round = true}, Dot(9, 19.5, 1.9), Dot(17, 19.5, 1.9)})
-- A backpack: the loop, a full flap with its buckle, the body and a strap at each side.
WriteIcon("bags", {Arc(12, 4.5, 2.6, 2.5, 180, 360), {8, 8.6, 16, 8.6, round = true, half = 3}, {12, 10, 12, 14.8, half = 1.5},
	{6, 9, 6, 20.5, 18, 20.5, 18, 9}, {2.7, 14, 2.7, 19, round = true}, {21.3, 14, 21.3, 19, round = true}})
WriteIcon("menu", {{5, 6, 19, 6}, {5, 12, 19, 12}, {5, 18, 19, 18}})
do -- a gear
	local wheel = Arc(12, 12, 5.4, 5.4, 0, 360)
	wheel.half = 1.9
	local lines = {wheel}
	for i = 0, 7 do
		local angle = math.rad(i * 45)
		local x, y = math.cos(angle), math.sin(angle)
		lines[#lines + 1] = {12 + 6 * x, 12 + 6 * y, 12 + 9.6 * x, 12 + 9.6 * y, half = 1.9}
	end
	WriteIcon("settings", lines)
end

-- The entries with information.
WriteIcon("friends", {Arc(9, 8, 3.6, 3.6, 0, 360), Arc(9, 20, 6.5, 6.5, 180, 360), Arc(15.5, 8, 3.6, 3.6, -80, 80), Arc(15, 20, 7, 6.5, 285, 360)})
-- A piece of a puzzle: a knob at the top and one at the right, a notch at the left.
WriteIcon("addons", {{3.5, 7.5, 7.8, 7.5, round = true}, Arc(10, 5.5, 2.7, 2.7, 133, 407), {12.2, 7.5, 16.5, 7.5, 16.5, 11.8, round = true},
	Arc(18.5, 14, 2.7, 2.7, 223, 497), {16.5, 16.2, 16.5, 20.5, 3.5, 20.5, 3.5, 16.2, round = true}, Arc(5.5, 14, 2.7, 2.7, 137, -137),
	{3.5, 11.8, 3.5, 7.5, round = true}})
WriteIcon("durability", {{12, 3, 19.5, 5.5, 19.5, 12, 17, 17, 12, 21, 7, 17, 4.5, 12, 4.5, 5.5, 12, 3, round = true}})
WriteIcon("gold", {Arc(12, 12, 8.5, 8.5, 0, 360), {12, 8, 12, 16, half = 1.3}})
WriteIcon("performance", {{2, 13, 7, 13, 10, 5, 14, 19, 17, 13, 22, 13, round = true}})
WriteIcon("instances", {{5, 21, 5, 11}, Arc(12, 11, 7, 7, 180, 360), {19, 11, 19, 21}, {2, 21, 22, 21}, {12, 13, 12, 21, half = 1.6}})
WriteIcon("mail", {{3, 5, 21, 5, 21, 19, 3, 19, 3, 5}, {3, 6, 12, 13, 21, 6, round = true}})
WriteIcon("speed", {{5, 5, 12, 12, 5, 19, round = true}, {12, 5, 19, 12, 12, 19, round = true}})
WriteIcon("memory", {{7, 7, 17, 7, 17, 17, 7, 17, 7, 7}, {10, 3, 10, 6}, {14, 3, 14, 6}, {10, 18, 10, 21}, {14, 18, 14, 21},
	{3, 10, 6, 10}, {3, 14, 6, 14}, {18, 10, 21, 10}, {18, 14, 21, 14}})
WriteIcon("currencies", {{7, 4, 17, 4, 21, 10, 12, 20, 3, 10, 7, 4, round = true}, {3, 10, 21, 10}})
WriteIcon("loot", {{4, 10, 4, 20, 20, 20, 20, 10}, Arc(12, 10, 8, 6, 180, 360), {4, 12, 20, 12}, {12, 12, 12, 16, half = 1.6}})
WriteIcon("sets", {{8, 4, 3, 8, 5, 12, 7.5, 11, 7.5, 20, 16.5, 20, 16.5, 11, 19, 12, 21, 8, 16, 4, 12, 7, 8, 4, round = true}})

-- The buttons of the bags.
WriteIcon("order", {{4, 6, 20, 6}, {4, 12, 15, 12}, {4, 18, 10, 18}})
WriteIcon("tidy", {{19, 3, 13, 10, round = true}, {8, 9.5, 14.5, 15, round = true}, {8, 9.5, 3, 17, 9, 21, 14.5, 15, round = true}, {8.5, 14.5, 6, 18.5, round = true}})
-- A favorite: the outline of a star again and again, each time smaller, so that it is full.
do
	local lines = {}
	for size = 1, 4 do
		local star = {round = true, half = 1.4}
		for i = 0, 10 do
			local angle, radius = math.rad(i * 36 - 90), (i % 2 == 0 and 2.5 or 1.1) * size
			star[2 * i + 1], star[2 * i + 2] = 12 + radius * math.cos(angle), 12.6 + radius * math.sin(angle)
		end
		lines[size] = star
	end
	WriteIcon("star", lines)
end

-- Dark at the top, bright at the bottom.
Write("media/statusbars/gradient.tga", 64, 64, function(_, y)
	return Lerp(0.43, 0.865, y / 63), 1
end)

-- Nearly flat. The light falls on the top left and on the bottom right corner.
Write("media/statusbars/smooth.tga", 256, 32, function(x, y)
	local along, down = x / 255, y / 31 * 2 - 1
	if down < 0 then return 0.663 - down * Lerp(0.135, 0.02, along), 1 end
	return 0.663 + down * Lerp(-0.105, 0.11, along), 1
end)

-- Nothing at all: a link in a text made of it can be clicked where nothing is seen, see modules/dock/people.lua.
Write("media/blank.tga", 8, 8, function() return 1, 0 end)

-- One even gray, as dark as the "Flat" of SharedMedia.
Write("media/statusbars/flat.tga", 16, 16, function() return 0.56, 1 end)

-- The light on a unit frame under the mouse: a thin shine along the upper and the lower edge that ends before the corners. It is added to what is
-- there, so black is nothing.
Write("media/statusbars/highlight.tga", 128, 16, function(x, y)
	local row = min(y, 15 - y)
	local shine = row == 0 and 0.88 or row == 1 and 0.76 or 0
	return shine * math.sin(math.pi * (x + 0.5) / 128) ^ 1.1, 1
end)

-- The dock in the shape of an arrow, in the measures of modules/dock/arrow.lua: x is counted from the middle of the screen or from the start of a
-- piece, y from the top of the screen. The fill is black where the shadow is; everything else is white with alpha and gets its color in the game.
do
	-- The corners of cubic curves that follow each other: {x, y, then the two handles and the end of each}.
	local function Trace(path, pieces)
		local points = {{path[1], path[2]}}
		for i = 3, #path, 6 do
			local from = points[#points]
			for step = 1, pieces do
				local t = step / pieces
				local s = 1 - t
				local a, b, c, d = s * s * s, 3 * s * s * t, 3 * s * t * t, t * t * t
				points[#points + 1] = {a * from[1] + b * path[i] + c * path[i + 2] + d * path[i + 4], a * from[2] + b * path[i + 1] + c * path[i + 3] + d * path[i + 5]}
			end
		end
		return points
	end
	-- How far away the nearest point of a line is.
	local function Distance(points, x, y)
		local nearest = math.huge
		for i = 1, #points - 1 do
			local from, to = points[i], points[i + 1]
			local dx, dy = to[1] - from[1], to[2] - from[2]
			local length = dx * dx + dy * dy
			local along = length > 0 and max(0, min(1, ((x - from[1]) * dx + (y - from[2]) * dy) / length)) or 0
			local offX, offY = from[1] + along * dx - x, from[2] + along * dy - y
			nearest = min(nearest, offX * offX + offY * offY)
		end
		return sqrt(nearest)
	end
	-- The value of a curve that never goes back, by the axis `by`.
	local function Along(points, by, value)
		local other = 3 - by
		for i = 1, #points - 1 do
			local from, to = points[i], points[i + 1]
			if value >= min(from[by], to[by]) and value <= max(from[by], to[by]) and from[by] ~= to[by] then
				return Lerp(from[other], to[other], (value - from[by]) / (to[by] - from[by]))
			end
		end
	end
	local HALF_LINE, LIGHT, LIGHT_REACH = 0.75, 0.34, 3
	local function Smooth(low, high, value)
		local t = max(0, min(1, (value - low) / (high - low)))
		return t * t * (3 - 2 * t)
	end
	local function Cover(outside, density) return max(0, min(1, 0.5 - outside * density)) end
	local function Light(distance) return math.exp(-(distance / LIGHT_REACH) ^ 2) end
	local function Neon(distance, density) return max(Cover(distance - HALF_LINE, density), LIGHT * Light(distance)) end

	-- The lower edge of the bar. The arrow is brightest at 40 percent of its height and lies on a soft shadow.
	local SHADOW, SHADOW_REACH = 0.45, 6
	local function Fill(edge, density)
		return function(x, y)
			local distance = Distance(edge, x, y)
			if y < Along(edge, 1, x) then distance = -distance end
			local tone = y < 31 and Lerp(0.6, 1, max(0, y) / 31) or Lerp(1, 0.5, min(1, (y - 31) / 47))
			local cover, shadow = Cover(distance, density), SHADOW * max(0, 1 - max(0, distance) / SHADOW_REACH) ^ 1.5
			local alpha = cover + (1 - cover) * shadow
			return alpha > 0 and tone * cover / alpha or 0, alpha
		end
	end
	-- A piece of `units` of the screen on each side.
	local function WritePiece(name, pixels, units, shade)
		Write("media/dock/" .. name .. ".tga", pixels, pixels, function(x, y) return shade((x + 0.5) * units / pixels, (y + 0.5) * units / pixels) end)
	end
	local function WriteEdge(name, pixels, units, edge)
		WritePiece(name .. "fill", pixels / 2, units, Fill(edge, pixels / 2 / units))
		WritePiece(name .. "line", pixels, units, function(x, y) return 1, Neon(Distance(edge, x, y), pixels / units) end)
	end
	-- From the middle outwards: the bar runs into the tip, and at its end it rises to the strip along the screen.
	WriteEdge("tip", 256, 96, Trace({-0.01, 45, 20, 37, 30, 35, 52, 35, 90, 35, 100, 35, 110, 35}, 60))
	WriteEdge("end", 128, 64, Trace({-10, 35, -4, 35, 0, 35, 6, 35, 28, 35, 32, 17, 58, 17, 62, 17, 68, 17, 80, 17}, 60))

	-- The head, a diamond with a pointed top and sides that are bent a little. The file is 56 wide and 68 high.
	local WIDTH, HEIGHT = 56, 68
	local side = Trace({0, 4, 7, 12, 15, 22, 23, 30, 16, 39, 7, 50, 0, 62}, 80)
	local function WriteHead(name, pixels, shade)
		Write("media/dock/" .. name .. ".tga", pixels, pixels, function(column, row)
			local x, y = math.abs((column + 0.5) / pixels - 0.5) * WIDTH, (row + 0.5) / pixels * HEIGHT
			local distance, wide = Distance(side, x, y), Along(side, 2, y)
			if wide and x < wide then distance = -distance end
			return 1, shade(distance, pixels / HEIGHT)
		end)
	end
	WriteHead("headfill", 128, function(distance, density) return Cover(distance - 2.25, density) end)
	WriteHead("headline", 256, function(distance, density) return Cover(math.abs(distance) - HALF_LINE, density) end)
	WriteHead("headglow", 128, function(distance) return Light(distance) end)

	-- What the fire in it is made of: a spark with a bright middle and a soft wisp. Brightness only, as they are added to what is there.
	local function WriteGlow(name, pixels, shade)
		Write("media/dock/" .. name .. ".tga", pixels, pixels, function(column, row)
			local x, y = (column + 0.5) / pixels * 2 - 1, (row + 0.5) / pixels * 2 - 1
			local distance = sqrt(x * x + y * y)
			return shade(distance) * Smooth(1, 0.7, distance), 1
		end)
	end
	WriteGlow("spark", 32, function(distance) return max(Smooth(0.36, 0.08, distance), 0.42 * math.exp(-(distance / 0.42) ^ 2)) end)
	WriteGlow("wisp", 64, function(distance) return math.exp(-(distance / 0.5) ^ 2) end)

	-- The white heat at the tip, in the measures of the head.
	local inside = Trace({0, 4, 7, 12, 15, 22, 23, 30, 16, 39, 7, 50, 0, 60}, 80)
	Write("media/dock/headheat.tga", 64, 128, function(column, row)
		local x, y = ((column + 0.5) / 64 - 0.5) * WIDTH, (row + 0.5) / 128 * HEIGHT
		local wide = Along(inside, 2, y)
		if not wide then return 0, 1 end
		return max(0, 1 - sqrt((x / 10) ^ 2 + ((y - 58) / 17) ^ 2)) ^ 1.5 * Smooth(1.02, 0.7, math.abs(x) / max(wide, 0.8)), 1
	end)

	-- The bands in the lower corners of the screen, 192 wide and high, in three parts: the hook they begin with, the bend in the corner and the step
	-- on the way to the middle. What is between them is stretched from the edges of these. The line is the inner edge, the band lies at its left.
	local BAND = 9
	local hook = Trace({-14, -4, -8, 1, -6, 3, 0, 8, 14, 16, 18, 28, 18, 48, 18, 60, 18, 70, 18, 90}, 60)
	local corner = Trace({84, -20, 84, -10, 84, 0, 84, 10, 84, 38, 100, 54, 128, 54, 136, 54, 142, 54, 162, 54}, 60)
	local step = Trace({-20, 111, -10, 111, 0, 111, 8, 111, 48, 111, 48, 125, 88, 125, 96, 125, 104, 125, 116, 125}, 60)
	-- The distance to the line, negative on the side of the band.
	local function GetDepth(line, x, y)
		local nearest, sign = math.huge, 1
		for i = 1, #line - 1 do
			local from, to = line[i], line[i + 1]
			local dx, dy = to[1] - from[1], to[2] - from[2]
			local length = dx * dx + dy * dy
			local along = length > 0 and max(0, min(1, ((x - from[1]) * dx + (y - from[2]) * dy) / length)) or 0
			local offX, offY = x - from[1] - along * dx, y - from[2] - along * dy
			local distance = offX * offX + offY * offY
			if distance < nearest then nearest, sign = distance, dx * offY - dy * offX > 0 and -1 or 1 end
		end
		return sqrt(nearest) * sign
	end
	local function WriteCorner(name, shade)
		WritePiece("corner" .. name, 512, 192, function(x, y)
			if y > 84 then
				if y < 94 or y > 142 or x > 98 then return 1, 0 end
				return shade(GetDepth(step, x, y))
			end
			if x < 48 then return shade(GetDepth(hook, x, y)) end
			return shade(GetDepth(corner, x, y))
		end)
	end
	local density = 512 / 192
	WriteCorner("fill", function(depth)
		local inside = Cover(max(depth, -BAND - depth), density)
		local shadow = 0.5 * max(0, 1 - max(0, depth, -BAND - depth) / 4) ^ 1.5
		local alpha = inside + (1 - inside) * shadow
		return alpha > 0 and Lerp(0.45, 1, max(0, min(1, 1 + depth / BAND))) * inside / alpha or 0, alpha
	end)
	WriteCorner("line", function(depth)
		local glow = 0.3 * math.exp(-(depth / 3) ^ 2) + 0.12 * math.exp(-(depth / 7) ^ 2) * Smooth(-9, -3, depth)
		return 1, max(Cover(math.abs(depth) - HALF_LINE, density), min(1, glow), 0.4 * Cover(math.abs(depth + BAND) - 0.5, density))
	end)
end
