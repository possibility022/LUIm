--- What LUIm does by itself at a vendor: selling junk, repairing, restocking, in this order. All of it is off until the player turns it on, and one
--- line in the chat says what was done, unless the player does not want it. What was not possible is always said. The button for junk uses the same way of selling.
---
--- - Only one thing is on the way at a time. The next one waits until the last one has been seen in the bags, or is given up.
--- - What is sold is chosen when it begins, by the numbers the client gives to every single item (GUID). So it does not matter where they lie, and what
---   is bought back meanwhile stays. Right before one is sold everything about it is read again.
--- - A favorite of the bags is never sold here, whatever else is said about it.
--- - Restocking counts what has arrived before it buys more. Goods that come in bundles may be too many, but by less than one bundle.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local Vendor = LUIm:GetModule("Vendor") ---@type LUImVendor

local ceil, floor, ipairs, issecretvalue, min, next, pairs, sort, type =
	math.ceil, math.floor, ipairs, issecretvalue, math.min, next, pairs, table.sort, type
local bitand = bit.band

local PACE = 0.2 -- seconds until the next look
local TRIES = 12 -- looks until something is given up
local REFUSALS = 3 -- so many items in a row that are not taken: this vendor buys nothing
local POOR = 0

---@class LUImVendorWork
---@field step function? @ what runs now
---@field sold number
---@field income number
---@field bought table<number, number> @ id -> how many
---@field spent number
---@field repair number? @ paid by the player
---@field guild number? @ paid by the guild
---@field notes string[]

-- ####################################################################################################################
-- ##### Running ######################################################################################################
-- ####################################################################################################################

