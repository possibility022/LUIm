--- What a vendor has and what was sold to it, and buying from it.
---
--- The game knows goods by their place in the list, and that can change at any time. So each one has a `sign` of everything that matters: what it is,
--- how many, the price. Before something is bought it is looked for by that sign, and what is not the same any more is not bought.
---
--- The questions of the game before a purchase read fields of its own window, which LUIm does not write. So LUIm asks the same questions itself.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local Vendor = LUIm:GetModule("Vendor") ---@type LUImVendor
local UI = LUIm.UI

local floor, huge, ipairs, max, min, tostring, type = math.floor, math.huge, ipairs, math.max, math.min, tostring, type

local MAX_COSTS = 3
local QUESTION_MARK = 134400
local HIGH_PRICE = _G.MERCHANT_HIGH_PRICE_COST or 1500000 -- from here on the game asks
local PACE = 0.25 -- seconds between two purchases

---@class LUImGood : LUImItem @ goods of a vendor, or something that was sold to it
---@field index number @ the place it was read at
---@field sign string
---@field sold boolean? @ it can be bought back
---@field price number @ in copper, for `stack` of them
---@field stack number @ how many one purchase gives
---@field left number @ how many there are; below zero there is no end to them
---@field costs table[] @ {icon, count, link, currency: string?} for `stack` of them
---@field special boolean? @ it costs something other than money
---@field unknown boolean? @ the game has not loaded yet what it costs
---@field affordable boolean
---@field purchasable boolean
---@field usable boolean
---@field gone boolean? @ only its place is still there, see Vendor:Refresh

-- ####################################################################################################################
-- ##### Reading ######################################################################################################
-- ####################################################################################################################

