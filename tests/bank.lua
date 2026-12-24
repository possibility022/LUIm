-- Run from the repository root with Lua 5.1: the bank. The window of the game is played with the fields that a click on an item reads.
local passed = 0
local function Check(value, why) assert(value, why) passed = passed + 1 end
local Load, Bags = dofile("tests/fixtures/addon.lua"), dofile("tests/fixtures/bags.lua")
local BREAD, ORE, TOOTH, RUBY, SWORD, HELM = 4, 6, 7, 11, 1, 2
local CHARACTER, ACCOUNT = 0, 2
local PLACES = -2 -- the bag whose items are the bags in the bank

-- The bank of the client and the code of its window. Whatever LUIm does to that window beyond asking it is an error: `playing` is on only while the
-- code of the game runs. The one thing LUIm may do is to lay it under another frame, while it is closed and outside of a fight.
local function Banker(game, client)
	local env, ui = game.env, game.ui
	local first = game.forever and 15 or 12
	local bank = {tabs = {[CHARACTER] = {}, [ACCOUNT] = {}}, viewable = {[CHARACTER] = true, [ACCOUNT] = true}, locked = {}, money = 5000000, first = first,
		moved = 0, refundable = {}, closed = 0, picked = {}, sorted = {}, next = {tabCost = 25000, canAfford = true}, bags = {}}
	local playing = 0
	local function Play(func, ...)
		playing = playing + 1
		func(...)
		playing = playing - 1
	end
	local function Never() bank.moved = bank.moved + 1 error("LUIm moves, buys and deposits nothing") end
	env.Enum.BankType = {Character = CHARACTER, Guild = 1, Account = ACCOUNT}
	env.C_Bank = {
		FetchPurchasedBankTabData = function(kind) return bank.tabs[kind] end,
		FetchBankLockedReason = function(kind) return bank.locked[kind] end,
		FetchDepositedMoney = function() return bank.money end,
		PurchaseBankTab = Never, AutoDepositItemsIntoBank = Never, DepositMoney = Never, WithdrawMoney = Never,
		CloseBankFrame = function()
			assert(playing > 0 or bank.IsHidden(), "LUIm ends a visit that the window of the game ends")
			bank.closed = bank.closed + 1
			bank.Leave()
		end,
		CanViewBank = function(kind) return kind == CHARACTER or not game.forever or bank.warband == true end,
		ShouldUsePlayerBagsInBank = function() return game.forever == true end,
		HasMaxBankTabs = function() return bank.next == nil end,
		FetchNextPurchasableBankTabData = function() return bank.next end,
	}
	env.C_XMLUtil = {GetTemplateInfo = function(name) return name == "BankPanelPurchaseButtonScriptTemplate" and not bank.noTemplate and {} or nil end}
	env.C_Container.UseContainerItem = Never
	env.C_Container.SortBank = function(kind) assert(bank.IsHidden() and bank.clicked) bank.sorted[#bank.sorted + 1] = kind end
	env.C_Container.PickupContainerItem = function(bag, slot)
		assert(bank.IsHidden() and bank.clicked and bag == PLACES and not ui.combat, "only places for bags, at a click")
		bank.picked[#bank.picked + 1] = slot
	end
	-- The places for bags are a bag of their own. The first one, which is the bank itself, is not in use.
	env.Enum.BagIndex.Characterbanktab, env.Enum.BagIndex.CharacterBankTab_1 = PLACES, 6
	client.bags[PLACES] = {size = 0, family = 0}
	env.Enum.PlayerInteractionType = {Merchant = 5, Banker = 8, MailInfo = 17}
	env.C_Cursor = {GetCursorItem = function() return bank.cursor end}
	env.C_Item.CanBeRefunded = function(place) return place.refundable == true end

	-- A template of the game makes buttons with a click of its own.
	local CreateFrame = env.CreateFrame
	env.CreateFrame = function(kind, name, parent, template)
		local made = CreateFrame(kind, name, parent, template)
		if template == "BankPanelPurchaseButtonScriptTemplate" then
			assert(not bank.buy, "one is enough")
			bank.buy = made
			made.attributes = {}
			function made:SetAttribute(key, value) self.attributes[key] = value end
			made:SetScript("OnClick", function(self) bank.asked = self.attributes.overrideBankType end)
			bank.click = made:GetScript("OnClick")
		end
		return made
	end

	local function Guard(frame)
		for _, name in ipairs({"Show", "Hide", "SetShown", "SetAlpha", "SetPoint", "ClearAllPoints", "SetScript", "HookScript", "EnableMouse"}) do
			local method = frame[name]
			frame[name] = function(...)
				assert(playing > 0, "LUIm calls " .. name .. " of the window of the game")
				return method(...)
			end
		end
	end
	local frame, panel = env.CreateFrame("Frame", "BankFrame", env.UIParent), nil
	panel = env.CreateFrame("Frame", "BankPanel", frame)
	frame:Hide()
	frame.strata, frame.level = "MEDIUM", 7
	-- What its scripts do. Below a hidden frame they do not run.
	frame:SetScript("OnShow", function()
		assert(playing > 0, "the scripts of the window ran for an addon")
		panel:SetBankType(bank.opening or CHARACTER)
		env.OpenAllBags(frame)
	end)
	frame:SetScript("OnHide", function()
		assert(playing > 0, "the scripts of the window ran for an addon")
		env.CloseAllBags(frame)
		env.C_Bank.CloseBankFrame()
	end)
	Guard(frame)
	Guard(panel)
	for _, name in ipairs({"SetParent", "SetFrameStrata", "SetFrameLevel"}) do
		local method = frame[name]
		panel[name] = function() error("LUIm calls " .. name .. " of the panel") end
		frame[name] = function(...)
			assert(game.forever and not frame:IsShown() and not ui.combat, "the window of the game is moved while it is open, or in a fight")
			return method(...)
		end
	end
	function bank.IsHidden() return frame:GetParent() ~= env.UIParent end
	panel.bankType = CHARACTER -- it chooses its first tab as it is made
	function panel:SetBankType(kind)
		assert(playing > 0, "LUIm calls SetBankType")
		self.bankType = kind
	end
	function panel:GetActiveBankType() return self.bankType end
	frame.BankPanel = panel
	function frame:GetActiveBankType() return self.BankPanel:IsShown() and self.BankPanel:GetActiveBankType() or nil end
	bank.frame, bank.panel = frame, panel

	--- What a click on any item reads.
	function bank.Snapshot()
		local fields = {}
		for _, one in ipairs({frame, panel}) do
			for key, value in pairs(one) do
				if type(value) ~= "table" and key ~= "SetBankType" and key ~= "shown" then fields[#fields + 1] = tostring(key) .. "=" .. tostring(value) end
			end
		end
		table.sort(fields)
		return table.concat(fields, ";")
	end

	function bank.Select(kind) Play(function() panel:SetBankType(kind) end) ui.Update(0) end
	function bank.Open(kind)
		bank.opening = kind
		bank.there = true
		-- The client tells everybody; LUIm may hear of it before the window of the game is open.
		ui.Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 8)
		Play(function() frame:Show() end)
		ui.Update(0)
	end
	-- The visit is over, and the client tells everybody.
	function bank.Leave()
		if not bank.there then return end
		bank.there = false
		-- Away from the bank the client knows nothing about it.
		bank.away = {}
		for bag = 6, 25 do bank.away[bag], client.bags[bag] = client.bags[bag], nil end
		ui.Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 8)
		if not bank.deaf and frame:IsShown() then Play(function() frame:Hide() end) end -- as HideUIPanel does
	end
	-- Escape, or another window that needs the room.
	function bank.Close() if frame:IsShown() then Play(function() frame:Hide() end) end end
	function bank.Return()
		for bag, content in pairs(bank.away) do client.bags[bag] = content end
		bank.away = nil
	end
	function bank.Buy(kind, index, size, name)
		local bag = (kind == ACCOUNT and first or 6) + index - 1
		bank.tabs[kind][index] = {ID = bag, bankType = kind, name = name or "", icon = index * 7}
		client.bags[bag] = {size = size, family = 0}
		return client.bags[bag]
	end
	return bank
end

local function Start(options)
	options.files = false
	local game = Load(options)
	game.forever = options.forever
	local client, bank = Bags.Client(game, {combined = true}), nil
	if not options.none then
		bank = Banker(game, client)
		local one, two, account = bank.Buy(CHARACTER, 1, 8, "Gear"), bank.Buy(CHARACTER, 2, 4), bank.Buy(ACCOUNT, 1, 6, "Shared")
		one[1], one[3], one[4] = {id = SWORD}, {id = BREAD, count = 7}, {id = TOOTH}
		two[2], two[3] = {id = HELM}, {id = ORE, count = 20}
		account[1] = {id = RUBY, count = 3}
	end
	client.bags[0][1] = {id = BREAD, count = 3}
	if options.prepare then options.prepare(client, game, bank) end
	game.LoadAddon()
	game.Login()
	game.ui.Update(0)
	game.ui.Update(0)
	local module, bags = game.LUIm:GetModule("Bank"), game.LUIm:GetModule("Bags")
	if bank and not options.alone then
		-- Both windows, as there always are on Retail.
		module.db.profile.window = "game"
		module:Update()
		assert(not bank.IsHidden(), "the window of the game is back")
	end
	return game, client, bank, module, bags
end

local function Shown(module, bags)
	local window, groups = module.window, {}
	for i, section in ipairs(window.sections) do
		local names = {}
		if not window.headers[i].folded then
			for _, item in ipairs(section.items) do
				local button = bags.GetButton(item)
				assert(button and button:IsVisible(), "a button is not shown")
				names[#names + 1] = item.link and item.name .. ((item.count or 1) > 1 and " x" .. item.count or "") or "free " .. (item.free or 1)
			end
		end
		groups[#groups + 1] = section.title .. ": " .. table.concat(names, ", ")
	end
	return table.concat(groups, " | ")
end
local function CountVisible(client, from)
	local count = 0
	for _, button in ipairs(client.buttons) do if button:IsVisible() and button:GetParent():GetID() >= from then count = count + 1 end end
	return count
end
local function Tabs(module)
	local found = {}
	for _, child in ipairs({module.window.frame:GetChildren()}) do if child.title and child.number and child:IsVisible() then found[#found + 1] = child end end
	return found
end

for _, forever in ipairs({true, false}) do
	-- ################################################################################################################
	-- ##### A Visit ##################################################################################################
	-- ################################################################################################################
	do
		local game, client, bank, module, bags = Start({forever = forever})
		local env, ui, first = game.env, game.ui, bank.first
		local function Next() ui.Update(0) end
		local news = 0
		game.LUIm.RegisterCallback(client, "BankChanged", function()
			news = news + 1
			-- As something would that remembers both banks.
			for _, kind in ipairs({CHARACTER, ACCOUNT}) do Check(module:ReadBank(kind) or bank.locked[kind], "both can be read when it is said") end
		end)
		Check(module.enabled and not module:GetObstacle() and not module.window, "the bank is on, and nothing is made before the first visit")
		Check(module:ReadBank(CHARACTER) == nil, "away from the bank nothing is known, which is not the same as nothing in it")
		local reads = client.reads
		ui.Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 5) Next()
		Check(client.reads == reads and not module.window and news == 0, "a vendor is nothing for the bank")

		bank.Open()
		assert(#ui.errors == 0, ui.errors[1])
		local window = module.window
		Check(window.frame:IsVisible() and bags.window.frame:IsVisible() and bank.frame:IsVisible(), "the window opens beside the one of the game, with the bags")
		Check(Shown(module, bags) == "Equipment: Iron Helm, Zweihänder | Consumables: Bread x7 | Crafting: Copper Ore x20 | Junk: Broken Tooth | Free places: free 7",
			"all tabs in groups: " .. Shown(module, bags))
		Check(window.status:GetText() == "7 of 12 free" and window.title:GetText() == "Bank" and window.money:GetText() == "", "the line at the top")
		Check(news == 1, "once per visit it is said that the bank can be read: " .. news)
		Check(bags.GetButton(bags:GetPlace(6, 2)) ~= nil and bags.GetButton(bags:GetPlace(6, 5)) == nil, "buttons are made for what is shown only")

		-- A click is the one of the game, at the right place.
		for _, item in ipairs(module.items) do
			local button = bags.GetButton(item)
			if button and button:IsVisible() then
				ui.Click(button)
				Check(client.used[#client.used] == item.bag .. ":" .. item.slot, "bag and place of a click")
			end
		end

		-- Tabs.
		local tabs = Tabs(module)
		Check(#tabs == 3 and tabs[1].title == "All tabs" and tabs[2].title == "Gear" and tabs[3].title == "Tab 2" and tabs[2].text == "5 of 8 free", "a button for each tab")
		local before = bank.Snapshot()
		ui.Click(tabs[3])
		Check(Shown(module, bags) == "Equipment: Iron Helm | Crafting: Copper Ore x20 | Free places: free 2", "one tab: " .. Shown(module, bags))
		Check(window.status:GetText() == "2 of 4 free" and CountVisible(client, 6) == 3, "only its places")
		Check(bank.Snapshot() == before, "the window of the game has not noticed")
		ui.Click(tabs[1])
		Check(window.status:GetText() == "7 of 12 free", "all of them again")

		Bags.CheckWindow(Check, game, window, module.db.profile)
		module:Refresh(true)

		-- Search.
		window:Search("helm")
		Check(Shown(module, bags) == "Equipment: Iron Helm", "the search leaves only what fits: " .. Shown(module, bags))
		window:Search("nothing like that")
		Check(#window.sections == 0 and window.empty:GetText() == "Nothing found.", "nothing fits")
		window:Search("")
		Check(window.empty:GetText() == "" and CountVisible(client, 6) == 6, "and back")

		-- The game shows the bank of the warband.
		bank.Select(ACCOUNT)
		Check(Shown(module, bags) == "Crafting: Ruby x3 | Free places: free 5" and window.title:GetText() == "Warband bank", "the window follows: " .. Shown(module, bags))
		Check(window.money:GetText() ~= "" and #Tabs(module) == 0, "with its money, and one tab needs no buttons")
		bank.money = game.SECRET
		ui.Fire("ACCOUNT_MONEY")
		bank.money = 0
		ui.Fire("ACCOUNT_MONEY")

		-- What can still be given back cannot be laid down there.
		Check(not window.shield, "no shield without need")
		bank.cursor = {refundable = true, IsValid = function() return true end}
		ui.Fire("CURSOR_CHANGED", false, 1, 0, 0)
		local button = bags.GetButton(bags:GetPlace(first, 1))
		Check(window.shield:IsVisible() and window.shield.mouse and window.shield:GetFrameLevel() > button:GetFrameLevel() + 5, "the items are covered")
		bank.Select(CHARACTER)
		Check(not window.shield:IsVisible(), "in the own bank it can be given back later")
		bank.Select(ACCOUNT)
		Check(window.shield:IsVisible(), "covered again")
		bank.cursor = nil
		ui.Fire("CURSOR_CHANGED", true, 0, 1, 0)
		Check(not window.shield:IsVisible(), "the mouse is empty")
		bank.cursor = {IsValid = function() return true end}
		ui.Fire("CURSOR_CHANGED", false, 1, 0, 0)
		Check(not window.shield:IsVisible(), "anything else can be laid down")
		bank.cursor = nil

		-- Changes.
		bank.Select(CHARACTER)
		news, client.reads = 0, 0
		ui.Fire("BAG_UPDATE", 0) Next()
		local alone = client.reads
		Check(news == 0, "the bags are nothing for the bank")
		client.bags[6][2], client.bags[7][1] = {id = RUBY}, {id = RUBY, count = 2}
		ui.Fire("BAG_UPDATE", 6) ui.Fire("BAG_UPDATE", 7) ui.Fire("BAG_UPDATE", 6) Next()
		Check(news == 1 and Shown(module, bags):find("Crafting: Ruby x2, Ruby, Copper Ore x20 |", 1, true), "many changes are one picture: " .. Shown(module, bags))
		Check(client.reads - alone <= 12, "only what has changed is read, once: " .. client.reads)
		client.bags[6][2].locked = true
		ui.Fire("ITEM_LOCK_CHANGED", 6, 2)
		Check(bags:GetPlace(6, 2).locked, "the item is being moved")
		-- Under the mouse nothing jumps away.
		local hovered = bags.GetButton(bags:GetPlace(6, 2))
		ui.Enter(hovered)
		local left, top, helm = hovered:GetLeft(), hovered:GetTop(), bags.GetButton(bags:GetPlace(7, 2))
		local helmLeft = helm:GetLeft()
		client.bags[6][2], client.bags[6][1] = nil, nil
		ui.Fire("BAG_UPDATE", 6) Next()
		Check(hovered:GetLeft() == left and hovered:GetTop() == top and helm:GetLeft() == helmLeft, "under the mouse everything stays")
		ui.Leave(hovered)
		Check(not hovered:IsVisible(), "it is arranged when the mouse is gone")
		-- Data that comes late.
		client.unloaded[SWORD] = true
		client.bags[6][1] = {id = SWORD}
		ui.Fire("BAG_UPDATE", 6) Next()
		client.unloaded[SWORD] = nil
		ui.Fire("GET_ITEM_INFO_RECEIVED", SWORD, true) Next()
		Check(bags:GetPlace(6, 1).loaded, "late data arrives")
		client.unloaded[HELM] = true
		client.bags[6][7] = {id = HELM}
		-- An item that was seen before is known by its link, so this one has another.
		client.bags[6][7].link = "|cffffffff|Hitem:2::::7|h[2]|h|r"
		window:Search("bread")
		ui.Fire("BAG_UPDATE", 6) Next()
		Check(not bags:GetPlace(6, 7).loaded and Shown(module, bags) == "Consumables: Bread x7", "one that the search leaves out")
		client.unloaded[HELM] = nil
		ui.Fire("GET_ITEM_INFO_RECEIVED", HELM, true) Next()
		Check(bags:GetPlace(6, 7).loaded, "late data of what is not shown arrives too")
		window:Search("")
		client.bags[6][7] = nil
		ui.Fire("BAG_UPDATE", 6) Next()

		-- A new tab.
		bank.Buy(CHARACTER, 3, 6, "New")[1] = {id = RUBY, count = 9}
		ui.Fire("BANK_TABS_CHANGED", CHARACTER) Next()
		Check(#Tabs(module) == 4 and Shown(module, bags):find("Ruby x9", 1, true), "a tab that was bought")
		ui.Click(Tabs(module)[4])
		bank.tabs[CHARACTER][3] = nil
		ui.Fire("BANK_TABS_CHANGED", CHARACTER) Next()
		Check(module.tab == nil and Shown(module, bags):find("Iron Helm", 1, true), "a tab that is gone is not chosen any more")
		-- It got its places later, as with a bag that is put in.
		client.bags[7] = {size = 0, family = 0}
		ui.Fire("BAG_CONTAINER_UPDATE") Next()
		client.bags[7] = {size = 3, family = 0, {id = HELM}}
		ui.Fire("BAG_CONTAINER_UPDATE") Next()
		Check(Shown(module, bags):find("Iron Helm", 1, true) and Tabs(module)[3].text == "2 of 3 free", "a bag was put in")

		-- Walking away, while something is on its way.
		client.bags[6][3].locked = true
		ui.Fire("ITEM_LOCK_CHANGED", 6, 3)
		news = 0
		bank.Close()
		ui.Fire("BAG_UPDATE", 6)
		ui.Fire("ITEM_LOCK_CHANGED", 6, 3)
		Next()
		Check(not window.frame:IsVisible() and not module.kind and not bags.window.frame:IsVisible(), "the window closes with the one of the game")
		Check(news == 0 and module:ReadBank(CHARACTER) == nil, "and nobody is told that the bank is empty")
		reads = client.reads
		ui.Fire("BAG_UPDATE", 6) ui.Fire("BANK_TABS_CHANGED", CHARACTER) Next()
		Check(client.reads == reads and news == 0, "away from it nothing is heard")

		-- The next visit.
		bank.Return()
		bank.Open()
		Check(window.frame:IsVisible() and window.search == "" and news == 1, "it opens again")
		ui.Click(window.tools[1])
		Check(not window.frame:IsVisible() and bank.frame:IsVisible(), "its button closes only this window")
		bank.Select(ACCOUNT)
		ui.Fire("BAG_UPDATE", first) Next()
		Check(not window.frame:IsVisible() and news >= 2, "it stays closed for this visit, but changes are still told")
		bank.Select(CHARACTER)
		bank.Close() Next() bank.Return() bank.Open()
		Check(window.frame:IsVisible(), "and is there at the next one")

		-- Straight from one banker to the next.
		ui.Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 8)
		ui.Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 8) Next()
		Check(window.frame:IsVisible(), "it stays as long as the window of the game does")

		-- A bank that is locked, and one without tabs.
		bank.locked[ACCOUNT] = 1
		bank.Select(ACCOUNT)
		Check(module:ReadBank(ACCOUNT) == nil and window.empty:GetText():find("cannot be used now", 1, true) and CountVisible(client, 6) == 0, "a locked bank")
		bank.locked[ACCOUNT], bank.tabs[ACCOUNT] = nil, {}
		bank.Select(CHARACTER) bank.Select(ACCOUNT)
		Check(window.empty:GetText():find("no tab yet", 1, true) and window.status:GetText() == "", "nothing bought yet")
		bank.Select(CHARACTER)

		-- The order has its own setting.
		ui.Click(window.tools[2])
		Check(module.db.profile.order == "price" and bags.db.profile.order == "usual", "the order by price, only here")
		ui.Click(window.tools[2])
		Check(module.db.profile.order == "usual", "and back")

		-- Off and on during a visit.
		module:SetEnabled(false)
		Check(not window.frame:IsVisible() and not module.kind, "turned off it is gone at once")
		client.reads = 0
		bank.Select(ACCOUNT) bank.Select(CHARACTER)
		Check(client.reads == 0, "and hears of nothing")
		module:SetEnabled(true) Next()
		Check(window.frame:IsVisible(), "turned on it is back")
		bags:SetEnabled(false) Next()
		Check(not window.frame:IsVisible() and module:GetObstacle():find("needs the bags", 1, true), "it needs the bags of LUIm")
		bags:SetEnabled(true) Next()
		Check(window.frame:IsVisible() and not module:GetObstacle(), "they are back")

		-- Another profile.
		local db = game.LUIm.db
		module.db.profile.size = 30
		db:SetProfile("Other")
		Check(bags.GetButton(bags:GetPlace(6, 3)):GetWidth() == 36, "another profile has other settings")
		db.profile.modules.Bank = false
		game.LUIm:UpdateModules()
		db:SetProfile("Default") Next()
		Check(window.frame:IsVisible() and bags.GetButton(bags:GetPlace(6, 3)):GetWidth() == 30, "and back")
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
		Check(bank.moved == 0, "nothing was moved, bought or deposited")
	end

	-- ################################################################################################################
	-- ##### In a Fight ###############################################################################################
	-- ################################################################################################################
	do
		local game, client, bank, module, bags = Start({forever = forever})
		local ui = game.ui
		ui.combat = true
		bank.Open()
		Check(not module.window and #ui.errors == 0, "the first visit in a fight waits: no buttons can be made")
		game.EndCombat() ui.Update(0)
		Check(module.window.frame:IsVisible() and Shown(module, bags):find("Iron Helm", 1, true), "it opens after the fight")
		ui.combat = true
		client.bags[6][6], client.bags[6][7] = {id = RUBY, count = 2}, {id = RUBY, count = 5}
		ui.Fire("BAG_UPDATE", 6) ui.Update(0)
		ui.Fire("BAG_UPDATE", 6) ui.Update(0)
		Check(module.window.status:GetText() == "5 of 12 free" and #ui.errors == 0, "places without a button wait for the end of the fight")
		game.EndCombat() ui.Update(0)
		Check(Shown(module, bags):find("Ruby x5, Ruby x2", 1, true), "then they are there")
		ui.combat = true
		bank.Close() ui.Update(0)
		Check(not module.window.frame:IsVisible(), "it closes in a fight")
		bank.Return() bank.Open()
		Check(module.window.frame:IsVisible(), "and opens, once it has its buttons")
		-- Should the client call it protected after all.
		module.window.frame.IsProtected = function() return true end
		bank.Close() ui.Update(0)
		Check(module.window.frame:IsVisible(), "a protected window waits")
		game.EndCombat() ui.Update(0)
		Check(not module.window.frame:IsVisible() and #ui.errors == 0, "and closes afterwards: " .. tostring(ui.errors[1]))
	end

	-- ################################################################################################################
	-- ##### A Large Bank #############################################################################################
	-- ################################################################################################################
	do
		local game, client, bank, module, bags = Start({forever = forever, prepare = function(_, _, bank)
			for i = 1, 6 do
				local tab = bank.Buy(CHARACTER, i, 98, "Tab " .. i)
				for slot = 1, 98 do tab[slot] = {id = slot % 12 + 1} end
			end
		end})
		local ui = game.ui
		bank.Open()
		local window = module.window
		local settings = module.db.profile
		Check(window.columns == settings.columns and window.scroll:GetRange() > 0, "too much is scrolled, the rows stay as long as they are")
		Check(window.view:GetHeight() <= settings.height + 6.01 and window.frame:GetHeight() < game.env.UIParent:GetHeight(), "the height of the settings")
		Check(CountVisible(client, 6) == 588, "all of it is there")
		local least, most, right = math.huge, 0, 0
		for _, button in ipairs(client.buttons) do
			if button:IsVisible() and button:GetParent():GetID() >= 6 then
				least, most, right = math.min(least, button:GetLeft()), math.max(most, button:GetRight()), window.scroll.bar:GetLeft()
			end
		end
		Check(least >= window.view:GetLeft() + 3 and most <= right, "nothing lies below the bar: " .. most .. " " .. right)
		for _, tab in ipairs(Tabs(module)) do
			Check(tab:GetBottom() >= window.view:GetTop() and tab:GetTop() <= window.title:GetBottom() + 2, "the tabs are between the title and the items")
			Check(tab:GetRight() <= window.frame:GetRight(), "and inside of the window")
		end
		window.scroll:ScrollTo(200)
		client.bags[6][1] = nil
		ui.Fire("BAG_UPDATE", 6) ui.Update(0)
		Check(window.scroll:GetOffset() == 200, "a change does not scroll")
		ui.Click(Tabs(module)[3])
		Check(window.scroll:GetOffset() == 0 and window.status:GetText() == "0 of 98 free", "another tab begins at its top")
		settings.columns, settings.size = 6, 24
		module:Update()
		for _, tab in ipairs(Tabs(module)) do
			Check(tab:GetRight() <= window.frame:GetRight() and tab:GetBottom() >= window.view:GetTop(), "in a small window the tabs take two lines")
		end
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
		Check(bags.window.scroll == nil, "the bags do not scroll")
	end

	-- ################################################################################################################
	-- ##### Without It ###############################################################################################
	-- ################################################################################################################
	do
		local game, _, _, module = Start({forever = forever, none = true})
		Check(module:GetObstacle():find("another bank", 1, true) and not module.window, "a client without this bank")
		game.ui.Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 8) game.ui.Update(0)
		module:SetEnabled(false) module:SetEnabled(true)
		Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
	end
	do
		local game, client, bank, module = Start({forever = forever, prepare = function(client) client.addons.BetterBags = true end})
		local set = rawget(bank.panel, "SetBankType")
		local before = bank.Snapshot()
		client.reads = 0
		bank.Open()
		bank.Select(ACCOUNT) bank.Select(CHARACTER)
		Check(not module.window and client.reads == 0 and #client.buttons == 0, "with another addon for bags nothing of this is there")
		Check(rawget(bank.panel, "SetBankType") == set, "not even the hook")
		bank.Close() game.ui.Update(0)
		before = before:gsub("bankType=%d", "")
		Check(bank.Snapshot():gsub("bankType=%d;?", ""):gsub(";", "") == before:gsub(";", ""), "and nothing was written")
		Check(module:GetObstacle():find("BetterBags", 1, true) and #game.ui.errors == 0, "the settings say why")
		local rows = game.LUIm:GetModule("Bags").CreateObstacleSection(module).rows
		Check(not rows[2].hidden() and rows[2].buttons[1].confirm():find("BetterBags", 1, true), "with the button to change it")
	end

	-- ################################################################################################################
	-- ##### Favorites ################################################################################################
	-- ################################################################################################################
	do
		local game, client, bank, module, bags = Start({forever = forever})
		local ui = game.ui
		bank.Open()
		local window = module.window
		ui.Click(window.tools[3])
		local item
		for button in pairs(window.shown) do
			local other = bags.GetItemOf(button)
			if other.link then item = other end
		end
		local used, mark = #client.used, nil
		for _, child in ipairs({window.content:GetChildren()}) do
			if child:IsVisible() and child.star and child.id == item.id then mark = child end
		end
		ui.Click(mark)
		Check(bags.IsFavorite(item.id) and #client.used == used, "marked in the bank too, without using the item")
		module.db.profile.groups.favorite = true
		module:Update()
		Check(Shown(module, bags):find("^Favorites: " .. item.name), "a group of their own: " .. Shown(module, bags))
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	end

	-- ################################################################################################################
	-- ##### Settings #################################################################################################
	-- ################################################################################################################
	do
		local game, _, bank, module, bags = Start({forever = forever})
		Check(module.db.profile.columns == 12, "twelve in a row")
		bank.Open()
		local function Look(id)
			for _, item in ipairs(module.items) do if item.id == id then return Bags.GetLook(bags.GetButton(item)) end end
		end
		Check(Look(SWORD).number == "" and Look(SWORD).edge and not Look(TOOTH).gray, "items look as in the bags")
		for _, row in ipairs(bags.CreateItemSection(module).rows) do row.set(row.kind == "toggle" or "none") end
		Check(Look(SWORD).number == "50" and not Look(SWORD).edge and Look(TOOTH).gray, "and have settings of their own")
		Check(not bags.db.profile.itemLevel and bags.db.profile.edges == "uncommon", "which the bags do not share")
		bank.Close()
		for _, open in ipairs({false, true}) do
			if open then bank.Open() end
			local lists = {module:CreateSections()}
			for _, group in ipairs(module:CreatePages()) do
				for _, page in ipairs(group.pages) do lists[#lists + 1] = page.sections() end
			end
			for _, sections in ipairs(lists) do
				for _, section in ipairs(sections) do
					for _, row in ipairs(section.rows) do
						if row.kind == "slider" then
							row.set(row.min) row.set(row.max)
							Check(row.get() == row.max, row.name)
						elseif row.kind == "toggle" then
							local value = row.get()
							row.set(not value)
							Check(row.get() == not value, row.name)
							row.set(value)
						elseif row.kind == "dropdown" then
							for _, item in ipairs(type(row.items) == "function" and row.items() or row.items) do
								Check(item.value ~= "new" and item.value ~= "keys", "groups a bank never has are not offered")
								row.set(item.value)
								Check(row.get() == item.value, row.name)
							end
						elseif row.kind == "buttons" then
							row.buttons[1].onClick()
						end
						if section.title == "Position" and row == section.rows[#section.rows] then section.action.onClick() end
					end
				end
			end
			local order, seen, count = bags.GetGroupOrder(module.db.profile), {}, 0
			for _, id in ipairs(order) do if not seen[id] then seen[id], count = true, count + 1 end end
			Check(#order == 10 and count == 10, "each group is there once")
		end
		Check(module.db.profile.x == module:GetDefaultPlace().x and module.db.profile.x > 600, "the position is back, beside the window of the game")
		Check(bags.db.profile.size == 36 and bags.db.profile.columns == 8 and bags.db.profile.x == bags.info.defaults.profile.x, "the bags keep their own settings")
		Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
	end
	-- ################################################################################################################
	-- ##### The Bank in the Window of the Bags #######################################################################
	-- ################################################################################################################
	do
		local game, client, bank, module, bags = Start({forever = forever, prepare = function(_, started)
			local env = started.env
			env.GetInventoryItemLink, env.GetInventoryItemID = function() end, function() end
			env.GetServerTime, env.date = os.time, os.date
		end})
		local env, ui = game.env, game.ui
		local own = game.LUIm:GetModule("Storage"):GetOwn()
		bank.Open()
		for _ = 1, 10 do ui.Update(1) end
		Check(bags:IsOwn() and module.open, "at the banker both windows are open, the bags with the own ones")
		local before = bank.Snapshot()
		bags.window.input:SetValue("ore", true) bags.window:Search("ore")
		bags.window.places.onSelect("bank")
		Check(bags:IsOwn() and bags.window.places.selected == "bags", "the tab leads to the real bank, and the bags stay")
		Check(module.window.search == "ore" and module.window.input:GetText() == "ore", "which is searched too")
		ui.Click(module.window.tools[1])
		ui.Update(0)
		Check(not module.open and bank.frame:IsShown(), "closed during the visit")
		bags:ShowPlace(own, "bank", ORE)
		Check(module.open and module.window.frame:IsVisible() and bags:IsOwn(), "it comes back")
		module.tab = 6
		game.LUIm:GetModule("Storage"):OpenRecord("Twink - Realm")
		game.LUIm:GetModule("Storage"):Tell()
		bags:ShowPlace("Twink - Realm", "bank")
		Check(not bags:IsOwn(), "the bank of somebody else is a remembered one, also at the banker")
		bags.window.choice.options.onChange(own)
		Check(bags:IsOwn() and bags.window.choice:GetValue() == own and module.open and not module.tab, "back at the own character it is the real bank, all of it, and the own bags")
		if module:HasWarbandBank() then
			bags:ShowPlace("account", "bank")
			Check(bags.owner == "account" and not bags:IsOwn(), "the window of the game shows the other bank: this one is a remembered one")
			bags:ShowOwn()
			bank.Select(ACCOUNT)
			bags:ShowPlace("account", "bank")
			Check(bags:IsOwn() and module.open, "and now it is the real one")
			bank.Select(CHARACTER)
		end
		Check(bank.Snapshot() == before and bank.moved == 0, "nothing the clicks of the game read has changed")
		bank.Close()
		ui.Update(0)
		bags:Find()
		bags.window.places.onSelect("bank")
		Check(not bags:IsOwn() and bags.place == "bank" and not module.open, "away from the banker it is what is remembered")
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	end
end

-- ####################################################################################################################
-- ##### Only One Window ##############################################################################################
-- ####################################################################################################################

do
	local game, _, bank, module = Start({alone = true})
	Check(not bank.IsHidden() and not module.taken and not module:HasChoice(), "on Retail the window of the game stays where it is")
	bank.Open()
	Check(bank.frame:IsVisible() and module.window.frame:IsVisible() and not module:CanTidy() and not bank.buy, "with everything that belongs to it")
	local hidden = module:CreateSections()[3].rows[1].hidden
	Check(hidden(), "and there is nothing to choose")
	Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
end

local function StartAlone(options)
	options.forever, options.alone = true, true
	local game, client, bank, module, bags = Start(options)
	local ui = game.ui
	-- What the player does. Only then may something move.
	local function Do(func, ...)
		bank.clicked = true
		func(...)
		bank.clicked = false
	end
	return game, client, bank, module, bags, ui, Do
end

do
	local game, client, bank, module, bags, ui, Do = StartAlone({})
	local env = game.env
	local function Next() ui.Update(0) end
	Check(module.taken and bank.IsHidden() and not module.window, "the window of the game is hidden, and nothing is made before the first visit")
	Check(module.db.profile.x == 16, "LUIm's window stands in its place")
	local before = bank.Snapshot()
	local set = rawget(bank.panel, "SetBankType")
	bank.Open()
	local window = module.window
	Check(window.frame:IsVisible() and bank.frame:IsShown() and not bank.frame:IsVisible() and bags.window.frame:IsVisible(), "one window, and the bags")
	Check(module.kind == CHARACTER and Shown(module, bags):find("Iron Helm", 1, true) and window.title:GetText() == "Bank", "the own bank is in it: " .. Shown(module, bags))
	Check(bank.frame:GetActiveBankType() == CHARACTER, "a right click in the bags puts things into it")
	Check(bank.Snapshot() == before and rawget(bank.panel, "SetBankType") == set, "nothing that a click reads was written")
	for _, item in ipairs(module.items) do
		local button = bags.GetButton(item)
		if button and button:IsVisible() then
			ui.Click(button)
			Check(client.used[#client.used] == item.bag .. ":" .. item.slot, "a click on an item is the one of the game")
		end
	end
	Bags.CheckWindow(Check, game, window, module.db.profile)

	-- Every way to leave ends the visit once.
	bank.Close() Next() Next()
	Check(bank.closed == 1 and not window.frame:IsVisible() and not bags.window.frame:IsVisible() and not module.kind, "Escape: " .. bank.closed)
	bank.Return() bank.Open()
	Check(window.frame:IsVisible(), "the next visit")
	ui.Click(window.tools[1]) Next() Next()
	Check(bank.closed == 2 and not window.frame:IsVisible() and not bags.window.frame:IsVisible() and not bank.frame:IsShown() and not module.left, "its button: " .. bank.closed)
	bank.Return() bank.Open()
	bank.Leave() Next() Next()
	Check(bank.closed == 3 and not window.frame:IsVisible() and not bank.frame:IsShown(), "walking away: " .. bank.closed)
	-- Bags that were open before stay open.
	bank.Return()
	env.ToggleAllBags() Next()
	Check(bags.open, "the bags are open")
	bank.Open()
	ui.Click(window.tools[1]) Next()
	Check(bags.open and bank.closed == 4, "and stay open after the visit")
	env.ToggleAllBags() Next()
	-- Should the game not close its window for any reason, the next visit is one all the same.
	bank.Return() bank.Open()
	bank.deaf = true
	ui.Click(window.tools[1]) Next()
	Check(not window.frame:IsVisible() and bank.frame:IsShown() and bank.closed == 5, "the game has not closed its window")
	bank.Return() bank.Open()
	Check(window.frame:IsVisible(), "the next visit is there")
	ui.Click(window.tools[1]) Next()
	ui.Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 5) Next()
	Check(not window.frame:IsVisible(), "a vendor is not one")
	bank.Return() bank.Open()
	bank.deaf = nil

	-- Straight from here to a mailbox: the game opens the bags for that while the bank still closes.
	bank.Close()
	env.OpenAllBags(env.UIParent)
	Next() Next()
	Check(not window.frame:IsVisible() and bags.open, "the bags stay for the mailbox")
	env.CloseAllBags(env.UIParent) Next()
	Check(not bags.open, "and close with it")
	-- And to a vendor of LUIm, or from one.
	bank.Return() bank.Open()
	local vendor = {}
	bank.Close()
	bags:OpenFor(vendor) Next()
	Check(not module.open and bags.open, "a vendor keeps them too")
	bank.Return() bank.Open()
	bags:CloseFor(vendor)
	Check(module.open and bags.open, "and leaves them to the bank")
	bank.Close() Next()
	Check(not bags.open, "the last one closes them")
	bank.Return() bank.Open()

	-- What the bags look for is here.
	module.tab = 6
	Check(module:ComeForward(CHARACTER, "ore") and window.search == "ore" and not module.tab, "a search leads into this window")
	Check(not module:ComeForward(ACCOUNT, "ore"), "but not for a bank that is not there")
	window.input:SetValue("", true) window:Search("")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))

	-- The places for bags.
	client.bags[PLACES] = {size = 0, family = 0, [2] = {id = HELM}}
	bank.Buy(CHARACTER, 3, 0)
	ui.Fire("BANK_TABS_CHANGED", CHARACTER) Next()
	local tabs = Tabs(module)
	Check(#tabs == 4 and tabs[2].title == "Gear" and not tabs[2].slot, "the bank itself is no place for a bag")
	Check(tabs[3].title == "Iron Helm" and tabs[3].slot == 2 and tabs[3].icon.texture == 200 and tabs[3].text:find("2 of 4 free", 1, true), "the bag in a place, with its room: " .. tabs[3].text)
	Check(tabs[4].title == "Place for a bag" and tabs[4].slot == 3 and not tabs[4].icon.texture, "a place without one")
	Check(tabs[4].edge:IsVisible() and not tabs[2].edge:IsVisible(), "which can be seen")
	ui.Click(tabs[3])
	Check(module.tab == 7 and #bank.picked == 0, "a click shows what is in a bag")
	client.hand = "a bag"
	Do(ui.Click, tabs[4])
	Check(bank.picked[1] == 3 and module.tab == 7, "with a bag at the mouse it puts that in")
	ui.Click(tabs[2])
	Check(#bank.picked == 1 and module.tab == 6, "but not into the bank itself")
	Do(ui.Run, tabs[3], "OnReceiveDrag")
	client.hand = nil
	Do(ui.Run, tabs[3], "OnDragStart")
	Check(#bank.picked == 3 and bank.picked[3] == 2, "laid on it and dragged out")
	Do(ui.Run, tabs[2], "OnDragStart")
	Check(#bank.picked == 3, "the bank itself stays")
	client.bags[PLACES][2].locked = true
	ui.Fire("ITEM_LOCK_CHANGED", PLACES, 2)
	Check(tabs[3].icon.gray and not tabs[4].icon.gray, "a bag that is being moved is gray")
	client.bags[PLACES][2] = nil
	client.reads = 0
	ui.Fire("PLAYERBANKSLOTS_CHANGED", 2) Next()
	Check(tabs[3].title == "Place for a bag" and client.reads < 4, "it is gone, and nothing else was read: " .. client.reads)
	ui.combat = true
	ui.Run(tabs[3], "OnDragStart")
	Check(#bank.picked == 3 and game.printed[#game.printed]:find("Not in a fight", 1, true), "not in a fight")
	game.EndCombat()
	ui.Click(tabs[1])

	-- Buying.
	local buy = bank.buy
	Check(buy:IsVisible() and buy:GetLeft() > Tabs(module)[4]:GetRight() and buy:GetTop() == Tabs(module)[4]:GetTop(), "a plus behind the places")
	Check(buy:GetScript("OnClick") == bank.click, "its click is the one of the game")
	ui.Click(buy)
	Check(bank.asked == CHARACTER, "which asks for this bank")
	for key in pairs(buy) do Check(key ~= "info" and key ~= "icon" and key ~= "edge", "nothing of LUIm is in its fields") end
	ui.Enter(buy) ui.Leave(buy)
	bank.next = nil
	ui.Fire("BANK_TABS_CHANGED", CHARACTER) Next()
	Check(not buy:IsVisible() and #Tabs(module) == 4, "nothing more to buy")
	-- A new character has nothing, not even the first place, which is free.
	bank.next, bank.tabs[CHARACTER] = {tabCost = 0, canAfford = true}, {}
	ui.Fire("BANK_TABS_CHANGED", CHARACTER) Next()
	Check(buy:IsVisible() and #Tabs(module) == 0 and window.empty:GetText():find("first one is free", 1, true), "the first place: " .. window.empty:GetText())
	Check(buy:GetBottom() >= window.view:GetTop(), "above the items")
	Do(function() module:Tidy() end)
	Check(#bank.sorted == 0, "nothing to tidy")
	bank.noTemplate = true
	ui.Fire("BANK_TABS_CHANGED", CHARACTER) Next()
	Check(not buy:IsVisible(), "no button without the one of the game")
	bank.noTemplate = nil
	env.BANK_LOCKED_REASON_BANK_DISABLED = "The bank is closed today."
	bank.locked[CHARACTER] = 2
	ui.Fire("BANK_TABS_CHANGED", CHARACTER) Next()
	Check(window.empty:GetText() == "The bank is closed today.", "the words of the game for a locked bank")
	bank.locked[CHARACTER] = 9
	ui.Fire("BANK_TABS_CHANGED", CHARACTER) Next()
	Check(window.empty:GetText() == "This bank cannot be used now.", "or others")
	bank.locked[CHARACTER] = nil
	bank.next = {tabCost = 5, canAfford = false}
	bank.Buy(CHARACTER, 1, 8)
	ui.Fire("BANK_TABS_CHANGED", CHARACTER) Next()
	Check(#Tabs(module) == 2 and Tabs(module)[2].title == "Bank" and buy:IsVisible(), "a single place, and the next one")

	-- Tidying.
	local tidy = window.tools[4]
	Check(tidy:IsVisible(), "a button to tidy")
	Do(ui.Click, tidy)
	Check(#bank.sorted == 1 and bank.sorted[1] == CHARACTER, "the player wants no question")
	env.GetCVarBool = function(name) return name == "bankConfirmTabCleanUp" end
	Do(ui.Click, tidy)
	Check(#bank.sorted == 1, "or one")
	local dialog = game.LUIm.UI.Dialog
	Do(ui.Click, dialog.buttons[2].frame)
	Check(#bank.sorted == 2, "then after a yes")
	Do(ui.Click, tidy)
	bank.Close() Next()
	Check(#bank.sorted == 2 and not dialog.frame:IsVisible(), "the question ends with the visit")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	Check(bank.moved == 0 and bank.Snapshot() == before, "nothing else was moved, and still nothing was written")
end

-- The setting, the module, the bags, and what the client says at the bank.
do
	local game, client, bank, module, bags, ui = StartAlone({})
	local function Next() ui.Update(0) end
	local choice = module:CreateSections()[3]
	Check(not choice.rows[1].hidden() and module:CreateSections()[2].hidden(), "it can be chosen")
	bank.Open()
	local window = module.window
	choice.rows[1].set("game")
	Check(module.taken and bank.IsHidden() and window.frame:IsVisible() and bank.closed == 0, "during a visit nothing changes")
	Check(module.db.profile.x == 16, "and the window stays where it is")
	bank.Close() Next()
	Check(module.db.profile.x == 640, "from now on it stands beside the other one")
	Check(not module.taken and not bank.IsHidden() and bank.frame:GetFrameLevel() == 7 and bank.frame:GetFrameStrata() == "MEDIUM", "it is back in its place")
	bank.Return() bank.Open()
	Check(bank.frame:IsVisible() and window.frame:IsVisible() and not window.tools[4]:IsVisible() and not (bank.buy and bank.buy:IsVisible()), "both, each with what belongs to it")
	choice.rows[1].set("luim")
	Check(not bank.IsHidden() and bank.frame:IsVisible() and module.db.profile.x == 640, "and again not during a visit")
	bank.Close() Next()
	Check(bank.IsHidden() and bank.closed == 2 and module.db.profile.x == 16, "hidden again")
	module.db.profile.x = 3
	bags.CreatePositionSection(module).action.onClick()
	Check(module.db.profile.x == 16, "the position is back")
	game.LUIm.db:SetProfile("Other")
	Check(module.db.profile.x == 16, "in another profile it stands there too")
	game.LUIm.db:SetProfile("Default")
	module.db.profile.x = 77
	choice.rows[1].set("game") choice.rows[1].set("luim")
	Check(module.db.profile.x == 77, "where the player has put it, it stays")

	-- Off during a visit: without LUIm's window there would be none.
	bank.Return() bank.Open()
	module:SetEnabled(false) Next()
	Check(bank.closed == 3 and not window.frame:IsVisible() and not bank.IsHidden() and not bank.frame:IsShown(), "turned off the visit is over, and the window of the game is back")
	bank.Return() bank.Open()
	Check(bank.frame:IsVisible() and not window.frame:IsVisible(), "at the next one")
	module:SetEnabled(true) Next()
	Check(window.frame:IsVisible() and bank.frame:IsVisible() and not module.taken, "on again it waits")
	bank.Close() Next()
	Check(module.taken, "for the end of the visit")
	bank.Return() bank.Open()
	bags:SetEnabled(false) Next() Next()
	Check(not module.taken and not bank.IsHidden() and not window.frame:IsVisible(), "without the bags of LUIm there is the window of the game")
	bags:SetEnabled(true) Next()
	Check(module.taken, "and with them it is hidden")

	-- Off in a fight: the window of the game cannot be given back, and there is none for this visit.
	bank.Return()
	local closed = bank.closed
	ui.combat = true
	module:SetEnabled(false)
	bank.Open()
	Check(module.taken and not window.frame:IsVisible(), "no window")
	bank.Close() Next()
	Check(bank.closed == closed + 1, "but the visit is ended")
	bank.Return() bank.Open()
	game.EndCombat() Next()
	Check(bank.closed == closed + 2 and not module.taken and not bank.IsHidden() and not bank.frame:IsShown(), "after the fight the window of the game is back for the next one")
	module:SetEnabled(true) Next()
	Check(module.taken, "on again")

	-- In a fight.
	bank.Return()
	ui.combat = true
	module.db.profile.window = "game"
	module:Update()
	Check(module.taken and bank.IsHidden(), "in a fight it is not moved")
	bank.Open()
	Check(window.frame:IsVisible(), "a visit in a fight")
	game.EndCombat()
	Check(module.taken, "during a visit the end of the fight changes nothing")
	bank.Close() Next()
	Check(not module.taken, "after it")
	module.db.profile.window = "luim"
	module:Update()
	Check(module.taken and #ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))

	-- The client has a bank of the warband after all.
	bank.Return()
	bank.warband = true
	bank.Open()
	Check(window.frame:IsVisible() and bank.IsHidden(), "this visit goes on")
	bank.Close() Next()
	bank.warband = nil -- away from the bank it does not say so
	Check(not module.taken and not bank.IsHidden() and choice.rows[1].hidden(), "from the next one on there are both")
	Check(#ui.errors == 0 and bank.moved == 0, "no errors: " .. tostring(ui.errors[1]))
end

-- The first visit in a fight: here LUIm's window is the only one.
do
	local game, _, bank, module, bags, ui = StartAlone({})
	ui.combat = true
	bank.Open()
	Check(module.window.frame:IsVisible() and #ui.errors == 0, "it opens, without the items")
	game.EndCombat() ui.Update(0)
	Check(Shown(module, bags):find("Iron Helm", 1, true), "they come after the fight")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end
-- Another addon for bags.
do
	local _, _, bank, module = StartAlone({prepare = function(client) client.addons.BetterBags = true end})
	Check(not module.taken and not bank.IsHidden(), "with another addon for bags the window of the game is left alone")
	bank.Open()
	Check(bank.frame:IsVisible() and bank.closed == 0, "and is there")
end

-- ####################################################################################################################
-- ##### Values Nobody Planned For ####################################################################################
-- ####################################################################################################################
for _, forever in ipairs({true, false}) do
	local game, _, bank, module = Start({forever = forever, width = 1024, height = 768, prepare = function(client, _, bank)
		client.money = 1234567890
		for tab = 3, 6 do
			local content = bank.Buy(CHARACTER, tab, 30)
			for slot = 1, 28 do content[slot] = {id = slot % 3 == 0 and SWORD or slot % 2 == 0 and ORE or RUBY, count = slot % 3 ~= 0 and 999 or 1} end
		end
	end})
	bank.Open()
	game.ui.Update(0)
	local window, ui = module.window, game.ui
	local function CheckAll(why)
		-- What is scrolled out of sight is below the window, so only left and right count for the buttons.
		Bags.CheckLayout(Check, game, window, why)
		local top, tabs = window.view:GetTop(), Tabs(module)
		Check(#tabs > 2, why .. ": there are tabs")
		for _, tab in ipairs(tabs) do
			Check(tab:GetBottom() >= top - 0.01 and tab:GetRight() <= window.frame:GetRight(), why .. ": the tabs are above the items, in the window")
		end
	end
	CheckAll("by default")
	Check(window.scale == 1 and window.title:IsShown() and window.status:IsShown(), "as large as ever, with title and number")
	local sections = module:CreateSections()
	for _, group in ipairs(module:CreatePages()) do
		for _, page in ipairs(group.pages) do for _, section in ipairs(page.sections()) do sections[#sections + 1] = section end end
	end
	dofile("tests/fixtures/sweep.lua")(ui, Check, sections, function() return {window = window.frame} end, CheckAll)
	-- The narrowest window says in several lines that nothing is found.
	local settings = module.db.profile
	settings.columns, settings.size, settings.space, settings.fontSize = 6, 24, 2, 20
	module:Update()
	CheckAll("the narrowest")
	Check(window.title:IsShown() and not window.status:IsShown(), "the title stays where only the number has no room")
	window:Search("there is no such thing")
	Check(window.empty:GetText() ~= "" and window.empty:GetStringHeight() <= window.view:GetHeight(), "why there is nothing has room")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

print("Bank checks passed: " .. passed)
