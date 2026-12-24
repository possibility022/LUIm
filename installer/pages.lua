--- The first pages of the installer: the way through it, the layout and the modules. The pictures and the cards are for the other pages too.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UI = LUIm.UI
local Pixel = UI.Pixel

local CreateFrame, floor, format, ipairs, max, next, pairs, setmetatable, tconcat = CreateFrame, math.floor, string.format, ipairs, math.max, next, pairs, setmetatable, table.concat

-- What the player chose. Nothing is written before "Install" is pressed.
-- settings: name of a module -> {[an entry of info.choices] = value}
-- look: custom, color and font, see "Color and Font"
local chosen = {layout = nil, modules = {}, settings = {}, look = {}}
local Installer = LUIm.Installer ---@type LUImInstaller

--- The layout "Install" would use: the one the player clicked on, or the one that is there.
---@return string id
function Installer.GetChosenLayout()
	return chosen.layout or LUIm:GetLayout(LUIm.db.profile.layout) and LUIm.db.profile.layout or LUIm.layouts[1].id
end
local GetChosenLayout = Installer.GetChosenLayout

--- Whether a module would be on after "Install".
function Installer.IsModuleChosen(module)
	local wanted = chosen.modules[module.name]
	if wanted == nil then return module:IsWanted() end
	return wanted
end
local IsChosen = Installer.IsModuleChosen

---@param wanted boolean
function Installer.ChooseModule(module, wanted) chosen.modules[module.name] = wanted end

local function Write(choice, settings, value)
	if choice.set then choice.set(settings, value) else settings[choice.key] = value end
end

--- The settings a module would have after "Install", as a table of its own.
---@param module LUImModule
function Installer.GetChosenSettings(module)
	local settings = LUIm:GetLayoutSettings(module, GetChosenLayout())
	for choice, value in pairs(chosen.settings[module.name] or {}) do Write(choice, settings, value) end
	return settings
end

--- @param choice table @ an entry of info.choices, see steps.lua
function Installer.ChooseSetting(module, choice, value)
	chosen.settings[module.name] = chosen.settings[module.name] or {}
	chosen.settings[module.name][choice] = value
end

-- ####################################################################################################################
-- ##### Small Picture of a Layout ####################################################################################
-- ####################################################################################################################

-- The screen in small. A module draws on it with `info.drawLayout(canvas, settings)`:
--   canvas.scale                   size of a unit of the screen
--   canvas:Box(level, r, g, b, a)  a rectangle to be placed; one of a higher level, up to 7, lies on top
-- What is not always on the screen, such as a window, is only drawn on the page of its module, with
-- `info.drawPreview(canvas, settings, getSettings)` in place of `info.drawLayout`. The last one is a function that returns the settings of another module.
--   canvas:Window(settings, width, height)       a window at the place in the settings, with its opacity and neon lines
--   canvas:Icons(box, columns, size, space, top) places for icons, as many lines as fit
--   canvas:Lines(box, count, height, top)        texts
--   canvas:Outline(left, bottom, right, top)     a line around an area, in units of the screen
local Canvas = {}

function Canvas:Box(level, r, g, b, a)
	self.used = self.used + 1
	local box = self.boxes[self.used]
	if not box then
		box = self:CreateTexture()
		self.boxes[self.used] = box
	end
	box:SetDrawLayer(self.layer, level)
	box:SetVertexColor(1, 1, 1) -- another color of canvas:Bar would stay
	box:SetColorTexture(r, g, b, a or 1)
	box:ClearAllPoints()
	box:Show()
	return box
end

--- The same with a texture for bars.
function Canvas:Bar(level, texture, r, g, b)
	local box = self:Box(level, r, g, b)
	local file = LUIm:GetMedia("statusbar", texture)
	if file then
		box:SetTexture(file)
		box:SetVertexColor(r, g, b)
	end
	return box
end

function Canvas:Window(settings, width, height)
	local scale = self.scale
	local x, y = LUIm.KeepOnScreen(settings.point, settings.x, settings.y, width, height)
	local box = self:Box(1, 0, 0, 0, settings.opacity)
	box:SetSize(width * scale, height * scale)
	box:SetPoint(settings.point, self, settings.point, x * scale, y * scale)
	for _, side in ipairs({"TOP", "BOTTOM"}) do
		if settings.neon == "both" or settings.neon == side:lower() then
			local line = self:Box(3, LUIm:GetAccent())
			line:SetPoint(side .. "LEFT", box, side .. "LEFT", 0, 0)
			line:SetPoint(side .. "RIGHT", box, side .. "RIGHT", 0, 0)
			line:SetHeight(1)
		end
	end
	return box
end

local EDGE = 12 -- of a window

