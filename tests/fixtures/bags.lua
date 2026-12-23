-- The bags of the client: what is in them, their buttons, and the functions and frames of the game. Not a test itself:
--   local Bags = dofile("tests/fixtures/bags.lua")
--   local client = Bags.Client(game, {combined = true})   before the addon is loaded
--   client.bags[bag][slot] = {id = 4, count = 3}          then fire BAG_UPDATE; what an item can have is read in Client
--   Bags.ITEMS, Bags.Link(id), Bags.GetId(link)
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
		GetItemQualityColor = function(quality) return quality / 10, 0, 0, "ff000000" end,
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

return {ITEMS = ITEMS, Link = Link, GetId = GetId, Client = Client}
