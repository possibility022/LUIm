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
local function Shadow(depth) -- 0 outside, 1 at the frame
	return max(0, min(1, depth)) ^ 1.15
end
Write("media/borders/glow.tga", TILE * 8, TILE, function(column, y)
	local tile = floor(column / TILE)
	local u, v = (column % TILE + 0.5) / TILE, (y + 0.5) / TILE
	if tile == 0 or tile == 2 then return 1, Shadow(u) end
	if tile == 1 or tile == 3 then return 1, Shadow(1 - u) end
	-- Corners are round: what counts is the distance to the corner of the frame.
	local dx = (tile == 4 or tile == 6) and 1 - u or u
	local dy = (tile == 4 or tile == 5) and 1 - v or v
	return 1, Shadow(1 - sqrt(dx * dx + dy * dy))
end)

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
