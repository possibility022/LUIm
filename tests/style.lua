-- Run from the repository root with Lua 5.1: the shared look, meaning textures, backdrop and bars.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local game = dofile("tests/fixtures/addon.lua")()
local LUIm, ui, env = game.LUIm, game.ui, game.env
game.Login()

-- ##### Textures #####################################################################################################
for _, medium in ipairs({{"border", "LUIm Glow", 128, 16}, {"statusbar", "LUIm Gradient", 64, 64}, {"statusbar", "LUIm Smooth", 256, 32}, {"statusbar", "LUIm Flat", 16, 16}}) do
	local kind, name, width, height = unpack(medium)
	local path = LUIm:GetMedia(kind, name)
	local file = io.open(((path or ""):gsub("^Interface\\AddOns\\LUIm\\", ""):gsub("\\", "/")), "rb")
	Check(file, name .. " leads to a file: " .. tostring(path))
	local data = file:read("*a")
	file:close()
	Check(data:byte(3) == 2 and data:byte(17) == 32, name .. " is an uncompressed TGA with alpha")
	Check(data:byte(13) + data:byte(14) * 256 == width and data:byte(15) + data:byte(16) * 256 == height, name .. " has its size")
	Check(#data == 18 + width * height * 4, name .. " is complete")
	if name == "LUIm Flat" then Check(data:sub(19) == ("\143\143\143\255"):rep(width * height), "it is one even gray") end
end
-- The files of LUI are as LUI has them, so only that they are there and are pictures is checked.
for _, medium in ipairs({{"border", "LUI_Glow", 128, 16}, {"statusbar", "LUI_Gradient", 64, 64}, {"statusbar", "LUI_Minimalist", 256, 32}}) do
	local kind, name, width, height = unpack(medium)
	Check(env.LibStub("LibSharedMedia-3.0"):IsValid(kind, name), name .. " can be chosen")
	local file = io.open((LUIm:GetMedia(kind, name):gsub("^Interface\\AddOns\\LUIm\\", ""):gsub("\\", "/")), "rb")
	Check(file, name .. " leads to a file")
	local head = file:read(18)
	file:close()
	Check(head:byte(13) + head:byte(14) * 256 == width and head:byte(15) + head:byte(16) * 256 == height, name .. " has its size")
end
do -- "Flat" is in the addon SharedMedia, which is not here.
	Check(LUIm:GetMedia("statusbar", "Flat") == LUIm:GetMedia("statusbar", "LUIm Flat"), "without its texture there is one that looks the same")
	Check(LUIm:GetMedia("statusbar", "LUIm Flat Lower") == LUIm:GetMedia("statusbar", "LUIm Flat"), "and for one that LUIm had before")
	env.LibStub("LibSharedMedia-3.0"):Register("statusbar", "Flat", "Interface\\AddOns\\SharedMedia\\statusbar\\Flat")
	Check(LUIm:GetMedia("statusbar", "Flat") == "Interface\\AddOns\\SharedMedia\\statusbar\\Flat", "with it, it is used")
end

-- ##### Backdrop #####################################################################################################
local owner = env.CreateFrame("Frame", nil, env.UIParent)
owner:SetSize(250, 43)
owner:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 100, 100)
local function Is(region, left, bottom, width, height)
	local function Near(a, b) return math.abs(a - b) < 0.001 end
	return Near(region:GetLeft(), left) and Near(region:GetBottom(), bottom) and Near(region:GetWidth(), width) and Near(region:GetHeight(), height)
end

