--- The pages of the bags in the settings window.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags

local ipairs = ipairs

-- One setting of a module with a window of items.
local function Row(module, kind, name, key, row)
	row.kind, row.name = kind, name
	row.get = function() return module.db.profile[key] end
	row.set = function(value)
		module.db.profile[key] = value
		module:Update()
	end
	return row
end
Bags.CreateSettingRow = Row

local function GetOrders()
	local items = {}
	for i, order in ipairs(Bags.ORDERS) do items[i] = {value = order.id, text = order.title} end
	return items
end

local function ResetPosition(module)
	-- The place in the layout that was installed, or else the default.
	local place = module.GetDefaultPlace and module:GetDefaultPlace() or LUIm:GetLayoutSettings(module, LUIm.db.profile.layout or "")
	local settings = module.db.profile
	settings.point, settings.x, settings.y = place.point, place.x, place.y
	module:Update()
	LUIm.callbacks:Fire("OptionsChanged")
end

--- Why the module does nothing, if it is so, and a way out where another addon for bags is the reason.
---@param module LUImBags|LUImBank|LUImVendor
---@param isHidden function? @ () whether it does not matter now
function Bags.CreateObstacleSection(module, isHidden)
	-- The bank and the vendor can have a reason of their own, which this would not change.
	local function IsNoHelp() return #Bags:GetOthers() == 0 or not (module:GetObstacle() or ""):find(Bags:GetObstacle(), 1, true) end
	return {hidden = function() return isHidden ~= nil and isHidden() or module:GetObstacle() == nil end, rows = {
		{kind = "text", text = function() return module:GetObstacle() or "" end},
		{kind = "buttons", hidden = IsNoHelp, buttons = {{
			text = L["Use the bags of LUIm"], style = "Primary",
			confirm = function() return Bags:DescribeReplacing() end, onClick = function() Bags:ReplaceOthers() end,
		}}},
	}}
end

---@param module LUImBags|LUImBank
---@param columns string @ explains how many icons are in a row
function Bags.CreateWindowSection(module, columns)
	return {title = L["Window"], rows = {
		Row(module, "slider", L["Icons in a row"], "columns", {min = 6, max = 24, step = 1, desc = columns}),
		Row(module, "slider", L["Size of the icons"], "size", {min = 24, max = 56, step = 1}),
		Row(module, "slider", L["Space between the icons"], "space", {min = 2, max = 16, step = 1}),
		Row(module, "slider", L["Font size"], "fontSize", {min = 8, max = 20, step = 1}),
		Row(module, "slider", L["Background"], "opacity", {min = 0, max = 1, step = 0.05, percent = true}),
		Row(module, "dropdown", L["Neon line"], "neon", {items = {
			{value = "top", text = L["Top"]}, {value = "bottom", text = L["Bottom"]}, {value = "both", text = L["Both"]}, {value = "none", text = L["None"]},
		}}),
	}}
end

--- What is seen of a single item.
---@param module LUImBags|LUImBank|LUImVendor
---@param isOff function? @ () whether the window is not used
---@return table[]
function Bags.CreateItemRows(module, isOff)
	return {
		Row(module, "dropdown", L["Colored edge"], "edges", {disabled = isOff, items = {
			{value = "all", text = L["Every item"]}, {value = "uncommon", text = L["Uncommon and better"]}, {value = "rare", text = L["Rare and better"]}, {value = "none", text = L["None"]},
		}, desc = L["In the color of the quality. Things for quests have an edge too, except with \"None\"."]}),
		Row(module, "toggle", L["Item level"], "itemLevel", {disabled = isOff, desc = L["On weapons and armor, in the color of the quality."]}),
	}
end

