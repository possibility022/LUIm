--- What is in a place of a bag, as a table with everything the module needs to know about it. It is read once after a change; sorting, searching
--- and drawing only look at the table.
---
--- Bags:DescribeItem works for any table with a link or an id, so it also fits items that are not in a bag.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local UI = LUIm.UI

local ipairs, issecretvalue, pairs, type, wipe = ipairs, issecretvalue, pairs, type, wipe

---@class LUImItem
---@field key number @ of the place, unique
---@field bag number
---@field slot number
---@field family number @ of the bag: 0 takes anything, any other number only one kind of things
---@field link string? @ without it the place is empty
---@field id number?
---@field count number?
---@field quality number?
---@field icon (number|string)?
---@field bound boolean?
---@field locked boolean? @ the game is moving it
---@field worthless boolean? @ no vendor takes it
---@field new boolean?
---@field quest boolean?
---@field startsQuest boolean? @ and that quest was not accepted yet
---@field name string
---@field level number
---@field class number @ see Enum.ItemClass
---@field subclass number
---@field place number @ on the body from the head down; behind them what is not worn
---@field vendor number? @ what a vendor pays for one, in copper
---@field rank string? @ the sign for its quality among those for crafting, an atlas
---@field words string @ for the search
---@field loaded boolean @ the game knew all of that
---@field free number? @ for an empty place that stands for this many
---@field value number? @ what the order by price looks at

-- ####################################################################################################################
-- ##### Items ########################################################################################################
-- ####################################################################################################################

-- Where an item is worn, in the order the character window has them. What is not here is not worn.
local PLACES = {}
for i, name in ipairs({"HEAD", "NECK", "SHOULDER", "CLOAK", "CHEST", "ROBE", "BODY", "TABARD", "WRIST", "HAND", "WAIST", "LEGS", "FEET", "FINGER",
	"TRINKET", "WEAPONMAINHAND", "WEAPON", "2HWEAPON", "WEAPONOFFHAND", "SHIELD", "HOLDABLE", "RANGED", "RANGEDRIGHT", "THROWN", "RELIC",
	"PROFESSION_TOOL", "PROFESSION_GEAR", "AMMO", "QUIVER", "BAG"}) do
	PLACES["INVTYPE_" .. name] = i
end
local NOT_WORN = 100

local known = {} -- link or id -> what the game says about it; only what is complete
-- id -> it was asked for: true until it has arrived. It is asked for once only, or an item that never comes would be asked for forever.
local awaited = {}

-- Things for crafting come in several qualities on Retail, with a sign for each.
local function GetRank(source)
	local api = _G.C_TradeSkillUI
	local info = api and type(api.GetItemReagentQualityInfo) == "function" and api.GetItemReagentQualityInfo(source)
	return info and info.iconInventory or nil
end

local function Look(source, id)
	local found = known[source]
	if found then return found end
	local api = _G.C_Item
	local _, kind, subkind, place, icon, class, subclass = api.GetItemInfoInstant(source)
	local name, link, quality, level, _, _, _, _, _, _, price = api.GetItemInfo(source)
	found = {
		name = name, link = link, icon = icon, quality = quality, class = class or -1, subclass = subclass or -1, place = PLACES[place] or NOT_WORN,
		kinds = (kind or "") .. " " .. (subkind or ""), vendor = price and price > 0 and price or nil,
		rank = GetRank(source), level = name and (api.GetDetailedItemLevelInfo(source) or level) or 0,
	}
	if name then
		known[source] = found
	elseif id and awaited[id] == nil then
		awaited[id] = true
		api.RequestLoadItemDataByID(id)
	end
	return found
end

--- Fill in what depends on the item only. What the table has already, such as the quality of this very item, stays.
---@param item LUImItem @ with `link`, `id` or both
function Bags:DescribeItem(item)
	-- The links of pets and keystones are not those of items. The game describes only the cage of a pet; the name of the pet is in the link.
	-- The part of a link that says which item it is does as well.
	local isItem = item.link and (item.link:find("|Hitem:", 1, true) or item.link:find("^item:"))
	local found = Look(isItem and item.link or item.id or item.link, item.id)
	if isItem and found.link and not item.link:find("|H", 1, true) then item.link = found.link end
	item.name = not isItem and item.link and item.link:match("|h%[(.-)%]|h") or found.name or item.name or ""
	item.icon, item.quality = item.icon or found.icon, item.quality or found.quality
	item.level, item.class, item.subclass, item.place, item.vendor = found.level, found.class, found.subclass, found.place, found.vendor
	item.rank = found.rank
	item.words, item.loaded = UI:Fold(item.name .. " " .. found.kinds), found.name ~= nil