local backdrop = LUIm:CreateBackdrop(owner)
Check(Is(backdrop, 96, 96, 258, 51), "the backdrop reaches 4 beyond the frame")
Check(Is(backdrop.fill, 99, 99, 252, 45), "the fill starts 3 further in")
Check(backdrop:GetFrameLevel() == owner:GetFrameLevel(), "it is below the children of the frame")
Check(#backdrop.pieces == 8, "four corners and four edges")
local function CheckPieces(edge, left, bottom, width, height, why)
	local right, top = left + width - edge, bottom + height - edge
	local expected = {
		{left, top, edge, edge}, {right, top, edge, edge}, {left, bottom, edge, edge}, {right, bottom, edge, edge},
		{left, bottom + edge, edge, height - 2 * edge}, {right, bottom + edge, edge, height - 2 * edge},
		{left + edge, top, width - 2 * edge, edge}, {left + edge, bottom, width - 2 * edge, edge},
	}
	for i, place in ipairs(expected) do Check(Is(backdrop.pieces[i], unpack(place)), why .. ", piece " .. i) end
end
CheckPieces(5, 96, 96, 258, 51, "the shadow goes around without gaps")
for i, piece in ipairs(backdrop.pieces) do
	Check(piece:GetTexture() == LUIm:GetMedia("border", "LUIm Glow"), "piece " .. i .. " has the texture")
	Check(piece.color[1] == 0 and piece.color[4] == 1, "piece " .. i .. " is black")
end
-- Every piece shows a tile of its own.
local tiles = {}
for _, piece in ipairs(backdrop.pieces) do
	local tile = math.floor(piece.coord[1] * 8)
	Check(not tiles[tile], "tile " .. tile .. " is used once")
	tiles[tile] = true
end

owner:SetSize(100, 20)
CheckPieces(5, 96, 96, 108, 28, "it follows the size of the frame")
backdrop:SetStyle({padding = 6, edge = 4, inset = 2})
CheckPieces(4, 94, 94, 112, 32, "another style can be set later")
Check(Is(backdrop.fill, 96, 96, 108, 28), "with its fill")
backdrop:SetBorderColor(1, 0, 0, 0.7)
backdrop:SetFillColor(0, 0, 1, 0)
Check(backdrop.pieces[8].color[1] == 1 and backdrop.pieces[8].color[4] == 0.7, "the shadow can have any color")
Check(backdrop.fill.color[3] == 1 and backdrop.fill.color[4] == 0, "the fill too")

-- ##### Panel ########################################################################################################
do
	local parent = env.CreateFrame("Frame", nil, env.UIParent)
	parent:SetFrameLevel(5)
	local panel = LUIm:CreatePanel(parent)
	panel:SetSize(200, 100)
	panel:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 100, 100)
	Check(panel:GetFrameLevel() == 4 and panel.backdrop:GetFrameLevel() == 4, "a panel is behind its parent")
	Check(panel.backdrop.fill.color[4] == 0.3 and panel.backdrop.pieces[8].color[4] == 0.3, "its shadow is as faint as the surface")
	Check(Is(panel.backdrop.fill, 101, 101, 198, 98) and Is(panel.backdrop.pieces[3], 96, 96, 5, 5), "which ends where the shadow begins, so nothing is darker")
	panel:SetOpacity(0.6)
	Check(panel.backdrop.fill.color[4] == 0.6 and panel.backdrop.pieces[1].color[4] == 0.6, "both follow the setting")
	Check(LUIm:CreatePanel(env.UIParent, 1):GetFrameLevel() >= 0, "it never goes below the lowest level")
end

-- ##### Neon #########################################################################################################
do
	local file = assert(io.open("media/borders/neoncorner.tga", "rb"))
	local data = file:read("*a")
	file:close()
	Check(data:byte(17) == 32 and #data == 18 + 128 * 128 * 4, "the neon angle is an uncompressed TGA with alpha")
	-- Two pixels per unit. The rows may start at the top or at the bottom.
	local fromTop = math.floor(data:byte(18) / 32) % 2 == 1
	local function Alpha(x, y)
		local row = math.floor(y * 2)
		if not fromTop then row = 127 - row end
		return data:byte(18 + (row * 128 + math.floor(x * 2)) * 4 + 4)
	end
	Check(Alpha(30, 9) == 255 and Alpha(9, 30) == 255 and Alpha(51, 9) == 255, "both lines are where style.lua expects them")
	Check(Alpha(30, 0) < 10 and Alpha(30, 18) < 10 and Alpha(60, 9) < 10 and Alpha(30, 7) > 80, "with a glow of 8 around them")

	local panel = env.CreateFrame("Frame", nil, env.UIParent)
	panel:SetSize(200, 50)
	panel:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 100, 100)
	local line = LUIm:CreateNeonLine(panel)
	line:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
	line:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, 0)
	Check(Is(line, 100, 148, 200, 2), "a neon line is 2 high")
	Check(Is(line.pieces[1], 92, 140, 20, 18) and Is(line.pieces[2], 288, 140, 20, 18), "its ends have the glow around them")
	Check(Is(line.pieces[3], 112, 140, 176, 18), "the middle fills the space between them")
	line:SetColor(1, 0.5, 0)
	Check(line.pieces[1].color[2] == 0.5 and line.pieces[3].color[4] == 1, "it takes a color")
