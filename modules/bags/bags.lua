--- The bags: everything the player carries in one window, sorted into groups. This file has the settings, the events and opening and closing.
--- items.lua reads what is in a place, prices.lua what it is worth, groups.lua sorts, buttons.lua has the buttons, window.lua the window,
--- currencies.lua has the line of currencies, favorites.lua has the items the player has marked, equipped.lua the bags that are worn, game.lua follows the bags of the game, lists.lua and options.lua are for the settings.
---
--- The same window also shows what is only remembered about the bank and the other characters, see places.lua, and searches all of it, see elsewhere.lua.
---
--- Sorting is only how the items are shown. LUIm never moves, uses or sells one: every click on an item is handled by the game's own button, and
--- the button that tidies the real bags calls the function of the game for that.
---
--- While the window is closed no item is read.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Sharing = LUIm.Sharing

local C_Timer, CreateFrame, InCombatLockdown, ipairs, issecretvalue, pairs, type, wipe =
	C_Timer, CreateFrame, InCombatLockdown, ipairs, issecretvalue, pairs, type, wipe

---@class LUImBags : LUImModule
---@field window LUImItemWindow? @ made when the bags of the game are taken
---@field taken boolean? @ the bags of the game are hidden, and LUIm shows its own
---@field open boolean?
---@field owner string @ whose items are shown, see places.lua
---@field place "bags"|"bank"
---@field lit (number|string)? @ an item that was chosen in the list of what was found
---@field reveal boolean? @ it has to be brought into sight
---@field unfolded boolean? @ the player has unfolded that list, or folded it; without a choice the settings count
---@field equipped boolean? @ the bags the player wears are shown, see equipped.lua
---@field items LUImItem[] @ every place of the bags, also the empty ones
local Bags = LUIm:NewModule("Bags", {
	title = L["Bags"], desc = L["All bags in one window, sorted into groups, with a search and the prices of the auction house."],
	defaults = {profile = {
		columns = 8, size = 36, space = 5, fontSize = 12, opacity = 0.8, neon = "top",
		edges = "uncommon", itemLevel = false, paleJunk = false, -- see Bags.PaintItem
		order = "usual", priceOf = "stack", tooltip = true,
		groups = {favorite = true, new = true, quest = true, equipment = true, use = true, crafting = true},
		groupOrder = {"new", "quest", "equipment", "use", "crafting", "rest", "keys", "junk", "free"},
		junk = true, free = "one", currencies = true, folded = {}, favorites = {}, -- id of the item -> true
		-- The search beyond what is shown: what it looks through, whether it counts "items" or "places", and whether the list unfolds by "click" or "auto".
		searchElsewhere = true, searchOthers = true, searchBanks = true, searchCount = "items", searchUnfold = "click",
		point = "BOTTOMRIGHT", x = -20, y = 90, locked = false,
	}},
	sharing = {
		groupOrder = Sharing.List(Sharing.Word, 40), folded = Sharing.Map(Sharing.Word, Sharing.Yes), favorites = Sharing.Map(Sharing.Whole, Sharing.Yes),
		-- As on the page: in a narrower window the buttons at the top would have no room.
		columns = Sharing.Range(6, 24), size = Sharing.Range(24, 56), space = Sharing.Range(2, 16), fontSize = Sharing.Range(8, 20),
	},
	options = function(self) return self:CreateSections() end,
	pages = function(self) return self:CreateGroupPages() end,
	-- Left of the minimap, which is in that corner there, and above its lower half. The window comes and goes, so it needs no room of its own on the screen: there is no
	-- `getAreas`, and it is not in the picture of a layout.
	layouts = {compact = {x = -615, y = 217}},
})

Bags.items = {}

local NEEDED = {"C_Container", "C_Item", "C_NewItems", "ContainerFrame1", "ContainerFrameCombinedBags", "ToggleAllBags"}

--- Whether the client has the bags this module is made for.
---@return boolean
function Bags:HasBags()
	for _, name in ipairs(NEEDED) do
		if _G[name] == nil then return false end
	end
	return true
end

-- ####################################################################################################################
-- ##### Places #######################################################################################################
-- ####################################################################################################################

local function GetIndex(name) return _G.Enum.BagIndex and _G.Enum.BagIndex[name] end

--- The bag for reagents only, where the client has one.
Bags.REAGENTS = GetIndex("ReagentBag")
--- Forever has a ring for keys. It is a bag too, but its free places are of no interest.
Bags.KEYS = GetIndex("Keyring")

