-- Run from the repository root with Lua 5.1: the bags.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Load = dofile("tests/fixtures/addon.lua")

-- ####################################################################################################################
-- ##### The Client ###################################################################################################
-- ####################################################################################################################

local CONSUMABLE, WEAPON, GEM, ARMOR, REAGENT, GOODS, QUEST, KEY, MISC = 0, 2, 3, 4, 5, 7, 12, 13, 15

-- id -> {name, class, subclass, place on the body, quality, level, price at a vendor}
local ITEMS = {
	[1] = {"Zweihänder", WEAPON, 8, "INVTYPE_2HWEAPON", 3, 50, 900},
	[2] = {"Iron Helm", ARMOR, 4, "INVTYPE_HEAD", 2, 20, 300},
	[3] = {"Steel Helm", ARMOR, 4, "INVTYPE_HEAD", 2, 40, 500},
	[4] = {"Bread", CONSUMABLE, 5, "", 1, 1, 5},
	[5] = {"Water", CONSUMABLE, 5, "", 1, 1, 0},
	[6] = {"Copper Ore", GOODS, 7, "", 1, 1, 10},
	[7] = {"Broken Tooth", MISC, 0, "", 0, 1, 7},
	[8] = {"Sealed Letter", QUEST, 0, "", 1, 1, 0},
	[9] = {"Hearthstone", MISC, 0, "", 1, 1, 0},
	[10] = {"Skeleton Key", KEY, 0, "", 1, 1, 0},
	[11] = {"Ruby", GEM, 0, "", 2, 1, 100},
	[12] = {"Odd Scroll", CONSUMABLE, 4, "", 1, 1, 20},
}
local function Link(id) return ("|cffffffff|Hitem:%d::::|h[%d]|h|r"):format(id, id) end
local function GetId(source) return type(source) == "number" and source or tonumber(source:match("item:(%d+)")) end

-- Fields that the code of the game reads at a click, and its methods that write them.
local FIELDS = {"count", "containerFrame", "isExtended", "hasItem", "readable", "matchesSearch", "bagID", "isProfessionItem", "isCraftedItem"}
local METHODS = {"Initialize", "SetBagID", "UpdateExtended", "SetIsExtended", "SetHasItem", "UpdateCooldown", "SetReadable", "SetMatchesSearch",
	"SetItemButtonCount", "SetItemButtonQuality", "SetItem"}

