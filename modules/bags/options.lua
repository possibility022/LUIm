--- The pages of the bags in the settings window.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags

local ipairs, min, tconcat = ipairs, math.min, table.concat

--- Makes rows for the settings of a module with a window of items, see core/rows.lua.
---@param module LUImModule
---@return LUImRows
function Bags.CreateRows(module)
	return LUIm.CreateRows({module = module, update = function() module:Update() end})
end

local function GetOrders()
	local items = {}
	for i, order in ipairs(Bags.ORDERS) do items[i] = {value = order.id, text = order.title} end
	return items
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
			text = L["Use the Bags of LUIm"], style = "Primary",
			confirm = function() return Bags:DescribeReplacing() end, onClick = function() Bags:ReplaceOthers() end,
		}}},
	}}
end

---@param module LUImBags|LUImBank
---@param columns string @ explains how many icons are in a row
function Bags.CreateWindowSection(module, columns)
	local rows = Bags.CreateRows(module)
	return LUIm.CreateSection(L["Window"], {
		rows.Slider(L["Icons in a row"], "columns", 6, 24, {desc = columns}), rows.Slider(L["Size of the icons"], "size", 24, 56), rows.Slider(L["Spacing"], "space", 2, 16),
		rows.FontSize("fontSize", 8, 20), rows.Background("opacity"), rows.NeonLine("neon"),
	})
end

--- What is seen of a single item.
---@param module LUImBags|LUImBank|LUImVendor
---@param isHidden function? @ () whether the window is not used
function Bags.CreateItemSection(module, isHidden)
	local rows = Bags.CreateRows(module)
	local list = {
		rows.Dropdown(L["Colored edge"], "edges", {
			{value = "all", text = L["Every item"]}, {value = "uncommon", text = L["Uncommon and better"]}, {value = "rare", text = L["Rare and better"]}, {value = "none", text = L["None"]},
		}, {desc = L["In the color of the quality. Things for quests have an edge too, except with \"None\"."]}),
		rows.Toggle(L["Item level"], "itemLevel", {desc = L["On weapons and armor, in the color of the quality."]}),
	}
	-- A vendor has no junk to sell.
	if module.info.defaults.profile.paleJunk ~= nil then
		list[3] = rows.Toggle(L["Junk without color"], "paleJunk", {desc = L["The pictures of gray items are gray too."]})
	end
	return LUIm.CreateSection(L["Items"], list, {hidden = isHidden})
end

---@param module LUImBags|LUImBank
---@param note string
function Bags.CreateOrderSection(module, note)
	local rows = Bags.CreateRows(module)
	return LUIm.CreateSection(L["Order"], {
		rows.Dropdown(L["Inside a group"], "order", GetOrders, {desc = L["By kind: place on the body, kind, quality, level and name. A button in the window changes to the price and back."]}),
		rows.Dropdown(L["Price"], "priceOf", {{value = "stack", text = L["Of the whole stack"]}, {value = "one", text = L["Of one"]}},
			{disabled = function() return module.db.profile.order ~= "price" end}),
	}, {note = note})
end

---@param module LUImBags|LUImBank|LUImVendor
---@param isHidden function? @ () whether the window is not used
function Bags.CreatePositionSection(module, isHidden)
	local section = Bags.CreateRows(module).CreatePositionSection({lock = "locked", desc = L["Unlocked, the window can be dragged by every empty place of it, outside of combat."]})
	section.hidden = isHidden
	return section
end

-- What the search finds beyond the shown place, see elsewhere.lua.
local function CreateSearchSection(self)
	local rows = Bags.CreateRows(self)
	local function IsImpossible() return not self:HasPlaces() end
	local section = rows.CreatePart(L["Search elsewhere"], {
		rows.Toggle(L["Enabled"], "searchElsewhere", {desc = L["Search beyond what the window shows."]}),
		rows.Toggle(L["Other characters"], "searchOthers"),
		rows.Toggle(L["Banks"], "searchBanks"),
		rows.Dropdown(L["The number counts"], "searchCount", {{value = "items", text = L["Items"]}, {value = "places", text = L["Places"]}},
			{desc = L["Items: with their stacks added up. Places: the bags and the bank of a character are one each."]}),
		rows.Dropdown(L["The list unfolds"], "searchUnfold", {{value = "click", text = L["By a click"]}, {value = "auto", text = L["By itself"]}},
			{desc = L["By itself: when there is nothing in what the window shows."]}),
	}, {isOff = IsImpossible, note = L["The number beside the search says how much there is elsewhere, and a click on it where."]})
	local Describe = section.note
	section.note = function() return IsImpossible() and L["off, it needs the module \"All Items\""] or Describe() end
	return section
