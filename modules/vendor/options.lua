--- The pages of the vendor in the settings window. The lists of items are made in modules/bags/lists.lua.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local Vendor = LUIm:GetModule("Vendor") ---@type LUImVendor

local floor = math.floor

local COPPER_PER_GOLD = 10000

local function Row(kind, name, key, row)
	row.kind, row.name = kind, name
	row.get = row.get or function() return Vendor.db.profile[key] end
	row.set = row.set or function(value)
		Vendor.db.profile[key] = value
		Vendor:Update()
	end
	return row
end

-- What LUIm does by itself begins at the next vendor, so nothing has to be updated.
local function Switch(name, key, desc)
	return Row("toggle", name, key, {desc = desc, set = function(value) Vendor.db.profile[key] = value end})
end

local function ResetPosition()
	local place, settings = Vendor.info.defaults.profile, Vendor.db.profile
	settings.point, settings.x, settings.y = place.point, place.x, place.y
	Vendor:Update()
	LUIm.callbacks:Fire("OptionsChanged")
end

function Vendor:CreateSections()
	local function IsGame() return self.db.profile.window ~= "luim" end
	return {
		Bags.CreateObstacleSection(self, IsGame),
		{title = L["Window"], rows = {
			Row("dropdown", L["Window of vendors"], "window", {items = {{value = "luim", text = L["LUIm"]}, {value = "game", text = L["The one of the game"]}}}),
			Row("dropdown", L["Goods"], "view", {disabled = IsGame, items = {{value = "list", text = L["As a list"]}, {value = "icons", text = L["As icons with prices"]}},
				desc = L["A button in the window changes it too."]}),
			Row("dropdown", L["Equipment"], "filter", {disabled = IsGame, items = {{value = "class", text = L["For your class"]}, {value = "all", text = L["Everything"]}},
				desc = L["Only vendors with equipment for several classes leave something out."]}),
			Row("slider", L["Width of the list"], "width", {min = 260, max = 600, step = 5, disabled = function() return IsGame() or self.db.profile.view ~= "list" end}),
			Row("slider", L["Icons in a row"], "columns", {min = 4, max = 12, step = 1, disabled = function() return IsGame() or self.db.profile.view == "list" end}),
			Row("slider", L["Height of the window"], "height", {min = 260, max = 1000, step = 10, disabled = IsGame, desc = L["The window is lower when there are fewer goods."]}),
			Row("slider", L["Size of the icons"], "size", {min = 24, max = 56, step = 1, disabled = IsGame}),
			Row("slider", L["Space between the icons"], "space", {min = 2, max = 20, step = 1, disabled = function() return IsGame() or self.db.profile.view == "list" end}),
			Row("slider", L["Font size"], "fontSize", {min = 8, max = 18, step = 1, disabled = IsGame}),
			Row("slider", L["Background"], "opacity", {min = 0, max = 1, step = 0.05, percent = true, disabled = IsGame}),
			Row("dropdown", L["Neon line"], "neon", {disabled = IsGame, items = {
				{value = "top", text = L["Top"]}, {value = "bottom", text = L["Bottom"]}, {value = "both", text = L["Both"]}, {value = "none", text = L["None"]},
			}}),
		}},
		{title = L["Items"], rows = Bags.CreateItemRows(self, IsGame)},
		{title = L["By itself"], note = L["What LUIm does by itself is on the pages below this one."], rows = {
			Switch(L["Say what was done"], "report", L["One line in the chat with what was sold, repaired and bought. What was not possible is always said."]),
		}},
		{title = L["Position"], hidden = IsGame, rows = {
			Row("toggle", L["Lock position"], "locked", {desc = L["Unlocked, the window can be dragged by every empty place of it, outside of combat."]}),
			Row("slider", L["Horizontal"], "x", {min = -2500, max = 2500, step = 1}),
			Row("slider", L["Vertical"], "y", {min = -1500, max = 1500, step = 1}),
			{kind = "buttons", buttons = {{text = L["Reset Position"], onClick = ResetPosition}}},
		}},
	}
