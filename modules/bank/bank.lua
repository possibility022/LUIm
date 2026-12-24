--- The bank: everything in it in one window like the one of the bags, sorted into groups. This file has the settings, reads the bank and follows the window
--- of the game; window.lua draws, places.lua has the places for bags and what else the player can do with the bank itself, game.lua hides the window of the
--- game, options.lua is the page in the settings.
---
--- Where the client has a bank of the warband, on Retail, the window of the game stands beside this one. Where it has none, in Forever, it is only
--- hidden, see game.lua: `Bank.taken`.
---
--- How a click finds its way. A right click on an item in the bags, and on one in this window, ends in the code of the game with
--- `C_Container.UseContainerItem(bag, slot, nil, BankFrame:GetActiveBankType())`: with a bank open the item is put into it or taken out, otherwise it
--- is used. For that **every** click on an item, everywhere, reads `BankFrame:IsShown()`, `BankFrame.BankPanel`, `BankPanel:IsShown()` and the field
--- `BankPanel.bankType`. If an addon has caused one of these fields to be written, the click counts as one of the addon, and items cannot be used any
--- more until a `/reload`. `bankType` is written by `BankPanel:SetBankType`, which runs when the window of the game is shown and at a click on its tabs. So:
---
--- - Never call `SetBankType`, `SetTab`, `SelectTab` or `Reset` of these frames, and never show, hide or move them: showing runs their scripts, and
---   those write the fields. That is why the window of the game decides which bank is shown and where a right click puts something. LUIm asks it, which
---   writes nothing, and hears of a change through `hooksecurefunc`. The one exception is in game.lua: it is laid under a hidden frame while it is closed.
--- - Buying tabs, money, depositing everything and tidying stay in the window of the game, with its questions. Where that one is hidden, places.lua has what
---   the player needs of it. LUIm moves, buys and tidies nothing without a click.
--- - Before something that could still be given back to a vendor is put into the bank of the warband, the window of the game asks. The buttons of
---   LUIm's window would not, see UpdateShield in window.lua.
---
--- While another addon for bags is on nothing of this happens, not even the hook.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Sharing = LUIm.Sharing
local Bags = LUIm:GetModule("Bags") ---@type LUImBags

local C_Timer, hooksecurefunc, InCombatLockdown, ipairs, issecretvalue, pairs, type, wipe =
	C_Timer, hooksecurefunc, InCombatLockdown, ipairs, issecretvalue, pairs, type, wipe

---@class LUImBank : LUImModule
---@field window LUImItemWindow? @ made at the first visit
---@field kind number? @ the bank the window of the game shows, see Enum.BankType; nothing away from the bank
---@field tab number? @ the only tab that is shown, as the number of its bag; otherwise all of them
---@field dismissed boolean? @ the player has closed the window, and it stays closed for this visit
---@field open boolean?
---@field taken boolean? @ the window of the game is hidden, and there is only this one, see game.lua
---@field left boolean? @ LUIm has ended the visit, and the window of the game does not know it yet
local Bank = LUIm:NewModule("Bank", {
	title = L["Bank"], desc = L["All tabs of the bank in one window, sorted into groups like the bags, with a search."],
	defaults = {profile = {
		columns = 12, size = 36, space = 5, height = 500, fontSize = 12, opacity = 0.8, neon = "top",
		edges = "uncommon", itemLevel = false, paleJunk = false,
		order = "usual", priceOf = "stack",
		-- Nothing in a bank is new, and there are no keys.
		groups = {favorite = false, new = false, quest = true, equipment = true, use = true, crafting = true},
		groupOrder = {"new", "quest", "equipment", "use", "crafting", "rest", "keys", "junk", "free"},
		junk = true, free = "one", folded = {},
		window = "luim", -- or "game": its window is there too. It only counts where there is a choice, see Bank:HasChoice
		-- To the right of the window of the game, which is wider on Retail, and its tabs. Where that one is hidden, see Bank:GetDefaultPlace.
		point = "TOPLEFT", x = LUIm.IsRetail and 810 or 640, y = -116, locked = false,
	}},
	sharing = {
		groupOrder = Sharing.List(Sharing.Word, 40), folded = Sharing.Map(Sharing.Word, Sharing.Yes),
		columns = Sharing.Range(6, 24), size = Sharing.Range(24, 56), space = Sharing.Range(2, 16), height = Sharing.Range(200, 1400), fontSize = Sharing.Range(8, 20),
	},
	options = function(self) return self:CreateSections() end,
	pages = function(self) return self:CreatePages() end,
	-- The window comes and goes, so it needs no room of its own on the screen.
})