---@param module LUImBags|LUImBank
function Bags.CreateItemSection(module)
	local rows = Bags.CreateItemRows(module)
	rows[#rows + 1] = Row(module, "toggle", L["Junk without color"], "paleJunk", {desc = L["The pictures of gray items are gray too."]})
	return {title = L["Items"], rows = rows}
end

---@param module LUImBags|LUImBank
---@param note string
function Bags.CreateOrderSection(module, note)
	return {title = L["Order"], note = note, rows = {
		Row(module, "dropdown", L["Inside a group"], "order", {items = GetOrders, desc = L["By kind: place on the body, kind, quality, level and name. A button in the window changes to the price and back."]}),
		Row(module, "dropdown", L["Price"], "priceOf", {items = {{value = "stack", text = L["Of the whole stack"]}, {value = "one", text = L["Of one"]}},
			disabled = function() return module.db.profile.order ~= "price" end}),
	}}
end

function Bags.CreatePositionSection(module)
	return {title = L["Position"], rows = {
		Row(module, "toggle", L["Lock position"], "locked", {desc = L["Unlocked, the window can be dragged by every empty place of it, outside of combat."]}),
		Row(module, "slider", L["Horizontal"], "x", {min = -2500, max = 2500, step = 1}),
		Row(module, "slider", L["Vertical"], "y", {min = -1500, max = 1500, step = 1}),
		{kind = "buttons", buttons = {{text = L["Reset Position"], onClick = function() ResetPosition(module) end}}},
	}}
end

-- What the search finds beyond the shown place, see elsewhere.lua.
local function CreateSearchSection(self)
	local function IsOff() return not self:HasPlaces() or not self.db.profile.searchElsewhere end
	return {title = L["Search"], note = L["The number beside the search says how much there is elsewhere, and a click on it where. It comes from what the module \"All Items\" remembers."], rows = {
		Row(self, "toggle", L["Search elsewhere"], "searchElsewhere", {desc = L["Beyond what the window shows."], disabled = function() return not self:HasPlaces() end}),
		Row(self, "toggle", L["Other characters"], "searchOthers", {disabled = IsOff}),
		Row(self, "toggle", L["Banks"], "searchBanks", {disabled = IsOff}),
		Row(self, "dropdown", L["The number counts"], "searchCount", {items = {{value = "items", text = L["Items"]}, {value = "places", text = L["Places"]}},
			desc = L["Items: with their stacks added up. Places: the bags and the bank of a character are one each."], disabled = IsOff}),
		Row(self, "dropdown", L["The list unfolds"], "searchUnfold", {items = {{value = "click", text = L["By a click"]}, {value = "auto", text = L["By itself"]}},
			desc = L["By itself: when there is nothing in what the window shows."], disabled = IsOff}),
	}}
end

function Bags:CreateSections()
	local order = self.CreateOrderSection(self, L["Only how the items are shown. They stay in their places in the bags."])
	order.rows[#order.rows + 1] = Row(self, "toggle", L["Value in the tooltip"], "tooltip", {desc = L["What an item of the bags or the bank is worth, and where that is known from."]})
	order.rows[#order.rows + 1] = {kind = "text", text = function()
		if self:HasAuctionPrices() then return L["The prices of the auction house come from the addon Auctionator. What is soulbound or has no price there counts with the price of a vendor."] end
		return L["Without the addon Auctionator only the prices of vendors are known."]
	end}
	return {
		self.CreateObstacleSection(self),
		self.CreateWindowSection(self, L["Rows get longer by themselves when the window would not fit on the screen."]),
		self.CreateItemSection(self),
		order,
		CreateSearchSection(self),
		self.CreatePositionSection(self),
	}
end

-- ####################################################################################################################
-- ##### Groups #######################################################################################################
-- ####################################################################################################################

--- Which groups there are, and their order.
---@param module LUImBags|LUImBank
---@param without table<string, boolean> @ groups that this window never has
---@param junk string @ explains what becomes of junk that is not shown
function Bags.CreateGroupSections(module, without, junk)
	local shown, places, titles = {}, {}, {}
	-- The places of the others are not offered, but stay in the settings.
	local function GetOrder()
		local order, offered = Bags.GetGroupOrder(module.db.profile), {}
		for place, id in ipairs(order) do
			if not without[id] then offered[#offered + 1] = place end
		end
		return order, offered
	end
	for _, group in ipairs(Bags.GROUPS) do
		if not without[group.id] then
			titles[#titles + 1] = {value = group.id, text = group.title}
			local i = #titles
			if group.choice then
				shown[#shown + 1] = {
					kind = "toggle", name = group.title,
					get = function() return module.db.profile.groups[group.id] end,
					set = function(value)
						module.db.profile.groups[group.id] = value
						module:Update()
					end,
				}
			end
			places[i] = {
				kind = "dropdown", name = L["Place %d"]:format(i), items = titles,
				get = function()
					local order, offered = GetOrder()
					return order[offered[i]]
				end,
				-- The two change places, so that each group is there once.
				set = function(id)
					local order, offered = GetOrder()
					local to = offered[i]
					for from, other in ipairs(order) do
						if other == id then order[from] = order[to] end
					end
					order[to] = id
					module.db.profile.groupOrder = order
					module:Update()
					LUIm.callbacks:Fire("OptionsChanged")
				end,
			}
		end
	end
	shown[#shown + 1] = Row(module, "toggle", L["Junk"], "junk", {desc = junk})
	shown[#shown + 1] = Row(module, "dropdown", L["Free places"], "free", {items = {
		{value = "one", text = L["One, with the number"]}, {value = "all", text = L["All"]}, {value = "none", text = L["None"]},
	}, desc = L["Items can be laid down there. Bags for one kind of things have a place of their own."]})
	return {
		{title = L["Groups"], note = L["Items of a group that is turned off are where they would be without it, mostly in the group \"Other\"."], rows = shown},
		{title = L["Order of the groups"], rows = places},
	}
end

local function CreateGroupSections()
	return Bags.CreateGroupSections(Bags, {}, L["Gray items. Turned off they are in the bags, but not in the window."])
end

local function CreateFavoriteSections()
	return {Bags.CreateListSection({
		title = L["Favorites"], note = L["The star at the top of the bags or the bank marks them with a click."],
		getList = function() return Bags.db.profile.favorites end,
		onChange = function() LUIm.callbacks:Fire("FavoritesChanged") end,
	})}
end

function Bags:CreateGroupPages()
	return {{title = L["Contents"], pages = {
		{id = "bags:groups", title = L["Groups"], desc = L["A click on the title of a group in the window folds it."], sections = CreateGroupSections},
		{id = "bags:favorites", title = L["Favorites"], desc = L["LUIm never sells them, neither as junk nor from a list. Selling by hand stays possible. In the bags they have a group of their own."], sections = CreateFavoriteSections},
	}}}
end

-- What the installer asks for, and its picture, see installer/steps.lua.
--- @param columns number @ the largest number of icons in a row
function Bags.CreateChoices(columns)
	return {
		{kind = "slider", key = "columns", name = L["Icons in a row"], min = 6, max = columns, step = 1},
		{kind = "slider", key = "size", name = L["Size of the icons"], min = 24, max = 56, step = 1},
		{kind = "slider", key = "opacity", name = L["Background"], min = 0, max = 1, step = 0.05, percent = true},
		{kind = "dropdown", key = "neon", name = L["Neon line"], items = {
				{value = "top", text = L["Top"]}, {value = "bottom", text = L["Bottom"]}, {value = "both", text = L["Both"]}, {value = "none", text = L["None"]},
			}},
	}
end

--- A window with icons. About as large as the real one, whose height depends on what is in it.
function Bags.DrawWindow(canvas, settings, lines)
	local step = settings.size + settings.space
	local box = canvas:Window(settings, settings.columns * step - settings.space + 24, settings.height or lines * step + 60)
	canvas:Icons(box, settings.columns, settings.size, settings.space, 45)
end

Bags.info.choices = Bags.CreateChoices(24)
function Bags.info.drawPreview(canvas, settings) Bags.DrawWindow(canvas, settings, 7) end