---@return number[] @ the numbers of the bags the player carries
function Bags.GetCarried()
	local bags = {}
	for bag = 0, _G.NUM_BAG_SLOTS or 4 do bags[#bags + 1] = bag end
	bags[#bags + 1] = Bags.REAGENTS
	local bar = _G.C_ActionBar
	if Bags.KEYS and bar and type(bar.ShouldShowKeyring) == "function" and bar.ShouldShowKeyring() then bags[#bags + 1] = Bags.KEYS end
	return bags
end

-- ####################################################################################################################
-- ##### Reading and Drawing ##########################################################################################
-- ####################################################################################################################

-- By the code of the game nothing in the window is protected: its button has no secure template, and the game itself makes, moves and shows them
-- in a fight. Should a client see that differently, the window waits for the end of the fight instead of causing an error.
local function IsBlocked() return InCombatLockdown() and Bags.window.frame:IsProtected() end

-- Bag -> whether it has to be read again.
local dirty = {}

local function ReadAll()
	local items, free, total = Bags.items, 0, 0
	wipe(items)
	for _, bag in ipairs(Bags.GetCarried()) do
		local from = #items
		local kind = Bags:ReadBag(bag, items, dirty[bag])
		-- Bags for one kind of things only are not counted, as in the dock.
		if kind == 0 and bag ~= Bags.KEYS then
			total = total + #items - from
			for i = from + 1, #items do
				if not items[i].link then free = free + 1 end
			end
		end
	end
	wipe(dirty)
	return free, total
end

--- Bring the window up to date. While the mouse is on them the items keep their places, so that a click never hits another one than the player
--- aimed at.
---@param anew boolean? @ arrange everything, also under the mouse: the player asked for it
function Bags:Refresh(anew)
	if not self.open then return end
	if IsBlocked() then return LUIm:RunOutOfCombat(self.Refresh, self, true) end
	if anew then self:DrawLine() end
	if not self:IsOwn() then return self:DrawPlace() end
	self:LeavePlace()
	local window = self.window
	local free, total = ReadAll()
	local sections = self.Arrange(self.items, self.db.profile)
	self:UnfoldLit(sections)
	self:DrawCurrencies(not anew and window:IsHeld())
	if anew or not window:IsHeld() then window:Draw(sections) else window:Keep(sections) end
	self:LightUp(sections)
	window:SetStatus(L["%d of %d free"]:format(free, total))
	self:PaintEquipped()
	window:FitTitle()
	self:UpdateMoney()
end

local queued = false

local function Run()
	queued = false
	Bags:Refresh()
end

-- Looting and selling change many places at once: they are drawn together, in the next picture. While something else is shown they only stay dirty.
local function Queue()
	if queued or not Bags.open or not Bags:IsOwn() then return end
	queued = true
	C_Timer.After(0, Run)
end

--- Read everything again in the next picture.
function Bags:QueueAll()
	for _, bag in ipairs(self.GetCarried()) do dirty[bag] = true end
	Queue()
end

function Bags:UpdateMoney()
	if not self:IsOwn() then return end
	local money = _G.GetMoney()
	if not issecretvalue(money) then self.window:SetInfo(LUIm.WriteMoney(money), LUIm.WriteMoney(money, true)) end
	self:PlaceMore()
end

-- ####################################################################################################################
-- ##### Events #######################################################################################################
-- ####################################################################################################################

-- An item of the bags the game did not know when it was read.
local function IsMissing(id)
	for _, item in ipairs(Bags.items) do
		if item.id == id and item.link and not item.loaded then return true end
	end
	return false
end

-- Only while the window is open.
local EVENTS = {
	BAG_UPDATE = function(_, bag)
		dirty[bag] = true
		Queue()
	end,
	BAG_UPDATE_DELAYED = function(self) self:PaintEquipped() end,
	BAG_NEW_ITEMS_UPDATED = Bags.QueueAll, QUEST_ACCEPTED = Bags.QueueAll, QUEST_REMOVED = Bags.QueueAll,
	BAG_UPDATE_COOLDOWN = function(self) self:UpdateCooldowns() end,
	ITEM_LOCK_CHANGED = function(self, bag, slot)
		if slot then self:UpdateLock(bag, slot) else self:PaintEquipped() end -- without it the place is one on the body, as those for bags are
	end,
	PLAYER_MONEY = Bags.UpdateMoney,
	CURRENCY_DISPLAY_UPDATE = Queue,
}

-- These also while the bags of the game are not LUIm's, and everything in the window is remembered.
local SHARED_EVENTS = {
	GET_ITEM_INFO_RECEIVED = function(self, id, success)
		if not success then return end
		-- Remembered items are asked for in the same way, by the thousand: the bags are only read again for one of their own.
		if self:IsAwaited(id) and self.taken and IsMissing(id) then self:QueueAll() end
		self:OnSavedLoaded(id)
	end,
	UI_SCALE_CHANGED = function(self) self:Refresh(true) end,
	DISPLAY_SIZE_CHANGED = function(self) self:Refresh(true) end,
}

-- Not the events of the module: turned off in a fight, the window is still there until the end of it, and has to show what is in the bags.
local listener

local function Listen()
	if not listener then
		listener = CreateFrame("Frame")
		listener:SetScript("OnEvent", function(_, event, ...) (EVENTS[event] or SHARED_EVENTS[event])(Bags, ...) end)
	end
	for event in pairs(SHARED_EVENTS) do listener:RegisterEvent(event) end
	if not Bags.taken then return end
	for event in pairs(EVENTS) do listener:RegisterEvent(event) end
end

-- ####################################################################################################################
-- ##### Opening and Closing ##########################################################################################
-- ####################################################################################################################

--- Make the buttons for all places. Runs outside of combat only: what is made in a fight may not be usable in it.
function Bags.PrepareButtons()
	local self = Bags
	if not self.taken then return end
	local more
	for _, bag in ipairs(self.GetCarried()) do
		more = self:CreateButtons(self.window, bag, _G.C_Container.GetContainerNumSlots(bag)) or more
	end
	if more and self.open then self:QueueAll() end
end

--- Open or close the window. Both are called by game.lua, which follows the bags of the game, and by Bags:Find for the command. It opens with the own bags.
---@param open boolean
function Bags:SetOpen(open)
	if not self.window or open == (self.open or false) then return end
	if IsBlocked() then
		LUIm:RunOutOfCombat(function() self:FollowGame() end)
		return
	end
	if open then
		self.open = true
		self:ResetPlace()
		self:AskAgain()
		if self.taken and not InCombatLockdown() then self.PrepareButtons() end
		Listen()
		self:FollowPlaces(true)
		for _, bag in ipairs(self.GetCarried()) do dirty[bag] = true end
		self:ForgetMissingPrices()
		self.window:Show()
		self:Refresh(true)
		LUIm.PlaySound("IG_BACKPACK_OPEN")
	else
		self.window:Hide()
		self.open = nil
		listener:UnregisterAllEvents()
		self:FollowPlaces(false)
		self:ForgetEquipped()
		self:ForgetNew()
		LUIm.PlaySound("IG_BACKPACK_CLOSE")
	end
end

--- Close the window, also where the bags of the game are not LUIm's.
function Bags:Close()
	if self.taken then self:CloseGame() else self:SetOpen(false) end
end

--- A bag was put on, taken off or changed for another one.
function Bags:OnBagsChanged()
	self:QueueAll()
	LUIm:RunOutOfCombat(self.PrepareButtons)
end

-- ####################################################################################################################
-- ##### Window #######################################################################################################
-- ####################################################################################################################

--- From one order to the prices and back, with one click.
---@param module LUImBags|LUImBank @ whose window it is
function Bags.SwitchOrder(module)
	local settings = module.db.profile
	if settings.order == "price" then
		settings.order = module.lastOrder or "usual"
	else
		module.lastOrder, settings.order = settings.order, "price"
	end
	module:Refresh(true)
	LUIm.callbacks:Fire("OptionsChanged")
end

--- The button for it at the top of a window.
---@param window LUImItemWindow
---@param module LUImBags|LUImBank
---@return Button
function Bags.AddOrderTool(window, module)
	return window:AddTool({
		icon = function() return module.db.profile.order == "price" and "gold" or "order" end,
		title = function() return L["Order: %s"]:format(Bags.GetOrderTitle(module.db.profile.order)) end,
		text = function()
			if module.db.profile.order == "price" then return L["Click to leave the order by price."] end
			return L["Click for the most valuable first."]
		end,
		onClick = function() Bags.SwitchOrder(module) end,
	})
end

local function CreateWindow()
	local window = Bags.CreateWindow({
		name = "LUImBags", title = L["Bags"],
		getSettings = function() return Bags.db.profile end,
		close = function() Bags:Close() end,
		change = function() Bags:Refresh(true) end,
		search = function() Bags:OnSearch() end,
	})
	Bags.AddOrderTool(window, Bags)
	if type(_G.C_Container.SortBags) == "function" then
		window:AddTool({
			icon = function() return "tidy" end, title = L["Tidy the bags"],
			text = L["The game sorts the real bags: it moves the items to other places and puts stacks together."],
			hidden = function() return not Bags:IsOwn() end, -- nothing is moved that cannot be seen
			onClick = function() _G.C_Container.SortBags() end,
		})
	end
	Bags.AddMarkTool(window)
	Bags.AddEquippedTool(window)
	return window
end

--- The window, made once. The buttons of the game come later, see Bags.PrepareButtons.
function Bags:PrepareWindow()
	if not self.window then self.window = CreateWindow() end
end

-- ####################################################################################################################
-- ##### Module #######################################################################################################
-- ####################################################################################################################

--- Bring everything up to date after a change of the settings.
function Bags:Update()
	if self.window then
		self.window:Paint()
		self:Refresh(true)
		self:CountElsewhere()
	end
end

function Bags:OnEnable()
	if not self:HasBags() then return end
	self:RegisterEvent("ADDON_LOADED", "OnAddonLoaded")
	self:RegisterEvent("BAG_CONTAINER_UPDATE", "OnBagsChanged")
	self:WatchPrices()
	-- Not during a login: other addons for bags have started by then.
	C_Timer.After(0, function() self:UpdateGame() end)
end

function Bags:OnDisable()
	if not self.taken then return end
	-- In a fight the bags of LUIm stay until it is over: without them there would be none.
	self:UpdateGame()
end

function Bags:OnProfileChanged() self:Update() end