--- Whether the client has the bank this module is made for: one with tabs.
---@return boolean
function Bank:HasBank()
	local api, frame, panel = _G.C_Bank, _G.BankFrame, _G.BankPanel
	return Bags:HasBags() and _G.Enum.BankType ~= nil and type(api) == "table" and type(api.FetchPurchasedBankTabData) == "function"
		and frame ~= nil and type(frame.GetActiveBankType) == "function" and panel ~= nil and type(panel.SetBankType) == "function"
end

--- Whether there is a bank of the warband at all. Everything that names it to the player asks here.
---
--- `Enum.BankType.Account` is in both clients, and `C_Bank.CanViewBank` only answers at a banker, where the game asks it for the tabs of its own window. So
--- away from there it counts which client it is: Retail has this bank, Forever does not.
---@return boolean
function Bank:HasWarbandBank()
	local api, kinds = _G.C_Bank, _G.Enum.BankType
	if type(api) ~= "table" or not kinds or kinds.Account == nil then return false end
	return LUIm.IsRetail or type(api.CanViewBank) == "function" and api.CanViewBank(kinds.Account) == true
end

--- Why there is only the window of the game.
---@return string? reason @ for the player
function Bank:GetObstacle()
	if not self:HasBank() then return L["This game has another bank than the one this module is made for."] end
	if Bags.taken then return end
	return L["The bank of LUIm needs the bags of LUIm."] .. " " .. (Bags:GetObstacle() or L["They are turned off."])
end

-- ####################################################################################################################
-- ##### Reading ######################################################################################################
-- ####################################################################################################################

-- Bag -> whether it has to be read again. What was not read during this visit is not in here.
local dirty = {}

--- Read a bank. This is also for whoever wants to remember it: the callback "BankChanged" says when there is something new, at the beginning of a visit
--- and after changes, at most once in a picture.
---
--- Nothing is returned for a bank that cannot be read, which is not the same as an empty one. The items are those of the places, see
--- Bags:GetPlace: they change with the next reading.
---@param kind number @ see Enum.BankType
---@return LUImItem[]? items @ every place, also the empty ones
---@return table[]? tabs @ {ID = bag, name, icon, ...}, as the game describes them
function Bank:ReadBank(kind)
	local api = _G.C_Bank
	if not self.kind or type(api.FetchBankLockedReason) == "function" and api.FetchBankLockedReason(kind) ~= nil then return end
	local tabs = api.FetchPurchasedBankTabData(kind)
	if issecretvalue(tabs) or type(tabs) ~= "table" then return end
	local items = {}
	for _, tab in ipairs(tabs) do
		Bags:ReadBag(tab.ID, items, dirty[tab.ID] ~= false)
		dirty[tab.ID] = false
	end
	return items, tabs
end

-- ####################################################################################################################
-- ##### Drawing ######################################################################################################
-- ####################################################################################################################

-- As with the bags: by the code of the game nothing here is protected. Should a client see that differently, it waits. So does the first visit, because
-- buttons are not made in a fight; but not where this is the only window: there the items come after the fight.
local function IsBlocked()
	if not InCombatLockdown() then return false end
	if not Bank.window then return not Bank.taken end
	return Bank.window.frame:IsProtected()
end

local waiting = false

local function AfterCombat()
	if waiting then return end
	waiting = true
	LUIm:RunOutOfCombat(function()
		waiting = false
		Bank:FollowGame()
		Bank:Refresh(true)
	end)
end

