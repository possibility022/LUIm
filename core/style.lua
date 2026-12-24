--- The look all modules share: the soft shadow around a frame, neon lines, icons and the bars. It has the proportions of LUI and knows nothing about
--- unit frames. Colors are given by the module.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)

local CreateFrame, ipairs, max, min, pairs, pcall, setmetatable, unpack = CreateFrame, ipairs, math.max, math.min, pairs, pcall, setmetatable, unpack

-- ####################################################################################################################
-- ##### Backdrop #####################################################################################################
-- ####################################################################################################################

-- A border file has eight tiles in a row, each `edge` wide on the screen: left, right, top, bottom and the four corners. One
-- pixel is left out on every side of a tile, so that its neighbor does not shine through.
local TILES, MARGIN_X, MARGIN_Y = 8, 1 / 128, 1 / 16

-- Point of the frame, tile.
local CORNERS = {{"TOPLEFT", 4}, {"TOPRIGHT", 5}, {"BOTTOMLEFT", 6}, {"BOTTOMRIGHT", 7}}
-- Tile, the corners it is stretched between, and whether it lies on its side in the file.
local EDGES = {
	{0, "TOPLEFT", "BOTTOMLEFT", "BOTTOMLEFT", "TOPLEFT"},
	{1, "TOPRIGHT", "BOTTOMRIGHT", "BOTTOMRIGHT", "TOPRIGHT"},
	{2, "TOPLEFT", "TOPRIGHT", "TOPRIGHT", "TOPLEFT", true},
	{3, "BOTTOMLEFT", "BOTTOMRIGHT", "BOTTOMRIGHT", "BOTTOMLEFT", true},
}

---@class LUImBackdrop : Frame
---@field fill Texture
---@field pieces Texture[] @ the corners, then the edges
local Backdrop = {}

--- Change the look. What is left out gets the value of LUI's unit frames.
---@param style {border: string?, padding: number?, edge: number?, inset: number?}? @ border: name of a LibSharedMedia border; padding: how far it reaches beyond the owner; edge: thickness of the shadow; inset: where the fill starts, from the outside
function Backdrop:SetStyle(style)
	style = style or {}
	local padding, edge, inset = style.padding or 4, style.edge or 5, style.inset or 3
	local owner = self:GetParent()
	self:ClearAllPoints()
	self:SetPoint("TOPLEFT", owner, "TOPLEFT", -padding, padding)
	self:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", padding, -padding)
	self.fill:ClearAllPoints()
	self.fill:SetPoint("TOPLEFT", self, "TOPLEFT", inset, -inset)
	self.fill:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -inset, inset)
	local file = LUIm:GetMedia("border", style.border or "LUIm Glow")
	for _, piece in ipairs(self.pieces) do
		piece:SetTexture(file)
		piece:SetSize(edge, edge) -- the anchors of an edge overrule its length
	end
end

function Backdrop:SetBorderColor(r, g, b, a)
	for _, piece in ipairs(self.pieces) do piece:SetVertexColor(r, g, b, a or 1) end
end

--- The surface behind the content; with an alpha of 0 only the shadow is left.
function Backdrop:SetFillColor(r, g, b, a)
	self.fill:SetColorTexture(r, g, b, a or 1)
end

