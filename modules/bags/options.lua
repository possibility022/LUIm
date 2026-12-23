--- The pages of the bags in the settings window.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags

local ipairs = ipairs

local function Row(kind, name, key, row)
	row.kind, row.name = kind, name
	row.get = function() return Bags.db.profile[key] end
	row.set = function(value)
		Bags.db.profile[key] = value
		Bags:Update()
	end
	return row
end

local function GetOrders()
	local items = {}
	for i, order in ipairs(Bags.ORDERS) do items[i] = {value = order.id, text = order.title} end
	return items
end

local function ResetPosition()
	-- The place in the layout that was installed, or else the default.
	local place = LUIm:GetLayoutSettings(Bags, LUIm.db.profile.layout or "")
	local settings = Bags.db.profile
	settings.point, settings.x, settings.y = place.point, place.x, place.y
	Bags:Update()
	LUIm.callbacks:Fire("OptionsChanged")
end

function Bags:CreateSections()
	return {
		{hidden = function() return self:GetObstacle() == nil end, rows = {{kind = "text", text = function() return self:GetObstacle() or "" end}}},
		{title = L["Window"], rows = {
			Row("slider", L["Icons in a row"], "columns", {min = 6, max = 24, step = 1, desc = L["Rows get longer by themselves when the window would not fit on the screen."]}),
			Row("slider", L["Size of the icons"], "size", {min = 24, max = 56, step = 1}),
			Row("slider", L["Space between the icons"], "space", {min = 2, max = 16, step = 1}),
			Row("slider", L["Font size"], "fontSize", {min = 8, max = 20, step = 1}),
			Row("slider", L["Background"], "opacity", {min = 0, max = 1, step = 0.05, percent = true}),
			Row("dropdown", L["Neon line"], "neon", {items = {
				{value = "top", text = L["Top"]}, {value = "bottom", text = L["Bottom"]}, {value = "both", text = L["Both"]}, {value = "none", text = L["None"]},
			}}),
		}},
		{title = L["Order"], note = L["Only how the items are shown. They stay in their places in the bags."], rows = {
			Row("dropdown", L["Inside a group"], "order", {items = GetOrders, desc = L["By kind: place on the body, kind, quality, level and name. A button in the window changes to the price and back."]}),
			Row("dropdown", L["Price"], "priceOf", {items = {{value = "stack", text = L["Of the whole stack"]}, {value = "one", text = L["Of one"]}},
				disabled = function() return self.db.profile.order ~= "price" end}),
			Row("toggle", L["Value in the tooltip"], "tooltip", {desc = L["What an item of the bags is worth, and where that is known from."]}),
			{kind = "text", text = function()
				if self:HasAuctionPrices() then return L["The prices of the auction house come from the addon Auctionator. What is soulbound or has no price there counts with the price of a vendor."] end
				return L["Without the addon Auctionator only the prices of vendors are known."]
			end},
		}},
		{title = L["Position"], rows = {
			Row("toggle", L["Lock position"], "locked", {desc = L["Unlocked, the window can be dragged by its title, outside of combat."]}),
			Row("slider", L["Horizontal"], "x", {min = -2500, max = 2500, step = 1}),
			Row("slider", L["Vertical"], "y", {min = -1500, max = 1500, step = 1}),
			{kind = "buttons", buttons = {{text = L["Reset Position"], onClick = ResetPosition}}},
		}},
	}
end

-- ####################################################################################################################
-- ##### Groups #######################################################################################################
-- ####################################################################################################################

local function CreateGroupSections()
	local shown, places, titles = {}, {}, {}
	for i, group in ipairs(Bags.GROUPS) do
		titles[i] = {value = group.id, text = group.title}
		if group.choice then
			shown[#shown + 1] = {
				kind = "toggle", name = group.title,
				get = function() return Bags.db.profile.groups[group.id] end,
				set = function(value)
					Bags.db.profile.groups[group.id] = value
					Bags:Update()
				end,
			}
		end
		places[i] = {
			kind = "dropdown", name = L["Place %d"]:format(i), items = titles,
			get = function() return Bags.GetGroupOrder(Bags.db.profile)[i] end,
			-- The two change places, so that each group is there once.
			set = function(id)
				local order = Bags.GetGroupOrder(Bags.db.profile)
				for from, other in ipairs(order) do
					if other == id then order[from] = order[i] end
				end
				order[i] = id
				Bags.db.profile.groupOrder = order
				Bags:Update()
				LUIm.callbacks:Fire("OptionsChanged")
			end,
		}
	end
	shown[#shown + 1] = Row("toggle", L["Junk"], "junk", {desc = L["Gray items. Turned off they are in the bags, but not in the window."]})
	shown[#shown + 1] = Row("dropdown", L["Free places"], "free", {items = {
		{value = "one", text = L["One, with the number"]}, {value = "all", text = L["All"]}, {value = "none", text = L["None"]},
	}, desc = L["Items can be laid down there. Bags for one kind of things have a place of their own."]})
	return {
		{title = L["Groups"], note = L["Items of a group that is turned off are where they would be without it, mostly in the group \"Other\"."], rows = shown},
		{title = L["Order of the groups"], rows = places},
	}
end

function Bags:CreateGroupPages()
	return {{title = L["Contents"], pages = {
		{id = "bags:groups", title = L["Groups"], desc = L["A click on the title of a group in the window folds it."], sections = CreateGroupSections},
	}}}
end
