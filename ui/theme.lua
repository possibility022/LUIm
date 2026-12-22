--- Themes: data tables with a palette, font roles and the measurements and fills of every widget.
-- A widget asks for its values by name when it draws and never keeps them, so a theme can change at any time.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Pixel = UI.Pixel

local concat, error, format, ipairs, pairs, pcall, select, tostring, type =
	table.concat, error, string.format, ipairs, pairs, pcall, select, tostring, type

local themes = {}   -- as registered
local complete      -- the name of the first one, which has everything the widgets ask for
local current       -- the resolved theme in use
local currentName

-- ####################################################################################################################
-- ##### Registration and Inheritance #################################################################################
-- ####################################################################################################################

local function IsList(value)
	return value[1] ~= nil
end

-- Lay `source` over `target`: maps are merged, lists (colors, texture coordinates) and plain values replace what was there.
local function Merge(target, source)
	for key, value in pairs(source) do
		if type(value) == "table" and not IsList(value) then
			local below = target[key]
			target[key] = Merge((type(below) == "table" and not IsList(below)) and below or {}, value)
		else
			target[key] = value
		end
	end
	return target
end

local function Resolve(name, seen)
	local theme = themes[name]
	if not theme then error(format("UI theme %q is not registered", tostring(name)), 0) end
	if seen[name] then error(format("UI theme %q inherits from itself", name), 0) end
	seen[name] = true
	return Merge(theme.Parent and Resolve(theme.Parent, seen) or {}, theme)
end

--- Add a theme. `Parent` names the theme it changes; without it the theme has to define everything.
--- `false` turns a fill or an edge of the parent off. Mistakes are reported when the theme is used.
---@param name string
---@param data table
function UI:RegisterTheme(name, data)
	local old = themes[name]
	complete = complete or name
	themes[name] = data
	if name ~= currentName then return end
	local ok, err = pcall(self.SetTheme, self, name)
	if not ok then
		themes[name] = old
		error(err, 0)
	end
end

