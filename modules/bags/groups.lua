--- Groups and sorting. Nothing here knows about bags or buttons: it works on a list of items, see items.lua.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags

local ipairs, pairs, sort = ipairs, pairs, table.sort

-- ####################################################################################################################
-- ##### Groups #######################################################################################################
-- ####################################################################################################################

--- {id, title}. The ids are saved in the settings and never change. With `choice` the player can do without the group, and its items go where
--- they would be otherwise. With `first` it stands in front as long as the player has given it no other place.
Bags.GROUPS = {
	{id = "favorite", title = L["Favorites"], choice = true, first = true},
	{id = "new", title = L["New"], choice = true},
	{id = "quest", title = L["Quest"], choice = true},
	{id = "equipment", title = L["Equipment"], choice = true},
	{id = "use", title = L["Consumables"], choice = true},
	{id = "crafting", title = L["Crafting"], choice = true},
	{id = "rest", title = L["Other"]},
	{id = "keys", title = L["Keys"]},
	{id = "junk", title = L["Junk"]},
	{id = "free", title = L["Free places"]},
}
local titles = {}
for _, group in ipairs(Bags.GROUPS) do titles[group.id] = group.title end

-- Kind of the item -> group.
local CLASSES = {}
do
	local kinds = _G.Enum.ItemClass or {}
	for group, names in pairs({
		quest = {"Questitem"}, equipment = {"Weapon", "Armor", "Profession"}, use = {"Consumable", "ItemEnhancement", "Projectile", "Glyph"},
		crafting = {"Tradegoods", "Reagent", "Recipe", "Gem"}, keys = {"Key"},
	}) do
		for _, name in ipairs(names) do
			if kinds[name] then CLASSES[kinds[name]] = group end
		end
	end
end

local POOR = 0

--- Whether something can be put there. The ring for keys has places too, but they are of no interest.
---@param item LUImItem
function Bags.IsFree(item) return not item.link and item.bag ~= Bags.KEYS end

--- The group of an item, or nothing if it is not shown at all.
---@param item LUImItem
---@param settings table
---@return string? id
function Bags.GetGroup(item, settings)
	if not item.link then return settings.free ~= "none" and Bags.IsFree(item) and "free" or nil end
	local favorite = Bags.IsFavorite(item.id)
	if favorite and settings.groups.favorite then return "favorite" end
	-- As the game sees it: gray, and a vendor takes it. What the player wants to keep is no junk.
	if item.quality == POOR and not item.worthless and not favorite then return settings.junk and "junk" or nil end
	if item.new and settings.groups.new then return "new" end
	if item.quest and settings.groups.quest then return "quest" end
	local group = item.bag == Bags.KEYS and "keys" or CLASSES[item.class]
	if group == "keys" or group and settings.groups[group] then return group end
	return "rest"
end

--- The groups in the order of the player. One that is missing in the settings comes last or first, and one that is there twice counts once.
---@param settings table
---@return string[] ids
function Bags.GetGroupOrder(settings)
	local ids, seen = {}, {}
	local function Add(id)
		if titles[id] and not seen[id] then
			seen[id] = true
			ids[#ids + 1] = id
		end
	end
	local placed = {}
	for _, id in ipairs(settings.groupOrder) do placed[id] = true end
	for _, group in ipairs(Bags.GROUPS) do
		if group.first and not placed[group.id] then Add(group.id) end
	end
	for _, id in ipairs(settings.groupOrder) do Add(id) end
	for _, group in ipairs(Bags.GROUPS) do Add(group.id) end
	return ids
end

function Bags.GetGroupTitle(id) return titles[id] end

-- ####################################################################################################################
-- ##### Orders #######################################################################################################
-- ####################################################################################################################

-- What two items are compared by, one after the other. The last one is different for all of them, so that equal items never change places.
local FIELDS = {
	{"place"}, {"class"}, {"subclass"}, {"quality", true}, {"level", true}, {"name"}, {"count", true}, {"key"},
}

local function Compare(a, b, field, descending)
	local left, right = a[field], b[field]
	if left == right then return end
	-- The game may not have told everything yet.
	if left == nil then return false end
	if right == nil then return true end
	if descending then return left > right end
	return left < right
end

local function ByUsual(a, b)
	for _, field in ipairs(FIELDS) do
		local result = Compare(a, b, field[1], field[2])
		if result ~= nil then return result end
	end
	return false
end

local function First(name, descending)
	return function(a, b)
		local result = Compare(a, b, name, descending)
		if result ~= nil then return result end
		return ByUsual(a, b)
	end
end

--- {id, title, compare}. The ids are saved in the settings and never change.
Bags.ORDERS = {
	{id = "usual", title = L["By kind"], compare = ByUsual},
	{id = "price", title = L["By price"], compare = First("value", true)},
	{id = "quality", title = L["By quality"], compare = First("quality", true)},
	{id = "name", title = L["By name"], compare = First("name")},
}

local function GetOrder(id)
	for _, order in ipairs(Bags.ORDERS) do
		if order.id == id then return order end
	end
	return Bags.ORDERS[1]
end

function Bags.GetOrderTitle(id) return GetOrder(id).title end

-- ####################################################################################################################
-- ##### Arranging ####################################################################################################
-- ####################################################################################################################

-- One place stands for all free ones, but there is one for each kind of bag: an arrow cannot be laid into the bag for herbs.
-- It stays the same one as long as it is free, or the number would jump while things are sold.
local function CountFree(items, group)
	local shown, counts = {}, {}
	for _, item in ipairs(items) do
		if Bags.IsFree(item) then
			local family = item.family
			if not shown[family] or item.free and not shown[family].free then shown[family] = item end
			counts[family] = (counts[family] or 0) + 1
		end
	end
	for _, item in ipairs(items) do
		item.free = shown[item.family] == item and counts[item.family] or nil
		if item.free then group[#group + 1] = item end
	end
end

---@class LUImItemSection
---@field id string
---@field title string
---@field items LUImItem[]

--- Sort items into groups.
---@param items LUImItem[]
---@param settings table @ of a window: order, priceOf, groups, groupOrder, junk, free
---@return LUImItemSection[] @ those with something in them, in their order
function Bags.Arrange(items, settings)
	local groups = {}
	local order = GetOrder(settings.order)
	if order.id == "price" then Bags:ReadValues(items, settings) end
	for _, item in ipairs(items) do
		if settings.free ~= "one" then item.free = nil end
		local id = Bags.GetGroup(item, settings)
		if id and (id ~= "free" or settings.free == "all") then
			groups[id] = groups[id] or {}
			groups[id][#groups[id] + 1] = item
		end
	end
	for _, list in pairs(groups) do sort(list, order.compare) end
	if settings.free == "one" then
		groups.free = {}
		CountFree(items, groups.free)
	end

	local sections = {}
	for _, id in ipairs(Bags.GetGroupOrder(settings)) do
		if groups[id] and #groups[id] > 0 then sections[#sections + 1] = {id = id, title = titles[id], items = groups[id]} end
	end
	return sections
end