local function Client(game, options)
	options = options or {}
	local env, ui = game.env, game.ui
	local client = {money = 1234567, bags = {}, unloaded = {}, buttons = {}, reads = 0, asked = {}, new = {}, sorted = 0, used = {}, addons = {}}
	client.bags[0] = {size = 6, family = 0}
	for bag = 1, 4 do client.bags[bag] = {size = 0, family = 0} end
	if game.forever then client.bags[-1] = {size = 4, family = 256} else client.bags[5] = {size = 2, family = 0} end

	env.NUM_BAG_SLOTS, env.NUM_CONTAINER_FRAMES, env.NUM_TOTAL_BAG_FRAMES = 4, 7, 5
	env.Enum.BagIndex = {Keyring = -1, Backpack = 0, ReagentBag = 5}
	env.Enum.ItemClass = {Consumable = 0, Weapon = 2, Gem = 3, Armor = 4, Reagent = 5, Projectile = 6, Tradegoods = 7, ItemEnhancement = 8, Recipe = 9,
		Questitem = 12, Key = 13, Glyph = 16, Profession = 19}
	env.C_ActionBar = env.C_ActionBar or {}
	env.C_ActionBar.ShouldShowKeyring = function() return game.forever == true end
	env.GetMoney = function() return client.money end
	env.C_AddOns.IsAddOnLoaded = function(name) return client.addons[name] == true end

	local function Get(bag, slot) return client.bags[bag] and client.bags[bag][slot] end
	env.C_Container = {
		GetContainerNumSlots = function(bag) return client.bags[bag] and client.bags[bag].size or 0 end,
		GetContainerNumFreeSlots = function(bag) return 0, client.bags[bag] and client.bags[bag].family end,
		GetContainerItemInfo = function(bag, slot)
			client.reads = client.reads + 1
			local item = Get(bag, slot)
			if not item then return end
			local known = ITEMS[item.id]
			return {hyperlink = not item.bare and (item.link or Link(item.id)) or nil, itemID = item.id, stackCount = item.count or 1, quality = known[5], iconFileID = item.id * 100,
				itemName = known[1], isBound = item.bound or false, isLocked = item.locked or false, hasNoValue = known[7] == 0}
		end,
		GetContainerItemQuestInfo = function(bag, slot)
			local item = Get(bag, slot)
			return {isQuestItem = item.quest or false, questID = item.questID, isActive = item.active or false}
		end,
		GetContainerItemCooldown = function(bag, slot)
			local item = Get(bag, slot)
			if item and item.cooldown == "secret" then return game.SECRET, game.SECRET, game.SECRET end
			return item and item.cooldown or 0, item and item.cooldown and 30 or 0, 1
		end,
		SortBags = function() client.sorted = client.sorted + 1 end,
	}
	env.C_Item = {
		GetItemInfoInstant = function(source)
			local item = ITEMS[GetId(source)]
			return GetId(source), "Kind " .. item[2], "Sub", item[4], GetId(source) * 100, item[2], item[3]
		end,
		GetItemInfo = function(source)
			local id = GetId(source)
			if client.unloaded[id] then return end
			local item = ITEMS[id]
			return item[1], Link(id), item[5], item[6], 1, "", "", 20, item[4], id * 100, item[7], item[2], item[3]
		end,
		GetDetailedItemLevelInfo = function(source) return ITEMS[GetId(source)][6] end,
		RequestLoadItemDataByID = function(id) client.asked[id] = true end,
		GetItemQualityColor = function(quality) return quality / 10, 0, 0 end,
	}
	env.C_NewItems = {
		IsNewItem = function(bag, slot) return client.new[bag .. ":" .. slot] == true end,
		RemoveNewItem = function(bag, slot) client.new[bag .. ":" .. slot] = nil end,
	}

	-- The button of the game. It knows its bag and its place only from the numbers of the frames.
	local CreateFrame = env.CreateFrame
	env.CreateFrame = function(kind, name, parent, template)
		local frame = CreateFrame(kind, name, parent, template)
		if kind ~= "ItemButton" then return frame end
		assert(template == "ContainerFrameItemButtonTemplate" and name:find("^LUIm"))
		assert(not ui.combat, "a button was made in a fight")
		for _, method in ipairs(METHODS) do frame[method] = function() error("not to be called: " .. method) end end
		for _, part in ipairs({"icon", "IconBorder", "BattlepayItemTexture", "NewItemTexture", "flash", "IconQuestTexture"}) do frame[part] = frame:CreateTexture() end
		frame.Count = frame:CreateFontString()
		frame.Cooldown = CreateFrame("Cooldown", name .. "Cooldown", frame)
		local textures = {frame:CreateTexture(), frame:CreateTexture(), frame:CreateTexture()}
		function frame:GetNormalTexture() return textures[1] end
		function frame:GetPushedTexture() return textures[2] end
		function frame:GetHighlightTexture() return textures[3] end
		frame:SetScript("OnClick", function(self)
			for _, field in ipairs(FIELDS) do assert(rawget(self, field) == nil, "a field was written: " .. field) end
			client.used[#client.used + 1] = self:GetParent():GetID() .. ":" .. self:GetID()
		end)
		client.buttons[#client.buttons + 1] = frame
		return frame
	end

	-- The bags of the game: the functions and what they do to the frames. With one combined bag, or one for each.
	local frames = {}
	local function Frame(name)
		local frame = CreateFrame("Frame", name, env.UIParent)
		frame:Hide()
		frame.strata, frame.level = "MEDIUM", 3
		frames[#frames + 1] = frame
		return frame
	end
	local combined = Frame("ContainerFrameCombinedBags")
	for i = 1, 7 do Frame("ContainerFrame" .. i) end
	local function Find(bag)
		if options.combined and bag >= 0 and bag <= 4 then return combined end
		return env["ContainerFrame" .. (bag == -1 and 7 or bag + 1)]
	end
	local opener
	local function Size(bag) return env.C_Container.GetContainerNumSlots(bag) end
	local function IsOpen(bag) return Find(bag):IsShown() end
	local function AnyOpen() for bag = 0, 5 do if IsOpen(bag) then return true end end return false end
	env.OpenBag = function(bag) if Size(bag) > 0 then Find(bag):Show() end end
	env.CloseBag = function(bag) Find(bag):Hide() end
	env.OpenBackpack = function() env.OpenBag(0) end
	env.CloseBackpack = function() env.CloseBag(0) end
	env.ToggleBag = function(bag) if IsOpen(bag) then Find(bag):Hide() elseif Size(bag) > 0 then Find(bag):Show() end end
	env.ToggleBackpack = function() if IsOpen(0) then env.CloseAllBags() else env.ToggleBag(0) end end
	local function OpenAll() env.OpenBackpack() for bag = 1, 5 do env.OpenBag(bag) end end
	env.ToggleAllBags = function()
		local open, total = 0, 1
		if IsOpen(0) then open = open + 1 env.CloseBackpack() end
		for bag = 1, 5 do
			if not (options.combined and bag <= 4) then
				if Size(bag) > 0 then total = total + 1 end
				if IsOpen(bag) then open = open + 1 env.CloseBag(bag) end
			end
		end
		if open < total then OpenAll() end
	end
	env.OpenAllBags = function(frame)
		if AnyOpen() then return end
		opener = opener or frame
		OpenAll()
	end
	env.CloseAllBags = function(frame)
		if frame and frame ~= opener then return false end
		opener = nil
		env.CloseBackpack()
		for bag = 1, 5 do env.CloseBag(bag) end
	end
	client.frames, client.originals = frames, {ToggleAllBags = env.ToggleAllBags, OpenBag = env.OpenBag}
	return client
end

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

		local on = true
		game, client, bags = Start({forever = forever, combined = true, prepare = function(_, other)
			other.env.LUI = {GetModule = function(_, name) return name == "Bags" and {IsEnabled = function() return on end} end}
		end})
		Check(not bags.taken and bags:GetObstacle():find("LUI"), "the bags of the old LUI")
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
		Check(#bags.GetGroupOrder(settings) == 9, "none is lost")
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
			for slot = 1, 36 do client.bags[bag][slot] = {id = slot % 12 + 1} end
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

		-- Dragging by the title.
		local settings = bags.db.profile
		local handle
		for _, child in ipairs({window.frame:GetChildren()}) do if child:GetScript("OnDragStart") then handle = child end end
		local x = settings.x
		handle:GetScript("OnDragStart")(handle)
		ui.cursor[1] = ui.cursor[1] - 50
		ui.Update(0)
		handle:GetScript("OnDragStop")(handle)
		Check(settings.x ~= x and not handle:GetScript("OnUpdate"), "the window is dragged by its title")
		settings.locked, x = true, settings.x
		handle:GetScript("OnDragStart")(handle)
		Check(not handle:GetScript("OnUpdate"), "but not while it is locked")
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
			Check(#order == 9 and count == 9, "each group is there once")
		end
		Check(bags.db.profile.x == bags.info.defaults.profile.x, "the position is back")
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	end
end

print("Bag checks passed: " .. passed)
