-- Draws the textures in media/. Run from the repository root after changing a formula: luajit tools/textures.lua
-- They are made for LUIm and look like the ones of LUI; nothing is copied from there. All are grayscale and get their color in
-- the game.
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
WriteIcon("addons", {Dot(5, 8, 2.4), Dot(12, 8, 2.4), Dot(19, 8, 2.4), Dot(5, 16, 2.4), Dot(12, 16, 2.4), Dot(19, 16, 2.4)})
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

-- Nearly flat, but not dead: soft light from above that fades out downwards, and a grain along the bar that is felt more than
-- seen. The numbers are pseudo-random, so that the file is the same every time.
local seed = 1
local function Random()
	seed = seed * 16807 % 2147483647
	return seed / 2147483647 - 0.5
end
local GRAIN = 6 -- how far a speck is drawn out to both sides
local FLAT_WIDTH, FLAT_HEIGHT = 256, 32
local grain = {}
for y = 0, FLAT_HEIGHT - 1 do
	local specks = {}
	for x = 0, FLAT_WIDTH - 1 do specks[x] = Random() end
	grain[y] = {}
	for x = 0, FLAT_WIDTH - 1 do
		local sum = 0
		for offset = -GRAIN, GRAIN do sum = sum + specks[(x + offset) % FLAT_WIDTH] end
		grain[y][x] = sum / (2 * GRAIN + 1)
	end
end
-- One light for two bars that touch: the upper one has the first three quarters of it, the lower one the rest.
local function WriteFlat(name, first, last)
	Write("media/statusbars/" .. name .. ".tga", FLAT_WIDTH, FLAT_HEIGHT, function(x, y)
		local along, down = x / (FLAT_WIDTH - 1), Lerp(first, last, y / (FLAT_HEIGHT - 1))
		local light = 0.59 - 0.06 * down * down * (3 - 2 * down) -- 0.56 on average, which keeps the colors dark
		local foot = 1 - 0.05 * math.exp(-((1 - down) / 0.07) ^ 2)
		return light * foot * Lerp(1.01, 0.99, along) + grain[y][x] * 0.02, 1
	end)
end
WriteFlat("flat", 0, 0.75)
WriteFlat("flatlower", 0.75, 1)