local function GetCosts(index)
	local costs = {}
	if (_G.GetMerchantItemCostInfo(index) or 0) == 0 then return costs end
	for i = 1, MAX_COSTS do
		local icon, count, link, currency = _G.GetMerchantItemCostItem(index, i)
		if count and count > 0 then costs[#costs + 1] = {icon = icon or QUESTION_MARK, count = count, link = link, currency = currency} end
	end
	return costs
end

-- The part of a link that says what it is, without the name, which may come later.
local function GetKind(link) return link and (link:match("|H([^|]+)|h") or link) end

-- Nothing that is loaded later may be in it: the same good would become another one.
local function Sign(good)
	-- Two swords that were sold can have different enchantments.
	local kind = good.sold and GetKind(good.link) or good.id or good.link or good.name
	local sign = (good.sold and "sold:" or "") .. tostring(kind) .. ":" .. good.price .. ":" .. good.stack
	for _, cost in ipairs(good.costs) do sign = sign .. ":" .. cost.count end
	return good.special and sign .. ":special" or sign
end

local function IsSame(good, now)
	if not now or now.sign ~= good.sign then return false end
	for i, cost in ipairs(good.costs) do
		local first, second = GetKind(cost.link), GetKind(now.costs[i].link)
		if first and second and first ~= second then return false end
	end
	return true
end

--- What is at a place of the list of goods.
---@param index number
---@return LUImGood?
local function ReadGood(index)
	local info = _G.C_MerchantFrame.GetItemInfo(index)
	if not info then return end
	local name, icon, left = info.name, info.texture, info.numAvailable
	local currencies = _G.CurrencyContainerUtil
	if info.currencyID and currencies then
		name, icon, left = currencies.GetCurrencyContainerInfo(info.currencyID, left, name, icon, nil)
	end
	local stack, costs = max(info.stackCount or 1, 1), GetCosts(index)
	local good = {
		index = index, id = not info.currencyID and _G.GetMerchantItemID(index) or nil, link = _G.GetMerchantItemLink(index), name = name, icon = icon,
		price = info.price or 0, stack = stack, count = stack, left = left or -1, costs = costs, special = info.hasExtendedCost or #costs > 0 or nil,
		purchasable = info.isPurchasable ~= false, usable = info.isUsable ~= false, affordable = _G.CanAffordMerchantItem(index) ~= false,
	}
	for _, cost in ipairs(costs) do good.unknown = good.unknown or not cost.link end
	good.sign = Sign(good)
	return good
end

local function ReadSold(index)
	local name, icon, price, count, _, usable = _G.GetBuybackItemInfo(index)
	if not name then return end
	price = price or 0
	local good = {
		index = index, sold = true, id = _G.C_MerchantFrame.GetBuybackItemID(index), link = _G.GetBuybackItemLink(index), name = name, icon = icon,
		price = price, stack = count or 1, count = count or 1, left = -1, costs = {}, purchasable = true, usable = usable ~= false,
		affordable = price <= Vendor.GetPurse(),
	}
	good.sign = Sign(good)
	return good
end

local function Describe(good)
	if good.id then Bags:DescribeItem(good) end
	good.name = good.name or ""
	good.words = good.words or UI:Fold(good.name)
	good.loaded = good.loaded ~= false
	return good
end

--- Everything the vendor has, in its order.
---@return LUImGood[]
function Vendor:ReadGoods()
	local list = {}
	for index = 1, _G.GetMerchantNumItems() do
		local good = ReadGood(index)
		if good then list[#list + 1] = Describe(good) end
	end
	return list
end

--- What was sold, the last one first.
---@return LUImGood[]
function Vendor:ReadSold()
	local list = {}
	for index = _G.GetNumBuybackItems(), 1, -1 do
		local good = ReadSold(index)
		if good then list[#list + 1] = Describe(good) end
	end
	return list
end

--- The same good as it is now, wherever it is.
---@param good LUImGood
---@return LUImGood? now @ nothing if it is not there any more, or not for the same price
function Vendor:Find(good)
	local Read = good.sold and ReadSold or ReadGood
	local total = good.sold and _G.GetNumBuybackItems() or _G.GetMerchantNumItems()
	local now = good.index <= total and Read(good.index)
	if IsSame(good, now) then
		now.name = now.name or good.name
		return now
	end
	for index = 1, total do
		now = Read(index)
		if IsSame(good, now) then return now end
	end
end

--- The first good that is this item and costs only money.
---@param id number
---@return LUImGood?
function Vendor:FindPlain(id)
	for index = 1, _G.GetMerchantNumItems() do
		if _G.GetMerchantItemID(index) == id then
			local good = ReadGood(index)
			if good and good.id == id and not good.special and good.price > 0 and good.purchasable then return good end
		end
	end
end

-- ####################################################################################################################
-- ##### Prices #######################################################################################################
-- ####################################################################################################################

local function GetOwned(cost)
	if not cost.link then return huge end
	if cost.currency then
		local info = _G.C_CurrencyInfo.GetCurrencyInfoFromLink(cost.link)
		return info and info.quantity or 0
	end
	return _G.C_Item.GetItemCount(cost.link, false, false, true) or 0
end

--- How many can be bought now, by what there is and what the player can pay. Always whole purchases.
---@param good LUImGood
---@return number
function Vendor:GetMost(good)
	local most = good.left >= 0 and good.left or huge
	if good.price > 0 then most = min(most, floor(self.GetPurse() / good.price) * good.stack) end
	for _, cost in ipairs(good.costs) do most = min(most, floor(GetOwned(cost) / cost.count) * good.stack) end
	-- For nothing, or for something the game has not told yet.
	if most == huge then most = self:GetPerCall(good) end
	return floor(most / good.stack) * good.stack
end

--- How many the game sells at once.
function Vendor:GetPerCall(good)
	local most = _G.GetMerchantItemMaxStack(good.index)
	return max(floor((type(most) == "number" and most or 1) / good.stack), 1) * good.stack
end

--- What a number of them costs, as a text with icons.
---@param good LUImGood
---@param count number? @ one purchase without it
---@param named boolean? @ with the names of what is paid
---@param short boolean? @ see LUIm.WriteMoney
function Vendor.WritePrice(good, count, named, short)
	local times = (count or good.stack) / good.stack
	local text = ""
	for _, cost in ipairs(good.costs) do
		text = ("%s%d|T%s:0|t %s"):format(text, floor(cost.count * times + 0.5), tostring(cost.icon), named and (cost.currency or cost.link or "") .. " " or "")
	end
	if good.price > 0 or text == "" and not good.special then text = text .. LUIm.WriteMoney(floor(good.price * times + 0.5), short) end
	return text:trim()
end

-- ####################################################################################################################
-- ##### Questions ####################################################################################################
-- ####################################################################################################################

-- Some of what can be paid with can only be earned up to a limit. The game warns before the last of it is spent.
local function GetLimitWarning(good, count)
	local cost = #good.costs == 1 and good.costs[1]
	local ask = _G.C_Item.GetLimitedCurrencyItemInfo
	if not cost or not cost.link or cost.currency or type(ask) ~= "function" then return end
	local name, _, quantity, most, earned = ask(cost.link)
	if not name then return end
	local rest = most - (earned - quantity) - cost.count * count / good.stack
	if rest <= 0 then return L["You cannot get more %s after this. This is the last purchase with it."]:format(name) end
	return L["%d %s can still be had after this."]:format(rest, name)
end

--- What has to be asked before a purchase.
---@param good LUImGood
---@param count number
---@return string? question @ nothing if the game would not ask either
function Vendor:GetQuestion(good, count)
	local price = good.price * count / good.stack
	if not good.special and price < HIGH_PRICE and count <= self:GetPerCall(good) then return end
	local text = (good.unknown or good.special and good.price <= 0 and #good.costs == 0) and L["Not only for money: the game has not told the price yet."]
		or L["Price: %s"]:format(self.WritePrice(good, count, true))
	if good.special and not _G.C_MerchantFrame.IsMerchantItemRefundable(good.index) then text = text .. "\n" .. L["It cannot be given back."] end
	local warning = GetLimitWarning(good, count)
	return warning and text .. "\n" .. warning or text
end

local function Ask(title, text, button, onYes)
	UI:ShowDialog(Vendor.window.frame, {
		title = title, text = text, buttons = {{text = _G.CANCEL or L["Cancel"]}, {text = button, style = "Primary", onClick = onYes}},
	})
end
Vendor.Ask = Ask

-- ####################################################################################################################
-- ##### Buying #######################################################################################################
-- ####################################################################################################################

--- One purchase. How much one may be is GetPerCall.
---@param good LUImGood @ just found
---@param count number
function Vendor.Send(good, count)
	-- Without a number the game sells one stack of the vendor.
	if count == good.stack then _G.BuyMerchantItem(good.index) else _G.BuyMerchantItem(good.index, count) end
end

-- More than the game sells at once is bought in several steps.
local function Continue(self, good, count)
	local now = self:Find(good)
	if not now then return end
	local part = min(count, self:GetPerCall(now), self:GetMost(now))
	if part < now.stack then return end
	self.Send(now, part)
	if count > part then self:Later(self.visit, PACE, Continue, good, count - part) end
end

--- The player wants to buy.
---@param good LUImGood
---@param count number? @ one purchase without it
---@param check boolean? @ ask in any case, because it is not the number the player gave
function Vendor:Order(good, count, check)
	if not self.visit then return end
	local now = self:Find(good)
	if not now then return LUIm:Print(L["The vendor has not got this any more, or not for the same price."]) end
	count = count or now.stack
	local price = self.WritePrice(now, count, true)
	local question = self:GetQuestion(now, count) or check and L["Price: %s"]:format(price)
	local function Buy()
		local last = self.visit and self:Find(now)
		if not last then return end
		-- What it costs has arrived since the question.
		if question and self.WritePrice(last, count, true) ~= price then return self:Order(last, count, check) end
		-- What cannot be bought is still tried once: the game says why not.
		if count <= self:GetPerCall(last) then self.Send(last, count) else Continue(self, last, count) end
	end
	if not question then return Buy() end
	Ask(count > 1 and L["Buy %d of %s?"]:format(count, now.name or "") or L["Buy %s?"]:format(now.name or ""), question, L["Buy"], Buy)
end

--- Ask how many.
---@param good LUImGood
function Vendor:AskNumber(good)
	local now = self:Find(good)
	if not now then return end
	local most, price = max(self:GetMost(now), now.stack), self.WritePrice(now)
	local text = now.stack > 1 and L["How many? The vendor sells them by %d, for %s."]:format(now.stack, price) or L["How many? One costs %s."]:format(price)
	UI:ShowDialog(self.window.frame, {
		title = now.name, input = {value = tostring(now.stack), maxLetters = 5},
		text = text .. "\n" .. L["Possible now: %d"]:format(self:GetMost(now)),
		buttons = {{text = _G.CANCEL or L["Cancel"]}, {text = L["Buy"], style = "Primary", onClick = function(text)
			local wanted = UI:ParseNumber(text)
			if not wanted or wanted < 1 then return false end
			local count = max(floor(min(wanted, most) / now.stack), 1) * now.stack
			self:Order(now, count, count ~= wanted)
		end}},
	})
end

---@param good LUImGood
function Vendor:BuyBack(good)
	local now = self:Find(good)
	if now then _G.BuybackItem(now.index) end
end

--- Sell what hangs at the mouse.
function Vendor:SellHeld()
	local place = _G.C_Cursor.GetCursorItem()
	if not place then return end
	if _G.C_Item.CanBeRefunded(place) then
		return LUIm:Print(L["This can be given back for what it has cost. Click it with the right button in the bags: the game asks then."])
	end
	-- If something else has to be asked, the game does it.
	_G.SellCursorItem()
end
