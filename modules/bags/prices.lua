--- What an item is worth: the price of the auction house that the addon Auctionator has seen last, or what a vendor pays. A price is read once for
--- each item and kept until Auctionator has new ones. It is only asked with its public functions, and nothing in it is changed.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags

local ipairs, pcall, type, wipe = ipairs, pcall, type, wipe

local NAME = "LUIm" -- Auctionator wants to know who asks

local prices = {} -- link -> price in the auction house
local missing = {} -- link -> there is none

local function GetAuctionator(method)
	local addon = _G.Auctionator
	local api = type(addon) == "table" and type(addon.API) == "table" and addon.API.v1
	return type(api) == "table" and type(api[method]) == "function" and api[method] or nil
end

--- Whether prices of the auction house can be known.
function Bags:HasAuctionPrices() return GetAuctionator("GetAuctionPriceByItemLink") ~= nil end

local function GetAuctionPrice(item)
	local link = item.link
	if prices[link] or missing[link] then return prices[link] end
	local ask = GetAuctionator("GetAuctionPriceByItemLink")
	if not ask then return end
	-- What goes wrong in there is not worth an error for each item of the bags.
	local ok, price = pcall(ask, NAME, link)
	if ok and type(price) == "number" and price > 0 then
		prices[link] = price
	elseif item.loaded then
		missing[link] = true
	end
	return prices[link]
end

--- What one of an item is worth. What is bound to the player cannot be sold in the auction house.
---@param item LUImItem
---@return number? price @ in copper
---@return "auction"|"vendor"|nil source
function Bags:GetPrice(item)
	local price = not item.bound and GetAuctionPrice(item)
	if price then return price, "auction" end
	if item.vendor and not item.worthless then return item.vendor, "vendor" end
end

--- Set the value that the order by price looks at.
---@param items LUImItem[]
---@param settings table
function Bags:ReadValues(items, settings)
	for _, item in ipairs(items) do
		local price = item.link and self:GetPrice(item) or 0
		item.value = settings.priceOf == "stack" and price * (item.count or 1) or price
	end
end

--- Auctionator may not have had its prices yet when they were asked for.
function Bags:ForgetMissingPrices() wipe(missing) end

local watching = false

--- Hear of new prices from now on.
function Bags:WatchPrices()
	local register = not watching and GetAuctionator("RegisterForDBUpdate")
	if not register then return end
	watching = pcall(register, NAME, function()
		wipe(prices)
		wipe(missing)
		if self.enabled then self:QueueAll() end
	end)
end

-- ####################################################################################################################
-- ##### Tooltip ######################################################################################################
-- ####################################################################################################################

local SOURCES = {auction = L["Auction house"], vendor = L["Vendor"]}

local function AddValue(tooltip)
	local item = Bags.db.profile.tooltip and tooltip == _G.GameTooltip and Bags.GetItemOf(tooltip:GetOwner())
	if not item or not item.link then return end
	local price, source = Bags:GetPrice(item)
	if not price then return end
	local count = item.count or 1
	local text = LUIm.WriteMoney(price * count)
	if count > 1 then text = L["%s (one: %s)"]:format(text, LUIm.WriteMoney(price)) end
	tooltip:AddDoubleLine(SOURCES[source], text, nil, nil, nil, 1, 1, 1)
end

local hooked = false

--- Add the line with the value to the tooltips of the items in the windows of the bags and the bank.
function Bags:HookTooltip()
	local processor = _G.TooltipDataProcessor
	if hooked or not processor then return end
	hooked = true
	processor.AddTooltipPostCall(_G.Enum.TooltipDataType.Item, AddValue)
end
