--- The pages of the installer: the layout and the modules.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UI = LUIm.UI
local Pixel = UI.Pixel

local CreateFrame, ipairs, max, pairs, setmetatable = CreateFrame, ipairs, math.max, pairs, setmetatable

-- What the player chose. Nothing is written before "Install" is pressed.
local chosen = {layout = nil, modules = {}}
local Installer = LUIm.Installer ---@type LUImInstaller

--- The layout "Install" would use: the one the player clicked on, or the one that is there.
---@return string id
function Installer.GetChosenLayout()
	return chosen.layout or LUIm:GetLayout(LUIm.db.profile.layout) and LUIm.db.profile.layout or LUIm.layouts[1].id
end
local GetChosenLayout = Installer.GetChosenLayout

-- ####################################################################################################################
-- ##### Small Picture of a Layout ####################################################################################
-- ####################################################################################################################

-- The screen in small. A module draws on it with `info.drawLayout(canvas, settings)`:
--   canvas.scale                   size of a unit of the screen
--   canvas:Box(level, r, g, b, a)  a rectangle to be placed; one of a higher level, up to 7, lies on top
local Canvas = {}

function Canvas:Box(level, r, g, b, a)
	self.used = self.used + 1
	local box = self.boxes[self.used]
	if not box then
		box = self:CreateTexture()
		self.boxes[self.used] = box
	end
	box:SetDrawLayer("ARTWORK", level)
	box:SetColorTexture(r, g, b, a or 1)
	box:ClearAllPoints()
	box:Show()
	return box
end

--- Draw the modules as they are with a layout.
---@param width number
---@param id string @ of the layout
---@param more fun(canvas: table)? @ draws on top of that
function Canvas:Draw(width, id, more)
	self.scale, self.used = width / UIParent:GetWidth(), 0
	self:SetSize(width, UIParent:GetHeight() * self.scale)
	for _, module in ipairs(LUIm.modules) do
		if module.info.drawLayout then LUIm.Call(module.info.drawLayout, self, LUIm:GetLayoutSettings(module, id)) end
	end
	if more then LUIm.Call(more, self) end
	for i = self.used + 1, #self.boxes do self.boxes[i]:Hide() end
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
	local canvas = CreateFrame("Frame", nil, frame)
	for name, method in pairs(Canvas) do canvas[name] = method end
	canvas.boxes = {}
	canvas:SetClipsChildren(true)
	canvas.back = canvas:CreateTexture(nil, "BACKGROUND")
	canvas.back:SetAllPoints(canvas)
	canvas.back:SetColorTexture(0.16, 0.18, 0.2)
	card.canvas = canvas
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
	id = "layout", title = L["Layout"], desc = L["Choose how LUIm looks. Everything can be changed later in the settings."],
	sections = {{rows = {{kind = "custom", flush = true, create = CreateLayoutCards}}}},
	install = function()
		LUIm:SetLayout(GetChosenLayout())
		chosen.layout = nil
	end,
})

-- ####################################################################################################################
-- ##### Modules ######################################################################################################
-- ####################################################################################################################

--- Whether a module would be on after "Install".
function Installer.IsModuleChosen(module)
	local wanted = chosen.modules[module.name]
	if wanted == nil then return module:IsWanted() end
	return wanted
end
local IsChosen = Installer.IsModuleChosen

-- After the layout, which resets the profile: what the player saw here counts, also where nothing was clicked.
local function InstallModules()
	for _, module in ipairs(LUIm.modules) do
		local wanted = chosen.modules[module.name]
		if wanted ~= nil then LUIm.db.profile.modules[module.name] = wanted end
	end
	chosen.modules = {}
end

Installer:AddPage({
	id = "modules", title = L["Modules"], desc = L["Turn off what the game or another addon should do."],
	sections = function()
		local rows = {}
		for i, module in ipairs(LUIm.modules) do
			rows[i] = {
				kind = "toggle", name = module.info.title, desc = module.info.desc,
				get = function() return IsChosen(module) end,
				set = function(wanted) chosen.modules[module.name] = wanted end,
			}
		end
		return {{rows = rows}}
	end,
	install = InstallModules,
})