--- Lay a fill and a soft shadow behind a frame, black at first. Only anchors are used, no sizes are read: those can be secret.
---@param owner Frame
---@param style table? @ see Backdrop:SetStyle
---@return LUImBackdrop
function LUIm:CreateBackdrop(owner, style)
	local backdrop = CreateFrame("Frame", nil, owner)
	for name, method in pairs(Backdrop) do backdrop[name] = method end
	backdrop:SetFrameLevel(owner:GetFrameLevel()) -- below the children of the owner
	backdrop.fill = backdrop:CreateTexture(nil, "BACKGROUND")

	local pieces, corners = {}, {}
	for i, corner in ipairs(CORNERS) do
		local point, tile = corner[1], corner[2]
		local piece = backdrop:CreateTexture(nil, "BORDER")
		piece:SetPoint(point, backdrop, point, 0, 0)
		piece:SetTexCoord(tile / TILES + MARGIN_X, (tile + 1) / TILES - MARGIN_X, MARGIN_Y, 1 - MARGIN_Y)
		pieces[i], corners[point] = piece, piece
	end
	for _, edge in ipairs(EDGES) do
		local tile, from, fromPoint, to, toPoint, onSide = unpack(edge)
		local piece = backdrop:CreateTexture(nil, "BORDER")
		piece:SetPoint(from, corners[from], fromPoint, 0, 0)
		piece:SetPoint(to, corners[to], toPoint, 0, 0)
		local left, right = tile / TILES + MARGIN_X, (tile + 1) / TILES - MARGIN_X
		if onSide then
			piece:SetTexCoord(left, 1 - MARGIN_Y, right, 1 - MARGIN_Y, left, MARGIN_Y, right, MARGIN_Y)
		else
			piece:SetTexCoord(left, right, MARGIN_Y, 1 - MARGIN_Y)
		end
		pieces[#pieces + 1] = piece
	end
	backdrop.pieces = pieces

	backdrop:SetStyle(style)
	backdrop:SetFillColor(0, 0, 0)
	backdrop:SetBorderColor(0, 0, 0)
	return backdrop
end

-- ####################################################################################################################
-- ##### Panel ########################################################################################################
-- ####################################################################################################################

-- The surface ends where the shadow begins: what is see-through would be darker where the two lie on each other.
local PANEL_STYLE = {padding = 4, edge = 5, inset = 5}

---@class LUImPanel : Frame
---@field backdrop LUImBackdrop
local Panel = {}

--- How dark the panel is. The shadow is as faint as the surface, or it would stand around it like a frame.
---@param opacity number @ 0 to 1
function Panel:SetOpacity(opacity)
	self.backdrop:SetFillColor(0, 0, 0, opacity)
	self.backdrop:SetBorderColor(0, 0, 0, opacity)
end

--- A see-through black surface with a soft shadow, to lie behind something that has no background of its own. It is below the parent and
--- goes with it; the module places it.
---@param parent Frame
---@param opacity number? @ 0.3 by default
---@return LUImPanel
function LUIm:CreatePanel(parent, opacity)
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetFrameLevel(max(parent:GetFrameLevel() - 1, 0))
	panel.backdrop, panel.SetOpacity = self:CreateBackdrop(panel, PANEL_STYLE), Panel.SetOpacity
	panel:SetOpacity(opacity or 0.3)
	return panel
end

-- ####################################################################################################################
-- ##### Texts ########################################################################################################
-- ####################################################################################################################

local FONT = "LUIm Noto Sans"

-- The font of all texts that have none of their own.
LUIm.defaults.profile.font = FONT

local Media = LibStub("LibSharedMedia-3.0")

-- The texts in the shared font, which follow when it changes: text -> its size and its flags.
local sizes, allFlags = setmetatable({}, {__mode = "k"}), setmetatable({}, {__mode = "k"})

--- The name of the font all texts of LUIm have: the one of the player, or the usual one while that is not there.
---@return string
function LUIm.GetFontName()
	local name = LUIm.db.profile.font
	return Media:IsValid("font", name) and name or FONT
end

local function WriteFont(text, size, flags, font)
	local ok, loaded = pcall(text.SetFont, text, LUIm:GetMedia("font", font), size, flags)
	if not ok or loaded == false then text:SetFont(_G.STANDARD_TEXT_FONT, size, flags) end
end

--- Give a text the font of LUIm. A font file that is missing is an error in some clients and a `false` in others.
--- Without `font` it is the shared one, and the text follows when the player chooses another. A text of the game, which gets its own font back
--- some day, has to be given LUIm.GetFontName() instead, or it would follow then too.
---@param text FontString
---@param size number
---@param flags string? @ "OUTLINE" for a text without a surface behind it
---@param font string? @ name of a LibSharedMedia font, for a module that lets the player choose
function LUIm.SetFont(text, size, flags, font)
	flags = flags or ""
	sizes[text], allFlags[text] = not font and size or nil, not font and flags or nil
	WriteFont(text, size, flags, font or LUIm.GetFontName())
end

--- Bring all texts in line with the shared font. The modules have to follow, because the texts have another width now.
function LUIm:UpdateFonts()
	local font = self.GetFontName()
	for text, size in pairs(sizes) do WriteFont(text, size, allFlags[text], font) end
end

--- Choose the font of all texts that have none of their own.
---@param name string @ of LibSharedMedia
function LUIm:SetSharedFont(name)
	self.db.profile.font = name
	self:UpdateFonts()
	self:UpdateModules(true)
end

-- The addon that brings the font may be loaded after LUIm.
Media.RegisterCallback(sizes, "LibSharedMedia_Registered", function(_, kind, name)
	if kind == "font" and LUIm.db and name == LUIm.db.profile.font then LUIm:SetSharedFont(name) end
end)

-- ####################################################################################################################
-- ##### Neon #########################################################################################################
-- ####################################################################################################################

-- One texture, drawn by tools/textures.lua, has an angle: two lines 2 thick and 44 long that meet at the top left. Their glow reaches 8
-- further, so the angle starts 8 from the edges of the file, which is 64 wide. A straight line is made of the upper one.
local NEON_FILE = "Interface\\AddOns\\" .. LUIm.name .. "\\media\\borders\\neoncorner.tga"
local NEON_SIZE, NEON_GLOW, NEON_THICK = 64, 8, 2
-- Where the parts of a straight line are in the file: a piece of the middle, and the end with its glow.
local NEON_MIDDLE, NEON_END, NEON_STOP = 24, 40, 60
local NEON_HEIGHT = 2 * NEON_GLOW + NEON_THICK

---@class LUImNeon : Frame
---@field pieces Texture[]
local Neon = {}

function Neon:SetColor(r, g, b, a)
	for _, piece in ipairs(self.pieces) do piece:SetVertexColor(r, g, b, a or 1) end
end

local function CreateNeon(parent)
	local neon = CreateFrame("Frame", nil, parent)
	neon.pieces, neon.SetColor = {}, Neon.SetColor
	return neon
end

local function CreateNeonPiece(neon, left, right, top, bottom)
	local piece = neon:CreateTexture(nil, "ARTWORK")
	piece:SetTexture(NEON_FILE)
	piece:SetTexCoord(left / NEON_SIZE, right / NEON_SIZE, top / NEON_SIZE, bottom / NEON_SIZE)
	neon.pieces[#neon.pieces + 1] = piece
	return piece
end

--- Neon angles around the corners of a frame, white at first.
---@param owner Frame @ at least 100 wide and high
---@param distance number @ how far outside of the frame they are, to their outer side
---@return LUImNeon
function LUIm:CreateNeonCorners(owner, distance)
	local neon = CreateNeon(owner)
	neon:SetAllPoints(owner)
	local out = distance + NEON_GLOW
	for _, point in ipairs({"TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT"}) do
		local right, bottom = point:find("RIGHT") ~= nil, point:find("BOTTOM") ~= nil
		local piece = CreateNeonPiece(neon, right and NEON_SIZE or 0, right and 0 or NEON_SIZE, bottom and NEON_SIZE or 0, bottom and 0 or NEON_SIZE)
		piece:SetSize(NEON_SIZE, NEON_SIZE)
		piece:SetPoint(point, neon, point, right and out or -out, bottom and -out or out)
	end
	return neon
end

--- A straight neon line, white at first, for the upper side of a panel. The module places its left and its right end; it is 2 high and
--- has to be at least 24 wide. The glow reaches 8 beyond it.
---@param parent Frame
---@return LUImNeon
function LUIm:CreateNeonLine(parent)
	local neon = CreateNeon(parent)
	neon:SetHeight(NEON_THICK)
	local left = CreateNeonPiece(neon, NEON_STOP, NEON_END, 0, NEON_HEIGHT)
	left:SetSize(NEON_STOP - NEON_END, NEON_HEIGHT)
	left:SetPoint("LEFT", neon, "LEFT", -NEON_GLOW, 0)
	local right = CreateNeonPiece(neon, NEON_END, NEON_STOP, 0, NEON_HEIGHT)
	right:SetSize(NEON_STOP - NEON_END, NEON_HEIGHT)
	right:SetPoint("RIGHT", neon, "RIGHT", NEON_GLOW, 0)
	local middle = CreateNeonPiece(neon, NEON_MIDDLE, NEON_END, 0, NEON_HEIGHT)
	middle:SetPoint("TOPLEFT", left, "TOPRIGHT", 0, 0)
	middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT", 0, 0)
	return neon
end

---@class LUImNeonSides
---@field lines table<string, LUImNeon> @ by side: "top" and "bottom"
local NeonSides = {}
NeonSides.__index = NeonSides

---@param which "top"|"bottom"|"both"|"none"
function NeonSides:Show(which)
	for side, line in pairs(self.lines) do line:SetShown(which == side or which == "both") end
end

function NeonSides:SetColor(r, g, b, a)
	for _, line in pairs(self.lines) do line:SetColor(r, g, b, a) end
end

--- Neon lines at the upper and the lower side of a frame, for a setting that says which of them are seen.
---@param owner Frame
---@return LUImNeonSides
function LUIm:CreateNeonSides(owner)
	local lines = {}
	for side, point in pairs({top = "TOP", bottom = "BOTTOM"}) do
		local line = self:CreateNeonLine(owner)
		line:SetPoint(point .. "LEFT", owner, point .. "LEFT", 0, 0)
		line:SetPoint(point .. "RIGHT", owner, point .. "RIGHT", 0, 0)
		lines[side] = line
	end
	return setmetatable({lines = lines}, NeonSides)
end

--- What such a setting can be, for a dropdown.
function LUIm.GetNeonItems()
	local L = LUIm.L
	return {{value = "top", text = L["Top"]}, {value = "bottom", text = L["Bottom"]}, {value = "both", text = L["Both"]}, {value = "none", text = L["None"]}}
end

--- Give a texture the glow of the neon lines, for behind a thin colored line that is not one itself. The texture has to reach about 8 beyond
--- that line at the top and at the bottom; its ends are cut straight.
---@param texture Texture
function LUIm.SetNeonGlow(texture)
	texture:SetTexture(NEON_FILE)
	texture:SetTexCoord(NEON_MIDDLE / NEON_SIZE, NEON_END / NEON_SIZE, 0, NEON_HEIGHT / NEON_SIZE)
end

-- ####################################################################################################################
-- ##### Icons ########################################################################################################
-- ####################################################################################################################

-- An icon has an edge in its frame. Around the frame follow a black line of 1 and a small shadow, which ends 3 outside.
-- core/masque.lua gives the action buttons the same look.
local ICON_BACKDROP = {padding = 3, edge = 4, inset = 2}

-- edge: thickness; crop: what is cut off the picture on each side, as a part of it; shadow: its opacity.
LUIm.defaults.profile.icons = {edge = 2, crop = 0.08, shadow = 1}

local Range = LUIm.Sharing.Range
LUIm.Sharing.core.edge, LUIm.Sharing.core.crop, LUIm.Sharing.core.shadow = Range(0, 4), Range(0, 0.2), Range(0, 1)

---@class LUImIcon
---@field icon Texture
---@field owner Frame
---@field backdrop LUImBackdrop
---@field inside number
---@field size number?

local icons = {} ---@type LUImIcon[] @ those that follow a change of the settings
local entries = setmetatable({}, {__mode = "k"}) ---@type table<Texture, LUImIcon>

local LARGEST_EDGE = 0.25 -- of the icon on each side, so that at least half of it is the picture

--- The settings of the icons: edge, crop and shadow. Never keep the table: it is another one after a change of the profile.
---@return table
function LUIm:GetIconLook() return self.db.profile.icons end

local function DressIcon(entry)
	local look, icon, owner = LUIm:GetIconLook(), entry.icon, entry.owner
	local edge, crop = (entry.size and min(look.edge, entry.size * LARGEST_EDGE) or look.edge) + entry.inside, look.crop
	icon:SetPoint("TOPLEFT", owner, "TOPLEFT", edge, -edge)
	icon:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", -edge, edge)
	icon:SetTexCoord(crop, 1 - crop, crop, 1 - crop)
	entry.backdrop:SetBorderColor(0, 0, 0, look.shadow)
end

--- Give a frame the look of an icon. The edge is black, which is the fill of the backdrop. A picture that gets other coordinates later has
--- to be painted again after the callback "IconsChanged".
---@param owner Frame
---@param inside number? @ space between the edge and the picture
---@param fixed boolean? @ it may not be touched any more, so it does not follow a change of the settings
---@return Texture icon @ the picture, still empty
---@return LUImBackdrop backdrop
function LUIm:CreateIcon(owner, inside, fixed)
	local entry = {icon = owner:CreateTexture(nil, "ARTWORK"), owner = owner, backdrop = self:CreateBackdrop(owner, ICON_BACKDROP), inside = inside or 0}
	entries[entry.icon] = entry
	DressIcon(entry)
	if not fixed then icons[#icons + 1] = entry end
	return entry.icon, entry.backdrop
end

--- Tell how large an icon is, for one that can get smaller than 16: its edge would leave nothing of the picture otherwise.
---@param icon Texture @ from LUIm:CreateIcon
---@param size number
function LUIm.SetIconSize(icon, size)
	local entry = entries[icon]
	entry.size = size
	DressIcon(entry)
end

local function DressIcons()
	for _, entry in ipairs(icons) do DressIcon(entry) end
	LUIm.callbacks:Fire("IconsChanged")
end

--- Bring all icons in line with the settings. Some are on protected buttons, so in combat this waits for its end.
function LUIm:UpdateIcons() self:RunOutOfCombat(DressIcons) end

--- The colored edge of an icon, for the ones that need it. It is white: color it with SetVertexColor, or let the game do it.
---@param owner Frame @ one that LUIm:CreateIcon was called for
---@return Texture
function LUIm:CreateIconEdge(owner)
	local edge = owner:CreateTexture(nil, "BORDER", nil, 1) -- above the shadow, which reaches a little into the frame
	edge:SetAllPoints(owner)
	edge:SetColorTexture(1, 1, 1)
	return edge
end

-- ####################################################################################################################
-- ##### Bars #########################################################################################################
-- ####################################################################################################################

-- The empty part of a bar has 0.4 times its color, unless the module wants something else.
local EMPTY = 0.4

---@class LUImBar : StatusBar
---@field empty Texture
---@field shade Texture
local Bar = {}

---@param name string @ name of a LibSharedMedia status bar
function Bar:SetBarTexture(name)
	local file = LUIm:GetMedia("statusbar", name)
	self:SetStatusBarTexture(file)
	self.empty:SetTexture(file)
end

--- Color the bar and its empty part. The numbers are only passed on, so they may be secret.
function Bar:SetBarColor(r, g, b)
	self:SetStatusBarColor(r, g, b)
	self.empty:SetVertexColor(r, g, b)
end

--- How bright the empty part is: 0 is black, 1 like the bar.
---@param brightness number
function Bar:SetEmptyBrightness(brightness)
	self.shade:SetColorTexture(0, 0, 0, 1 - brightness)
end

--- Let the full part be the darker one instead of the empty one.
---@param inverted boolean
function Bar:SetInverted(inverted)
	self.shade:ClearAllPoints()
	self.shade:SetAllPoints(inverted and self:GetStatusBarTexture() or self)
	self.shade:SetDrawLayer(inverted and "ARTWORK" or "BACKGROUND", 1)
end

--- A status bar with a darker version of itself behind the empty part.
---@param parent Frame
---@param texture string? @ "LUIm Gradient" by default
---@param name string? @ global name, has to start with LUIm
---@return LUImBar
function LUIm:CreateBar(parent, texture, name)
	local bar = CreateFrame("StatusBar", name, parent)
	for key, method in pairs(Bar) do bar[key] = method end
	bar.empty = bar:CreateTexture(nil, "BACKGROUND", nil, 0)
	bar.empty:SetAllPoints(bar)
	-- Black on top does the multiplication, which Lua could not do with a secret color.
	bar.shade = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
	bar.shade:SetAllPoints(bar)
	bar:SetEmptyBrightness(EMPTY)
	bar:SetBarTexture(texture or "LUIm Gradient")
	return bar
end