---@return string[]
function UI:GetThemes()
	local names = {}
	for name in pairs(themes) do names[#names + 1] = name end
	table.sort(names)
	return names
end

---@return string
function UI:GetTheme()
	return currentName
end

--- Use a theme. One that is not complete is refused with an error that says what is wrong, and the old one stays.
---@param name string
function UI:SetTheme(name)
	local theme = Resolve(name, {})
	local problems = self:FindThemeProblems(theme, Resolve(complete, {}))
	if problems then error(format("UI theme %q cannot be used: %s", name, problems), 0) end
	current, currentName = theme, name
	self:RefreshTheme()
end

--- Values of the current theme by path: UI:Token("Controls", "Button").
function UI:Token(...)
	local value = current
	for i = 1, select("#", ...) do
		value = value[(select(i, ...))]
		if value == nil then
			error(format("UI theme %q has no %s", currentName, concat({...}, ".")), 2)
		end
	end
	return value
end

-- ####################################################################################################################
-- ##### Colors #######################################################################################################
-- ####################################################################################################################

local queued = false

--- The highlight color. The host sets it; without one the theme's own Accent is used. Everything is drawn with it in the next
--- frame, once: a color picker changes it many times.
function UI:SetAccent(r, g, b)
	local accent = self.accent
	if accent and accent[1] == r and accent[2] == g and accent[3] == b then return end
	self.accent = {r, g, b, 1}
	if queued then return end
	queued = true
	C_Timer.After(0, function()
		if queued then self:RefreshTheme() end
	end)
end

--- Resolve a color: a palette name, {r, g, b, a} or {Color = ..., Alpha = ...}.
--- "Accent" is the host's color. "OnAccent" is the palette's Dark or Light, whichever is readable on top of it.
---@return number r, number g, number b, number a
function UI:Color(ref, alpha)
	if type(ref) == "table" and ref.Color then
		return self:Color(ref.Color, alpha or ref.Alpha)
	end
	local color = ref
	if type(ref) == "string" then
		if ref == "Accent" and self.accent then
			color = self.accent
		elseif ref == "OnAccent" then
			local r, g, b = self:Color("Accent")
			color = current.Palette[(0.299 * r + 0.587 * g + 0.114 * b) > 0.6 and "Dark" or "Light"]
		else
			color = current.Palette[ref]
		end
		if not color then error(format("UI theme %q has no color %q", currentName, ref), 2) end
	end
	return color[1], color[2], color[3], alpha or color[4] or 1
end

-- ####################################################################################################################
-- ##### Painting #####################################################################################################
-- ####################################################################################################################

--- Draw a fill on a texture. A fill is a color (see UI:Color) or a table:
---   {Color, Alpha}                      a flat color
---   {Icon = "close", Color}             one of the toolkit's glyphs, tinted
---   {Texture = path|fileID, Color}      an image, tinted; optional TexCoord = {left, right, top, bottom}
---   {Color, Gradient = {orientation, fromAlpha, toAlpha}}
--- plus Blend = "ADD". `false` or nil hides the texture.
---@param alpha number? @ replaces the fill's own alpha
function UI:Paint(texture, fill, alpha)
	if not fill then
		texture:Hide()
		return
	end
	local isTable = type(fill) == "table" and not IsList(fill)
	local spec = isTable and fill or nil
	local r, g, b, a = self:Color(spec and (spec.Color or "White") or fill, alpha or (spec and spec.Alpha))
	local image = spec and (spec.Texture or (spec.Icon and self:Icon(spec.Icon)))

	local coord = spec and spec.TexCoord
	if coord then
		texture:SetTexCoord(coord[1], coord[2], coord[3], coord[4])
	else
		texture:SetTexCoord(0, 1, 0, 1)
	end
	if image then
		texture:SetTexture(image)
		texture:SetVertexColor(r, g, b, a)
	else
		local gradient = spec and spec.Gradient
		if gradient then
			texture:SetColorTexture(1, 1, 1, 1)
			local strength = alpha or 1
			texture:SetGradient(gradient[1], CreateColor(r, g, b, gradient[2] * strength), CreateColor(r, g, b, gradient[3] * strength))
		else
			texture:SetVertexColor(1, 1, 1, 1)
			texture:SetColorTexture(r, g, b, a)
		end
	end
	texture:SetBlendMode(spec and spec.Blend or "BLEND")
	texture:Show()
end

---@param name string @ file name in ui/media without its extension
---@return string
function UI:Icon(name)
	return self.mediaPath .. name .. ".png"
end

-- ####################################################################################################################
-- ##### Edges ########################################################################################################
-- ####################################################################################################################

---@class UIEdge
---@field frame Frame
---@field top Texture
---@field bottom Texture
---@field left Texture
---@field right Texture

--- Four lines along the inside of a frame. They stay hidden until PaintEdge.
---@param frame Frame
---@param layer DrawLayer?
---@return UIEdge
function UI:CreateEdge(frame, layer, subLevel)
	local edge = {frame = frame}
	for _, side in ipairs({"top", "bottom", "left", "right"}) do
		local line = frame:CreateTexture(nil, layer or "BORDER", nil, subLevel)
		line:Hide()
		edge[side] = line
	end
	return edge
end

--- Draw an edge: {Color, Alpha, Size, Outset}. `Outset` moves it outside the frame. `false` hides it.
function UI:PaintEdge(edge, spec, alpha)
	if not spec then
		edge.top:Hide() edge.bottom:Hide() edge.left:Hide() edge.right:Hide()
		return
	end
	local frame = edge.frame
	local size = Pixel:Length(frame, spec.Size or 1)
	local out = Pixel:Length(frame, spec.Outset or 0)
	local top, bottom, left, right = edge.top, edge.bottom, edge.left, edge.right
	top:ClearAllPoints()
	top:SetPoint("TOPLEFT", frame, "TOPLEFT", -out, out)
	top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", out, out)
	top:SetHeight(size)
	bottom:ClearAllPoints()
	bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -out, -out)
	bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", out, -out)
	bottom:SetHeight(size)
	-- The sides stop short of the corners: overlapping see-through lines would show as brighter dots.
	left:ClearAllPoints()
	left:SetPoint("TOPLEFT", frame, "TOPLEFT", -out, out - size)
	left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -out, size - out)
	left:SetWidth(size)
	right:ClearAllPoints()
	right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", out, out - size)
	right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", out, size - out)
	right:SetWidth(size)
	local r, g, b, a = self:Color(spec.Color, alpha or spec.Alpha)
	for _, line in ipairs({top, bottom, left, right}) do
		line:SetColorTexture(r, g, b, a)
		line:Show()
	end
