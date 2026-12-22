--- UI toolkit: themed controls and windows made of plain frames and textures.
-- The ui/ folder is self-contained. It only knows the WoW API and the private table of the addon that loads it, so it can be
-- moved into an addon of its own. The host passes in what it owns (accent color, font, translated texts) with UI:Configure.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@type string
local addonName, ns = ...

---@class UIToolkit
---@field Pixel UIPixel
---@field Tween UITween
local UI = {}
ns.UI = UI

local ipairs, pairs, pcall, type = ipairs, pairs, pcall, type
local sort = table.sort

UI.addonName = addonName
UI.mediaPath = "Interface\\AddOns\\" .. addonName .. "\\ui\\media\\"

-- Texts the toolkit shows by itself, in English. The host replaces them with translations through Configure.
UI.strings = {}

-- ####################################################################################################################
-- ##### Widget Registry ##############################################################################################
-- ####################################################################################################################
-- Every widget draws itself in :Style(). The registry calls it again when the theme, the accent or the pixel grid changes.
-- Weak keys: a widget its owner dropped is not kept alive.

local widgets = setmetatable({}, {__mode = "k"})
local widgetCount = 0

-- Restyle order: controls first, then what is laid out by their size.
UI.ORDER_CONTROL, UI.ORDER_LAYOUT, UI.ORDER_WINDOW = 1, 2, 3

---@param widget table @ needs a :Style() method
---@param order number? @ one of UI.ORDER_*, controls by default
function UI:Register(widget, order)
	widgetCount = widgetCount + 1
	widgets[widget] = {order = order or self.ORDER_CONTROL, id = widgetCount}
	return widget
end

-- Frames that open and close with everything in them: windows, the dialog and the menu. While one is closed nothing of it is
-- drawn; it is marked and catches up when it opens.
local roots = setmetatable({}, {__mode = "k"}) -- frame -> {stale}

---@param frame Frame
function UI:RegisterRoot(frame)
	roots[frame] = {stale = false}
end

-- The nearest root a region is in, false without one. `known` remembers the answers during one pass.
local function RootOf(region, known)
	if not region then return false end
	local root = known[region]
	if root == nil then
		root = roots[region] and region or RootOf(region:GetParent(), known)
		known[region] = root
	end
	return root
end

--- A test for the regions that are to be drawn now: all but those in closed roots, or with `only` those of that root.
---@param only Frame?
---@return function
function UI:GetDrawFilter(only)
	if not only then
		for frame, state in pairs(roots) do
			if not frame:IsShown() then state.stale = true end
		end
	end
	local known = {}
	return function(region)
		local root = region and region.GetParent and RootOf(region, known) or false
		if only then return root == only end
		return not root or root:IsShown()
	end
end

--- Call before a root is shown: it catches up with what changed while it was closed.
---@param frame Frame
function UI:Wake(frame)
	local state = roots[frame]
	if not state or not state.stale then return end
	state.stale = false
	self:RefreshTheme(frame)
end

local function Protected(widget, method)
	local ok, err = pcall(widget[method], widget)
	if not ok then geterrorhandler()(err) end
end

--- Draw every widget again. An error in one of them is reported and does not stop the others.
---@param only Frame? @ a root: draw just what is in it
function UI:Restyle(only)
	local ToDraw = self:GetDrawFilter(only)
	local list = {}
	for widget in pairs(widgets) do
		if ToDraw(widget.frame) then list[#list + 1] = widget end
	end
	sort(list, function(a, b)
		local first, second = widgets[a], widgets[b]
		if first.order ~= second.order then return first.order < second.order end
		return first.id < second.id
	end)
	-- Windows find their scale first: everything in them is rounded to the pixels of that scale.
	for _, widget in ipairs(list) do
		if widget.Rescale then Protected(widget, "Rescale") end
	end
	for _, widget in ipairs(list) do Protected(widget, "Style") end
end

-- ####################################################################################################################
-- ##### Host Configuration ###########################################################################################
-- ####################################################################################################################

--- Settings that belong to the addon using the toolkit. Everything is optional, and can be given again at any time.
---@param options table @ {accent = {r, g, b}, font = "path", strings = {Search = "..."}}
function UI:Configure(options)
	local redraw = false
	if type(options.strings) == "table" then
		for key, text in pairs(options.strings) do
			if self.strings[key] ~= text then
				self.strings[key] = text
				redraw = true
			end
		end
		if redraw then
			local list = {}
			for widget in pairs(widgets) do
				if widget.Translate then list[#list + 1] = widget end
			end
			for _, widget in ipairs(list) do Protected(widget, "Translate") end
		end
	end
	if options.font and options.font ~= self.font then
		self.font = options.font
		redraw = true
	end
	if options.accent then self:SetAccent(options.accent[1], options.accent[2], options.accent[3]) end
	if redraw then self:RefreshTheme() end
end

--- A text of the toolkit in the host's language; the key itself is the English text.
---@param key string
---@return string
function UI:String(key)
	return self.strings[key] or key
end
