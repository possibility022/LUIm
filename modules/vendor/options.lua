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

-- What LUIm does by itself begins at the next vendor, so nothing has to be updated.
local work = LUIm.CreateRows({module = Vendor, update = function() end})

function Vendor:CreateSections()
	local rows = Bags.CreateRows(self)
	local function IsGame() return self.db.profile.window ~= "luim" end
	local function IsList() return self.db.profile.view == "list" end
	local window = {
		rows.Dropdown(L["At the vendor"], "window", {{value = "luim", text = L["Only this window"]}, {value = "game", text = L["The one of the game"]}}),
		rows.Dropdown(L["Goods"], "view", {{value = "list", text = L["As a list"]}, {value = "icons", text = L["As icons with prices"]}}, {desc = L["A button in the window changes it too."]}),
		rows.Dropdown(L["Equipment"], "filter", {{value = "class", text = L["For your class"]}, {value = "all", text = L["Everything"]}},
			{desc = L["Only vendors with equipment for several classes leave something out."]}),
		rows.Slider(L["Width"], "width", 260, 600, {step = 5, disabled = function() return not IsList() end, desc = L["Of the list. With icons the window is as wide as a row of them."]}),
		rows.Slider(L["Icons in a row"], "columns", 4, 12, {disabled = IsList}),
		rows.Slider(L["Height"], "height", 260, 1000, {step = 10, desc = L["At most. The window is lower when there are fewer goods."]}),
		rows.Slider(L["Size of the icons"], "size", 24, 56),
		rows.Slider(L["Spacing"], "space", 2, 20, {disabled = IsList, desc = L["Between the icons."]}),
		rows.FontSize("fontSize", 8, 18), rows.Background("opacity"), rows.NeonLine("neon"),
	}
	for i = 2, #window do window[i].hidden = IsGame end
	window[3].hidden = function() return IsGame() or not self.HasFilter() end
	return {
		Bags.CreateObstacleSection(self, IsGame),
		LUIm.CreateSection(L["Window"], window),
		Bags.CreateItemSection(self, IsGame),
		LUIm.CreateSection(L["By itself"], {
			work.Toggle(L["Say what was done"], "report", {desc = L["One line in the chat with what was sold, repaired and bought. What was not possible is always said."]}),
		}, {note = L["What LUIm does by itself is on the pages below this one."]}),
		Bags.CreatePositionSection(self, IsGame),
	}
end

-- ####################################################################################################################
-- ##### By Itself ####################################################################################################
-- ####################################################################################################################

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
		LUIm.CreateSection(L["Sell junk by itself"], {
			work.Toggle(L["Enabled"], "sell", {desc = L["Gray items, one after the other. A button in the window of the vendor does it once."]}),
			{kind = "text", text = L["Never sold by itself either: the favorites of the bags, items of an equipment set, what is restocked, and what can still be given back for what it has cost."]},
		}),
		CreateListSection("keep", "also", {title = L["Never sell"],
			note = L["Exceptions: these stay, whatever they are."]}),
		CreateListSection("also", "keep", {title = L["Sell as well"], note = L["These are sold although they are not junk: all you carry of them, at every vendor."]}),
	}
end

local function CreateRepairSections()
	return {LUIm.CreateSection(L["Repair by itself"], work.Part({
		work.Toggle(L["Enabled"], "repair", {desc = L["Everything, at each vendor who can."]}),
		work.Input(L["Up to a price, in gold"], "limit", {
			numeric = true, min = 0, max = 100000, desc = L["Above it only a line in the chat says what it would cost. 0 is no limit. 0.5 is 50 silver."],
			get = function() return Vendor.db.profile.limit / COPPER_PER_GOLD end,
			set = function(value) Vendor.db.profile.limit = floor(value * COPPER_PER_GOLD + 0.5) end,
		}),
		work.Toggle(L["Money of the guild first"], "guild", {desc = L["Where your rank allows it and there is enough. Otherwise you pay yourself."]}),
	}))}
end

local function CreateStockSections()
	return {
		LUIm.CreateSection(L["Restock by itself"], {
			work.Toggle(L["Enabled"], "restock", {desc = L["Buys what is missing from the list below, as long as there is room and money."]}),
			{kind = "text", text = L["Only for money. What a vendor sells by five or by two hundred is bought until there is enough, so there may be a few more than you want."]},
		}),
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