local function WriteDone(parts, work)
	if work.sold > 0 then parts[#parts + 1] = L["sold %d for %s"]:format(work.sold, LUIm.WriteMoney(work.income)) end
	if work.repair then parts[#parts + 1] = L["repaired for %s"]:format(LUIm.WriteMoney(work.repair)) end
	if work.guild then parts[#parts + 1] = L["repaired with %s of the guild"]:format(LUIm.WriteMoney(work.guild)) end
	if next(work.bought) then
		local names = {}
		for id, count in pairs(work.bought) do names[#names + 1] = count .. " " .. (_G.C_Item.GetItemInfo(id) or L["Item %d"]:format(id)) end
		sort(names)
		parts[#parts + 1] = L["bought %s for %s"]:format(table.concat(names, ", "), LUIm.WriteMoney(work.spent))
	end
end

local function Write(work)
	local parts = {}
	if Vendor.db.profile.report then WriteDone(parts, work) end
	for _, note in ipairs(work.notes) do parts[#parts + 1] = note end
	if #parts > 0 then LUIm:Print(L["Vendor: %s."]:format(table.concat(parts, "; "))) end
end

--- The visit is over or everything is done. What was sent last may have been taken without anyone having looked.
---@param visit LUImVendorVisit
function Vendor:FinishWork(visit)
	local work = visit.work
	if not work then return end
	visit.work = nil
	if work.settle then work.settle(work) end
	Write(work)
	self:UnregisterEvent("MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL")
	self:QueueRefresh()
end

--- Whether something is being sold, repaired or bought by itself.
function Vendor:IsWorking() return self.visit ~= nil and self.visit.work ~= nil end

-- A step returns whether it needs another look. When the last one is done, the line is written.
local function Run(self, steps)
	local visit = self.visit
	local work = visit.work
	if not work then return end
	while steps[1] and not steps[1](self, work) do table.remove(steps, 1) end
	if visit.work ~= work then return end
	if steps[1] then return self:Later(visit, PACE, Run, steps) end
	self:FinishWork(visit)
end

local function Start(self, steps)
	if self:IsWorking() then return end
	self.visit.work = {sold = 0, income = 0, bought = {}, spent = 0, notes = {}}
	-- The game asks before an item is sold that could still be given to someone of the group. Then the player has the word.
	self:RegisterEvent("MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL", "StopSelling")
	Run(self, steps)
end

-- The client says it too, not only the events. Without a vendor, selling an item would be using it.
local function IsAtVendor()
	if not Vendor.visit then return false end
	local manager, kinds = _G.C_PlayerInteractionManager, _G.Enum.PlayerInteractionType
	if not manager or not kinds or type(manager.IsInteractingWithNpcOfType) ~= "function" then return true end
	return manager.IsInteractingWithNpcOfType(kinds.Merchant) == true
end

-- With one of these at the mouse a click would do something else than selling.
local function IsHandBusy()
	return _G.CursorHasItem() or type(_G.SpellIsTargeting) == "function" and _G.SpellIsTargeting() or _G.InRepairMode() or false
end

-- ####################################################################################################################
-- ##### Selling ######################################################################################################
-- ####################################################################################################################

-- The favorites of the auction house count too, if the game tells them here.
local function IsAuctionFavorite(id)
	local house = _G.C_AuctionHouse
	if not house or type(house.IsFavoriteItem) ~= "function" or type(house.MakeItemKey) ~= "function" then return false end
	if type(house.FavoritesAreAvailable) == "function" and not house.FavoritesAreAvailable() then return false end
	return house.IsFavoriteItem(house.MakeItemKey(id)) == true
end

--- Whether something may be sold by itself, by everything that is known about it right now. What is not known means no.
---@param bag number
---@param slot number
---@return string? guid
---@return number? value @ what the vendor pays
local function GetSellable(bag, slot)
	local info = _G.C_Container.GetContainerItemInfo(bag, slot)
	if not info or issecretvalue(info.itemID) or issecretvalue(info.quality) or issecretvalue(info.hyperlink) or issecretvalue(info.stackCount) then return end
	local id, link, settings = info.itemID, info.hyperlink, Vendor.db.profile
	if not id or not link or Bags.IsFavorite(id) then return end
	if not info.quality or info.isLocked or info.hasNoValue or settings.keep[id] then return end
	-- What is restocked is not sold either, or it would go back and forth at every vendor.
	if settings.stock[id] or info.quality ~= POOR and not settings.also[id] then return end
	local name, _, _, _, _, _, _, _, _, _, price = _G.C_Item.GetItemInfo(link)
	if not name then
		_G.C_Item.RequestLoadItemDataByID(id) -- for the next time
		return
	end
	if not price or price <= 0 or IsAuctionFavorite(id) then return end
	if _G.C_Container.GetContainerItemEquipmentSetInfo(bag, slot) then return end
	local place = _G.ItemLocation:CreateFromBagAndSlot(bag, slot)
	if not _G.C_Item.DoesItemExist(place) or _G.C_Item.CanBeRefunded(place) then return end
	return _G.C_Item.GetItemGUID(place), price * (info.stackCount or 1)
end

-- Every place that can hold something to sell.
local function Search(visitor)
	for _, bag in ipairs(Bags.GetCarried()) do
		if bag ~= Bags.KEYS then
			for slot = 1, _G.C_Container.GetContainerNumSlots(bag) do
				if visitor(bag, slot) then return true end
			end
		end
	end
	return false
end

local function IsThere(guid)
	return Search(function(bag, slot)
		local place = _G.ItemLocation:CreateFromBagAndSlot(bag, slot)
		return _G.C_Item.DoesItemExist(place) and _G.C_Item.GetItemGUID(place) == guid
	end)
end

--- What would be sold now.
---@return table<string, boolean> guids
---@return number count
---@return number value
function Vendor:FindJunk()
	local guids, count, total = {}, 0, 0
	Search(function(bag, slot)
		local guid, value = GetSellable(bag, slot)
		if guid then guids[guid], count, total = true, count + 1, total + value end
	end)
	return guids, count, total
end

--- Whether the vendor buys anything.
function Vendor.IsBuying()
	local ask = _G.C_MerchantFrame.IsSellAllJunkEnabled
	return type(ask) ~= "function" or ask() == true
end

local function CreateSale(guids)
	local sent, value, tries, refused = nil, 0, 0, 0
	local function Settle(work)
		if not sent or IsThere(sent) then return end
		work.sold, work.income = work.sold + 1, work.income + value
		sent, refused, tries = nil, 0, 0
	end
	return function(self, work)
		work.settle = Settle
		if not IsAtVendor() or work.stopped then return false end
		Settle(work)
		if sent then
			-- It is still there: on its way, or not taken.
			tries = tries + 1
			if tries < TRIES then return true end
			sent, refused, tries = nil, refused + 1, 0
			if refused >= REFUSALS then return false end
		end
		if IsHandBusy() then
			tries = tries + 1
			return tries < TRIES
		end
		local any = Search(function(bag, slot)
			local guid, worth = GetSellable(bag, slot)
			if not guid or not guids[guid] then return end
			guids[guid], sent, value, tries = nil, guid, worth, 0 -- each one is tried once
			_G.C_Container.UseContainerItem(bag, slot)
			return true
		end)
		return any
	end
end

--- The game has a question about what is being sold. It stays, and nothing more is sold.
function Vendor:StopSelling()
	local work = self.visit and self.visit.work
	if work then work.stopped = true end
end

--- Sell what counts as junk, one after the other. The player asked for it.
function Vendor:SellJunk()
	if self.visit and not self:IsWorking() then Start(self, {CreateSale((self:FindJunk()))}) end
end

-- ####################################################################################################################
-- ##### Repairing ####################################################################################################
-- ####################################################################################################################

--- What repairing everything costs.
---@return number? cost @ nothing if this vendor does not repair, or nothing is broken
function Vendor.GetRepairCost()
	if not _G.CanMerchantRepair() then return end
	local cost, possible = _G.GetRepairAllCost()
	if issecretvalue(cost) or not possible or not cost or cost <= 0 then return end
	return cost
end

--- What the guild pays for repairs of the player.
---@return number
function Vendor.GetGuildMoney()
	if not _G.CanGuildBankRepair() then return 0 end
	local allowed, there = _G.GetGuildBankWithdrawMoney(), _G.GetGuildBankMoney()
	if issecretvalue(allowed) or issecretvalue(there) or not allowed or not there then return 0 end
	return allowed < 0 and there or min(allowed, there)
end

local function CreateRepair()
	local payer, before
	local tries, waiting = 0, false
	-- The player left before the game answered.
	local function Settle(work)
		if waiting then work.notes[#work.notes + 1] = L["ordered repairs for %s"]:format(LUIm.WriteMoney(before)) end
	end
	return function(self, work)
		work.settle = Settle
		if not IsAtVendor() then return false end
		local settings, cost = self.db.profile, self.GetRepairCost()
		if payer then
			tries = tries + 1
			if cost and cost >= before and tries < TRIES then return true end
			waiting = false
			if not cost or cost < before then work[payer] = before - (cost or 0) end
			-- The guild did not pay, or not for all of it. The player pays the rest; if the player has not paid, that is the end.
			if payer == "repair" then return false end
		end
		if not cost then return false end
		if settings.limit > 0 and cost > settings.limit then
			work.notes[#work.notes + 1] = L["repairing costs %s, more than your limit of %s"]:format(LUIm.WriteMoney(cost), LUIm.WriteMoney(settings.limit))
			return false
		end
		if not payer and settings.guild and self.GetGuildMoney() >= cost then
			payer = "guild"
		elseif self.GetPurse() >= cost then
			payer = "repair"
		else
			work.notes[#work.notes + 1] = L["repairing costs %s, more than you have"]:format(LUIm.WriteMoney(cost))
			return false
		end
		before, tries, waiting = cost, 0, true
		if payer == "guild" then _G.RepairAllItems(true) else _G.RepairAllItems() end
		return true
	end
end

-- ####################################################################################################################
-- ##### Restocking ###################################################################################################
-- ####################################################################################################################

--- How many of an item find room in the bags. Bags for one kind of things count if the item belongs there, except the one for reagents.
---@param id number
---@return number? room @ nothing if the game has not loaded the item yet
function Vendor.GetRoom(id)
	local _, _, _, _, _, _, _, most, place = _G.C_Item.GetItemInfo(id)
	if not most then return end
	local family = _G.C_Item.GetItemFamily(id) or 0
	if place == "INVTYPE_BAG" then family = 0 end -- for a bag it is the kind of things that go into it
	local room = 0
	for _, bag in ipairs(Bags.GetCarried()) do
		if bag ~= Bags.KEYS and bag ~= Bags.REAGENTS then
			local free, kind = _G.C_Container.GetContainerNumFreeSlots(bag)
			if kind == 0 or type(kind) == "number" and kind > 0 and bitand(family, kind) > 0 then
				room = room + (free or 0) * most
				for slot = 1, _G.C_Container.GetContainerNumSlots(bag) do
					local info = _G.C_Container.GetContainerItemInfo(bag, slot)
					if info and not issecretvalue(info.itemID) and info.itemID == id and not info.isLocked then room = room + most - (info.stackCount or most) end
				end
			end
		end
	end
	return room
end

local function Count(id) return _G.C_Item.GetItemCount(id) or 0 end

--- How many of an item to buy now, in one purchase. The last bundle is bought whole, so up to one less than a bundle may be too many.
---@param good LUImGood
---@param wanted number
---@return number? count @ 0 if nothing is missing, or it is not possible; nothing if the game has not loaded the item yet
function Vendor:GetMissing(good, wanted)
	local room = self.GetRoom(good.id)
	if not room then return end
	local bundles = ceil((wanted - Count(good.id)) / good.stack)
	if bundles <= 0 then return 0 end
	return floor(min(bundles * good.stack, self:GetMost(good), room, self:GetPerCall(good)) / good.stack) * good.stack
end

local function CreateRestock(self)
	local ids = {}
	for id in pairs(self.db.profile.stock) do ids[#ids + 1] = id end
	sort(ids)
	local sent, before, price, expected = nil, 0, 0, 0
	local tries, waited = 0, false
	local function Settle(work)
		local more = sent and Count(sent) - before or 0
		if more <= 0 then return end
		work.bought[sent] = (work.bought[sent] or 0) + more
		work.spent = work.spent + floor(price * more + 0.5)
		before, expected = before + more, expected - more
		if expected <= 0 then sent, tries = nil, 0 end
	end
	return function(_, work)
		work.settle = Settle
		if not IsAtVendor() then return false end
		-- The first look comes a little later: the goods may still be on their way.
		if not waited then
			waited = true
			return true
		end
		Settle(work)
		if sent then
			tries = tries + 1
			if tries < TRIES then return true end
			-- It did not arrive, or not all of it. Nothing more of this: it could still come.
			sent, tries = nil, 0
			table.remove(ids, 1)
		end
		while ids[1] do
			local id = ids[1]
			local wanted, good = self.db.profile.stock[id], self:FindPlain(id)
			local count = 0
			if wanted and good then count = self:GetMissing(good, wanted) end
			if not count then
				if tries == 0 then _G.C_Item.RequestLoadItemDataByID(id) end
				tries = tries + 1
				if tries < TRIES then return true end
			elseif count > 0 then
				sent, before, price, expected, tries = id, Count(id), good.price / good.stack, count, 0
				self.Send(good, count)
				return true
			end
			table.remove(ids, 1)
			tries = 0
		end
		return false
	end
end

--- What the player has turned on, at the beginning of a visit.
function Vendor:WorkByItself()
	local settings, steps = self.db.profile, {}
	if settings.sell and self.IsBuying() then
		local guids, count = self:FindJunk()
		if count > 0 then steps[#steps + 1] = CreateSale(guids) end
	end
	if settings.repair and self.GetRepairCost() then steps[#steps + 1] = CreateRepair() end
	if settings.restock and next(settings.stock) then steps[#steps + 1] = CreateRestock(self) end
	if #steps > 0 then Start(self, steps) end
end