end

-- ####################################################################################################################
-- ##### Fonts ########################################################################################################
-- ####################################################################################################################
-- A font object is never changed once made: texts using it may not redraw. Another look is another object, and because font
-- objects cannot be freed they are kept by look and shared. The color belongs to the text: it changes far more often.

local fontObjects, fontCount = {}, 0
local texts = setmetatable({}, {__mode = "k"})   -- text -> role
local justify = setmetatable({}, {__mode = "k"}) -- text -> horizontal alignment
local files = setmetatable({}, {__mode = "k"})   -- text -> font file used instead of the role's

-- Font objects do not tell whether a file works, font strings do.
local probeFrame = CreateFrame("Frame")
probeFrame:Hide()
local probe = probeFrame:CreateFontString()
local usable = {} -- font file -> whether it works

local function IsUsable(file, size, flags)
	if usable[file] == nil then
		local ok, success = pcall(probe.SetFont, probe, file, size, flags)
		usable[file] = ok and success ~= false
	end
	return usable[file]
end

local function FontForRole(spec, ownFile)
	local size = Pixel:FontSize(spec.Size)
	local flags = spec.Flags or ""
	local shadow = spec.Shadow
	local file = ownFile or spec.File or UI.font
	-- A file that is missing or broken must not leave the text without a font.
	if file and not IsUsable(file, size, flags) then file = spec.File or UI.font end
	if not file or not IsUsable(file, size, flags) then file = GameFontNormal:GetFont() end
	local key = concat({file, size, flags, shadow and shadow or 0}, "|")
	local font = fontObjects[key]
	if not font then
		fontCount = fontCount + 1
		font = CreateFont(UI.addonName .. "UIFont" .. fontCount)
		font:SetFont(file, size, flags)
		font:SetShadowColor(0, 0, 0, shadow or 0)
		font:SetShadowOffset(shadow and 1 or 0, shadow and -1 or 0)
		fontObjects[key] = font
	end
	return font
end

-- A font object brings its own color and alignment along, so the text's are set again every time.
local function ApplyFont(text, role)
	local spec = current.Fonts[role]
	if not spec then error(format("UI theme %q has no font role %q", currentName, tostring(role)), 3) end
	text:SetFontObject(FontForRole(spec, files[text]))
	text:SetTextColor(UI:Color(spec.Color))
	text:SetJustifyH(justify[text] or "LEFT")
end

--- Draw a font string or an edit box with a role of the theme, now and after every theme change.
---@param align string? @ "LEFT", "CENTER" or "RIGHT"; stays until another one is given
---@param file string? @ a font file instead of the role's, to preview a font
function UI:SetFont(text, role, align, file)
	texts[text] = role
	files[text] = file
	if align then justify[text] = align end
	ApplyFont(text, role)
end

--- A single-line, left-aligned text. Callers that want wrapping turn it on.
---@param parent Frame
---@param role string
---@return FontString
function UI:CreateText(parent, role, layer)
	local text = parent:CreateFontString(nil, layer or "OVERLAY")
	self:SetFont(text, role)
	text:SetWordWrap(false)
	return text
end

-- ####################################################################################################################
-- ##### Refresh ######################################################################################################
-- ####################################################################################################################

--- Apply the current theme again: fonts first, because widgets measure their texts. Closed windows follow when they open.
---@param only Frame? @ a root: just what is in it
function UI:RefreshTheme(only)
	if not only then queued = false end
	if not current then return end
	local ToDraw = self:GetDrawFilter(only)
	for text, role in pairs(texts) do
		if ToDraw(text) then
			local ok, err = pcall(ApplyFont, text, role)
			if not ok then geterrorhandler()(err) end
		end
	end
	self:Restyle(only)
end
