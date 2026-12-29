-- Run from the repository root with Lua 5.1: the bags.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Load = dofile("tests/fixtures/addon.lua")

local Fixture = dofile("tests/fixtures/bags.lua")
local ITEMS, Link, GetId, Client = Fixture.ITEMS, Fixture.Link, Fixture.GetId, Fixture.Client

local function Start(options)
	options = options or {}
	options.files = false
	local game = Load(options)
	local client = Client(game, options)
	if options.prepare then options.prepare(client, game) end
	game.LoadAddon()
	game.Login()
	game.ui.Update(0)
	game.ui.Update(0)
	return game, client, game.LUIm:GetModule("Bags")
end

-- What the window shows: "New: Bread x2, Water | Junk: Broken Tooth". Folded groups have nothing behind them.
local function Shown(bags)
	local window, groups = bags.window, {}
	for i, section in ipairs(window.sections) do
		local names = {}
		if not window.headers[i].folded then
			for _, item in ipairs(section.items) do
				local button = bags.GetButton(item)
				assert(button:IsVisible(), "a button is not shown")
				names[#names + 1] = item.link and item.name .. ((item.count or 1) > 1 and " x" .. item.count or "") or "free " .. (item.free or 1)
			end
		end
		groups[#groups + 1] = section.title .. ": " .. table.concat(names, ", ")
	end
	return table.concat(groups, " | ")
end
local function CountVisible(client)
	local count = 0
	for _, button in ipairs(client.buttons) do if button:IsVisible() then count = count + 1 end end
	return count
end
-- No two buttons lie on each other, and all of them are in the window.
local function CheckGeometry(client, bags)
	local window, seen = bags.window, {}
	local function At(region) return region:GetLeft(), region:GetBottom(), region:GetRight(), region:GetTop() end
	local left, bottom, right, top = At(window.frame)
	for _, button in ipairs(client.buttons) do
		if button:IsVisible() then
			local a, b, c, d = At(button)
			Check(a >= left and b >= bottom and c <= right and d <= top, "a button is outside of the window")
			for _, other in ipairs(seen) do
				Check(c <= other[1] + 0.01 or a >= other[3] - 0.01 or d <= other[2] + 0.01 or b >= other[4] - 0.01, "two buttons lie on each other")
			end
			seen[#seen + 1] = {a, b, c, d}
		end
	end
	for _, header in ipairs(window.headers) do
		if header:IsVisible() then
			local a, b, c, d = At(header)
			for _, other in ipairs(seen) do
				Check(c <= other[1] + 0.01 or a >= other[3] - 0.01 or d <= other[2] + 0.01 or b >= other[4] - 0.01, "a title lies on a button")
			end
		end
	end
end

for _, forever in ipairs({true, false}) do
	-- ################################################################################################################
	-- ##### Opening and Closing ######################################################################################
	-- ################################################################################################################
	for _, combined in ipairs({true, false}) do
		local game, client, bags = Start({forever = forever, combined = combined, prepare = function(client)
			client.bags[1].size = 4
			client.bags[0][1] = {id = 4, count = 3}
		end})
		local env, ui = game.env, game.ui
		local window = bags.window
		local function Next() ui.Update(0) end
		local function Hidden()
			for _, frame in ipairs(client.frames) do if frame:IsVisible() then return false end end
			return true
		end
		Check(bags.taken and not window.frame:IsVisible(), "the bags of the game are taken and closed")
		Check(client.reads == 0, "nothing is read before the bags are opened")
		Check(#client.buttons == (forever and 14 or 12), "every place has its button before the first fight: " .. #client.buttons)
		env.ToggleAllBags() Next()
		assert(#ui.errors == 0, ui.errors[1])
		Check(window.frame:IsVisible() and Hidden(), "the key opens the window, and the bags of the game are not seen")
		env.ToggleAllBags() Next()
		Check(not window.frame:IsVisible(), "and closes it")
		for _, name in ipairs({"ToggleBackpack", "ToggleAllBags"}) do
			for _, other in ipairs({"ToggleBackpack", "ToggleAllBags"}) do
				env[name]() Next()
				Check(window.frame:IsVisible(), name .. " opens")
				env[other]() Next()
				Check(not window.frame:IsVisible(), other .. " closes what " .. name .. " has opened")
			end
		end
		env.ToggleBag(1) Next()
		Check(window.frame:IsVisible(), "the key of a single bag opens it too")
		env.ToggleBag(0) Next()
		Check(not window.frame:IsVisible(), "and that of another one closes it")
		env.ToggleAllBags() Next()
		Check(window.frame:IsVisible(), "no bag of the game has stayed open")
		-- Escape: the game closes all bags without saying who asks.
		env.CloseAllBags() Next()
		Check(not window.frame:IsVisible(), "Escape closes")

		local vendor, mail = {}, {}
		env.OpenAllBags(vendor) Next()
		Check(window.frame:IsVisible(), "a vendor opens the bags")
		env.CloseAllBags(mail) Next()
		Check(window.frame:IsVisible(), "something else does not close them")
		env.CloseAllBags(vendor) Next()
		Check(not window.frame:IsVisible(), "they close with the vendor")
		env.ToggleAllBags() Next()
		env.OpenAllBags(vendor) Next()
		env.CloseAllBags(vendor) Next()
		Check(window.frame:IsVisible(), "what the player has opened stays open after the vendor")
		ui.Click(window.tools[1])
		Check(not window.frame:IsVisible(), "the button of the window closes it")
		env.ToggleAllBags() Next()
		Check(window.frame:IsVisible(), "and the key opens it again at once")

		-- In a fight.
		env.CloseAllBags() Next()
		ui.combat = true
		env.ToggleAllBags() Next()
		Check(window.frame:IsVisible(), "the bags open in a fight")
		client.bags[2].size = 4
		client.bags[2][1] = {id = 6}
		ui.Fire("BAG_CONTAINER_UPDATE") Next()
		local made = #client.buttons
		game.EndCombat() Next()
		Check(#client.buttons == made + 4, "the buttons of a new bag are made after the fight")
		Check(Shown(bags):find("Copper Ore"), "and what is in it is shown then")
		CheckGeometry(client, bags)
		-- Should the client call it protected after all.
		env.CloseAllBags() Next()
		ui.combat, window.frame.protected = true, true
		env.ToggleAllBags() Next()
		Check(not window.frame:IsVisible(), "a protected window stays closed in the fight")
		game.EndCombat()
		Check(window.frame:IsVisible(), "and opens after it")
		window.frame.protected = nil

		-- Off and on.
		local LUIm = game.LUIm
		bags:SetEnabled(false)
		Check(not window.frame:IsVisible() and not bags.taken, "turned off, the window is closed")
		for _, frame in ipairs(client.frames) do
			Check(frame:GetParent() == env.UIParent and frame.strata == "MEDIUM" and frame.level == 3, "the frames of the game are back")
		end
		env.ToggleAllBags() Next()
		Check(not Hidden() and not window.frame:IsVisible(), "the bags of the game are used again")
		made = #client.buttons
		bags:SetEnabled(true) Next() Next()
		Check(Hidden() and window.frame:IsVisible(), "turned on while they are open, the window takes their place")
		Check(#client.buttons == made, "the buttons are used again")
		ui.combat = true
		bags:SetEnabled(false)
		Check(bags.taken, "in a fight nothing is given back")
		env.ToggleAllBags() Next()
		env.ToggleAllBags() Next()
		Check(window.frame:IsVisible() and Hidden(), "and the window still opens and closes")
		client.bags[0][2] = {id = 11}
		ui.Fire("BAG_UPDATE", 0) Next()
		Check(Shown(bags):find("Ruby"), "and shows what is in the bags")
		game.EndCombat()
		Check(not bags.taken, "but after it")
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
		Check(LUIm.IsForever == forever, "the client")
	end

	-- ################################################################################################################
	-- ##### Equipped Bags ############################################################################################
	-- ################################################################################################################
	do
		local game, client, bags = Start({forever = forever, combined = true, prepare = function(client)
			client.bags[1] = {size = 4, family = 0, [1] = {id = 6}}
			client.equipped[1] = {name = "Small Pouch", icon = 77}
		end})
		local env, ui, window = game.env, game.ui, bags.window
		local function Next() ui.Update(0) end
		local function Line()
			local list = {}
			for _, child in ipairs({window.frame:GetChildren()}) do
				if child.bag and child:IsVisible() then list[#list + 1] = child end
			end
			return list
		end
		env.ToggleAllBags() Next()
		local tool, height = window.tools[5], window.frame:GetHeight()
		Check(tool:IsVisible() and #Line() == 0, "the bags that are worn are hidden at first, and there is a button for them")
		ui.Click(tool)
		local line = Line()
		Check(#line == 5 and window.frame:GetHeight() > height, "a click shows the four places and the one for reagents: " .. #line)
		for i, button in ipairs(line) do
			Check(button.slot == 30 + i and button:GetBottom() >= window.view:GetTop() and button:GetRight() <= window.frame:GetRight(), "in their order, above the items")
			Check(ui.GetTarget(window.frame, button:GetLeft() + 5, button:GetBottom() + 5) == button, "and each gets its clicks")
			if window.places then Check(button:GetTop() <= window.places.frame:GetBottom(), "below the choice of the place") end
		end
		CheckGeometry(client, bags)
		Fixture.CheckLayout(Check, game, window, "with the equipped bags")
		Check(line[1].title == "Small Pouch" and line[1].icon.texture == 77 and line[1].text:find("3 of 4 free", 1, true) and not line[1].edge:IsShown(), "a bag with its room: " .. line[1].text)
		Check(line[1].number:GetText() == "1/4" and line[1].number:IsVisible() and line[2].number:GetText() == "", "how much of it is used is seen without the mouse: " .. line[1].number:GetText())
		Check(line[2].title == "Place for a bag" and not line[2].icon.texture and line[2].edge:IsShown(), "an empty place")
		Check(line[5].title == "Place for a reagent bag", "and the one for reagents")

		-- Changing the small one for a larger one.
		ui.Click(line[1])
		Check(#client.moved == 0, "a click alone does nothing")
		client.hand = "a larger bag"
		ui.Run(line[1], "OnReceiveDrag")
		ui.Click(line[2])
		client.hand = nil
		ui.Run(line[1], "OnDragStart")
		Check(table.concat(client.moved, ", ") == "PutItemInBag 31, PutItemInBag 32, PickupBagFromSlot 31", "laid down and dragged out: " .. table.concat(client.moved, ", "))
		client.equipped[1].locked = true
		ui.Fire("ITEM_LOCK_CHANGED", 31)
		Check(line[1].icon.gray and not line[2].icon.gray, "a bag that is being moved is gray")
		client.equipped[1], client.bags[1].size = {name = "Large Pack", icon = 78}, 16
		ui.Fire("BAG_CONTAINER_UPDATE") ui.Fire("BAG_UPDATE", 1) Next()
		Check(line[1].title == "Large Pack" and line[1].icon.texture == 78 and not line[1].icon.gray and line[1].text:find("15 of 16 free", 1, true), "the larger one is there: " .. line[1].text)

		Check(line[1].number:GetText() == "1/16", "with its numbers: " .. line[1].number:GetText())
		client.bags[1][2] = {id = 4}
		ui.Fire("BAG_UPDATE", 1) Next()
		Check(line[1].number:GetText() == "2/16", "which follow what is put into it")
		-- The numbers of two full bags have room beside each other, also in the narrowest window, and stay above the items.
		client.bags[1].size, client.equipped[2], client.bags[2].size = 36, {name = "Other Pack", icon = 79}, 36
		for bag = 1, 2 do for slot = 1, 36 do client.bags[bag][slot] = {id = 4} end end
		for _, columns in ipairs({6, 8, 24}) do
			bags.db.profile.columns, bags.db.profile.size, bags.db.profile.space = columns, 24, 2
			bags:Update() ui.Fire("BAG_CONTAINER_UPDATE") Next()
			local first, second = line[1].number, line[2].number
			Check(first:GetText() == "36/36" and second:GetText() == "36/36", "full bags: " .. first:GetText())
			Check(first:GetRight() < second:GetLeft() and first:GetLeft() >= window.frame:GetLeft(), columns .. " icons in a row: the numbers are apart")
			Check(first:GetBottom() >= window.view:GetTop() and line[5]:GetRight() <= window.frame:GetRight(), "and nothing runs into the items or out of the window")
		end

		-- In a fight.
		ui.combat = true
		client.hand = "a bag"
		ui.Run(line[1], "OnDragStart") ui.Run(line[1], "OnReceiveDrag")
		client.hand = nil
		Check(#client.moved == 3 and game.printed[#game.printed]:find("Not in a fight", 1, true), "not in a fight")
		game.EndCombat() Next()

		-- Only with the own bags, and the choice above the items stays under the mouse.
		local top = window.places.frame:GetTop()
		window.places.onSelect("bank")
		Check(#Line() == 0 and not tool:IsVisible() and window.places.frame:GetTop() >= top - 0.01, "a remembered place has none")
		window.places.onSelect("bags")
		Check(#Line() == 5 and tool:IsVisible() and math.abs(window.places.frame:GetTop() - top) < 0.01, "and back")

		ui.Click(tool)
		Check(#Line() == 0, "another click hides them")
		ui.Click(tool)
		env.ToggleAllBags() Next()
		env.ToggleAllBags() Next()
		Check(window.frame:IsVisible() and #Line() == 0, "and so does closing the window")
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))

		local _, _, other = Start({forever = forever, combined = true, prepare = function(_, without) without.env.PutItemInBag = nil end})
		Check(#other.window.tools == 4, "no button where the client cannot do it")
	end

	-- ################################################################################################################
	-- ##### Keys #####################################################################################################
	-- ################################################################################################################
	-- What the bindings of the game call: TOGGLEBACKPACK, OPENALLBAGS, TOGGLEBAG1 to 4 and TOGGLEREAGENTBAG1.
	for _, combined in ipairs({true, false}) do
		local game, client, bags = Start({forever = forever, combined = combined, prepare = function(client)
			for bag = 1, 5 do client.bags[bag] = {size = 4, family = 0} end
		end})
		for _, key in ipairs({{"ToggleBackpack"}, {"ToggleAllBags"}, {"ToggleBag", 4}, {"ToggleBag", 3}, {"ToggleBag", 2}, {"ToggleBag", 1}, {"ToggleBag", 5}}) do
			local why = key[1] .. " " .. tostring(key[2])
			for _ = 1, 2 do
				game.env[key[1]](key[2]) game.ui.Update(0)
				Check(bags.window.frame:IsVisible(), why .. " opens the window")
				for _, frame in ipairs(client.frames) do Check(not frame:IsVisible(), why .. ": and nothing of the game") end
				game.env[key[1]](key[2]) game.ui.Update(0)
				Check(not bags.window.frame:IsVisible(), why .. " closes it")
			end
		end
	end

	-- ################################################################################################################
	-- ##### Other Addons #############################################################################################
	-- ################################################################################################################
	do
		local game, client, bags = Start({forever = forever, combined = true, prepare = function(client) client.addons.BetterBags = true end})
		local env = game.env
		Check(not bags.taken and not bags.window and #client.buttons == 0, "with another addon for bags nothing is made")
		for name, original in pairs(client.originals) do Check(env[name] == original, "no function of the game is touched: " .. name) end
		for _, frame in ipairs(client.frames) do Check(frame:GetParent() == env.UIParent, "nor its frames") end
		env.ToggleAllBags() game.ui.Update(0)
		Check(env.ContainerFrameCombinedBags:IsVisible(), "the bags open as before")
		Check(bags:GetObstacle():find("BetterBags"), "the settings say why")
		bags:Update()
		bags.db.profile.size = 40
		bags:OnProfileChanged()
		Check(#game.ui.errors == 0, "changes of the settings do no harm")

		-- The way out, on the pages of all three.
		local LUIm, ui = game.LUIm, game.ui
		client.addons.Baganator = true
		LUIm.Options:Toggle()
		local options = LUIm.Options.window
		local function Button(page)
			options:OpenPage(page) ui.Update(1)
			for _, block in ipairs(options.pages.view.blocks) do
				for _, entry in ipairs(block.entries) do
					local button = entry.row and entry.row.buttons and entry.row.buttons[1]
					if button and button.label:GetText() == "Use the Bags of LUIm" and button.frame:IsVisible() then return button.frame end
				end
			end
		end
		local function Answer(text)
			for _, button in ipairs(LUIm.UI.Dialog.buttons) do
				if button.frame:IsShown() and button.label:GetText() == text then ui.Click(button.frame) ui.Update(0) return end
			end
			error("no button " .. text)
		end
		for _, page in ipairs({"module:Bags", "module:Bank", "module:Vendor"}) do
			local button = Button(page)
			local module = LUIm:GetModule(page:match(":(.*)"))
			Check((button ~= nil) == (module:GetObstacle():find("BetterBags", 1, true) ~= nil), page .. ": the button is where the other addon is the reason")
		end
		ui.Click(Button("module:Bags"))
		local question = LUIm.UI.Dialog.text:GetText()
		Check(question:find("BetterBags", 1, true) and question:find("Baganator", 1, true) and question:find("this character only", 1, true) and question:find("list of addons", 1, true),
			"it asks first, names all of them and says the way back: " .. question)
		Check(not next(client.disabled) and client.reloads == 0, "and does nothing before the answer")
		Answer("Cancel")
		Check(not next(client.disabled) and client.reloads == 0, "no means no")
		ui.combat = true
		bags:ReplaceOthers()
		Check(not next(client.disabled) and client.reloads == 0 and game.printed[#game.printed]:find("fight", 1, true), "not in a fight, which is said")
		ui.combat = false
		client.stubborn = "Baganator"
		bags:ReplaceOthers()
		Check(not next(client.disabled) and client.reloads == 0 and game.printed[#game.printed]:find("Baganator could not", 1, true), "one that stays on: nothing changes")
		client.stubborn = nil
		bags:SetEnabled(false)
		ui.Click(Button("module:Bags"))
		Answer("OK")
		Check(client.disabled.BetterBags == "Player-1-000" and client.disabled.Baganator == "Player-1-000" and client.reloads == 1, "yes: both are off for this character, and the interface reloads")
		Check(bags:IsWanted(), "the bags of LUIm are on, if they were off")
		local others = 0
		for _ in pairs(client.disabled) do others = others + 1 end
		Check(others == 2 and #ui.errors == 0, "nothing else is touched: " .. tostring(ui.errors[1]))

		-- A controller has bags of its own: turning the addon off would not help.
		game, client, bags = Start({forever = forever, combined = true, prepare = function(one, other)
			one.addons.BetterBags = true
			other.env.InputUtil = {IsGamepadUIEnabled = function() return true end}
		end})
		Check(#bags:GetOthers() == 0, "nothing to replace with a controller")

		local on = true
		game, client, bags = Start({forever = forever, combined = true, prepare = function(_, other)
			other.env.LUI = {GetModule = function(_, name) return name == "Bags" and {IsEnabled = function() return on end} end}
		end})
		Check(not bags.taken and bags:GetObstacle():find("LUI"), "the bags of the old LUI")
		Check(#bags:GetOthers() == 0, "they are a module and no addon: there is no button")
		on = false
		bags:UpdateGame()
		Check(bags.taken, "but not when it leaves them alone")

		game, client, bags = Start({forever = forever, combined = true})
		client.addons.Bagnon = true
		game.ui.Fire("ADDON_LOADED", "Bagnon")
		Check(not bags.taken, "one that starts later gets the bags too")
	end

	-- ################################################################################################################
	-- ##### Groups and Sorting #######################################################################################
	-- ################################################################################################################
	do
		local game, client, bags = Start({forever = forever, combined = true, prepare = function(client)
			client.bags[0] = {size = 16, family = 0, {id = 7, count = 2}, {id = 9, bound = true}, {id = 6, count = 20}, {id = 1}, {id = 3}, {id = 2},
				{id = 4, count = 5}, {id = 4, count = 20}, {id = 8}, {id = 5}, {id = 11}, {id = 12, questID = 77}}
			client.bags[1] = {size = 4, family = 32, {id = 6, count = 3}}
			client.new["0:11"] = true
			if forever then client.bags[-1][1] = {id = 10} end
		end})
		local env, ui, settings = game.env, game.ui, bags.db.profile
		local function Next() ui.Update(0) end
		local FREE = " | Free places: free 4, free 3" .. (forever and "" or ", free 2")
		local KEYS = forever and " | Keys: Skeleton Key" or ""
		env.ToggleAllBags() Next()
		local usual = "New: Ruby | Quest: Odd Scroll, Sealed Letter | Equipment: Steel Helm, Iron Helm, Zweihänder | Consumables: Bread x20, Bread x5, Water"
			.. " | Crafting: Copper Ore x20, Copper Ore x3 | Other: Hearthstone" .. KEYS .. " | Junk: Broken Tooth x2" .. FREE
		Check(Shown(bags) == usual, "the groups: " .. Shown(bags))
		CheckGeometry(client, bags)
		Check(bags.window.status:GetText() == "4 of 16 free", "bags for one kind of things are not counted: " .. bags.window.status:GetText())
		Check(bags.window.money:GetText():find("123"), "the money")
		client.money = 9999
		ui.Fire("PLAYER_MONEY")
		Check(bags.window.money:GetText() == "99s 99c", "the money changes")

		local function Reads(expected, why)
			Check(Shown(bags) == expected, why .. ": " .. Shown(bags))
			CheckGeometry(client, bags)
		end
		local function Set(key, value) settings[key] = value bags:Update() end
		settings.groups.quest = false
		Set("order", "name")
		Check(Shown(bags):find("Consumables: Bread x20, Bread x5, Odd Scroll, Water", 1, true), "items of a group that is off go where they belong: " .. Shown(bags))
		Check(Shown(bags):find("Other: Hearthstone, Sealed Letter", 1, true), "or to the rest")
		settings.groups.quest = true
		Set("junk", false)
		Check(not Shown(bags):find("Broken"), "junk can be hidden")
		Set("junk", true)
		Set("free", "all")
		Check(CountVisible(client) == (forever and 14 + 4 + 3 or 13 + 4 + 3 + 2), "all free places: " .. CountVisible(client))
		Set("free", "none")
		Check(not Shown(bags):find("Free"), "no free places")
		Set("free", "one")
		settings.order = "quality"
		bags:Update()
		Check(Shown(bags):find("Equipment: Zweihänder, Steel Helm, Iron Helm", 1, true), "by quality: " .. Shown(bags))
		settings.order = "broken"
		bags:Update()
		Reads(usual, "an order that does not exist is the usual one")

		-- By price, first without Auctionator.
		settings.order = "usual"
		bags:Update()
		ui.Click(bags.window.tools[2])
		Check(settings.order == "price" and Shown(bags):find("Consumables: Bread x20, Bread x5, Water", 1, true), "the button orders by price: " .. Shown(bags))
		Check(Shown(bags):find("Equipment: Zweihänder, Steel Helm, Iron Helm", 1, true), "the most valuable first")
		ui.Click(bags.window.tools[2])
		Check(settings.order == "usual", "and back")
		Check(not bags:HasAuctionPrices(), "without Auctionator there are the prices of vendors only")

		-- With it. A price is asked for once.
		local asked, prices, tell = 0, {[2] = 5000, [4] = 1, [5] = 30, [9] = 99999}, nil
		env.Auctionator = {API = {v1 = {
			GetAuctionPriceByItemLink = function(name, link)
				assert(name == "LUIm" and type(link) == "string")
				asked = asked + 1
				if GetId(link) == 6 then error("broken") end
				return prices[GetId(link)]
			end,
			RegisterForDBUpdate = function(name, callback) assert(name == "LUIm") tell = callback end,
		}}}
		ui.Fire("ADDON_LOADED", "Auctionator")
		env.CloseAllBags() Next()
		client.new["0:11"] = true
		env.ToggleAllBags() Next()
		settings.order = "price"
		bags:Update()
		Check(Shown(bags):find("Equipment: Iron Helm, Zweihänder, Steel Helm", 1, true), "the price of the auction house counts: " .. Shown(bags))
		Check(Shown(bags):find("Consumables: Water, Bread x20, Bread x5", 1, true), "for the whole stack: " .. Shown(bags))
		local before = asked
		bags:Update()
		Check(asked == before, "a known price is not asked for again")
		settings.priceOf = "one"
		prices[4] = 29
		tell() Next()
		Check(asked > before, "new prices are read")
		Check(Shown(bags):find("Consumables: Water, Bread x20, Bread x5", 1, true), "the price of one: " .. Shown(bags))
		prices[4] = 31
		tell() Next()
		Check(Shown(bags):find("Consumables: Bread x20, Bread x5, Water", 1, true), "sorted again: " .. Shown(bags))
		local price, source = bags:GetPrice(bags:GetPlace(0, 2))
		Check(price == nil and source == nil, "what is soulbound has no price in the auction house")
		price, source = bags:GetPrice(bags:GetPlace(0, 3))
		Check(price == 10 and source == "vendor", "an error in the other addon does no harm")

		-- The tooltip.
		local tooltip = env.GameTooltip
		local function Tip(button)
			tooltip.owner, tooltip.lines = button, {}
			for _, func in ipairs(game.tooltipCalls.after[0]) do func(tooltip) end
			return table.concat(tooltip.lines, "\n")
		end
		do
			Check(Tip(bags.GetButton(bags:GetPlace(0, 8))) == "Auction house | 6s 20c (one: 31c)", "the value: " .. Tip(bags.GetButton(bags:GetPlace(0, 8))))
			Check(Tip(bags.GetButton(bags:GetPlace(0, 2))) == "", "nothing without a price")
			Check(Tip(env.UIParent) == "", "nothing for other tooltips")
			settings.tooltip = false
			Check(Tip(bags.GetButton(bags:GetPlace(0, 8))) == "", "it can be turned off")
		end
		settings.order, settings.priceOf = "usual", "stack"

		-- Order of the groups and folding.
		settings.folded.free = true
		bags:Update()
		local last = bags.window.headers[#bags.window.sections]
		Check(last.text:GetText() == "Free places (" .. (forever and 7 or 9) .. ")", "the free places are all counted: " .. last.text:GetText())
		settings.folded.free = nil
		settings.groupOrder = {"junk", "junk", "gone", "free"}
		bags:Update()
		Check(Shown(bags):find("^Junk: Broken Tooth x2 | Free places"), "the order of the groups: " .. Shown(bags))
		Check(#bags.GetGroupOrder(settings) == 10, "none is lost")
		Check(bags.GetGroupOrder(settings)[1] == "favorite" and bags.GetGroupOrder(settings)[2] == "junk", "favorites stand first until they get another place")
		settings.groupOrder = {"new", "quest", "equipment", "use", "crafting", "rest", "keys", "junk", "free"}
		bags:Update()
		ui.Click(bags.window.headers[3])
		Check(settings.folded.equipment and Shown(bags):find("Equipment:  |", 1, true), "a click folds: " .. Shown(bags))
		Check(bags.window.headers[3].text:GetText() == "Equipment (3)", "with the number of items")
		CheckGeometry(client, bags)
		ui.Click(bags.window.headers[3])
		Reads(usual, "and unfolds")

		-- Search.
		local function Bright()
			local names = {}
			for _, item in ipairs(bags.items) do
				local button = bags.GetButton(item)
				if button and button:IsVisible() and item.link then
					local shaded = false
					for _, region in ipairs(button.regions) do if region.subLevel == 7 and region.shown then shaded = true end end
					if not shaded then names[#names + 1] = item.name end
				end
			end
			table.sort(names)
			return table.concat(names, ",")
		end
		local all = Bright()
		bags.window.input:Focus()
		ui.Type("helm")
		Check(Bright() == "Iron Helm,Steel Helm", "typing searches at once: " .. Bright())
		env.CloseAllBags() Next()
		client.new["0:11"] = true
		env.ToggleAllBags() Next()
		Check(bags.window.input:GetText() == "" and Bright() == all, "closed while typing, nothing of it is left")
		bags.window:Search("HELM")
		Check(Bright() == "Iron Helm,Steel Helm", "the search: " .. Bright())
		bags.window:Search("zweihander")
		Check(Bright() == "Zweihänder", "without accents")
		bags.window:Search("[%")
		Check(Bright() == "", "signs mean nothing special")
		bags.window:Search("kind 0")
		Check(Bright() == "Bread,Bread,Odd Scroll,Water", "the kind counts too: " .. Bright())
		client.bags[0][13] = {id = 3}
		ui.Fire("BAG_UPDATE", 0) Next()
		Check(Bright() == "Bread,Bread,Odd Scroll,Water", "a new item is left out as well")
		client.bags[0][13] = nil
		ui.Fire("BAG_UPDATE", 0) Next()
		env.CloseAllBags() Next() env.ToggleAllBags() Next()
		Check(Bright():gsub("Ruby,", "") == all:gsub("Ruby,", ""), "it ends with the window")
		Check(Shown(bags):find("Crafting: Copper Ore x20, Copper Ore x3, Ruby", 1, true) == nil and not Shown(bags):find("New:", 1, true),
			"what was new is not after the bags were closed: " .. Shown(bags))
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	end

	-- ################################################################################################################
	-- ##### Changes ##################################################################################################
	-- ################################################################################################################
	do
		local game, client, bags = Start({forever = forever, combined = true, prepare = function(client)
			client.bags[0] = {size = 10, family = 0, {id = 4, count = 5}, {id = 5}, {id = 2, cooldown = 100}, {id = 7}}
			client.unloaded[2] = true
		end})
		local env, ui, window = game.env, game.ui, bags.window
		local function Next() ui.Update(0) end
		local draws, Draw = 0, window.Draw
		window.Draw = function(...) draws = draws + 1 return Draw(...) end
		env.ToggleAllBags() Next()
		Check(client.asked[2], "an item the game does not know yet is asked for")
		Check(Shown(bags):find("Equipment: Iron Helm", 1, true), "its kind and name are known anyway: " .. Shown(bags))
		client.unloaded[2] = nil
		draws = 0
		ui.Fire("GET_ITEM_INFO_RECEIVED", 999, true) Next()
		Check(draws == 0, "news about other items are nothing for the bags")
		ui.Fire("GET_ITEM_INFO_RECEIVED", 2, true) Next()
		Check(draws == 1 and bags:GetPlace(0, 3).loaded and bags:GetPlace(0, 3).level == 20, "late data arrives")

		client.bags[0][5], client.unloaded[11] = {id = 11, bare = true}, true
		client.asked = {}
		ui.Fire("BAG_UPDATE", 0) Next()
		Check(client.asked[11] and Shown(bags):find("Crafting: Ruby", 1, true), "an item without a link is not an empty place: " .. Shown(bags))
		client.asked, draws = {}, 0
		ui.Fire("GET_ITEM_INFO_RECEIVED", 11, false) Next()
		ui.Fire("GET_ITEM_INFO_RECEIVED", 11, true) Next() Next()
		Check(not client.asked[11] and draws == 1, "one that never comes is not asked for again and again")
		client.unloaded[11] = nil

		-- Many changes at once.
		draws = 0
		for slot = 5, 10 do
			client.bags[0][slot] = {id = 6, count = slot}
			ui.Fire("BAG_UPDATE", 0)
			ui.Fire("ITEM_LOCK_CHANGED", 0, slot)
		end
		Next()
		Check(draws == 1, "many changes are one picture: " .. draws)
		Check(window.status:GetText() == "0 of 10 free" and (Shown(bags):match("Free places: (.*)") == (not forever and "free 2" or nil)), "full bags")
		Check(Shown(bags):find("Crafting: Copper Ore x10, Copper Ore x9, Copper Ore x8, Copper Ore x7, Copper Ore x6, Copper Ore x5", 1, true), "larger stacks first")
		client.reads = 0
		ui.Fire("BAG_UPDATE", 3) Next()
		Check(client.reads == 0, "a bag that has not changed is not read")

		-- Equal items keep their order.
		for slot = 5, 10 do client.bags[0][slot] = {id = 6, count = 5} end
		ui.Fire("BAG_UPDATE", 0) Next()
		local crafting
		for _, section in ipairs(window.sections) do if section.id == "crafting" then crafting = section end end
		for i, item in ipairs(crafting.items) do Check(item.slot == i + 4, "equal items are in the order of their places") end

		-- Under the mouse everything stays where it is.
		local function Where(slot) local button = bags.GetButton(bags:GetPlace(0, slot)) return button:IsVisible() and button:GetLeft() .. "," .. button:GetTop() end
		local hovered = bags.GetButton(bags:GetPlace(0, 6))
		ui.Enter(hovered)
		local places = {}
		for slot = 1, 10 do places[slot] = Where(slot) end
		client.bags[0][5], client.bags[0][6] = nil, nil
		draws = 0
		ui.Fire("BAG_UPDATE", 0) Next()
		for slot = 1, 10 do Check(Where(slot) == places[slot], "nothing moves under the mouse") end
		Check(draws == 0 and window.status:GetText() == "2 of 10 free", "but the numbers are right")
		client.bags[0][5] = {id = 1}
		ui.Fire("BAG_UPDATE", 0) Next()
		Check(Where(5) == places[5] and bags:GetPlace(0, 5).name == "Zweihänder", "what comes to a place that is shown is seen at once")
		ui.Click(hovered)
		Check(client.used[#client.used] == "0:6", "a click is for the place it is on")
		ui.Leave(hovered)
		Check(draws == 1 and Shown(bags):find("Equipment: Iron Helm, Zweihänder", 1, true), "it is arranged when the mouse is gone: " .. Shown(bags))
		CheckGeometry(client, bags)

		-- A place that was not shown.
		client.bags[0][5], client.bags[0][4] = nil, nil
		ui.Fire("BAG_UPDATE", 0) Next()
		hovered = bags.GetButton(bags:GetPlace(0, 1))
		ui.Enter(hovered)
		client.bags[0][5], client.bags[0][4], client.bags[0][6] = {id = 9}, {id = 8}, {id = 12}
		ui.Fire("BAG_UPDATE", 0) Next()
		Check(Where(4) and Where(5) and Where(6), "new items find room in the last line")
		CheckGeometry(client, bags)
		ui.Leave(hovered)
		CheckGeometry(client, bags)

		-- Every click goes to the right place.
		for _, item in ipairs(bags.items) do
			local button = bags.GetButton(item)
			if button:IsVisible() then
				ui.Click(button)
				Check(client.used[#client.used] == item.bag .. ":" .. item.slot, "bag and place of a click")
			end
		end

		-- Cooldowns and locks.
		local helm = bags.GetButton(bags:GetPlace(0, 3))
		Check(helm.Cooldown.cooldown and helm.Cooldown.cooldown[1] == 100, "a cooldown")
		client.bags[0][3].cooldown = "secret"
		ui.Fire("BAG_UPDATE_COOLDOWN")
		Check(helm.Cooldown.cooldown[1] == 100, "secret times are left alone")
		client.bags[0][3].cooldown = nil
		ui.Fire("BAG_UPDATE_COOLDOWN")
		Check(helm.Cooldown.cooldown == nil, "it is over")
		client.bags[0][3].locked = true
		ui.Fire("ITEM_LOCK_CHANGED", 0, 3)
		Check(bags:GetPlace(0, 3).locked, "the item is being moved")
		ui.Fire("ITEM_LOCK_CHANGED", 16)
		client.bags[0][3] = {id = 2, link = game.SECRET}
		ui.Fire("BAG_UPDATE", 0) Next()
		Check(bags:GetPlace(0, 3).name == "Iron Helm", "a secret item changes nothing")
		client.bags[0][3] = {id = 2}
		client.money = game.SECRET
		ui.Fire("PLAYER_MONEY")

		-- Tidying is done by the game, and only at a click.
		Check(client.sorted == 0, "nothing is moved by itself")
		ui.Click(window.tools[3])
		Check(client.sorted == 1, "the game sorts at a click")
		ui.Enter(window.tools[3])
		draws = 0
		ui.Fire("BAG_UPDATE", 0) Next()
		Check(draws == 1, "with the mouse on that button the result is seen at once")
		ui.Leave(window.tools[3])

		-- A bag that is taken off.
		client.bags[1].size = 6
		client.bags[1][1] = {id = 1}
		ui.Fire("BAG_CONTAINER_UPDATE") Next()
		Check(Shown(bags):find("Zweihänder"), "a new bag")
		client.bags[1] = {size = 0, family = 0}
		ui.Fire("BAG_CONTAINER_UPDATE") Next()
		Check(not Shown(bags):find("Zweihänder"), "it is gone")

		-- Closed, it hears of nothing.
		env.CloseAllBags() Next()
		client.reads = 0
		ui.Fire("BAG_UPDATE", 0) Next()
		Check(client.reads == 0, "closed, nothing is read")
		client.bags[0][1] = {id = 11}
		env.ToggleAllBags() Next()
		Check(Shown(bags):find("Ruby"), "opened, everything is read")

		-- Too much for the screen: longer rows.
		for bag = 0, 4 do
			client.bags[bag] = {size = 36, family = 0}
			for slot = 1, 20 do client.bags[bag][slot] = {id = slot % 12 + 1} end
		end
		ui.Fire("BAG_CONTAINER_UPDATE") Next() Next()
		Check(window.columns > 8 and window.frame:GetHeight() <= env.UIParent:GetHeight(), "the window fits on the screen: " .. window.columns)
		CheckGeometry(client, bags)

		-- Another profile.
		local db = game.LUIm.db
		bags.db.profile.size = 30
		db:SetProfile("Other")
		Check(bags.GetButton(bags:GetPlace(0, 1)):GetWidth() == 36, "another profile has other settings")
		db:SetProfile("Default")
		Check(bags.GetButton(bags:GetPlace(0, 1)):GetWidth() == 30, "and back")

		-- Dragging by every empty place, and the buttons at the top. Not with an item in the hand: then it is to be laid down.
		Fixture.CheckWindow(Check, game, window, bags.db.profile)
		local x = bags.db.profile.x
		client.hand = true
		ui.Drag(window.frame, window.frame:GetLeft() + 2, window.frame:GetTop() - 2, -50, 0)
		client.hand = nil
		Check(bags.db.profile.x == x, "with an item in the hand the window stays")
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))

		-- What is not in a bag can be described, sorted and searched too.
		local list = {}
		for i, id in ipairs({4, 1, 3}) do
			list[i] = {key = i, id = id, link = Link(id), count = 1, family = 0}
			bags:DescribeItem(list[i])
		end
		local pet = {id = 9, link = "|cff0070dd|Hbattlepet:39:1:2:3|h[Mechanical Squirrel]|h|r"}
		bags:DescribeItem(pet)
		Check(pet.name == "Mechanical Squirrel" and bags.Matches(pet, "squirrel"), "a pet has its own name")
		local sections = bags.Arrange(list, bags.info.defaults.profile)
		Check(#sections == 2 and sections[1].items[1].name == "Steel Helm" and sections[2].items[1].name == "Bread", "a list of saved items")
	end

	-- ################################################################################################################
	-- ##### Favorites ################################################################################################
	-- ################################################################################################################
	do
		local game, client, bags = Start({forever = forever, combined = true, prepare = function(client)
			client.bags[0].size = 8
			client.bags[0][1], client.bags[0][2], client.bags[0][3], client.bags[0][4] = {id = 4, count = 3}, {id = 7}, {id = 1}, {id = 4, count = 5}
		end})
		local env, ui = game.env, game.ui
		local settings = bags.db.profile
		env.ToggleAllBags() ui.Update(0)
		local window = bags.window
		local function Marks()
			local list = {}
			for _, child in ipairs({window.content:GetChildren()}) do
				if child:IsVisible() and child.star then list[#list + 1] = child end
			end
			return list
		end
		-- The one over a place of the first bag.
		local function Mark(slot)
			local button = bags.GetButton(bags:GetPlace(0, slot))
			if not button:IsVisible() then return end
			for _, mark in ipairs(Marks()) do
				if mark:GetLeft() == button:GetLeft() and mark:GetTop() == button:GetTop() then
					Check(mark:GetFrameLevel() > button:GetFrameLevel() and mark:GetWidth() == button:GetWidth(), "it covers the item")
					return mark
				end
			end
		end
		local function Star(slot)
			local button, count = bags.GetButton(bags:GetPlace(0, slot)), 0
			for _, region in ipairs({button:GetRegions()}) do
				if region.GetTexture and region:GetTexture() == bags.STAR and region:IsShown() then count = count + 1 end
			end
			return count > 0
		end
		Check(#Marks() == 0, "nothing lies over the items")
		ui.Click(window.tools[4])
		Check(window.marking and #Marks() == 4 and not Mark(5), "the tool lays one over each item, but not over free places: " .. #Marks())
		ui.Click(Mark(1))
		Check(settings.favorites[4] and bags.IsFavorite(4) and Star(1) and Star(4) and not Star(2), "a click marks all of the kind")
		Check(#client.used == 0, "and the item is not used")
		ui.Click(Mark(4))
		Check(not bags.IsFavorite(4) and next(settings.favorites) == nil and not Star(1), "a second one takes it back")

		-- In a fight, and with things that come meanwhile.
		ui.combat = true
		ui.Click(Mark(2))
		client.bags[0][6] = {id = 11}
		client.bags[0][3] = nil
		ui.Fire("BAG_UPDATE", 0) ui.Update(0)
		Check(bags.IsFavorite(7) and Mark(6) and not Mark(3), "it follows what is in the bags")
		ui.combat = false

		-- The group, also for junk that is not shown.
		Check(Shown(bags):find("^Favorites: Broken Tooth |"), "marked it leaves its group for one of their own: " .. Shown(bags))
		settings.groups.favorite = false
		bags:Update()
		Check(Shown(bags):find("Other: Broken Tooth", 1, true) and not Shown(bags):find("Junk", 1, true), "a favorite is no junk: " .. Shown(bags))
		settings.junk = false
		bags:Update()
		Check(Shown(bags):find("Broken Tooth", 1, true), "and does not disappear with it")
		settings.groups.favorite = true
		bags:Update()
		Check(Shown(bags):find("^Favorites: Broken Tooth |"), "the group: " .. Shown(bags))
		-- Nothing moves under the mouse.
		window.view.hovered = true
		local left = Mark(1):GetLeft()
		ui.Click(Mark(1))
		Check(Star(1) and Mark(1):GetLeft() == left and Shown(bags):find("^Favorites: Broken Tooth |"), "what is clicked stays where it is")
		window.view.hovered = false
		ui.Leave(Mark(1))
		Check(Shown(bags):find("^Favorites: Bread x5, Bread x3, Broken Tooth |"), "and moves when the mouse is gone: " .. Shown(bags))
		CheckGeometry(client, bags)

		env.CloseAllBags() ui.Update(0)
		env.ToggleAllBags() ui.Update(0)
		Check(not window.marking and #Marks() == 0, "closing the window ends it")
		ui.Click(bags.GetButton(bags:GetPlace(0, 1)))
		Check(#client.used == 1, "the items can be used again")

		-- Kept in the profile.
		game.LUIm.db:SetProfile("Other")
		Check(not bags.IsFavorite(4), "another profile has its own")
		game.LUIm.db:SetProfile("Default")
		Check(bags.IsFavorite(4), "and back")
		bags:SetEnabled(false)
		Check(bags.IsFavorite(4), "known while the bags are off")
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	end

	-- ################################################################################################################
	-- ##### The Look of an Item ######################################################################################
	-- ################################################################################################################
	do
		local GetLook = Fixture.GetLook
		local HELM, SWORD, BREAD, TOOTH, LETTER, RUBY = 2, 1, 4, 7, 8, 11
		local game, client, bags = Start({forever = forever, combined = true, prepare = function(client)
			client.bags[0].size = 8
			for slot, item in ipairs({{id = HELM}, {id = SWORD}, {id = BREAD, count = 3}, {id = TOOTH}, {id = LETTER, quest = true}, {id = RUBY}, {id = BREAD}}) do client.bags[0][slot] = item end
		end})
		local env, ui, settings = game.env, game.ui, bags.db.profile
		env.ToggleAllBags() ui.Update(0)
		local function Look(slot) return GetLook(bags.GetButton(bags:GetPlace(0, slot))) end
		local function Edges() local list = {} for slot = 1, 7 do list[slot] = Look(slot).edge and "x" or "-" end return table.concat(list) end
		local function Numbers() local list = {} for slot = 1, 7 do list[slot] = tostring(Look(slot).number) end return table.concat(list, ",") end
		local rows = {}
		for _, row in ipairs(bags.CreateItemSection(bags).rows) do rows[row.name] = row end
		Check(Edges() == "xx--xx-" and Numbers() == ",,3,,,," and not Look(4).gray, "as always: " .. Edges() .. " " .. Numbers())
		Check(Look(1).edge == 0.2 and Look(8).edge == 0.2 and Look(8).number == "1", "a free place has its gray edge")
		for value, edges in pairs({all = "xxxxxxx", rare = "-x--x--", none = "-------", nonsense = "xx--xx-", uncommon = "xx--xx-"}) do
			rows["Colored edge"].set(value)
			Check(Edges() == edges and Look(8).edge, "colored edge " .. value .. ": " .. Edges())
		end
		rows["Item level"].set(true)
		Check(Numbers() == "20,50,3,,,,", "the level of what is worn, the number of what is stacked: " .. Numbers())
		Check(Look(1).red == 0.2 and Look(2).red == 0.3 and Look(3).red == 1, "in the color of the quality")
		client.bags[0][1], client.bags[0][3] = {id = BREAD, count = 5}, {id = HELM}
		ui.Fire("BAG_UPDATE", 0) ui.Update(0)
		Check(Look(1).number == "5" and Look(1).red == 1 and Look(3).number == "20" and Look(3).red == 0.2, "and it follows what is in the place")
		ITEMS[HELM][6] = 1
		client.bags[0][3] = {id = HELM, link = Link(HELM) .. "x"}
		ui.Fire("BAG_UPDATE", 0) ui.Update(0)
		Check(Look(3).number == "", "a level of 1 says nothing")
		ITEMS[HELM][6] = 20
		rows["Junk without color"].set(true)
		Check(Look(4).gray and not Look(3).gray and not Look(8).gray, "only junk is without color")
		client.bags[0][4].locked = true
		ui.Fire("ITEM_LOCK_CHANGED", 0, 4)
		client.bags[0][4].locked = false
		ui.Fire("ITEM_LOCK_CHANGED", 0, 4)
		Check(Look(4).gray, "also after it was moved")
		rows["Junk without color"].set(false)
		Check(not Look(4).gray, "and back")
		-- Another profile, and the module off.
		game.LUIm.db:SetProfile("Other") ui.Update(0)
		Check(Look(2).number == "" and not bags.db.profile.itemLevel, "another profile has its own look")
		game.LUIm.db:SetProfile("Default") ui.Update(0)
		Check(Look(2).number == "50", "and back")
		bags:SetEnabled(false)
		rows["Item level"].set(false)
		Check(settings.itemLevel == false and #ui.errors == 0, "turned off it can be set: " .. tostring(ui.errors[1]))
	end

	-- ################################################################################################################
	-- ##### Settings #################################################################################################
	-- ################################################################################################################
	do
		local game, _, bags = Start({forever = forever, combined = true})
		local env, ui = game.env, game.ui
		for _, open in ipairs({false, true}) do
			if open then env.ToggleAllBags() ui.Update(0) end
			local lists = {bags:CreateSections()}
			for _, group in ipairs(bags:CreateGroupPages()) do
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
							local items = type(row.items) == "function" and row.items() or row.items
							for _, item in ipairs(items) do
								row.set(item.value)
								Check(row.get() == item.value, row.name)
							end
						elseif row.kind == "text" then
							Check(type(type(row.text) == "function" and row.text() or row.text) == "string", "a text")
						elseif row.kind == "buttons" then
							row.buttons[1].onClick()
						end
					end
				end
			end
			local order, seen = bags.GetGroupOrder(bags.db.profile), {}
			for _, id in ipairs(order) do seen[id] = true end
			local count = 0
			for _ in pairs(seen) do count = count + 1 end
			Check(#order == 10 and count == 10, "each group is there once")
		end
		local position = bags.CreatePositionSection(bags)
		position.action.onClick()
		Check(bags.db.profile.x == bags.info.defaults.profile.x and position.action.hidden(), "the position is back")

		-- The groups: a part of the settings in a table of its own, and an order that is saved with some left out.
		local groups, order = unpack(bags.CreateGroupSections(bags, {}, ""))
		groups.action.onClick() order.action.onClick()
		Check(groups.action.hidden() and order.action.hidden(), "nothing to set back")
		local first, second = order.rows[1].get(), order.rows[2].get()
		order.rows[1].set(second)
		Check(order.rows[1].get() == second and order.rows[2].get() == first and not order.action.hidden(), "two change places")
		order.rows[1].set(first)
		Check(order.rows[1].get() == first and order.action.hidden(), "changed back by hand it is as installed")
		order.rows[3].set(first)
		order.action.onClick()
		Check(order.rows[1].get() == first and order.action.hidden(), "and set back too")
		groups.rows[1].set(not groups.rows[1].get())
		Check(not groups.action.hidden(), "a group was changed")
		groups.action.onClick()
		Check(groups.action.hidden() and bags.info.defaults.profile.groupOrder ~= bags.db.profile.groupOrder, "and is back")
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	end
end

-- ####################################################################################################################
-- ##### Values Nobody Planned For ####################################################################################
-- ####################################################################################################################
for _, screen in ipairs({{1920, 1080}, {1024, 768}}) do
	local game, client, bags = Start({forever = true, combined = true, width = screen[1], height = screen[2], prepare = function(client)
		for bag = 1, 4 do client.bags[bag].size = 20 end
		for bag = 1, 4 do
			for slot = 1, 20 do client.bags[bag][slot] = {id = (bag * 7 + slot) % 12 + 1, count = slot % 3 == 0 and 1000 or slot} end
		end
		client.money = 1234567890
	end})
	local ui, settings = game.ui, bags.db.profile
	game.env.ToggleAllBags()
	ui.Update(0)
	local window = bags.window
	local function CheckAll(why)
		Fixture.CheckLayout(Check, game, window, why)
		CheckGeometry(client, bags)
	end
	CheckAll("by default")
	if screen[1] == 1920 then Check(window.scale == 1, "a window that fits is as large as ever") end
	local sections = bags:CreateSections()
	for _, group in ipairs(bags:CreateGroupPages()) do
		for _, page in ipairs(group.pages) do
			if page.id == "bags:groups" then for _, section in ipairs(page.sections()) do sections[#sections + 1] = section end end
		end
	end
	if screen[1] == 1024 then dofile("tests/fixtures/sweep.lua")(ui, Check, sections, function() return {window = window.frame} end, CheckAll) end
	-- Every size with every number of icons, with the free places one by one.
	settings.free, settings.junk = "all", true
	for _, columns in ipairs({6, 13, 24}) do
		for _, size in ipairs({24, 56}) do
			for _, space in ipairs({2, 16}) do
				for _, fontSize in ipairs({8, 20}) do
					settings.columns, settings.size, settings.space, settings.fontSize = columns, size, space, fontSize
					bags:Update()
					CheckAll(("%d icons of %d, %d apart, font %d"):format(columns, size, space, fontSize))
				end
			end
		end
	end
	-- Smaller than wanted, it can still be dragged, by as much as the mouse moves.
	Check(window.scale < 1, "the window is smaller where it has to be: " .. window.scale)
	settings.point, settings.x, settings.y, settings.locked = "BOTTOMLEFT", 0, 0, false
	window:Place()
	local frame = window.frame
	frame.move(5, 3)
	local left, bottom = game.LUIm.GetArea(frame)
	Check(math.abs(left - 5) < 0.01 and math.abs(bottom - 3) < 0.01, "dragged to " .. left .. ", " .. bottom)
	-- The settings of before are the size of before.
	settings.columns, settings.size, settings.space, settings.fontSize, settings.free = 8, 36, 5, 12, "one"
	bags:Update()
	CheckAll("again by default")
	if screen[1] == 1920 then Check(window.scale == 1 and frame:GetScale() == 1, "back to its size") end
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

print("Bag checks passed: " .. passed)