end

-- ##### Icons ########################################################################################################
local button = env.CreateFrame("Frame", nil, env.UIParent)
button:SetSize(26, 26)
button:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 100, 100)
local icon, shadow = LUIm:CreateIcon(button)
Check(Is(icon, 102, 102, 22, 22) and icon.coord[1] == 0.08 and icon.coord[2] == 0.92, "an icon is cut and leaves an edge of 2")
Check(Is(shadow.fill, 99, 99, 28, 28) and shadow.fill.color[1] == 0 and shadow.fill.color[4] == 1, "around the edge is a black line of 1")
Check(Is(shadow, 97, 97, 32, 32) and shadow.pieces[1]:GetWidth() == 4, "and a small shadow")
local edge = LUIm:CreateIconEdge(button)
Check(Is(edge, 100, 100, 26, 26) and edge.color[1] == 1, "the edge can have a color")
Check(edge.layer == "BORDER" and edge.subLevel > (shadow.pieces[1].subLevel or 0) and icon.layer == "ARTWORK", "above the shadow and below the picture")

-- ##### Settings of the icons ########################################################################################
do
	local look = LUIm:GetIconLook()
	Check(look.edge == 2 and look.crop == 0.08 and look.shadow == 1 and shadow.pieces[1].color[4] == 1, "the icons look as they did without settings")
	local apart, apartShadow = LUIm:CreateIcon(button, 2)
	local fixed = LUIm:CreateIcon(button, nil, true)
	Check(Is(apart, 104, 104, 18, 18), "a picture can keep away from the edge")
	local heard = 0
	LUIm.RegisterCallback(look, "IconsChanged", function() heard = heard + 1 end)
	look.edge, look.crop, look.shadow = 0, 0, 0
	LUIm:UpdateIcons()
	Check(Is(icon, 100, 100, 26, 26) and icon.coord[1] == 0 and icon.coord[2] == 1 and shadow.pieces[1].color[4] == 0 and heard == 1, "the smallest values")
	Check(shadow.fill.color[4] == 1 and Is(shadow.fill, 99, 99, 28, 28), "the black line stays")
	look.edge, look.crop, look.shadow = 4, 0.2, 0.5
	LUIm:UpdateIcons()
	Check(Is(icon, 104, 104, 18, 18) and icon.coord[3] == 0.2 and icon.coord[4] == 0.8 and shadow.pieces[8].color[4] == 0.5, "the largest ones")
	Check(Is(apart, 106, 106, 14, 14) and apartShadow.pieces[1].color[4] == 0.5, "also with a space")
	Check(Is(fixed, 102, 102, 22, 22), "one that may not be touched stays")
	Check(Is(LUIm:CreateIcon(button), 104, 104, 18, 18), "a new icon has them at once")
	LUIm.SetIconSize(apart, 8)
	Check(Is(apart, 104, 104, 18, 18), "the edge of a small icon takes no more than half of it")
	LUIm.SetIconSize(apart, 26)
	Check(Is(apart, 106, 106, 14, 14), "a larger one has all of it")
	LUIm.db:SetProfile("Other")
	Check(Is(icon, 102, 102, 22, 22) and shadow.pieces[1].color[4] == 1, "another profile has its own")
	ui.combat = true
	LUIm.db:SetProfile("Default")
	Check(Is(icon, 102, 102, 22, 22), "icons can be on protected buttons, so nothing changes in a fight")
	game.EndCombat()
	Check(Is(icon, 104, 104, 18, 18), "but afterwards")