end

-- ####################################################################################################################
-- ##### By Itself ####################################################################################################
-- ####################################################################################################################

local function IsOff(key) return function() return not Vendor.db.profile[key] end end

-- `key` is the list in the settings, `other` one that cannot have the same item.
local function CreateListSection(key, other, info)
	info.getList = function() return Vendor.db.profile[key] end
	info.onAdd = function(id)
		if other then Vendor.db.profile[other][id] = nil end
	end
	info.onChange = function() Vendor:QueueRefresh() end
	return Bags.CreateListSection(info)
end

local function CreateSellSections()
	return {
		{rows = {
			Switch(L["Sell junk by itself"], "sell", L["Gray items, one after the other. A button in the window of the vendor does it once."]),
			{kind = "text", text = L["Never sold by itself either: the favorites of the bags, items of an equipment set, what is restocked, and what can still be given back for what it has cost."]},
		}},
		CreateListSection("keep", "also", {title = L["Never sell"],
			note = L["Exceptions: these stay, whatever they are."]}),
		CreateListSection("also", "keep", {title = L["Sell as well"], note = L["These are sold although they are not junk: all you carry of them, at every vendor."]}),
	}
end

local function CreateRepairSections()
	return {{rows = {
		Switch(L["Repair by itself"], "repair", L["Everything, at each vendor who can."]),
		Row("input", L["Up to a price, in gold"], "limit", {
			numeric = true, min = 0, max = 100000, disabled = IsOff("repair"), desc = L["Above it only a line in the chat says what it would cost. 0 is no limit. 0.5 is 50 silver."],
			get = function() return Vendor.db.profile.limit / COPPER_PER_GOLD end,
			set = function(value) Vendor.db.profile.limit = floor(value * COPPER_PER_GOLD + 0.5) end,
		}),
		Row("toggle", L["Money of the guild first"], "guild", {disabled = IsOff("repair"), set = function(value) Vendor.db.profile.guild = value end,
			desc = L["Where your rank allows it and there is enough. Otherwise you pay yourself."]}),
	}}}
end

local function CreateStockSections()
	return {
		{rows = {
			Switch(L["Restock by itself"], "restock", L["Buys what is missing from the list below, as long as there is room and money."]),
			{kind = "text", text = L["Only for money. What a vendor sells by five or by two hundred is bought until there is enough, so there may be a few more than you want."]},
		}},
		CreateListSection("stock", nil, {numbers = true, title = L["Always in the bags"],
			note = L["Alt and a click on the goods of a vendor does the same."]}),
	}
end

function Vendor:CreatePages()
	return {{title = L["By itself"], pages = {
		{id = "vendor:sell", title = L["Junk"], desc = L["What a vendor buys from you. Holding Shift while you open a vendor leaves all of this out."], sections = CreateSellSections},
		{id = "vendor:repair", title = L["Repairs"], desc = L["Holding Shift while you open a vendor leaves all of this out."], sections = CreateRepairSections},
		{id = "vendor:stock", title = L["Restocking"], desc = L["Holding Shift while you open a vendor leaves all of this out."], sections = CreateStockSections},
	}}}
end

-- What the installer asks for, and its picture, see installer/steps.lua.
Vendor.info.choices = {
	{kind = "dropdown", key = "view", name = L["Goods"], items = {{value = "list", text = L["As a list"]}, {value = "icons", text = L["As icons with prices"]}}},
	{kind = "slider", key = "opacity", name = L["Background"], min = 0, max = 1, step = 0.05, percent = true},
}
function Vendor.info.drawPreview(canvas, settings)
	if settings.view == "list" then
		canvas:Lines(canvas:Window(settings, settings.width, settings.height), 12, 20, 50)
	else
		canvas:Icons(canvas:Window(settings, settings.columns * (settings.size + settings.space) + 18, settings.height), settings.columns, settings.size, settings.space, 50)
	end
end