end

--- Whether an item that has just been loaded is one that was asked for.
---@param id number
function Bags:IsAwaited(id)
	local wanted = awaited[id]
	if wanted then awaited[id] = false end
	return wanted
end

--- Whether an item fits what is searched for.
---@param item LUImItem
---@param text string @ through UI:Fold
function Bags.Matches(item, text)
	return text == "" or item.link ~= nil and item.words:find(text, 1, true) ~= nil
end

-- ####################################################################################################################
-- ##### New ##########################################################################################################
-- ####################################################################################################################

-- Key of the place -> id of the item. The game forgets that an item is new as soon as the mouse was on it; here it stays with the new ones until
-- the bags are closed, or it would move away from under the mouse.
local new = {}

local function IsNew(item)
	if _G.C_NewItems.IsNewItem(item.bag, item.slot) then new[item.key] = item.id end
	return new[item.key] == item.id
end

--- The bags were closed: the player has seen what is new, as in the bags of the game.
function Bags:ForgetNew()
	for _, item in ipairs(self.items) do
		if new[item.key] and item.link then _G.C_NewItems.RemoveNewItem(item.bag, item.slot) end
	end
	wipe(new)
end

-- ####################################################################################################################
-- ##### Places #######################################################################################################
-- ####################################################################################################################

local places = {} ---@type table<number, LUImItem>
local PER_BAG = 1000 -- a bag is never that large

--- The table of a place. It is always the same one, whatever is in it.
---@return LUImItem
function Bags:GetPlace(bag, slot)
	local key = bag * PER_BAG + slot
	local item = places[key]
	if not item then
		item = {key = key, bag = bag, slot = slot, family = 0, name = ""}
		places[key] = item
	end
	return item
end

local KEPT = {key = true, bag = true, slot = true, family = true, free = true}
local function Clear(item)
	for field in pairs(item) do
		if not KEPT[field] then item[field] = nil end
	end
	item.name = ""
end

local function Read(self, item)
	local container = _G.C_Container
	local info = container.GetContainerItemInfo(item.bag, item.slot)
	local link = info and info.hyperlink
	if info and link == nil and not issecretvalue(info.itemID) then link = "item:" .. info.itemID end -- not loaded yet
	-- By the documentation of the game none of this is ever secret. If it is, what was known stays.
	if info and (issecretvalue(link) or issecretvalue(info.stackCount) or issecretvalue(info.quality) or issecretvalue(info.itemID)) then return end
	Clear(item)
	if not link then return end
	item.link, item.id, item.count, item.quality, item.icon = link, info.itemID, info.stackCount or 1, info.quality, info.iconFileID
	item.name, item.bound, item.locked, item.worthless = info.itemName, info.isBound, info.isLocked, info.hasNoValue
	local quest = container.GetContainerItemQuestInfo(item.bag, item.slot)
	item.quest = quest and (quest.isQuestItem or quest.questID ~= nil) or false
	item.startsQuest = quest and quest.questID ~= nil and not quest.isActive or false
	self:DescribeItem(item)
	item.new = IsNew(item)
end

--- Add all places of a bag to a list, the empty ones too.
---@param bag number
---@param list LUImItem[]
---@param changed boolean? @ read them again; otherwise what is known counts
---@return number family @ see LUImItem
function Bags:ReadBag(bag, list, changed)
	local container = _G.C_Container
	local slots = container.GetContainerNumSlots(bag)
	if issecretvalue(slots) or not slots or slots == 0 then return 0 end
	local _, family = container.GetContainerNumFreeSlots(bag)
	if issecretvalue(family) or type(family) ~= "number" then family = 0 end
	-- The game has a bag of its own for reagents, and does not always call it one for a single kind of things.
	if bag == self.REAGENTS and family == 0 then family = -1 end
	for slot = 1, slots do
		local item = self:GetPlace(bag, slot)
		item.family = family
		if changed then Read(self, item) end
		list[#list + 1] = item
	end
	return family
end
