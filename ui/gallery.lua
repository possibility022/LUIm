--- The gallery: a window that shows every part of the toolkit, for trying it out and for checking themes.
-- Values live in memory only. The window is built the first time it is opened.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Pixel = UI.Pixel

local format, ipairs = string.format, ipairs

---@class UIGallery
---@field window UIWindow? @ once it was opened
local Gallery = {}
UI.Gallery = Gallery

local groups, byTitle = {}, {}

--- Add a page to a group of the sidebar.
---@param title string
---@param page table @ see UIWindow:SetPages
function Gallery:AddPage(title, page)
	local group = byTitle[title]
	if not group then
		group = {title = title, pages = {}}
		byTitle[title] = group
		groups[#groups + 1] = group
	end
	group.pages[#group.pages + 1] = page
end

--- A get and a set function for a value that is only kept here.
---@param values table
---@param key any
function Gallery.Bind(values, key)
	return function() return values[key] end, function(value) values[key] = value end
end

-- ####################################################################################################################
-- ##### Window #######################################################################################################
-- ####################################################################################################################

function Gallery:Create()
	self.window = UI:CreateSettingsWindow({
		name = "UIGallery", title = "UI Gallery", version = UI.addonName, icon = UI:Icon("check"), groups = groups,
		footer = {
			left = {{text = "Back to top", style = "Link", onClick = function()
				self.window:ActiveView().scroll:ScrollTo(0, true)
			end}},
			right = {{text = "Done", style = "Primary", onClick = function() self.window:Hide() end}},
		},
	})
end

function Gallery:Toggle()
	if not self.window then self:Create() end
	self.window:Toggle()
end

-- ####################################################################################################################
-- ##### Settings #####################################################################################################
-- ####################################################################################################################
-- A page the size of a real one: switches, lists and sliders side by side.

local Bind = Gallery.Bind
local values = {
	open = "both", close = "none", vendor = true, auction = true, mail = true, click = "swap", compare = false,
	inBag = true, dim = true, scope = {name = true, type = true}, level = true, color = true, size = 37, columns = 12, bind = "short",
}

local function Toggle(name, key, desc)
	local get, set = Bind(values, key)
	return {kind = "toggle", name = name, desc = desc, get = get, set = set}
end

local function Dropdown(name, key, desc, items)
	local get, set = Bind(values, key)
	return {kind = "dropdown", name = name, desc = desc, get = get, set = set, items = items}
end

local function Slider(name, key, desc, low, high)
	local get, set = Bind(values, key)
	return {kind = "slider", name = name, desc = desc, get = get, set = set, min = low, max = high, step = 1}
end

local OPENING = {{value = "both", text = "Open and Close"}, {value = "open", text = "Open Only"}, {value = "none", text = "Leave Alone"}}

Gallery:AddPage("Settings", {
	id = "general", title = "General", desc = "How bags open, look and behave.",
	sections = {
		{title = "Bags", rows = {
			Dropdown("All bags key", "open", "What the key for all bags does.", OPENING),
			Dropdown("Backpack key", "close", "What the key for the backpack does.", OPENING),
			Toggle("Open at vendors", "vendor", "Open the bags together with a vendor's window."),
			Toggle("Open at the auction house", "auction", "Open the bags together with the auction house."),
			Toggle("Open at mailboxes", "mail", "Open the bags together with a mailbox."),
		}},
		{title = "Interactions", rows = {
			Dropdown("Right click on a bag", "click", "What a right click on a bag slot does.",
				{{value = "swap", text = "Swap Bags"}, {value = "menu", text = "Open a Menu"}, {value = "none", text = "Nothing"}}),
			Toggle("Compare without Shift", "compare", "Always show the equipped item beside the tooltip."),
		}},
		{title = "Search", fold = false, rows = {
			Toggle("Search inside the bags", "inBag", "Show the field above the items instead of in its own window."),
			Toggle("Dim other items", "dim", "Items that were not found are dimmed instead of hidden."),
			{kind = "dropdown", name = "Search in", desc = "Which texts of an item are searched.", multi = true, wide = true, width = 260,
				items = {{value = "name", text = "Name"}, {value = "type", text = "Type"}, {value = "set", text = "Equipment set"}, {value = "text", text = "Tooltip"}},
				get = function(key) return values.scope[key] end, set = function(key, checked) values.scope[key] = checked end},
		}},
		{title = "Items", note = "applies to bags and the bank", fold = true, rows = {
			Toggle("Item level", "level", "Show the item level on equipment."),
			Toggle("Color by quality", "color", "Color the item level by the quality of the item."),
			Slider("Slot size", "size", "The size of an item slot.", 24, 60),
			Slider("Slots per row", "columns", "How many slots stand side by side.", 6, 24),
			Dropdown("Binding", "bind", "How soulbound and warbound items are marked.",
				{{value = "short", text = "Letters"}, {value = "icon", text = "Icon"}, {value = "none", text = "Not at All"}}),
		}},
	},
})

-- ####################################################################################################################
-- ##### Theme ########################################################################################################
-- ####################################################################################################################

-- A row whose content places itself: layout(width) puts it in order and returns its height.
local function Canvas(build)
	return {kind = "custom", flush = true, create = function(parent)
		local frame = CreateFrame("Frame", nil, parent)
		local layout = build(frame)
		return {frame = frame, Measure = function(_, width) return layout(width) end}
	end}
end

local PAD = 14

Gallery:AddPage("Theme", {
	id = "colors", title = "Colors", desc = "The palette of the current theme.",
	sections = {{title = "Palette", rows = {Canvas(function(frame)
		local swatches = {}
		for _, name in ipairs({"Accent", "OnAccent", "Surface", "Raised", "Field", "FieldHover", "FieldPressed", "Track", "Line",
			"Text", "TextSoft", "TextMuted", "Danger"}) do
			local swatch = {name = name, frame = CreateFrame("Frame", nil, frame)}
			swatch.fill = swatch.frame:CreateTexture(nil, "ARTWORK")
			swatch.fill:SetAllPoints(swatch.frame)
			swatch.edge = UI:CreateEdge(swatch.frame, "OVERLAY")
			swatch.label = UI:CreateText(frame, "Label")
			swatch.label:SetText(name)
			swatches[#swatches + 1] = swatch
		end
		return function()
			local pad = Pixel:Snap(frame, PAD)
			local y = 0
			for i, swatch in ipairs(swatches) do
				if i > 1 then y = y + Pixel:Snap(frame, 8) end
				Pixel:Size(swatch.frame, 64, 26)
				swatch.frame:ClearAllPoints()
				swatch.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -y)
				UI:Paint(swatch.fill, swatch.name)
				UI:PaintEdge(swatch.edge, {Color = "Line", Alpha = 0.3})
				swatch.label:ClearAllPoints()
				swatch.label:SetPoint("TOPLEFT", frame, "TOPLEFT", 2 * pad + swatch.frame:GetWidth(),
					-(y + Pixel:Center(frame, swatch.frame:GetHeight(), Pixel:Ceil(frame, swatch.label:GetStringHeight()))))
				y = y + swatch.frame:GetHeight()
			end
			return y
		end
	end)}}},
})

Gallery:AddPage("Theme", {
	id = "fonts", title = "Fonts", desc = "The font roles of the current theme.",
	sections = {{title = "Roles", rows = {Canvas(function(frame)
		local samples = {}
		for _, role in ipairs({"PageTitle", "WindowTitle", "PageDescription", "Label", "Body", "Muted", "Section", "NavGroup", "NavItem",
			"Button", "ButtonDanger", "ButtonLink"}) do
			local sample = UI:CreateText(frame, role)
			sample:SetText(format("%s: The quick brown fox jumps over the lazy dog, 0123456789", role))
			samples[#samples + 1] = sample
		end
		return function(width)
			local pad, y = Pixel:Snap(frame, PAD), 0
			for i, sample in ipairs(samples) do
				if i > 1 then y = y + Pixel:Snap(frame, 14) end
				sample:ClearAllPoints()
				sample:SetWidth(width - 2 * pad)
				sample:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -y)
				y = y + Pixel:Ceil(frame, sample:GetStringHeight())
			end
			return y
		end
	end)}}},
})