-- What the window shows of the bank: one tab or all, and only what is searched for.
local function Choose(self, items, tabs)
	local shown, free, total, search = {}, 0, 0, self.window.search
	local wanted
	for _, tab in ipairs(tabs) do
		if tab.ID == self.tab then wanted = tab.ID end
	end
	self.tab = wanted
	for _, item in ipairs(items) do
		if not wanted or item.bag == wanted then
			total = total + 1
			if not item.link then free = free + 1 end
			if Bags.Matches(item, search) then shown[#shown + 1] = item end
		end
	end
	return shown, free, total
end

-- The buttons are made for what is shown only: a bank can have a thousand places.
local function PrepareButtons(window, sections)
	for _, section in ipairs(sections) do
		for _, item in ipairs(section.items) do
			if not Bags.GetButton(item) then
				if InCombatLockdown() then return AfterCombat() end
				Bags.CreateButton(window, item)
			end
		end
	end
end

--- Bring the window up to date. While the mouse is on them the items keep their places, as in the bags.
---@param anew boolean? @ arrange everything, also under the mouse: the player asked for it
function Bank:Refresh(anew)
	if not self.open then return end
	if IsBlocked() then return AfterCombat() end
	local window = self.window
	local items, tabs = self:ReadBank(self.kind)
	local shown, free, total = Choose(self, items or {}, tabs or {})
	self.items = shown
	local sections = Bags.Arrange(shown, self.db.profile)
	PrepareButtons(window, sections)
	self:DrawTabs(items or {}, tabs or {})
	local arrange = anew or not window:IsHeld()
	if arrange then window:Draw(sections) else window:Keep(sections) end
	window:SetStatus(total > 0 and L["%d of %d free"]:format(free, total) or "")
	self:Explain(items ~= nil, tabs and #tabs or 0, #sections)
	if arrange and #sections == 0 then window:Draw(sections, window.empty:GetStringHeight() + 20) end -- a narrow window needs several lines for that
	self:UpdateMoney()
	self:UpdateShield()
end

--- The money of the warband. What the player carries is in the window of the bags.
function Bank:UpdateMoney()
	if not self.open then return end
	local api, text, short = _G.C_Bank, "", nil
	if self.kind == _G.Enum.BankType.Account and type(api.FetchDepositedMoney) == "function" then
		local money = api.FetchDepositedMoney(self.kind)
		if issecretvalue(money) then return end
		text, short = LUIm.WriteMoney(money or 0), LUIm.WriteMoney(money or 0, true)
	end
	self.window:SetInfo(text, short)
end

-- ####################################################################################################################
-- ##### Following the Game ###########################################################################################
-- ####################################################################################################################

local queued = false
local changed = false -- since the last picture, something in a bank

local function Run()
	queued = false
	Bank:FollowAll()
end

-- Many things change at once when a bank is opened or items are moved: they are handled together, in the next picture. By then the window of the game
-- is open or closed too, whoever hears of it first.
local function Queue()
	if queued or not Bank.enabled then return end
	queued = true
	C_Timer.After(0, Run)
end

-- A tab was bought, or a bag was put into it: places can come and go.
local function OnTabsChanged()
	wipe(dirty)
	changed = true
	Queue()
end

-- The game now knows an item: places with it that were read before that are read again.
local function ReadLate(id)
	for bag, again in pairs(dirty) do
		if not again then
			for slot = 1, _G.C_Container.GetContainerNumSlots(bag) do
				local item = Bags:GetPlace(bag, slot)
				if item.id == id and not item.loaded then
					dirty[bag], changed = true, true
					Queue()
					break
				end
			end
		end
	end
end

-- Only during a visit.
local EVENTS = {
	BAG_UPDATE = function(_, _, bag)
		if dirty[bag] == nil then return end -- a bag the player carries
		dirty[bag], changed = true, true
		Queue()
	end,
	BANK_TABS_CHANGED = OnTabsChanged, BANK_TAB_SETTINGS_UPDATED = OnTabsChanged, BAG_CONTAINER_UPDATE = OnTabsChanged,
	-- Another bag in a place for one. The items in it are told about by the others.
	PLAYERBANKSLOTS_CHANGED = function()
		if not Bank.taken then return end
		changed = true
		Queue()
	end,
	ITEM_LOCK_CHANGED = function(self, _, bag, slot)
		-- How the game names the place of a bag here is not known, so all of them are looked at. There are few.
		if slot and dirty[bag] ~= nil then Bags:UpdateLock(bag, slot) else self:UpdatePlaceLocks() end
	end,
	GET_ITEM_INFO_RECEIVED = function(_, _, id, success)
		-- Also items that are not shown: they may be a moment later.
		if success then ReadLate(id) end
	end,
	ACCOUNT_MONEY = "UpdateMoney",
	CURSOR_CHANGED = "UpdateShield",
	UI_SCALE_CHANGED = function(self) self:Refresh(true) end,
	DISPLAY_SIZE_CHANGED = function(self) self:Refresh(true) end,
}

local hooked = false

local function Arrive(self)
	wipe(dirty)
	changed = true
	for event, handler in pairs(EVENTS) do self:RegisterEvent(event, handler) end
	if self.taken then self:BeginVisit() end
	if hooked or self.taken then return end -- the bank never changes in a window that is hidden
	hooked = true
	hooksecurefunc(_G.BankPanel, "SetBankType", Queue)
end

local function Leave(self)
	for event in pairs(EVENTS) do self:UnregisterEvent(event) end
	wipe(dirty)
	changed = false
	self.dismissed, self.items = nil, nil
	if self.taken then self:EndVisit() end
end

-- The bank that is open in the window of the game.
local function GetGameKind()
	if not Bank.enabled or not Bags.taken or Bank.left then return end
	local frame = _G.BankFrame
	return frame:IsShown() and frame:GetActiveBankType() or nil
end

--- Open or close the window, show the bank that the window of the game shows, and what has changed in it.
function Bank:FollowGame()
	if not self:HasBank() then return end
	local kind, before = GetGameKind(), self.kind
	self.kind = kind
	if kind ~= before then self.tab = nil end
	if kind and not before then Arrive(self) elseif before and not kind then Leave(self) end
	self:SetOpen(kind ~= nil and not self.dismissed)
	if not kind then return end
	local another = kind ~= before
	if self.open and another then self.window.scroll:ScrollTo(0) end
	if another or changed then self:Refresh(another) end
	if changed then
		changed = false
		LUIm.callbacks:Fire("BankChanged")
	end
end

--- The same, and take the window of the game or give it back if that is due.
function Bank:FollowAll()
	self:FollowGame()
	self:UpdateGame()
end

---@param open boolean
function Bank:SetOpen(open)
	if open == (self.open or false) then return end
	if IsBlocked() then return AfterCombat() end
	if open then
		self.window = self.window or self:CreateWindow()
		self.open = true
		self.window:Show()
	else
		self.open = nil
		self.window:Hide()
	end
end

--- The player closes the window. If the one of the game is there it stays, and with it the visit.
function Bank:Dismiss()
	if self.taken then
		self.left = true
		return self:FollowGame()
	end
	self.dismissed = true
	self:SetOpen(false)
end

--- The player looks for this bank in the bags. If it is open, bring the window with it to the front, also one that was closed during this visit.
---@param kind number @ see Enum.BankType
---@param search string @ what is searched for in the bags
---@return boolean there
function Bank:ComeForward(kind, search)
	if not self.kind or self.kind ~= kind then return false end
	self.dismissed, self.tab = nil, nil -- the search is for all of it
	self:SetOpen(true)
	if not self.open then return false end
	if self.window.input:GetText() ~= search then
		self.window.input:SetValue(search, true)
		self.window:Search(search)
	else
		self:Refresh(true)
	end
	self.window.frame:Raise()
	return true
end

-- ####################################################################################################################
-- ##### Module #######################################################################################################
-- ####################################################################################################################

--- Bring everything up to date after a change of the settings.
function Bank:Update()
	self:UpdateGame()
	if not self.window then return end
	self.window:Paint()
	self:Refresh(true)
end

local function IsBanker(kind)
	local kinds = _G.Enum.PlayerInteractionType
	return kinds ~= nil and kind ~= nil and (kind == kinds.Banker or kind == kinds.CharacterBanker or kind == kinds.AccountBanker)
end

function Bank:OnEnable()
	if not self:HasBank() then return end
	LUIm.RegisterCallback(self, "ColorsChanged", "Update")
	LUIm.RegisterCallback(self, "FavoritesChanged", function() self:Refresh() end)
	LUIm.RegisterCallback(self, "BagsChanged", "FollowAll") -- the ones of LUIm came or went
	-- By these the game opens and closes its own window. They come for vendors and mailboxes too, but asking the window costs nothing.
	self:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, _, kind)
		if IsBanker(kind) then self.left = nil end -- the next visit
		Queue()
	end)
	self:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", Queue)
	self:FollowAll()
end

function Bank:OnDisable() self:FollowAll() end

function Bank:OnProfileChanged()
	self:FitPlace()
	self:Update()
end