function Canvas:Icons(box, columns, size, space, top)
	local step, height = (size + space) * self.scale, box:GetHeight()
	for line = 0, floor((height - (top + EDGE) * self.scale) / step) - 1 do
		for column = 0, columns - 1 do
			local icon = self:Box(2, 0.45, 0.45, 0.5, 0.8)
			icon:SetSize(size * self.scale, size * self.scale)
			icon:SetPoint("TOPLEFT", box, "TOPLEFT", EDGE * self.scale + column * step, -top * self.scale - line * step)
		end
	end
end

function Canvas:Lines(box, count, height, top)
	for i = 0, count - 1 do
		local line = self:Box(2, 1, 1, 1, i % 4 == 0 and 0.8 or 0.4)
		line:SetSize(box:GetWidth() * (i % 4 == 0 and 0.5 or 0.85 - i % 3 * 0.1), max(1, height * 0.5 * self.scale))
		line:SetPoint("TOPLEFT", box, "TOPLEFT", EDGE * self.scale, -(top + i * height * 1.4) * self.scale)
	end
end

function Canvas:Outline(left, bottom, right, top)
	local scale = self.scale
	local r, g, b = LUIm:GetAccent()
	local function Line(x, y, width, height)
		local line = self:Box(7, r, g, b)
		line:SetSize(max(1, width * scale), max(1, height * scale))
		line:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", x * scale, y * scale)
	end
	Line(left, bottom, right - left, 0)
	Line(left, top, right - left, 0)
	Line(left, bottom, 0, top - bottom)
	Line(right, bottom, 0, top - bottom)
end

function Canvas:Begin(width)
	self.scale, self.used, self.layer = width / UIParent:GetWidth(), 0, "ARTWORK"
	self:SetSize(width, UIParent:GetHeight() * self.scale)
end

function Canvas:End()
	for i = self.used + 1, #self.boxes do self.boxes[i]:Hide() end
end

--- Draw the modules as they are with a layout.
---@param width number
---@param id string @ of the layout
---@param more fun(canvas: table)? @ draws on top of that
function Canvas:Draw(width, id, more)
	self:Begin(width)
	for _, module in ipairs(LUIm.modules) do
		if module.info.drawLayout then LUIm.Call(module.info.drawLayout, self, LUIm:GetLayoutSettings(module, id)) end
	end
	if more then LUIm.Call(more, self) end
	self:End()
end

--- Draw the screen as it would be after "Install", with all choices.
---@param width number
---@param more fun(canvas: table)? @ draws on top of that
---@param without LUImModule? @ is left out
function Canvas:DrawChosen(width, more, without)
	self:Begin(width)
	for _, module in ipairs(LUIm.modules) do
		if module ~= without and module.info.drawLayout and IsChosen(module) then LUIm.Call(module.info.drawLayout, self, Installer.GetChosenSettings(module)) end
	end
	if more then LUIm.Call(more, self) end
	self:End()
end

--- The same with one module in front of the others.
---@param width number
---@param module LUImModule
function Canvas:DrawModule(width, module)
	self:DrawChosen(width, function()
		if not IsChosen(module) then return end
		self.layer = "OVERLAY"
		self:Box(-8, 0, 0, 0, 0.6):SetAllPoints(self)
		local info, settings = module.info, Installer.GetChosenSettings(module)
		local draw = info.drawPreview or info.drawLayout
		if draw then
			LUIm.Call(draw, self, settings, Installer.GetChosenSettings)
		elseif info.getAreas then
			LUIm.Call(info.getAreas, function(_, left, bottom, right, top)
				if left then self:Outline(left, bottom, right, top) end
			end, settings, Installer.GetChosenSettings)
		end
	end, module)
end

---@param parent Frame
function Installer.CreateCanvas(parent)
	local canvas = CreateFrame("Frame", nil, parent)
	for name, method in pairs(Canvas) do canvas[name] = method end
	canvas.boxes = {}
	canvas:SetClipsChildren(true)
	canvas.back = canvas:CreateTexture(nil, "BACKGROUND")
	canvas.back:SetAllPoints(canvas)
	canvas.back:SetColorTexture(0.16, 0.18, 0.2)
	return canvas
end

-- ####################################################################################################################
-- ##### Cards ########################################################################################################
-- ####################################################################################################################

local PAD, GAP = 14, 16

local Card = {}
Card.__index = Card

function Card:Paint()
	local selected = self.info.isChosen(self.item)
	UI:Paint(self.fill, {Color = "Line", Alpha = (selected or self.hovered) and 0.09 or 0.035})
	UI:PaintEdge(self.edge, selected and {Color = "Accent", Alpha = 1, Size = 2} or {Color = "Line", Alpha = self.hovered and 0.5 or 0.2, Size = 1})