end

-- ##### Bars #########################################################################################################
local bar = LUIm:CreateBar(owner)
Check(bar.barTexture == LUIm:GetMedia("statusbar", "LUIm Gradient") and bar.empty:GetTexture() == bar.barTexture, "a bar has a texture, also where it is empty")
bar:SetBarTexture("LUIm Smooth")
Check(bar.barTexture:find("smooth") and bar.empty:GetTexture() == bar.barTexture, "it can be another one")
bar:SetBarColor(1, 0.5, 0.25)
Check(bar.barColor[2] == 0.5 and bar.empty.color[2] == 0.5, "the empty part has the color of the bar")
Check(bar.shade.color[1] == 0 and bar.shade.color[4] == 0.6 and bar.shade.subLevel > bar.empty.subLevel, "made darker by black above it")
bar:SetBarColor(game.SECRET, game.SECRET, game.SECRET)
Check(bar.barColor[1] == game.SECRET and bar.empty.color[1] == game.SECRET, "a secret color is passed on")

-- ##### Borders ######################################################################################################
Check(LUIm:GetMedia("border", "None") == nil, "\"None\" is no border")
Check(LUIm:GetMedia("border", "Of an addon that is gone") == LUIm:GetMedia("border", "LUIm Glow"), "one that is missing is replaced")

-- ##### Shared font ##################################################################################################
do
	local media = env.LibStub("LibSharedMedia-3.0")
	media:Register("font", "Another", "Interface\\Another.ttf")
	local shared, own = owner:CreateFontString(), owner:CreateFontString()
	LUIm.SetFont(shared, 12, "OUTLINE")
	LUIm.SetFont(own, 14, "", "LUIm Prototype")
	local function Has(text, file, size, flags)
		local now, points, look = text:GetFont()
		return now:find(file, 1, true) and points == size and look == flags
	end
	Check(LUIm.GetFontName() == "LUIm Noto Sans" and Has(shared, "NotoSans", 12, "OUTLINE"), "the font is the usual one by default")
	LUIm:SetSharedFont("Another")
	Check(Has(shared, "Another", 12, "OUTLINE") and Has(own, "Prototype", 14, ""), "another one is for all texts without one of their own, with their size")
	LUIm.SetFont(shared, 20)
	Check(Has(shared, "Another", 20, ""), "also for a text that gets another size")
	LUIm.SetFont(shared, 20, "", "LUIm Prototype")
	LUIm:SetSharedFont("LUIm Noto Sans")
	Check(Has(shared, "Prototype", 20, ""), "a text that got its own does not follow any more")
	LUIm.SetFont(shared, 20)
	LUIm:SetSharedFont("Missing")
	Check(LUIm.GetFontName() == "LUIm Noto Sans" and Has(shared, "NotoSans", 20, ""), "for one that is missing there is the usual one")
	media:Register("font", "Missing", "Interface\\Missing.ttf")
	Check(Has(shared, "Missing", 20, ""), "until another addon brings it")
	LUIm.db:SetProfile("Other")
	Check(Has(shared, "NotoSans", 20, ""), "another profile has its own")
	LUIm.db:SetProfile("Default")
	Check(Has(shared, "Missing", 20, ""), "and back")
	LUIm:SetSharedFont("LUIm Noto Sans")
end

-- ##### Neon sides ###################################################################################################
do
	local sides = LUIm:CreateNeonSides(owner)
	local top, bottom = sides.lines.top, sides.lines.bottom
	for _, case in ipairs({{"none", false, false}, {"top", true, false}, {"bottom", false, true}, {"both", true, true}}) do
		sides:Show(case[1])
		Check(top:IsShown() == case[2] and bottom:IsShown() == case[3], "neon lines: " .. case[1])
	end
	Check(top:GetLeft() == owner:GetLeft() and top:GetRight() == owner:GetRight() and top:GetTop() > bottom:GetTop(), "each at its side of the frame")
	Check(#LUIm.GetNeonItems() == 4, "all of them can be chosen")
end

Check(#ui.errors == 0, ui.errors[1])
print("Style checks passed: " .. passed)
