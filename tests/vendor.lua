-- Run from the repository root with Lua 5.1: the vendor. The server is played too: what is sold or bought is there only after a while.
local passed = 0
local function Check(value, why) assert(value, why) passed = passed + 1 end
local Load, Bags = dofile("tests/fixtures/addon.lua"), dofile("tests/fixtures/bags.lua")
local ITEMS, Link, GetId = Bags.ITEMS, Bags.Link, Bags.GetId
local BREAD, WATER, ORE, TOOTH, STONE, RUBY, SWORD, HELM = 4, 5, 6, 7, 9, 11, 1, 2
ITEMS[13] = {"Torn Cloth", 15, 0, "", 0, 1, 3}
ITEMS[14] = {"Arrow", 6, 2, "INVTYPE_AMMO", 1, 1, 1}
ITEMS[15] = {"Small Pack", 1, 0, "INVTYPE_BAG", 1, 1, 50}
ITEMS[16] = {"Gray Sword", 2, 7, "INVTYPE_WEAPON", 0, 5, 40}
local CLOTH, ARROW, PACK, GRAY = 13, 14, 15, 16
local LAG = 0.3

-- Goods: {id, price, stack, left, max, costs = {{icon, count, link, name}}, hidden = left out by the filter of the class}
local function Server(game, client)
	local env, ui = game.env, game.ui
	local server = {goods = {}, sold = {}, used = {}, bought = {}, repairs = {}, closed = 0, cost = 0, guild = 0, allowed = -1, orders = {}, filter = 1, owned = {}, popups = {}}
	local guids = 0
	local nothing = function() end
	local function Slots(visit)
		for bag = 0, 5 do
			local content = client.bags[bag]
			for slot = 1, content and content.size or 0 do if visit(bag, slot, content[slot]) then return bag, slot end end
		end
	end
	local function Guid(item)
		if not item.guid then guids = guids + 1 item.guid = "Item-" .. guids end
		return item.guid
	end
	local function At(place) return client.bags[place.bag] and client.bags[place.bag][place.slot] end
	server.At, server.Guid = At, Guid
	local function Later(func) env.C_Timer.After(LAG, func) end
	local function Changed(bag)
		ui.Fire("BAG_UPDATE", bag)
		ui.Fire("BAG_UPDATE_DELAYED")
	end

	env.MerchantFrame = env.CreateFrame("Frame", "MerchantFrame", env.UIParent)
	env.MerchantFrame:Hide()
	env.MerchantFrame.selectedTab, env.MerchantFrame.level = 1, 5
	env.MerchantFrame:SetScript("OnHide", function() env.CloseMerchant() env.CloseAllBags(env.MerchantFrame) end)
	env.MerchantFrame:SetScript("OnShow", function(self) self.selectedTab = 1 env.OpenAllBags(self) end)
	local hide = env.MerchantFrame.Hide
	server.frame = env.MerchantFrame
	env.Enum.PlayerInteractionType = {Merchant = 5}
	env.C_PlayerInteractionManager = {IsInteractingWithNpcOfType = function(kind) return kind == 5 and server.open == true end}

	-- The client tells the interface, and its code opens and closes the window.
	function server.Open()
		server.open = true
		ui.Fire("MERCHANT_SHOW")
		env.MerchantFrame:Show()
		ui.Update(0)
	end
	local function Closed(first)
		if not server.open then return end
		server.open = false
		if first then env.MerchantFrame:Hide() end
		ui.Fire("MERCHANT_CLOSED")
		env.MerchantFrame:Hide()
	end
	-- Walking away. The window may be closed before the event comes.
	function server.WalkAway(first) Closed(first) ui.Update(0) end
	env.CloseMerchant = function()
		server.closed = server.closed + 1
		Closed()
	end
	-- Escape, or another window that needs the room.
	function server.Escape() env.MerchantFrame:Hide() ui.Update(0) end

	env.ItemLocation = {CreateFromBagAndSlot = function(_, bag, slot) return {bag = bag, slot = slot} end}
	local api = env.C_Item
	api.DoesItemExist = function(place) return At(place) ~= nil end
	api.GetItemGUID = function(place) return Guid(At(place)) end
	api.CanBeRefunded = function(place) return assert(At(place), "asked for an empty place").refund == true end
	api.GetItemFamily = function(id) return GetId(id) == ARROW and 1 or GetId(id) == PACK and 1 or 0 end
	api.GetItemCount = function(source)
		local id, count = GetId(source), 0
		Slots(function(_, _, item) if item and item.id == id then count = count + (item.count or 1) end end)
		return count
	end
	local GetItemInfo = api.GetItemInfo
	api.GetItemInfo = function(source)
		local name, link, quality, level, need, kind, sub, _, place, icon, price, class, subclass = GetItemInfo(source)
		if not name then return end
		return name, link, quality, level, need, kind, sub, (class == 2 or class == 4 or class == 1) and 1 or GetId(source) == ARROW and 200 or 20, place, icon, price, class, subclass
	end
	env.C_Container.GetContainerItemEquipmentSetInfo = function(bag, slot) return client.bags[bag][slot].set == true, "" end
	env.C_Container.GetContainerNumFreeSlots = function(bag)
		local free = 0
		for slot = 1, client.bags[bag].size do if not client.bags[bag][slot] then free = free + 1 end end
		return free, client.bags[bag].family
	end
	env.C_Container.UseContainerItem = function(bag, slot)
		assert(server.open, "without a vendor the item is used")
		local item = assert(client.bags[bag][slot], "an empty place")
		assert(not item.locked, "the item is being moved")
		server.used[#server.used + 1] = item.id
		if item.question then return ui.Fire("MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL", Link(item.id)) end
		if item.refused then return end
		item.locked = true
		Later(function()
			for number = 0, 5 do
				for place, other in pairs(client.bags[number] or {}) do
					if other == item then client.bags[number][place] = nil end
				end
			end
			client.money = client.money + ITEMS[item.id][7] * (item.count or 1)
			item.locked = nil
			table.insert(server.sold, item)
			Changed(bag)
			ui.Fire("MERCHANT_UPDATE")
		end)
	end

	local function List()
		local list = {}
		for _, good in ipairs(server.goods) do if server.filter == 0 or not good.hidden then list[#list + 1] = good end end
		return list
	end
	env.LE_LOOT_FILTER_ALL, env.LE_LOOT_FILTER_CLASS = 0, 1
	env.SetMerchantFilter = function(filter) server.filter = filter end
	env.GetMerchantNumItems = function() return #List() end
	env.GetMerchantItemID = function(index) local good = List()[index] return good and good[1] end
	env.GetMerchantItemLink = function(index) local good = List()[index] return good and Link(good[1]) end
	env.GetMerchantItemMaxStack = function(index) return List()[index][5] or 20 end
	env.GetMerchantItemCostInfo = function(index) return #(List()[index].costs or {}) end
	env.GetMerchantItemCostItem = function(index, i) local cost = (List()[index].costs or {})[i] if cost then return unpack(cost, 1, 4) end end
	env.CanAffordMerchantItem = function(index) return client.money >= List()[index][2] end
	env.C_MerchantFrame = {
		GetItemInfo = function(index)
			local good = List()[index]
			if not good then return end
			return {name = ITEMS[good[1]][1], texture = good[1] * 100, price = good[2], stackCount = good[3] or 1, numAvailable = good[4] or -1, isPurchasable = good.no ~= true, isUsable = true,
				hasExtendedCost = good.costs ~= nil}
		end,
		IsMerchantItemRefundable = function() return false end, IsSellAllJunkEnabled = function() return not server.buysNothing end,
		GetMerchantCurrencies = function() return server.currencies or {} end,
		GetBuybackItemID = function(index) return server.sold[index].id end,
		SellAllJunkItems = function() error("not to be called: it knows no exceptions") end,
	}
	env.C_CurrencyInfo = env.C_CurrencyInfo or {}
	env.C_CurrencyInfo.GetCurrencyInfoFromLink = function(link) return {quantity = server.owned[link] or 0} end
	env.C_CurrencyInfo.GetCurrencyInfo = function(id) return {quantity = 7, iconFileID = id} end
	env.BuyMerchantItem = function(index, count)
		assert(server.open, "there is no vendor")
		local good = assert(List()[index], "nothing is there")
		count = count or good[3] or 1
		assert(count % (good[3] or 1) == 0 and count <= math.max(good[5] or 20, good[3] or 1), "the game does not sell that many: " .. count)
		server.bought[#server.bought + 1] = {id = good[1], count = count}
		local price = good[2] * count / (good[3] or 1)
		if price > client.money or (good[4] or -1) >= 0 and good[4] < count or server.lost then return end
		client.money = client.money - price
		if good[4] and good[4] >= 0 then good[4] = good[4] - count end
		Later(function()
			local most, rest = select(8, api.GetItemInfo(good[1])), count
			Slots(function(_, _, item)
				if item and item.id == good[1] and rest > 0 then
					local add = math.min(rest, most - (item.count or 1))
					item.count, rest = (item.count or 1) + add, rest - add
				end
			end)
			while rest > 0 do
				local bag, slot = Slots(function(bag, _, item) return not item and (client.bags[bag].family == 0 or client.bags[bag].family == api.GetItemFamily(good[1])) end)
				assert(bag, "it does not fit")
				client.bags[bag][slot] = {id = good[1], count = math.min(rest, most)}
				rest = rest - most
			end
			Changed(0)
			ui.Fire("MERCHANT_UPDATE")
		end)
	end
	env.GetNumBuybackItems = function() return #server.sold end
	env.GetBuybackItemInfo = function(index)
		local item = server.sold[index]
		if item then return ITEMS[item.id][1], item.id * 100, ITEMS[item.id][7] * (item.count or 1), item.count or 1, 0, true, false end
	end
	env.GetBuybackItemLink = function(index) return server.sold[index] and Link(server.sold[index].id) end
	env.BuybackItem = function(index)
		local item = table.remove(server.sold, index)
		local bag, slot = Slots(function(bag, _, there) return not there and client.bags[bag].family == 0 end)
		client.bags[bag][slot] = item
		Changed(bag)
		ui.Fire("MERCHANT_UPDATE")
	end

	env.CanMerchantRepair = function() return server.repair == true end
	env.GetRepairAllCost = function() return server.cost, server.cost > 0 end
	env.CanGuildBankRepair = function() return server.guild > 0 end
	env.GetGuildBankWithdrawMoney = function() return server.allowed end
	env.GetGuildBankMoney = function() return server.guild end
	env.RepairAllItems = function(guild)
		assert(server.open)
		server.repairs[#server.repairs + 1] = guild and "guild" or "own"
		if guild and server.guildRefuses then return end
		local cost = server.cost
		if guild then server.guild = server.guild - cost else client.money = client.money - cost end
		Later(function() server.cost = 0 ui.Fire("UPDATE_INVENTORY_DURABILITY") end)
	end
	env.InRepairMode = function() return server.repairMode == true end
	env.ShowRepairCursor = function() server.repairMode = true end
	env.HideRepairCursor = function() server.repairMode = false end
	env.SetCursor, env.ResetCursor = nothing, nothing
	env.IsShiftKeyDown = function() return server.shift == true end
	env.IsAltKeyDown = function() return server.alt == true end
	env.IsModifiedClick = function() return server.ctrl == true end
	env.HandleModifiedItemClick = function(link) server.linked = link return true end
	env.CursorHasItem = function() return server.hand ~= nil end
	env.GetCursorInfo = function() if server.hand then return "item", server.hand.id end end
	env.ClearCursor = function() server.hand = nil end
	env.C_Cursor = {GetCursorItem = function() return server.handPlace end}
	env.SellCursorItem = function() server.handSold = (server.handSold or 0) + 1 server.hand = nil end
	env.StaticPopup_Visible = function(name) return server.popups[name] end
	env.StaticPopup_Hide = function(name) server.popups[name] = nil end
	env.UnitName = function() return "Innkeeper" end
	env.GameTooltip.SetMerchantItem = function(self, index) self.good = index end
	env.GameTooltip.SetBuybackItem = function(self, index) self.good = index end
	assert(hide)
	return server
end

local function Start(options)
	options.files = false
	local game = Load(options)
	local client = Bags.Client(game, {combined = true})
	client.bags[0].size, client.money = 10, 100000
	local server = Server(game, client)
	if options.addons then client.addons = options.addons end
	game.LoadAddon()
	game.Login()
	game.ui.Update(0) game.ui.Update(0)
	local vendor = game.LUIm:GetModule("Vendor")
	return game, client, server, vendor, vendor.db.profile
end

local function Fill(client, list)
	for slot = 1, client.bags[0].size do client.bags[0][slot] = list[slot] end
end
local function Content(client)
	local names = {}
	for slot = 1, client.bags[0].size do
		local item = client.bags[0][slot]
		if item then names[#names + 1] = ITEMS[item.id][1] .. " " .. (item.count or 1) end
	end
	return table.concat(names, ", ")
end
local function Wait(game, seconds) for _ = 1, math.ceil(seconds / 0.1) do game.ui.Update(0.1) end end
local function Cells(vendor)
	local cells = {}
	for _, cell in ipairs({vendor.window.scroll.child:GetChildren()}) do if cell:IsVisible() and cell.good then cells[#cells + 1] = cell end end
	return cells
end
local function Names(vendor)
	local names = {}
	for i, cell in ipairs(Cells(vendor)) do names[i] = cell.good.name .. (cell.good.gone and " (gone)" or "") end
	return table.concat(names, ", ")
end
local function Right(game, cell) game.ui.Run(cell, "OnClick", "RightButton") end
local function Left(game, cell) game.ui.Run(cell, "OnClick", "LeftButton") end
local function Dialog(game) local dialog = game.LUIm.UI.Dialog return dialog:IsShown() and dialog end
local function Press(game, index) game.ui.Click(game.LUIm.UI.Dialog.buttons[index].frame) end
local function Total(server, id)
	local total = 0
	for _, order in ipairs(server.bought) do if order.id == id then total = total + order.count end end
	return total
end

for _, forever in ipairs({true, false}) do
	-- ################################################################################################################
	-- ##### The Window of the Game ###################################################################################
	-- ################################################################################################################
	do
		local game, client, server, vendor, settings = Start({forever = forever})
		local env, ui, frame = game.env, game.ui, server.frame
		local bags = game.LUIm:GetModule("Bags")
		local fields = {}
		for key in pairs(frame) do fields[key] = true end
		server.goods = {{BREAD, 25, 5}, {ORE, 100}, {WATER, 50, 5}}
		Check(vendor.taken and frame:GetParent() ~= env.UIParent and not vendor.window, "the window of the game is taken; the own one is not made before it is needed")
		server.Open()
		assert(#ui.errors == 0, ui.errors[1])
		Check(frame:IsShown() and not frame:IsVisible() and vendor.window.frame:IsVisible(), "it is open without being seen, and the one of LUIm is there")
		Check(bags.open, "the bags open with it")
		Check(Names(vendor) == "Bread, Copper Ore, Water", "all goods: " .. Names(vendor))
		Bags.CheckWindow(Check, game, vendor.window, settings, {[vendor.window.scroll.frame] = true})
		Check(#server.used == 0 and #server.bought == 0, "dragging sells and buys nothing")
		ui.Click(vendor.window.tools[1])
		ui.Update(0)
		Check(server.closed == 1 and not server.open and not vendor.window.frame:IsVisible() and not bags.open and not frame:IsShown(), "the button ends the visit once, and the bags close")
		server.Open()
		server.Escape()
		Check(server.closed == 2 and not vendor.window.frame:IsVisible() and not vendor.visit, "Escape or another window ends it once")
		for _, first in ipairs({true, false}) do
			server.Open()
			server.WalkAway(first)
			Check(server.closed == 2 and not vendor.window.frame:IsVisible() and not vendor.visit, "walking away has ended it already")
		end
		env.ToggleAllBags() ui.Update(0)
		server.Open()
		server.WalkAway()
		Check(bags.open, "bags that were open before stay open")
		bags:ShowPlace(bags.owner, "bank")
		Check(not bags:IsOwn(), "something else is looked at")
		server.Open()
		Check(bags.open and bags:IsOwn(), "at a vendor the own bags come forward, for selling")
		server.WalkAway()
		env.ToggleAllBags() ui.Update(0)
		server.Open()
		server.popups.CONFIRM_REFUND_TOKEN_ITEM, server.repairMode = true, true
		server.WalkAway()
		Check(not server.popups.CONFIRM_REFUND_TOKEN_ITEM and not server.repairMode, "the question of the game and the hammer end with the visit")
		for key, value in pairs(frame) do
			Check(fields[key] or key == "Hide" and type(value) == "function", "no field of the window was written: " .. tostring(key))
		end
		Check(frame.selectedTab == 1, "nor was its tab changed")

		-- From one vendor to the next without an end between them.
		server.Open()
		local visit = vendor.visit
		ui.Fire("MERCHANT_SHOW") ui.Update(0)
		Check(vendor.visit ~= visit and vendor.window.frame:IsVisible() and server.closed == 2, "the next vendor is a visit of its own")

		-- The window of the game, chosen during a visit.
		settings.window = "game"
		vendor:Update()
		Check(server.closed == 3 and not vendor.visit, "changing the window ends the visit")
		ui.Update(0) ui.Update(0)
		Check(not vendor.taken and frame:GetParent() == env.UIParent and frame.level == 5, "the window of the game is back in its place")
		server.Open()
		Check(frame:IsVisible() and not vendor.window.frame:IsVisible(), "and is used")
		settings.window = "luim"
		vendor:Update()
		Check(not vendor.taken and frame:IsVisible() and server.open, "during a visit it is not taken")
		frame.selectedTab = 2
		server.WalkAway()
		ui.Update(0)
		Check(not vendor.taken, "nor while it shows what was sold: a click would sell nothing")
		server.Open() server.WalkAway() ui.Update(0)
		Check(vendor.taken, "after the next visit it is")

		-- Off and on, also in the middle of a visit and in a fight.
		for _, combat in ipairs({false, true}) do
			ui.combat = combat
			server.Open()
			local closed = server.closed
			vendor:SetEnabled(false)
			ui.Update(0)
			Check(server.closed == closed + 1 and not server.open and frame:GetParent() == env.UIParent, "turned off, the visit ends and the window is given back")
			server.Open()
			Check(frame:IsVisible(), "the game shows its own")
			server.WalkAway()
			vendor:SetEnabled(true) ui.Update(0)
			Check(vendor.taken and not frame:IsVisible(), "and on again")
		end
		game.EndCombat()

		-- The bags of LUIm are turned off.
		bags:SetEnabled(false) ui.Update(0) ui.Update(0)
		Check(not vendor.taken and frame:GetParent() == env.UIParent and vendor:GetObstacle():find("turned off"), "without the bags of LUIm the game has its window")
		server.Open() server.WalkAway()
		bags:SetEnabled(true) ui.Update(0) ui.Update(0)
		Check(vendor.taken and not vendor:GetObstacle(), "with them LUIm has it again")
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
		Check(#server.used == 0 and #server.bought == 0 and #server.repairs == 0 and #game.printed == 0 and client.money == 100000, "nothing is sold, bought or repaired by itself")
	end

	-- Another addon for bags.
	do
		local game, client, server, vendor, settings = Start({forever = forever, addons = {BetterBags = true}})
		local hide = server.frame.Hide
		Check(not vendor.taken and server.frame:GetParent() == game.env.UIParent and rawget(server.frame, "Hide") == nil and hide, "with another addon nothing of the game is touched")
		Check(vendor:GetObstacle():find("BetterBags"), "and the settings say why")
		Fill(client, {{id = TOOTH, count = 3}})
		settings.sell = true
		server.Open()
		Wait(game, 2)
		Check(#client.bags[0] == 0 and game.printed[1]:find("sold 1"), "what was turned on works all the same: " .. tostring(game.printed[1]))
		Check(server.open and server.closed == 0, "and does not end the visit")
		server.WalkAway()
		Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
	end

	-- ################################################################################################################
	-- ##### Buying ###################################################################################################
	-- ################################################################################################################
	do
		local game, client, server, vendor, settings = Start({forever = forever})
		local ui = game.ui
		local badge = "|Hcurrency:9|h[Badge]|h"
		server.owned[badge] = 12
		server.currencies = {9}
		server.goods = {{BREAD, 25, 5}, {ORE, 100, 1, 3}, {SWORD, 2000000, 1, nil, 1}, {HELM, 0, 1, nil, 1, costs = {{77, 5, badge, "Badge"}}}, {ARROW, 10, 200, nil, 200}, {RUBY, 40, 1, 0}}
		server.Open()
		local cells = Cells(vendor)
		Check(vendor.window.money:GetText():find("^7|T9:0|t"), "what the vendor takes is shown beside the money")
		Check(cells[2].name:GetText() == "Copper Ore (3 left)" and cells[6].name:GetText() == "Ruby (sold out)", "limited stock")
		Check(cells[3].price.textColor[2] < 0.5 and cells[1].price.textColor[2] > 0.5, "what is too dear is red")
		Check(cells[4].price:GetText() == "5|T77:0|t", "a price that is not money: " .. cells[4].price:GetText())
		Right(game, cells[1])
		Check(#server.bought == 1 and Total(server, BREAD) == 5 and not Dialog(game), "right click buys one purchase")
		Wait(game, 0.5)
		Right(game, cells[4])
		Check(#server.bought == 1 and Dialog(game).text:GetText():find("Badge") and Dialog(game).text:GetText():find("given back"), "a currency is asked for first")
		Press(game, 1)
		Check(#server.bought == 1 and not Dialog(game), "no means no")
		Right(game, cells[4]) Press(game, 2)
		Check(Total(server, HELM) == 1, "yes buys it")
		client.money = 5000000
		Right(game, cells[3])
		Check(Total(server, SWORD) == 0 and Dialog(game), "so is a high price")
		server.WalkAway()
		Check(not Dialog(game) and Total(server, SWORD) == 0, "the question goes with the vendor")

		-- How many.
		server.Open()
		cells = Cells(vendor)
		local before = #server.bought
		Left(game, cells[1])
		Check(#server.bought == before and Dialog(game).input:GetText() == "5", "left click asks how many")
		ui.Type("60")
		Press(game, 2)
		Check(#server.bought == before and Dialog(game).title:GetText() == "Buy 60 of Bread?", "a large number is asked for again: " .. tostring(Dialog(game).title:GetText()))
		Press(game, 2)
		Wait(game, 1.5)
		Check(#server.bought == before + 3 and Total(server, BREAD) == 65, "and bought in steps")
		before = #server.bought
		Left(game, cells[1]) ui.Type("13") Press(game, 2)
		Check(#server.bought == before and Dialog(game).title:GetText() == "Buy 10 of Bread?", "not the number that was typed: it asks")
		Press(game, 1)
		Left(game, cells[2]) ui.Type("50") Press(game, 2)
		Check(Dialog(game).title:GetText() == "Buy 3 of Copper Ore?", "not more than there are")
		Press(game, 2)
		Check(Total(server, ORE) == 3, "all of them")
		Wait(game, 0.5)
		client.money = 60
		Left(game, cells[1])
		Check(Dialog(game).text:GetText():find("Possible now: 10"), "not more than can be paid: " .. Dialog(game).text:GetText())
		for _, text in ipairs({"", "0", "x"}) do
			ui.Type(text) Press(game, 2)
			Check(Dialog(game), "no number: the question stays")
		end
		Press(game, 1)
		client.money = 100000

		-- The list has moved, or the price is another one.
		cells = Cells(vendor)
		local arrows = cells[5]
		Check(arrows.good.id == ARROW, "the arrows")
		table.remove(server.goods, 1)
		before = #server.bought
		Right(game, arrows)
		Check(#server.bought == before + 1 and server.bought[#server.bought].id == ARROW, "a click finds what it was made for")
		server.goods[4][2] = 5000
		Right(game, arrows)
		Check(#server.bought == before + 1 and game.printed[#game.printed]:find("not for the same price"), "but not for another price")
		Wait(game, 0.5)
		ui.Fire("MERCHANT_UPDATE") ui.Update(0)
		Right(game, Cells(vendor)[3])
		local dialog = Dialog(game)
		server.goods[3].costs[1][2] = 50
		Check(dialog, "a question")
		before = #server.bought
		Press(game, 2)
		Check(#server.bought == before, "dearer since the question: not bought")

		-- A price that arrives later is the same good, and is asked for again.
		local cost = server.goods[3].costs[1]
		cost[1], cost[2], cost[3] = nil, 5, nil
		ui.Fire("MERCHANT_UPDATE") ui.Update(0)
		vendor.window.scroll.frame.hovered = true
		Right(game, Cells(vendor)[3])
		Check(Dialog(game).text:GetText():find("not told the price"), "the price is not known yet: " .. Dialog(game).text:GetText())
		cost[1], cost[3] = 77, badge
		ui.Fire("GET_ITEM_INFO_RECEIVED", 1, false) ui.Update(0)
		Check(Cells(vendor)[3].price:GetText():find("134400"), "an answer without the data changes nothing")
		ui.Fire("GET_ITEM_INFO_RECEIVED", 1, true) ui.Update(0)
		Check(not Names(vendor):find("gone") and Cells(vendor)[3].price:GetText() == "5|T77:0|t", "it is still the same good: " .. Names(vendor))
		vendor.window.scroll.frame.hovered = false
		before = #server.bought
		Press(game, 2)
		Check(#server.bought == before and Dialog(game).text:GetText():find("Badge"), "with the price known it asks again")
		cost[3] = "|Hcurrency:10|h[Other]|h"
		Press(game, 2)
		Check(#server.bought == before, "for another currency nothing is bought")

		-- In the middle of several steps the player leaves.
		server.goods = {{BREAD, 25, 5}}
		Fill(client, {})
		client.money = 100000
		ui.Fire("MERCHANT_UPDATE") ui.Update(0)
		before = #server.bought
		Left(game, Cells(vendor)[1]) ui.Type("100") Press(game, 2) Press(game, 2)
		Wait(game, 0.3)
		server.WalkAway()
		local sent = #server.bought - before
		Wait(game, 3)
		server.Open()
		Wait(game, 3)
		Check(sent >= 1 and sent < 5 and #server.bought == before + sent, "leaving stops it, also for the next visit: " .. sent)

		-- Links, repairing one item, laying something down.
		server.ctrl = true
		Right(game, Cells(vendor)[1])
		Check(server.linked and #server.bought == before + sent, "with a key held the game does what the key means")
		server.ctrl, server.repairMode = false, true
		Right(game, Cells(vendor)[1])
		Check(#server.bought == before + sent, "nothing is bought with the hammer in hand")
		server.repairMode = false
		client.bags[0][9] = {id = HELM, refund = true}
		server.hand, server.handPlace = client.bags[0][9], {bag = 0, slot = 9}
		ui.Run(Cells(vendor)[1], "OnReceiveDrag")
		Check(not server.handSold and server.hand and game.printed[#game.printed]:find("given back"), "what can be given back is not sold")
		client.bags[0][9].refund = nil
		Left(game, Cells(vendor)[1])
		Check(server.handSold == 1 and #server.bought == before + sent, "something in the hand is sold, not bought")
		server.handPlace = nil

		-- Restocking with Alt.
		server.alt = true
		Right(game, Cells(vendor)[1])
		ui.Type("40") Press(game, 2)
		Check(settings.stock[BREAD] == 40, "Alt puts it on the list")
		Right(game, Cells(vendor)[1])
		Check(Dialog(game).input:GetText() == "40", "with its number")
		ui.Type("0") Press(game, 2)
		Check(settings.stock[BREAD] == nil, "and takes it off")
		server.alt = false
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	end

	-- ################################################################################################################
	-- ##### The List #################################################################################################
	-- ################################################################################################################
	do
		local game, client, server, vendor, settings = Start({forever = forever})
		local ui = game.ui
		for i = 1, 45 do server.goods[i] = {({BREAD, ORE, WATER, SWORD, RUBY})[i % 5 + 1], i * 111, 1, hidden = i % 9 == 0} end
		server.Open()
		local window = vendor.window
		Check(#Cells(vendor) == 40 and window.scroll:GetRange() > 0, "several pages of goods are one list to scroll")
		Check(window.frame:GetHeight() <= settings.height, "in a window that is not too high")
		local function CheckPlaces()
			local list = Cells(vendor)
			for i, cell in ipairs(list) do
				local parent = window.scroll.child
				Check(cell:GetLeft() >= parent:GetLeft() - 0.01 and cell:GetRight() <= parent:GetRight() + 0.01, "inside of the list")
				Check(cell.price:GetRight() <= cell:GetRight() + 0.01 and cell.holder:GetLeft() >= cell:GetLeft(), "the price and the icon are in their cell")
				for j = i + 1, #list do
					local other = list[j]
					Check(cell:GetRight() <= other:GetLeft() + 0.01 or other:GetRight() <= cell:GetLeft() + 0.01 or cell:GetTop() <= other:GetBottom() + 0.01
						or other:GetTop() <= cell:GetBottom() + 0.01, "no two lie on each other")
				end
			end
		end
		CheckPlaces()
		ui.Click(window.tools[2])
		Check(settings.view == "icons" and #Cells(vendor) == 40 and not Cells(vendor)[1].name:IsShown() and Cells(vendor)[2]:GetTop() == Cells(vendor)[1]:GetTop(), "as icons")
		CheckPlaces()
		Check(Cells(vendor)[1].price:GetText() == "1s 11c", "with the price below each: " .. Cells(vendor)[1].price:GetText())
		Right(game, Cells(vendor)[2])
		Check(#server.bought == 1 and server.bought[1].id == WATER, "a click buys here too")
		Wait(game, 0.5)
		ui.Click(window.tools[2])
		Check(settings.view == "list", "and back")

		-- The filter of the class and the search.
		ui.Click(window.tools[3])
		Check(settings.filter == "all" and #Cells(vendor) == 45, "goods for other classes")
		server.WalkAway()
		server.filter = 1
		server.Open()
		Check(#Cells(vendor) == 45, "the choice stays for the next vendor")
		ui.Click(window.tools[3])
		Check(#Cells(vendor) == 40, "and back")
		window.input:Focus() ui.Type("zwei")
		Check(Names(vendor):find("^Zweihänder") and not Names(vendor):find("Bread"), "the search: " .. Names(vendor))
		window.input:Focus() ui.Type("nothing like it")
		Check(#Cells(vendor) == 0 and window.empty:IsVisible(), "nothing found")
		window.input:Focus() ui.Type("")
		Check(#Cells(vendor) == 40, "the search is over")

		-- Late data.
		server.WalkAway()
		client.unloaded[RUBY], server.goods = true, {{RUBY, 5}, {BREAD, 5}}
		local GetItemInfo = game.env.C_MerchantFrame.GetItemInfo
		game.env.C_MerchantFrame.GetItemInfo = function(index)
			local info = GetItemInfo(index)
			if info and client.unloaded[RUBY] and index == 1 then info.name = nil end
			return info
		end
		server.Open()
		client.unloaded[RUBY] = nil
		ui.Fire("GET_ITEM_INFO_RECEIVED", RUBY, true) ui.Update(0)
		Check(Names(vendor) == "Ruby, Bread", "what arrives late is drawn: " .. Names(vendor))

		-- The settings change what is shown at once.
		server.goods = {{BREAD, 5}, {ORE, 5, hidden = true}}
		ui.Fire("MERCHANT_UPDATE") ui.Update(0)
		settings.filter = "all"
		vendor:Update()
		Check(Names(vendor) == "Bread, Copper Ore", "the filter follows the settings: " .. Names(vendor))
		settings.filter = "class"
		vendor:Update()
		server.goods = {{RUBY, 5}, {BREAD, 5}}

		-- Two of the same item that are not the same.
		local GetBuybackItemLink = game.env.GetBuybackItemLink
		server.sold = {{id = GRAY, enchant = 1}, {id = GRAY, enchant = 2}}
		game.env.GetBuybackItemLink = function(index) return server.sold[index] and ("|Hitem:16:%d|h[Gray Sword]|h"):format(server.sold[index].enchant) end
		local swords = vendor:ReadSold()
		table.remove(server.sold, 1)
		vendor:BuyBack(swords[2])
		Check(#server.sold == 1, "another one is not bought back instead")
		vendor:BuyBack(swords[1])
		Check(#server.sold == 0, "the right one is, where it is now")
		game.env.GetBuybackItemLink = GetBuybackItemLink

		-- Buying back, and nothing moves under the mouse.
		Fill(client, {})
		server.sold = {{id = TOOTH, count = 2}, {id = CLOTH}, {id = GRAY}}
		ui.Fire("MERCHANT_UPDATE") ui.Update(0)
		Check(window.actions.sold:GetText() == "Sold (3)", "the button says how many were sold")
		ui.Click(window.actions.sold.frame)
		Check(Names(vendor) == "Gray Sword, Torn Cloth, Broken Tooth" and server.frame.selectedTab == 1, "the last one first, and the tab of the game stays: " .. Names(vendor))
		window.scroll.frame.hovered = true
		local cells = Cells(vendor)
		Left(game, cells[1]) ui.Update(0)
		Check(Content(client) == "Gray Sword 1" and Names(vendor) == "Gray Sword (gone), Torn Cloth, Broken Tooth", "its place stays empty under the mouse: " .. Names(vendor))
		Left(game, cells[1]) ui.Update(0)
		Check(Content(client) == "Gray Sword 1", "a second click there does nothing")
		Right(game, cells[3]) ui.Update(0)
		Check(Content(client) == "Gray Sword 1, Broken Tooth 2", "each click is for what is under it")
		window.scroll.frame.hovered = false
		ui.Run(window.scroll.frame, "OnLeave")
		Check(Names(vendor) == "Torn Cloth", "arranged when the mouse is gone: " .. Names(vendor))
		ui.Click(window.actions.sold.frame)
		Check(Names(vendor) == "Ruby, Bread", "back to the goods")
		-- The same for goods.
		window.scroll.frame.hovered = true
		table.remove(server.goods, 1)
		server.goods[2] = {ORE, 9}
		ui.Fire("MERCHANT_UPDATE") ui.Update(0)
		Check(Names(vendor) == "Ruby (gone), Bread, Copper Ore", "goods keep their places too: " .. Names(vendor))
		window.scroll.frame.hovered = false

		-- Buttons.
		Fill(client, {{id = TOOTH}, {id = BREAD}})
		server.repair, server.cost, server.guild = true, 500, 0
		ui.Fire("BAG_UPDATE_DELAYED") ui.Update(0)
		local actions = window.actions
		Check(actions.repair.frame:IsVisible() and not actions.guild.frame:IsVisible() and actions.junk.frame:IsEnabled(), "a vendor who repairs")
		Check(actions.sold.frame:GetRight() <= actions.junk.frame:GetLeft() and actions.repair.frame:GetRight() <= window.frame:GetRight(), "the buttons stand beside each other")
		ui.Click(actions.repair.frame)
		Check(server.repairs[1] == "own", "a click repairs")
		Wait(game, 0.5)
		Check(not actions.repair.frame:IsEnabled(), "then nothing is broken")
		ui.Click(actions.junk.frame)
		Check(#server.used == 0 and Dialog(game), "selling junk asks first")
		Press(game, 2)
		Wait(game, 1)
		Check(Content(client) == "Bread 1" and game.printed[#game.printed]:find("sold 1"), "and sells it")
		server.guild, server.cost = 1000, 300
		ui.Fire("UPDATE_INVENTORY_DURABILITY") ui.Update(0)
		ui.Click(actions.guild.frame)
		Check(server.repairs[2] == "guild", "the guild pays at a click")
		server.buysNothing = true
		ui.Fire("BAG_UPDATE_DELAYED") ui.Update(0)
		Check(not actions.junk.frame:IsVisible(), "a vendor who buys nothing")

		-- The look of the goods.
		server.goods[2] = {SWORD, 9}
		ui.Fire("MERCHANT_UPDATE") ui.Update(0)
		local function Good(id)
			for _, cell in ipairs(Cells(vendor)) do if cell.good.id == id then return Bags.GetLook(cell.holder) end end
		end
		Check(Good(SWORD).number == "" and Good(SWORD).edge == 0.3, "a colored edge and no level, as always")
		for _, row in ipairs(Bags.FindRows(vendor:CreateSections(), "Items")) do row.set(row.kind == "toggle" or "none") end
		Check(Good(SWORD).number == "50" and Good(SWORD).red == 0.3 and not Good(SWORD).edge, "the level of equipment, and no edge")
		settings.itemLevel, settings.edges = false, "uncommon"

		-- With the window of the game the page only has what still counts.
		local sections = vendor:CreateSections()
		local function IsHidden(row) return row.hidden ~= nil and row.hidden() end
		for _, own in ipairs({true, false}) do
			settings.window = own and "luim" or "game"
			for _, section in ipairs(sections) do
				if section.title == "Items" or section.title == "Position" then Check(section.hidden() == not own, section.title) end
				if section.title == "Window" then
					for i, row in ipairs(section.rows) do Check(IsHidden(row) == (not own and i > 1), row.name) end
				end
			end
		end
		settings.window = "luim"
		-- Repairs: the limit is in gold on the page and in copper in the settings.
		local repairs = vendor:CreatePages()[1].pages[2].sections()[1]
		Check(not repairs.rows[1].disabled() and repairs.rows[2].disabled() and repairs.rows[3].disabled() and repairs.action.hidden(), "only the switch works while it is off")
		repairs.rows[1].set(true) repairs.rows[2].set(1.5)
		Check(settings.repair and settings.limit == 15000 and repairs.rows[2].get() == 1.5 and not repairs.rows[2].disabled(), "then the rest does too")
		repairs.action.onClick()
		Check(not settings.repair and settings.limit == 0 and repairs.action.hidden(), "both are set back")

		-- Every setting while the window is open, also in a fight.
		for _, combat in ipairs({false, true}) do
			ui.combat = combat
			local lists = {vendor:CreateSections()}
			for _, page in ipairs(vendor:CreatePages()[1].pages) do lists[#lists + 1] = page.sections() end
			for _, sections in ipairs(lists) do
				for _, section in ipairs(sections) do
					for _, row in ipairs(section.rows) do
						local before = row.get and row.get()
						if row.kind == "slider" then
							for _, value in ipairs({row.min, row.max}) do row.set(value) Check(row.get() == value, row.name) end
							CheckPlaces()
							row.set(before)
						elseif row.kind == "toggle" then
							row.set(not before)
							Check(row.get() == not before, row.name)
							row.set(before)
						elseif row.kind == "dropdown" then
							for _, item in ipairs(row.items) do row.set(item.value) Check(row.get() == item.value, row.name) end
							row.set(before)
							ui.Update(0) ui.Update(0)
							if not server.open then server.Open() server.WalkAway() ui.Update(0) server.Open() end
						end
					end
				end
			end
		end
		ui.combat = false
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	end

	-- ################################################################################################################
	-- ##### Selling by Itself ########################################################################################
	-- ################################################################################################################
	do
		local function Visit(list, change, leave)
			local game, client, server, vendor, settings = Start({forever = forever})
			settings.sell = true
			Fill(client, list)
			if change then change(settings, server, client, game) end
			server.Open()
			Wait(game, leave or 12)
			Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
			return client, server, game, vendor
		end
		local function Junk() return {{id = TOOTH, count = 3}, {id = BREAD}, {id = CLOTH}, {id = GRAY}, {id = STONE}, {id = TOOTH, count = 2}} end

		local client, server, game = Visit(Junk())
		Check(Content(client) == "Bread 1, Hearthstone 1" and #server.used == 4, "gray items are sold, each once: " .. Content(client))
		Check(#game.printed == 1 and game.printed[1]:find("sold 4 for 78c", 1, true), "one line says so: " .. tostring(game.printed[1]))
		client, _, game = Visit(Junk(), function(settings) settings.report = false end)
		Check(Content(client) == "Bread 1, Hearthstone 1" and #game.printed == 0, "without a word, if the player wants it so")
		client, server, game = Visit(Junk(), function(_, server) server.shift = true end)
		Check(#server.used == 0 and #game.printed == 0, "not with Shift held")
		client, server = Visit(Junk(), function(settings) settings.keep[TOOTH] = true end)
		Check(Content(client) == "Broken Tooth 3, Bread 1, Hearthstone 1, Broken Tooth 2", "exceptions stay: " .. Content(client))
		client = Visit(Junk(), function(settings) settings.also[BREAD], settings.also[TOOTH], settings.keep[TOOTH] = true, true, true end)
		Check(Content(client) == "Broken Tooth 3, Hearthstone 1, Broken Tooth 2", "more than junk, and an exception is stronger: " .. Content(client))
		client = Visit(Junk(), function(settings) settings.also[STONE] = true end)
		Check(Content(client) == "Bread 1, Hearthstone 1", "what has no price is not sold")
		client = Visit({{id = BREAD, count = 5}}, function(settings) settings.also[BREAD], settings.stock[BREAD] = true, 20 end)
		Check(Content(client) == "Bread 5", "what is restocked is not sold")
		client = Visit({{id = GRAY, set = true}, {id = GRAY, refund = true}, {id = GRAY, locked = true}, {id = CLOTH}})
		Check(Content(client) == "Gray Sword 1, Gray Sword 1, Gray Sword 1", "sets, what can be given back, and what is being moved stay: " .. Content(client))
		client, server = Visit(Junk(), function(_, _, client) client.unloaded[TOOTH] = true end)
		Check(Content(client) == "Broken Tooth 3, Bread 1, Hearthstone 1, Broken Tooth 2" and client.asked[TOOTH], "what is not loaded stays")
		client = Visit(Junk(), function(_, _, _, game)
			game.env.C_AuctionHouse = {MakeItemKey = function(id) return id end, IsFavoriteItem = function(key) return key == GRAY end}
		end)
		Check(Content(client):find("Gray Sword"), "a favorite stays")
		-- Favorites of the bags: whatever the lists say, with and without the bags of LUIm, and also when one is marked while it sells.
		local function Mark(game, ...) for _, id in ipairs({...}) do game.LUIm:GetModule("Bags").SetFavorite(id, true) end end
		client = Visit(Junk(), function(_, _, _, game) Mark(game, TOOTH) end)
		Check(Content(client) == "Broken Tooth 3, Bread 1, Hearthstone 1, Broken Tooth 2", "a favorite is not junk: " .. Content(client))
		client = Visit(Junk(), function(settings, _, _, game)
			settings.also[BREAD], settings.also[TOOTH] = true, true
			Mark(game, BREAD, TOOTH)
		end)
		Check(Content(client) == "Broken Tooth 3, Bread 1, Hearthstone 1, Broken Tooth 2", "it is stronger than the list of what is sold as well: " .. Content(client))
		client = Visit(Junk(), function(settings, _, _, game)
			settings.also[BREAD] = true
			Mark(game, BREAD)
			game.LUIm:GetModule("Bags"):SetEnabled(false)
		end)
		Check(Content(client) == "Bread 1, Hearthstone 1", "without the bags of LUIm too: " .. Content(client))
		client = Visit(Junk(), function(settings, _, _, game)
			settings.also[BREAD] = true
			local use = game.env.C_Container.UseContainerItem
			game.env.C_Container.UseContainerItem = function(...)
				use(...)
				Mark(game, BREAD, CLOTH, GRAY)
			end
		end)
		Check(Content(client):find("Bread 1, Torn Cloth 1, Gray Sword 1", 1, true), "marked while it sells, the rest stays: " .. Content(client))
		do
			local game, client, server, vendor, settings = Start({forever = forever})
			Fill(client, Junk())
			settings.also[BREAD] = true
			Mark(game, TOOTH, BREAD)
			server.Open()
			Wait(game, 0.2)
			local _, count = vendor:FindJunk()
			Check(count == 2, "the button for junk counts without them: " .. count)
			vendor:SellJunk()
			Wait(game, 5)
			Check(Content(client) == "Broken Tooth 3, Bread 1, Hearthstone 1, Broken Tooth 2" and #server.used == 2, "and sells without them: " .. Content(client))
		end
		client, server = Visit(Junk(), function(_, server) server.buysNothing = true end)
		Check(#server.used == 0, "nothing is offered to who buys nothing")
		client, server, game = Visit({{id = TOOTH, refused = true}, {id = CLOTH}})
		Check(Content(client) == "Broken Tooth 1" and game.printed[1]:find("sold 1 "), "one that is not taken does not stop the others, and is not counted")
		local refused = {}
		for i = 1, 8 do refused[i] = {id = TOOTH, refused = true} end
		client, server, game = Visit(refused)
		Check(#server.used == 3 and #game.printed == 0, "after three in a row it gives up: " .. #server.used)
		client = Visit({{id = TOOTH, refused = true}, {id = CLOTH}}, function(_, server, _, game)
			game.env.C_Timer.After(2.3, function() server.hand = {id = BREAD} end)
			game.env.C_Timer.After(3.5, function() server.hand = nil end)
		end)
		Check(Content(client) == "Broken Tooth 1", "something in the hand for a while only makes it wait: " .. Content(client))
		client, server = Visit({{id = CLOTH, question = true}, {id = TOOTH}})
		Check(#server.used == 1, "a question of the game stops it")
		client, server = Visit(Junk(), function(_, server) server.hand = {id = BREAD} end)
		Check(#server.used == 0, "not with something in the hand")

		-- Leaving in the middle.
		local vendor
		client, server, game, vendor = Visit(Junk(), nil, 0.5)
		local used = #server.used
		Check(used >= 1 and used < 4, "in the middle: " .. used)
		game.ui.Click(vendor.window.tools[1])
		Check(#game.printed <= 1, "it says what was done until then")
		Wait(game, 5)
		Check(#server.used == used, "leaving stops it at once")
		Check(not vendor.visit and #game.printed == 1, "with one line")

		-- Things move while it sells, and something is bought back.
		client, server, game, vendor = Visit(Junk(), nil, 0.2)
		local bag = client.bags[0]
		bag[3], bag[9], bag[4], bag[2] = bag[2], bag[3], nil, bag[4] -- cloth goes to 9, the bread to where it was, the sword to where the bread was
		Wait(game, 8)
		Check(Content(client) == "Bread 1, Hearthstone 1", "it finds them where they are, and never sells what came to their places: " .. Content(client))
		client, server, game, vendor = Visit(Junk(), nil, 0.7)
		Check(#server.sold >= 1, "one is sold")
		local back = server.sold[1].id
		game.env.BuybackItem(1)
		client.bags[0][10] = {id = GRAY, count = 1} -- looted meanwhile
		Wait(game, 8)
		Check(client.bags[0][10] and client.bags[0][10].id == GRAY and Content(client):find(ITEMS[back][1]), "what is bought back, or came later, stays: " .. Content(client))
		vendor.db.profile.keep[GRAY] = true
		client, server, game, vendor = Visit(Junk(), nil, 0.1)
		vendor.db.profile.keep[CLOTH] = true
		Wait(game, 8)
		Check(Content(client):find("Torn Cloth"), "an exception made while it sells counts")

		-- The module is turned off.
		client, server, game, vendor = Visit(Junk(), nil, 0.1)
		used = #server.used
		vendor:SetEnabled(false)
		Wait(game, 5)
		Check(#server.used == used, "turned off, it stops")
		Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
	end

	-- ################################################################################################################
	-- ##### Repairing by Itself ######################################################################################
	-- ################################################################################################################
	do
		local function Visit(change, leave)
			local game, client, server, vendor, settings = Start({forever = forever})
			settings.repair = true
			server.repair, server.cost = true, 1000
			change(settings, server, client)
			server.Open()
			if leave then server.WalkAway(true) end
			Wait(game, 8)
			Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
			return table.concat(server.repairs, ","), client, table.concat(game.printed, "|")
		end
		local repairs, client, printed = Visit(function() end)
		Check(repairs == "own" and client.money == 99000 and printed:find("repaired for 10s 0c", 1, true), "it repairs: " .. printed)
		repairs, _, printed = Visit(function(settings) settings.limit = 999 end)
		Check(repairs == "" and printed:find("more than your limit"), "not above the limit: " .. printed)
		repairs, _, printed = Visit(function(settings) settings.limit, settings.report = 999, false end)
		Check(repairs == "" and printed:find("more than your limit"), "which is said in any case: " .. printed)
		Check(Visit(function(settings) settings.limit = 1000 end) == "own", "the limit itself is allowed")
		repairs, client, printed = Visit(function(settings, server) settings.guild, server.guild = true, 5000 end)
		Check(repairs == "guild" and client.money == 100000 and printed:find("of the guild"), "the guild pays first: " .. printed)
		Check(Visit(function(_, server) server.guild = 5000 end) == "own", "but only if the player wants it")
		Check(Visit(function(settings, server) settings.guild, server.guild, server.allowed = true, 5000, 999 end) == "own", "and only what the rank allows")
		repairs, client = Visit(function(settings, server) settings.guild, server.guild, server.guildRefuses = true, 5000, true end)
		Check(repairs == "guild,own" and client.money == 99000, "if the guild does not, the player does: " .. repairs)
		repairs = Visit(function(settings, server) settings.guild, server.guild, settings.limit = true, 5000, 10 end)
		Check(repairs == "", "the limit counts for the guild too")
		repairs, _, printed = Visit(function(_, _, client) client.money = 500 end)
		Check(repairs == "" and printed:find("more than you have"), "too little money: " .. printed)
		Check(Visit(function(_, server) server.repair = false end) == "", "a vendor who does not repair")
		Check(Visit(function(_, server) server.shift = true end) == "", "not with Shift")
		repairs, _, printed = Visit(function(_, server) server.cost = 0 end)
		Check(repairs == "" and printed == "", "nothing broken")
		repairs, _, printed = Visit(function() end, true)
		Check(repairs == "own" and printed:find("ordered repairs for 10s 0c", 1, true), "leaving right after it: the line says what was sent: " .. printed)
	end

	-- ################################################################################################################
	-- ##### Restocking by Itself #####################################################################################
	-- ################################################################################################################
	do
		local function Visit(list, goods, change, leave)
			local game, client, server, vendor, settings = Start({forever = forever})
			settings.restock = true
			client.bags[5] = client.bags[5] or {size = 0, family = 0}
			Fill(client, list)
			server.goods = goods
			change(settings, server, client)
			if client.arrives then game.env.C_Timer.After(1.5, function() client.unloaded[client.arrives] = nil end) end
			server.Open()
			Wait(game, leave or 15)
			Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
			return server, client, table.concat(game.printed, "|"), game
		end
		local function Want(id, count) return function(settings) settings.stock[id] = count end end

		local server, client, printed = Visit({{id = BREAD, count = 3}}, {{ORE, 5}, {BREAD, 25, 5}}, Want(BREAD, 50))
		Check(Total(server, BREAD) == 50 and #server.bought == 3 and client.money == 100000 - 250, "what is missing, in several steps: " .. Total(server, BREAD))
		Check(printed:find("bought 50 Bread for 2s 50c", 1, true), "and one line: " .. printed)
		server = Visit({{id = BREAD, count = 3}}, {{BREAD, 25, 5}}, Want(BREAD, 20))
		Check(Total(server, BREAD) == 20, "three too many, because they come by five")
		server = Visit({{id = BREAD, count = 5}}, {{BREAD, 25, 5}}, Want(BREAD, 20))
		Check(Total(server, BREAD) == 15, "none too many when it fits")
		server = Visit({{id = BREAD, count = 19}}, {{BREAD, 25, 5}}, Want(BREAD, 20))
		Check(Total(server, BREAD) == 5, "one missing is one bundle")
		server = Visit({{id = BREAD, count = 19}}, {{BREAD, 25, 5, 4}}, Want(BREAD, 20))
		Check(#server.bought == 0, "no bundle that is not whole")
		server = Visit({{id = BREAD, count = 19}}, {{BREAD, 25, 5}}, function(settings, _, client) settings.stock[BREAD], client.money = 20, 24 end)
		Check(#server.bought == 0, "nor one that cannot be paid")
		for have = 0, 21 do
			local _, client, shop, vendor = Start({forever = forever})
			Fill(client, {have > 0 and {id = BREAD, count = have} or nil})
			shop.goods = {{BREAD, 1, 5}}
			local all = have + vendor:GetMissing(vendor:FindPlain(BREAD), 20)
			Check(have >= 20 and all == have or have < 20 and all >= 20 and all < 25, "never a whole bundle too many: " .. all)
		end
		server = Visit({}, {{ARROW, 10, 200, nil, 200}}, Want(ARROW, 350))
		Check(Total(server, ARROW) == 400, "goods by two hundred")
		server, _, printed = Visit({{id = BREAD, count = 20}}, {{BREAD, 25, 5}}, Want(BREAD, 20))
		Check(#server.bought == 0 and printed == "", "nothing is missing")
		server = Visit({}, {{BREAD, 25, 5}}, function(settings, server) settings.stock[BREAD], server.shift = 20, true end)
		Check(#server.bought == 0, "not with Shift")
		server = Visit({}, {{BREAD, 25, 5}}, function(settings, _, client) settings.stock[BREAD], client.money = 20, 60 end)
		Check(Total(server, BREAD) == 10, "only what can be paid: " .. Total(server, BREAD))
		server = Visit({}, {{ORE, 25, 1, 7}}, Want(ORE, 20))
		Check(Total(server, ORE) == 7 and #server.bought == 1, "only what there is")
		server = Visit({}, {{BREAD, 25, 5, costs = {{1, 1, "|Hcurrency:9|h[Badge]|h", "Badge"}}}, {BREAD, 0, 5, costs = {{1, 1, Link(ORE)}}}, {BREAD, 0, 5}}, Want(BREAD, 20))
		Check(#server.bought == 0, "nothing for anything else than money")
		server = Visit({}, {{BREAD, 25, 5, no = true}}, Want(BREAD, 20))
		Check(#server.bought == 0, "nothing that is not for this player")
		server = Visit({}, {{BREAD, 1, 5, costs = {{1, 1, Link(ORE)}}}, {BREAD, 25, 5}}, Want(BREAD, 5))
		Check(#server.bought == 1 and Total(server, BREAD) == 5, "the same thing for money is taken")

		server = Visit({}, {{BREAD, 25, 5}, {ORE, 5}}, function(settings, _, client)
			settings.stock[BREAD], settings.stock[ORE], client.unloaded[BREAD], client.unloaded[ORE] = 10, 5, true, true
			client.arrives = BREAD
		end)
		Check(Total(server, BREAD) == 10 and Total(server, ORE) == 0, "it waits for the data, and goes on without what never comes")

		-- Full bags.
		local full = {}
		for i = 1, 10 do full[i] = {id = STONE} end
		server = Visit(full, {{BREAD, 25, 5}}, Want(BREAD, 20))
		Check(#server.bought == 0, "full bags")
		full[4] = {id = BREAD, count = 13}
		server = Visit(full, {{BREAD, 25, 5}}, Want(BREAD, 60))
		Check(Total(server, BREAD) == 5, "a stack that has room for some: " .. Total(server, BREAD))
		full[4] = {id = STONE}
		server = Visit(full, {{ARROW, 10, 200, nil, 200}, {PACK, 10, 1, nil, 1}}, function(settings, _, client)
			settings.stock[ARROW], settings.stock[PACK] = 1000, 1
			client.bags[1] = {size = 2, family = 1}
		end)
		Check(Total(server, ARROW) == 400 and Total(server, PACK) == 0, "a quiver takes arrows, but no bag: " .. Total(server, ARROW))

		-- What never arrives is not ordered twice, and leaving stops everything.
		local game
		server, _, printed = Visit({}, {{BREAD, 25, 5}, {ORE, 5}}, function(settings, server) settings.stock[BREAD], settings.stock[ORE], server.lost = 20, 5, true end)
		Check(#server.bought == 2 and printed == "", "each one once, without an answer: " .. #server.bought)
		server, _, _, game = Visit({}, {{BREAD, 25, 5}}, Want(BREAD, 100), 0.5)
		local sent = #server.bought
		server.WalkAway(true)
		Wait(game, 5)
		Check(sent >= 1 and sent < 5 and #server.bought == sent, "leaving stops it: " .. sent)
		server.Open()
		Wait(game, 10)
		Check(Total(server, BREAD) == 100, "the next visit buys the rest: " .. Total(server, BREAD))

		-- All of it: selling comes first and makes room and money.
		full = {}
		for i = 1, 10 do full[i] = {id = GRAY} end
		server, client, printed, game = Visit(full, {{BREAD, 25, 5}}, function(settings, server, client)
			settings.sell, settings.repair, settings.stock[BREAD] = true, true, 20
			server.repair, server.cost, client.money = true, 200, 0
		end)
		Check(Content(client) == "Bread 20" and client.money == 400 - 200 - 100, "junk pays for repairs and bread: " .. Content(client) .. " " .. client.money)
		Check(#game.printed == 1 and printed:find("sold 10 for 4s 0c; repaired for 2s 0c; bought 20 Bread for 1s 0c", 1, true), "in one line: " .. printed)
	end

	-- ################################################################################################################
	-- ##### Settings #################################################################################################
	-- ################################################################################################################
	do
		local game, client, server, vendor, settings = Start({forever = forever})
		local ui, LUIm = game.ui, game.LUIm
		game.env.GameTooltip.SetItemByID = function(self, id) self.id = id end
		LUIm.Options:Toggle()
		local window = LUIm.Options.window
		for _, id in ipairs({"module:Vendor", "vendor:sell", "vendor:repair", "vendor:stock"}) do
			Check(window:OpenPage(id) and window:GetPage() == id, "the page opens: " .. id)
			Check(#ui.errors == 0, "without errors: " .. tostring(ui.errors[1]))
		end
		local function Lists()
			local lists = {}
			for _, block in ipairs(window.pages.view.blocks) do
				for _, entry in ipairs(block.entries) do
					if entry.spec.kind == "custom" then lists[#lists + 1] = {object = entry.row.control, frame = entry.row.frame} end
				end
			end
			return lists
		end
		local function Drop(list, id)
			server.hand = {id = id}
			ui.Run(list.object.drop, "OnReceiveDrag")
			ui.Update(0)
		end
		window:OpenPage("vendor:sell")
		local keep, also = Lists()[1], Lists()[2]
		local height = keep.frame:GetHeight()
		Drop(keep, BREAD) Drop(keep, TOOTH)
		Check(settings.keep[BREAD] and settings.keep[TOOTH] and not server.hand, "an item is dropped on the list and goes back to the bags")
		Check(keep.object.lines[1].name:GetText() == "Bread" and keep.frame:GetHeight() > height + 50 and also.frame:GetTop() < keep.frame:GetBottom(), "the list grows")
		Drop(also, BREAD)
		Check(settings.also[BREAD] and not settings.keep[BREAD] and not keep.object.lines[2].frame:IsShown(), "it is only in one of them")
		ui.Click(keep.object.lines[1].remove.frame)
		Check(settings.keep[TOOTH] == nil, "and taken off")
		window:OpenPage("bags:favorites")
		local bags = LUIm:GetModule("Bags")
		Drop(Lists()[1], BREAD)
		Check(bags.IsFavorite(BREAD) and Lists()[1].object.lines[1].name:GetText() == "Bread", "favorites have a list too")
		ui.Click(Lists()[1].object.lines[1].remove.frame)
		Check(not bags.IsFavorite(BREAD), "and are taken off there")
		window:OpenPage("vendor:sell")
		local add
		for _, row in ipairs(vendor:CreatePages()[1].pages[3].sections()[2].rows) do if row.kind == "input" then add = row end end
		Check(add.set("4") == nil and settings.stock[BREAD] == 1 and add.set(Link(ORE)) == nil and settings.stock[ORE] == 1, "by number or link")
		game.env.C_Item.GetItemInfoInstant = (function(original) return function(source) if ITEMS[GetId(source)] then return original(source) end end end)(game.env.C_Item.GetItemInfoInstant)
		Check(add.set("999") == false and add.set("abc") == false, "not something that is none")
		client.unloaded[BREAD] = true
		window:OpenPage("vendor:stock")
		Check(Lists()[1].object.lines[2].name:GetText() == "Item 4", "not loaded yet: " .. tostring(Lists()[1].object.lines[2].name:GetText()))
		client.unloaded[BREAD] = nil
		ui.Fire("GET_ITEM_INFO_RECEIVED", BREAD, true)
		local line = Lists()[1].object.lines[1]
		line.count:Focus() ui.Type("35") ui.Key("ENTER")
		Check(settings.stock[BREAD] == 35, "the number of it: " .. tostring(settings.stock[BREAD]))
		settings.stock[BREAD] = 20000
		game.LUIm.callbacks:Fire("OptionsChanged")
		line.count:Focus() ui.Key("ENTER")
		Check(settings.stock[BREAD] == 20000, "a long number stays what it is")
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
		Check(client.money == 100000, "nothing was paid")
	end
end

-- ####################################################################################################################
-- ##### Values Nobody Planned For ####################################################################################
-- ####################################################################################################################
for _, forever in ipairs({true, false}) do
	local game, client, server, vendor, settings = Start({forever = forever, width = 1024, height = 768})
	local ui, env = game.ui, game.env
	client.money = 1234567890
	server.goods = {}
	for i = 1, 30 do server.goods[i] = {i % 2 == 0 and BREAD or ORE, i % 3 == 0 and 123456789 or 25, 5} end
	env.CanMerchantRepair, env.CanGuildBankRepair = function() return true end, function() return true end
	server.Open()
	ui.Update(0)
	local window = vendor.window
	local function CheckAll(why)
		Bags.CheckLayout(Check, game, window, why)
		local area, seen = window.scroll.frame, {}
		for _, name in ipairs({"sold", "junk", "repair", "guild"}) do
			local button = window.actions[name].frame
			Check(button:IsShown() and button:GetTop() <= area:GetBottom() and button:GetBottom() >= window.input.frame:GetTop(), why .. ": the buttons are between the goods and the search")
			Check(button:GetWidth() >= 72 and button:GetRight() <= window.frame:GetRight(), why .. ": and have room for their text: " .. button:GetWidth())
			for _, other in ipairs(seen) do
				Check(button:GetLeft() >= other:GetRight() or button:GetTop() <= other:GetBottom(), why .. ": and are beside each other")
			end
			seen[#seen + 1] = button
		end
		for _, cell in ipairs(Cells(vendor)) do
			Check(cell:GetRight() <= window.frame:GetRight(), why .. ": a good is in the window")
			if cell.name:IsShown() then Check(cell.name:GetWidth() >= 50, why .. ": there is room for its name: " .. cell.name:GetWidth()) end
		end
	end
	CheckAll("by default")
	local sections = vendor:CreateSections()
	dofile("tests/fixtures/sweep.lua")(ui, Check, sections, function() return {window = window.frame} end, function(why)
		if vendor.open then CheckAll(why) end
	end)
	settings.window = "luim"
	vendor:Update()
	if not vendor.open then server.Open() ui.Update(0) end
	for _, view in ipairs({"list", "icons"}) do
		for _, width in ipairs({260, 600}) do
			for _, columns in ipairs({4, 12}) do
				for _, size in ipairs({24, 56}) do
					for _, fontSize in ipairs({8, 18}) do
						settings.view, settings.width, settings.columns, settings.size, settings.fontSize = view, width, columns, size, fontSize
						settings.space, settings.height = size == 24 and 2 or 20, size == 24 and 1000 or 260
						vendor:Update()
						CheckAll(("%s, %d wide, %d columns, icons of %d, font %d"):format(view, width, columns, size, fontSize))
					end
				end
			end
		end
	end
	-- What the client cannot do is not offered.
	local filter = Bags.FindRows(vendor:CreateSections(), "Window")[3]
	Check(filter.name == "Equipment" and filter.hidden() == not vendor.HasFilter(), "the filter is there where the game has one")
	env.SetMerchantFilter = nil
	Check(filter.hidden(), "and not without")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

print("Vendor checks passed: " .. passed)