end

function Bags:CreateSections()
	local items = self.CreateItemSection(self)
	items.rows[#items.rows + 1] = Bags.CreateRows(self).Toggle(L["Value in the tooltip"], "tooltip", {desc = L["What an item of the bags or the bank is worth, and where that is known from."]})
	items.rows[#items.rows + 1] = Bags.CreateRows(self).Toggle(L["Currencies"], "currencies", {desc = L["A line with them below the items, while the own bags are shown."]})
	local order = self.CreateOrderSection(self, L["Only how the items are shown. They stay in their places in the bags."])
	order.rows[#order.rows + 1] = {kind = "text", text = function()
		if self:HasAuctionPrices() then return L["The prices of the auction house come from the addon Auctionator. What is soulbound or has no price there counts with the price of a vendor."] end
		return L["Without the addon Auctionator only the prices of vendors are known."]
	end}
	return {
		self.CreateObstacleSection(self),
		self.CreateWindowSection(self, L["Rows get longer, and then the window smaller, when it would not fit on the screen."]),
		items,
		order,
		LUIm.Currencies.IsAvailable() and LUIm.Currencies.CreateSection() or {hidden = true, rows = {}},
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
	local rows, shown, places, titles = Bags.CreateRows(module), {}, {}, {}
	local groups = LUIm.CreateRows({module = module, update = function() module:Update() end, find = function(profile) return profile.groups end})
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
			if group.choice then shown[#shown + 1] = groups.Toggle(group.title, group.id) end
			places[i] = rows.Dropdown(L["Place %d"]:format(i), "groupOrder", titles, {
				keys = i == 1 and {"groupOrder"} or {}, -- all of them are one setting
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
					-- The saved order can leave some out. When this is the same one, the section has nothing to set back.
					local installed = LUIm.GetInstalledSettings(module)
					if tconcat(order, " ") == tconcat(Bags.GetGroupOrder(installed), " ") then order = LUIm.Copy(installed.groupOrder) end
					module.db.profile.groupOrder = order
					module:Update()
					LUIm.callbacks:Fire("OptionsChanged")
				end,
			})
		end
	end
	shown[#shown + 1] = rows.Toggle(L["Junk"], "junk", {desc = junk})
	shown[#shown + 1] = rows.Dropdown(L["Free places"], "free", {
		{value = "one", text = L["One, with the number"]}, {value = "all", text = L["All"]}, {value = "none", text = L["None"]},
	}, {desc = L["Items can be laid down there. Bags for one kind of things have a place of their own."]})
	return {
		LUIm.CreateSection(L["Groups"], shown, {note = L["Items of a group that is turned off are where they would be without it, mostly in the group \"Other\"."]}),
		LUIm.CreateSection(L["Order of the groups"], places),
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
		{kind = "dropdown", key = "neon", name = L["Neon line"], items = LUIm.GetNeonItems()},
	}
end

--- A window with icons. About as large as the real one, whose height depends on what is in it.
function Bags.DrawWindow(canvas, settings, lines)
	local step, columns = settings.size + settings.space, min(settings.columns, Bags.GetMostColumns(settings))
	local box = canvas:Window(settings, columns * step - settings.space + 24, settings.height or lines * step + 60)
	canvas:Icons(box, columns, settings.size, settings.space, 45)
end

Bags.info.choices = Bags.CreateChoices(24)
function Bags.info.drawPreview(canvas, settings) Bags.DrawWindow(canvas, settings, 7) end
