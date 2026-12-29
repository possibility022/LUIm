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
	-- The list of addons, which only changes what is loaded after a reload.
	client.disabled, client.reloads = {}, 0
	env.UnitGUID = function() return "Player-1-000" end
	env.C_AddOns.DisableAddOn = function(name, character)
		assert(not ui.combat, "not in a fight")
		if name ~= client.stubborn then client.disabled[name] = character or "all" end
	end
	env.C_AddOns.EnableAddOn = function(name, character) if client.disabled[name] == character then client.disabled[name] = nil end end
	env.C_AddOns.GetAddOnEnableState = function(name, character) return client.disabled[name] == character and 0 or 2 end
	env.C_UI = {Reload = function() client.reloads = client.reloads + 1 end}
	env.CursorHasItem = function() return client.hand ~= nil end

	-- The bags that are worn: bag -> {name, icon, locked}. The numbers on the body are the ones of the game.
	client.equipped, client.moved = {}, {}
	local function GetWorn(slot) return client.equipped[slot - 30] end
	env.GetInventoryItemTexture = function(unit, slot) assert(unit == "player") return GetWorn(slot) and GetWorn(slot).icon end
	env.IsInventoryItemLocked = function(slot) return GetWorn(slot) ~= nil and GetWorn(slot).locked == true end
	for _, name in ipairs({"PickupBagFromSlot", "PutItemInBag"}) do
		env[name] = function(slot)
			assert(not ui.combat, "a bag was moved in a fight")
			client.moved[#client.moved + 1] = name .. " " .. slot
		end
	end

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
		ContainerIDToInventoryID = function(bag) return bag >= 1 and bag <= 5 and 30 + bag or nil end,
		GetBagName = function(bag) return client.equipped[bag] and client.equipped[bag].name end,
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

--- What all windows made with Bags.CreateWindow have in common: the buttons at the top get their clicks, and every empty place drags the window.
---@param handles table<Frame, boolean>? @ other parts than the window itself that drag it
local function CheckWindow(Check, game, window, settings, handles)
	local ui, frame = game.ui, window.frame
	local left, bottom, width, height = frame:GetLeft(), frame:GetBottom(), frame:GetWidth(), frame:GetHeight()
	for _, tool in ipairs(window.tools) do
		if tool:IsVisible() then
			Check(tool:GetFrameLevel() > frame:GetFrameLevel(), "a button at the top is above the window")
			for _, part in ipairs({0.1, 0.5, 0.9}) do
				Check(ui.GetTarget(frame, tool:GetLeft() + part * tool:GetWidth(), tool:GetBottom() + part * tool:GetHeight()) == tool, "and gets the clicks everywhere on it")
			end
		end
	end
	-- Look everywhere: what is no button, no title of a group and no search drags the window.
	local empty, others = {}, {}
	for x = 2, width - 2, 5 do
		for y = 2, height - 2, 5 do
			local target = ui.GetTarget(frame, left + x, bottom + y)
			local list = (target == frame or handles and handles[target]) and empty or others
			list[#list + 1] = {x, y, target}
		end
	end
	Check(#empty > 20 and #others > 20, "there are empty places and others: " .. #empty .. " and " .. #others)
	local saved = {point = settings.point, x = settings.x, y = settings.y, locked = settings.locked}
	settings.locked, settings.point, settings.x, settings.y = false, "BOTTOMLEFT", 300, 0
	window:Place()
	local up = math.min(25, math.floor(game.env.UIParent:GetHeight() - height)) -- it stays on the screen
	Check(up > 5, "there is room to move it: " .. up)
	local function Drag(place) return ui.Drag(frame, frame:GetLeft() + place[1], frame:GetBottom() + place[2], 40, up) end
	for i = 1, #empty, math.max(1, math.floor(#empty / 12)) do
		settings.x, settings.y = 300, 0
		window:Place()
		Drag(empty[i])
		Check(settings.x == 340 and settings.y == up and frame:GetLeft() == 340 and frame:GetBottom() == up, "an empty place drags the window and it is saved")
		Check(not frame:GetScript("OnUpdate") and not empty[i][3]:GetScript("OnUpdate"), "and nothing runs on")
	end
	settings.x, settings.y = 300, 0
	window:Place()
	settings.locked = true
	Drag(empty[1])
	Check(settings.x == 300 and frame:GetLeft() == 300, "not while it is locked")
	settings.locked, ui.combat = false, true
	Drag(empty[1])
	ui.combat = false
	Check(settings.x == 300, "and not in a fight")
	local seen = {}
	for _, place in ipairs(others) do
		local target = place[3]
		if not seen[target] and not target.owner then
			seen[target] = true
			Check(not (target.dragButtons and target.get), "a button, a title or the search does not")
		end
	end
	settings.point, settings.x, settings.y, settings.locked = saved.point, saved.x, saved.y, saved.locked
	window:Place()
end

--- What has to be true of such a window with any settings: it is on the screen, and nothing in it lies on something else or runs out of it.
local function CheckLayout(Check, game, window, why)
	local LUIm, screen, frame = game.LUIm, game.env.UIParent, window.frame
	local function Is(value, what) Check(value, why .. ": " .. what) end
	local left, bottom, right, top = LUIm.GetArea(frame)
	Is(left >= -0.01 and bottom >= -0.01 and right <= screen:GetWidth() + 0.01 and top <= screen:GetHeight() + 0.01,
		("the window is on the screen: %s, %s, %s, %s"):format(left, bottom, right, top))
	local money, first = window.money, math.huge
	if money:IsShown() and (money:GetText() or "") ~= "" then Is(money:GetLeft() >= window.input.frame:GetRight(), "the money is beside the search") end
	for _, tool in ipairs(window.tools) do
		if tool:IsVisible() then
			first = math.min(first, tool:GetLeft())
			Is(tool:GetLeft() >= frame:GetLeft(), "the buttons at the top are in the window")
		end
	end
	for _, text in ipairs({window.title, window.status}) do
		if text:IsShown() and (text:GetText() or "") ~= "" then Is(text:GetRight() <= first, "the title ends before the buttons") end
	end
	for _, header in ipairs(window.headers or {}) do
		if header:IsVisible() then
			local size = select(2, header.text:GetFont())
			Is(header:GetHeight() >= size * 1.3 and header:GetRight() <= frame:GetRight(), "a title of a group has room")
		end
	end
	for button in pairs(window.shown or {}) do
		local number = select(1, button:GetRegions()) and nil
		for _, region in ipairs({button:GetRegions()}) do
			if region.kind == "FontString" and region.layer == "OVERLAY" and region ~= button.Count then number = number or region end
		end
		Is(number:GetStringWidth() <= button:GetWidth(), "a number is not wider than its button")
		Is(button:GetLeft() >= frame:GetLeft() and button:GetRight() <= frame:GetRight(), "a button is in the window")
	end
end

--- What Bags.PaintItem has drawn on a button: {number, red, edge, gray}. The colors of the qualities differ in their red only; `edge` is nil without one.
local function GetLook(button)
	local look = {}
	for _, region in ipairs({button:GetRegions()}) do
		if region.kind == "FontString" and region.layer == "OVERLAY" and not look.number then
			look.number, look.red = tostring(region:GetText() or ""), region.textColor[1]
		elseif region.layer == "BORDER" and region.subLevel == 1 then
			look.edge = region:IsShown() and region.color[1] or nil
		elseif region.kind == "Texture" and region.layer == "ARTWORK" then
			look.gray = region.gray
		end
	end
	return look
end

--- The rows of the section with a title.
local function FindRows(sections, title)
	for _, section in ipairs(sections) do if section.title == title then return section.rows end end
	error("there is no section " .. title, 2)
end

return {GetLook = GetLook, FindRows = FindRows, ITEMS = ITEMS, Link = Link, GetId = GetId, Client = Client, CheckWindow = CheckWindow, CheckLayout = CheckLayout}