end
Card.Style = Card.Paint

local function CreateCard(parent, info, item)
	local frame = CreateFrame("Button", nil, parent)
	local card = setmetatable({frame = frame, info = info, item = item, onClick = function() info.choose(item) end}, Card)
	card.fill = frame:CreateTexture(nil, "BACKGROUND")
	card.fill:SetAllPoints(frame)
	card.edge = UI:CreateEdge(frame, "OVERLAY")
	card.canvas = Installer.CreateCanvas(frame)
	card.title = UI:CreateText(frame, "DialogTitle")
	card.title:SetText(item.title)
	card.text = UI:CreateText(frame, "Body")
	card.text:SetWordWrap(true)
	card.text:SetJustifyH("LEFT")
	card.text:SetText(item.desc)
	UI:AttachStates(card)
	UI:Register(card)
	return card
end

--- Arrange the card for a width and return its height.
function Card:Layout(width)
	local frame, pad = self.frame, Pixel:Snap(self.frame, PAD)
	self.info.draw(self.canvas, width - 2 * pad, self.item)
	local y = pad
	for _, part in ipairs({self.canvas, self.title, self.text}) do
		part:ClearAllPoints()
		part:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -y)
		if part ~= self.canvas then part:SetWidth(width - 2 * pad) end
		y = y + Pixel:Ceil(frame, part == self.canvas and part:GetHeight() or part:GetStringHeight()) + Pixel:Snap(frame, 10)
	end
	return y
end

--- Things to choose from, each with a picture and a sentence, two in a line. For a row of the kind "custom".
---@param parent Frame
---@param info {items: {title: string, desc: string}[], isChosen: fun(item): boolean; choose: fun(item); draw: fun(canvas, width: number, item)}
function Installer.CreateCards(parent, info)
	local frame = CreateFrame("Frame", nil, parent)
	local cards, object = {}, {frame = frame}
	function object:Refresh()
		for _, card in ipairs(cards) do
			card:Paint()
			if self.width then card:Layout(self.width) end -- what is on the picture can depend on another choice
		end
	end
	for i, item in ipairs(info.items) do cards[i] = CreateCard(frame, info, item) end
	function object:Measure(width)
		local gap = Pixel:Snap(frame, GAP)
		local cardWidth = Pixel:Floor(frame, (width - gap) / 2)
		self.width = cardWidth
		local top = 0
		for i = 1, #cards, 2 do
			local height = max(cards[i]:Layout(cardWidth), cards[i + 1] and cards[i + 1]:Layout(cardWidth) or 0)
			for column = 0, 1 do
				local card = cards[i + column]
				if card then
					card.frame:SetSize(cardWidth, height)
					card.frame:ClearAllPoints()
					card.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", column * (cardWidth + gap), -top)
				end
			end
			top = top + height + gap
		end
		return top - gap
	end
	object.cards = cards
	return object
end

-- ####################################################################################################################
-- ##### Way ##########################################################################################################
-- ####################################################################################################################

local WAYS = {
	{id = "quick", title = L["Quick"], desc = L["The layout and your other addons. Everything else gets the defaults."]},
	{id = "steps", title = L["Step by Step"], desc = L["The same, and a page with a picture for every module. It asks for what changes how things look or feel."]},
}

local function DrawAreas(canvas)
	for _, area in ipairs(LUIm:GetAreas(IsChosen, Installer.GetChosenSettings)) do canvas:Outline(area.left, area.bottom, area.right, area.top) end
end

local function CreateWayCards(parent)
	return Installer.CreateCards(parent, {
		items = WAYS,
		isChosen = function(way) return Installer.way == way.id end,
		choose = function(way)
			Installer:SetWay(way.id)
			Installer.window:RefreshPage()
		end,
		draw = function(canvas, width, way) canvas:DrawChosen(width, way.id == "steps" and DrawAreas or nil) end,
	})
end

Installer:AddPage({
	id = "start", quick = true, title = L["Welcome"], desc = L["How much do you want to be asked? Nothing changes before \"Install\" on the last page."],
	sections = {{rows = {{kind = "custom", flush = true, create = CreateWayCards}}}},
})

-- ####################################################################################################################
-- ##### Layout #######################################################################################################
-- ####################################################################################################################

local function CreateLayoutCards(parent)
	local object
	object = Installer.CreateCards(parent, {
		items = LUIm.layouts,
		isChosen = function(layout) return GetChosenLayout() == layout.id end,
		choose = function(layout)
			chosen.layout = layout.id
			object:Refresh()
		end,
		draw = function(canvas, width, layout) canvas:Draw(width, layout.id) end,
	})
	return object
end

Installer:AddPage({
	id = "layout", quick = true, title = L["Layout"], desc = L["Choose how LUIm looks. Everything can be changed later in the settings."],
	sections = {{rows = {{kind = "custom", flush = true, create = CreateLayoutCards}}}},
	summary = function() return LUIm:GetLayout(GetChosenLayout()).title end,
	install = function()
		-- This resets the profile. What the player saw on the pages counts, also where nothing was clicked.
		for _, module in ipairs(LUIm.modules) do chosen.modules[module.name] = IsChosen(module) end
		LUIm:SetLayout(GetChosenLayout())
		chosen.layout = nil
	end,
})

-- ####################################################################################################################
-- ##### Color and Font ###############################################################################################
-- ####################################################################################################################

-- What the page shows is what comes with the layout, unless the player chooses something.
local function GetLook()
	local layout = LUIm:GetLayout(GetChosenLayout()).profile or {}
	local accent, default, look = layout.accent or {}, LUIm.defaults.profile.accent, chosen.look
	local custom = look.custom
	if custom == nil then custom = accent.custom or default.custom end
	return custom, look.color or {accent.r or default.r, accent.g or default.g, accent.b or default.b}, look.font or layout.font or LUIm.defaults.profile.font
end

Installer:AddPage({
	id = "look", title = L["Color and Font"], desc = L["What all modules share. The pictures of the installer keep the color of now."],
	sections = {{rows = {
		{
			kind = "dropdown", name = L["Accent color"], desc = L["The color of everything that is active or selected."],
			items = {{value = false, text = L["Class Color"]}, {value = true, text = L["Custom"]}},
			get = function() return (GetLook()) end, set = function(custom) chosen.look.custom = custom end,
		},
		{
			kind = "color", name = L["Custom color"], desc = L["Used when the accent color is set to Custom."], disabled = function() return not GetLook() end,
			get = function()
				local _, color = GetLook()
				return color[1], color[2], color[3]
			end,
			set = function(r, g, b) chosen.look.color = {r, g, b} end,
		},
		{
			kind = "dropdown", name = L["Font"], desc = L["For all texts that have no font of their own."], items = function() return LUIm:GetMediaItems("font") end,
			get = function() return (select(3, GetLook())) end, set = function(font) chosen.look.font = font end,
		},
	}}},
	forget = function() chosen.look = {} end,
	summary = function()
		if next(chosen.look) == nil then return end
		local custom, _, font = GetLook()
		return format(L["Accent color: %s. Font: %s."], custom and L["Custom"] or L["Class Color"], font)
	end,
	-- After the layout, which resets the profile.
	install = function()
		if next(chosen.look) == nil then return end
		local profile, custom, color, font = LUIm.db.profile, GetLook()
		profile.accent.custom, profile.accent.r, profile.accent.g, profile.accent.b, profile.font = custom, color[1], color[2], color[3], font
		chosen.look = {}
	end,
})

-- ####################################################################################################################
-- ##### Modules ######################################################################################################
-- ####################################################################################################################

local function Forget() chosen.modules, chosen.settings = {}, {} end

-- After the layout, which resets the profile.
local function InstallModules()
	for _, module in ipairs(LUIm.modules) do
		-- Only what is not as by default is saved, as everywhere.
		if IsChosen(module) ~= module:IsWanted() then LUIm.db.profile.modules[module.name] = IsChosen(module) end
		for choice, value in pairs(chosen.settings[module.name] or {}) do Write(choice, module.db.profile, value) end
	end
	Forget()
end

local function Describe()
	local off, changed = {}, {}
	for _, module in ipairs(LUIm.modules) do
		if not IsChosen(module) then
			off[#off + 1] = module.info.title
		elseif next(chosen.settings[module.name] or {}) ~= nil then
			changed[#changed + 1] = module.info.title
		end
	end
	local text = #off > 0 and format(L["Turned off: %s."], tconcat(off, ", ")) or L["All of them are on."]
	if #changed > 0 then text = text .. " " .. format(L["With your choices: %s."], tconcat(changed, ", ")) end
	return text
end

Installer:AddPage({
	id = "modules", title = L["Modules"], desc = L["Turn off what the game or another addon should do."],
	sections = function()
		local rows = {}
		for i, module in ipairs(LUIm.modules) do
			rows[i] = {
				kind = "toggle", name = module.info.title, desc = module.info.desc,
				get = function() return IsChosen(module) end,
				set = function(wanted) Installer.ChooseModule(module, wanted) end,
			}
		end
		return {{rows = rows}}
	end,
	forget = Forget, summary = Describe, install = InstallModules,
})
