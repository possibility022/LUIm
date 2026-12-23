--- Reads what the character in play carries, wears and has in the bank, and saves it.
---
--- - What is carried and worn is read when nothing has changed for a moment, and not in a fight.
--- - The bank can only be read while it is open. A tab that has changed is read in the next picture, kept here, and saved together with the rest or when
---   the bank closes. The functions of the client are enough for that: the window of the game is not touched, not even asked.
--- - What was known stays when a place cannot be read, when something in it is secret, and during a loading screen: the client takes the items away
---   before it, without a word, and brings them back in pieces afterwards. A place that had something in it and suddenly has nothing is not believed
---   at once, unless it was seen full before since then. Neither is a place where the client does not know an item yet.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local Bank = LUIm:GetModule("Bank") ---@type LUImBank
local Storage = LUIm:GetModule("Storage") ---@type LUImStorage

local C_Timer, InCombatLockdown, ipairs, issecretvalue, max, next, pairs, tonumber, type, wipe =
	C_Timer, InCombatLockdown, ipairs, issecretvalue, math.max, next, pairs, tonumber, type, wipe

local SETTLE = 1 -- seconds without a change before something is saved
local ARRIVE = 3 -- the same after a login and after a loading screen
local RETRY = 1 -- seconds until something that is not believed is read again
local TRIES = 5 -- that often; after that it is true

-- ####################################################################################################################
-- ##### Links ########################################################################################################
-- ####################################################################################################################

-- After the id a link has: an enchantment, four gems, the suffix and a number for it, then the level and the specialization of the character that looks at
-- it, and then what else makes the item a special one. The two about the character are nothing of the item.
local FIELD = ":[^:]*"
local OF_ITEM = "^(" .. FIELD:rep(7) .. ")" .. FIELD .. FIELD .. "(.*)$"

--- What is saved of a link: the id where there is nothing else to know, a part of the link for other items, and all of it for pets and keystones.
---@param link string
---@return number|string|nil key
function Storage.Pack(link)
	local item = link:match("|H(item:[^|]*)|h") or link:match("^item:[^|]*")
	if not item then return Storage.GetItemID(link) and link or nil end
	local id, rest = item:match("^item:(%d+)(.*)$")
	if not id then return end
	local before, after = rest:match(OF_ITEM)
	if before then rest = before .. "::" .. after end
	if not rest:find("[^:0]") then return tonumber(id) end
	return (("item:" .. id .. rest):gsub(":+$", ""))
end

-- ####################################################################################################################
-- ##### Places #######################################################################################################
-- ####################################################################################################################

-- Add an item to what is in a place. Returns whether the client knows it, or nothing if it is secret.
local function Add(contents, link, id, count)
	if issecretvalue(link) or issecretvalue(id) or issecretvalue(count) then return end
	local key = link and Storage.Pack(link)
	if not Storage.GetItemID(key) then key = Storage.GetItemID(id) end
	-- The client also says 0 for a place without an item. That is no item, and nothing to wait for.
	if not key then return not link and id == 0 end
	contents[key] = (contents[key] or 0) + max(1, count or 1)
	if link then return true end
	_G.C_Item.RequestLoadItemDataByID(id)
	return false
end

-- Add what is in a bag. Returns whether the client knows all of it, or nothing if it cannot be read.
local function ReadBag(contents, bag)
	local container, complete = _G.C_Container, true
	local slots = container.GetContainerNumSlots(bag)
	if issecretvalue(slots) or type(slots) ~= "number" then return end
	for slot = 1, slots do
		local info = container.GetContainerItemInfo(bag, slot)
		if issecretvalue(info) then return end
		if info then
			local known = Add(contents, info.hyperlink, info.itemID, info.stackCount)
			if known == nil then return end
			complete = complete and known
		end
	end
	return complete, slots
end

local function ReadCarried()
	local contents, complete = {}, true
	for _, bag in ipairs(Bags.GetCarried()) do
		local known, slots = ReadBag(contents, bag)
		-- The backpack always has places. Without them the client has no bags at all right now.
		if known == nil or bag == 0 and slots == 0 then return end
		complete = complete and known
	end
	return contents, complete
end

local LAST_WORN = 19

-- Also the tools of professions on Retail: they come behind the rest, before the bags.
local function GetLastWorn()
	local ask = _G.C_Container.ContainerIDToInventoryID
	local first = type(ask) == "function" and ask(1)
	return type(first) == "number" and max(LAST_WORN, first - 1) or LAST_WORN
end

local function ReadWorn()
	local contents, complete = {}, true
	for slot = 0, GetLastWorn() do -- the first one is for arrows
		local link, id = _G.GetInventoryItemLink("player", slot), _G.GetInventoryItemID("player", slot)
		if issecretvalue(link) or link or issecretvalue(id) or id then
			local known = Add(contents, link, id, slot == 0 and _G.GetInventoryItemCount("player", slot) or 1)
			if known == nil then return end
			complete = complete and known
		end
	end
	return contents, complete
end

-- ####################################################################################################################
-- ##### Doubt ########################################################################################################
-- ####################################################################################################################

local seen = {} -- place -> it had something in it since the login, the last loading screen or the opening of the bank
local tries = {} -- place -> how often it was not believed

-- Whether what was read is what is there.
local function IsBelieved(place, contents, complete, before)
	local isEmpty = next(contents) == nil
	if not isEmpty then seen[place] = true end
	if complete and (not isEmpty or seen[place] or not before or next(before) == nil) then
		tries[place] = nil
		return true
	end
	tries[place] = (tries[place] or 0) + 1
	if tries[place] <= TRIES then return false end
	tries[place] = nil
	return true
end

-- ####################################################################################################################
-- ##### Saving #######################################################################################################
-- ####################################################################################################################

local reading = false -- the module listens
local held = false -- there is a loading screen
local atBank = false
local bankBags = {} -- bag of the open bank -> it has to be read again: true at once, "later" when it was not believed, false not at all
local found = {} -- owner -> {time, money?, bags = {[bag] = contents}}, what was read in the bank and is not saved yet

local function Now() return _G.GetServerTime() end

local function SaveBank()
	local changed = false
	for owner, visit in pairs(found) do
		local record = Storage:OpenRecord(owner)
		local isFirst = not record.bankSeen
		for bag, contents in pairs(visit.bags) do changed = Storage:Save(owner, "bank", contents, bag) or changed end
		record.bankSeen, record.money = visit.time, visit.money or record.money
		if isFirst then Storage:OnCharactersChanged() end
	end
	if next(found) then changed = true end -- at least the time is another one
	wipe(found)
	return changed
end

-- With `leaving` there is no second look: only what is whole counts. Returns whether something changed, and whether something was not believed.
local function SaveOwn(leaving)
	local owner, changed, again = Storage:GetOwn(), false, false
	local record = Storage:GetRecord(owner)
	for place, Read in pairs({bags = ReadCarried, worn = ReadWorn}) do
		local contents, complete = Read()
		if contents then
			local believed
			if leaving then
				believed = complete and next(contents) ~= nil
			else
				believed = IsBelieved(place, contents, complete, record and record[place])
			end
			if believed then
				changed = Storage:Save(owner, place, contents) or changed
			else
				again = true
			end
		end
	end
	record = Storage:GetRecord(owner)
	if record then
		local money = _G.GetMoney()
		if not issecretvalue(money) and money ~= record.money then record.money, changed = money, true end
		record.seen, record.class = Now(), LUIm.playerClass
	end
	return changed, again
end

local Touch
local running, touched, wait = false, false, SETTLE
local waiting = false -- for the end of a fight
local arriving = false -- the bags may still be on their way: nothing was read since the login or the loading screen

local function AfterFight()
	waiting = false
	if reading then Touch() end
end

local function Run()
	running = false
	if not reading or held then return end
	if InCombatLockdown() then
		if waiting then return end
		waiting = true
		return LUIm:RunOutOfCombat(AfterFight)
	end
	if touched then return Touch() end
	wait, arriving = SETTLE, false
	local bank = SaveBank()
	local own, again = SaveOwn()
	if bank or own then Storage:Tell() end
	if again then
		running = true
		C_Timer.After(RETRY, Run)
	end
end

-- Something has changed: it is saved when nothing more has come for a moment.
---@param delay number?
Touch = function(delay)
	touched, wait = running, max(wait, delay or 0)
	if running or held or waiting then return end
	running = true
	C_Timer.After(wait, Run)
end

local function Arrive()
	arriving = true
	Touch(ARRIVE)
end

-- The player leaves before the last change has settled: what was mailed right before the logout is gone from here.
local function SaveNow()
	if held or arriving or not (running or waiting) then return end
	if SaveOwn(true) then Storage:Tell() end
end

-- ####################################################################################################################
-- ##### Bank #########################################################################################################
-- ####################################################################################################################

-- The tabs of a bank, or nothing if it cannot be looked into.
local function GetTabs(kind)
	local api = _G.C_Bank
	if type(api.CanViewBank) == "function" and not api.CanViewBank(kind) then return end
	if type(api.FetchBankLockedReason) == "function" and api.FetchBankLockedReason(kind) ~= nil then return end
	local tabs = api.FetchPurchasedBankTabData(kind)
	if not issecretvalue(tabs) and type(tabs) == "table" then return tabs end
end

local function GetBankMoney(kind)
	local api = _G.C_Bank
	if type(api.FetchDepositedMoney) ~= "function" then return end
	local money = api.FetchDepositedMoney(kind)
	if not issecretvalue(money) then return money end
end

-- Read the tabs that have changed, and with `retry` those that were not believed. With `closing` there is no second look, and the client may have taken the
-- items away already: only what has something in it counts. Returns whether something was not believed.
local function ReadBank(kind, owner, retry, closing)
	local tabs = GetTabs(kind)
	if not tabs then return end
	local record = Storage:GetRecord(owner)
	local known, again = record and record.bank or {}, false
	-- Tabs cannot be given back, so an empty list only counts where there were none before.
	if #tabs == 0 and next(known) then return end
	local visit = found[owner] or {bags = {}}
	for _, tab in ipairs(tabs) do
		local bag = tab.ID
		local state = bankBags[bag]
		if state == nil or state == true or retry and state == "later" then
			local contents = {}
			local complete = ReadBag(contents, bag)
			bankBags[bag] = false
			if complete ~= nil then
				local believed
				if closing then
					believed = complete and next(contents) ~= nil
				else
					believed = IsBelieved(bag, contents, complete, visit.bags[bag] or known[bag])
				end
				if believed then
					visit.bags[bag] = contents
				else
					bankBags[bag], again = "later", true
				end
			end
		end
	end
	local money = owner == Storage.ACCOUNT and GetBankMoney(kind) or nil
	if #tabs == 0 or next(visit.bags) or money and record and money ~= record.money then
		visit.time, visit.money = Now(), money
		found[owner] = visit
		Touch()
	end
	return again
end

local queued, retrying = false, false
local Retry

local function RunBank(retry, closing)
	if not atBank or not reading or held then return end
	local kinds = _G.Enum.BankType
	local own = ReadBank(kinds.Character, Storage:GetOwn(), retry, closing)
	local account = Bank:HasWarbandBank() and ReadBank(kinds.Account, Storage.ACCOUNT, retry, closing)
	if (own or account) and not retrying and not closing then
		retrying = true
		C_Timer.After(RETRY, Retry)
	end
end

Retry = function()
	retrying = false
	RunBank(true)
end

local function RunQueued()
	queued = false
	RunBank(false)
end

local function QueueBank()
	if queued or not atBank then return end
	queued = true
	C_Timer.After(0, RunQueued)
end

local function HasBank()
	return type(_G.C_Bank) == "table" and type(_G.C_Bank.FetchPurchasedBankTabData) == "function" and _G.Enum.BankType ~= nil
end

-- Whether a bank is open already, when the player turns this on during a visit.
local function IsAtBank()
	local manager, kinds = _G.C_PlayerInteractionManager, _G.Enum.PlayerInteractionType
	if not manager or type(manager.IsInteractingWithNpcOfType) ~= "function" or not kinds then return false end
	for _, name in ipairs({"Banker", "CharacterBanker", "AccountBanker"}) do
		if kinds[name] and manager.IsInteractingWithNpcOfType(kinds[name]) then return true end
	end
	return false
end

local function ForgetBank()
	for bag in pairs(bankBags) do seen[bag], tries[bag] = nil, nil end
	wipe(bankBags)
end

local function OpenBank()
	if not HasBank() then return end
	ForgetBank()
	atBank = true
	QueueBank()
end

local function SaveVisit()
	if SaveBank() then Storage:Tell() end
end

-- What was read last is saved at once: the player may be gone in a moment.
local function CloseBank()
	if not atBank then return end
	if queued then RunBank(false, true) end -- something changed in this very picture
	atBank = false
	ForgetBank()
	LUIm:RunOutOfCombat(SaveVisit)
end

-- ####################################################################################################################
-- ##### Events #######################################################################################################
-- ####################################################################################################################

local function OnChange() Touch() end

local function OnTabsChanged()
	if atBank then
		for bag in pairs(bankBags) do bankBags[bag] = true end
		QueueBank()
	end
	Touch()
end

local function OnLeaveWorld()
	CloseBank()
	SaveNow()
	held = true
	wipe(seen)
	wipe(tries)
end

local function OnEnterWorld()
	held = false
	Arrive()
end

local EVENTS = {
	BAG_UPDATE = function(_, _, bag)
		if bankBags[bag] ~= nil then
			bankBags[bag] = true
			QueueBank()
		else
			Touch()
		end
	end,
	BAG_CONTAINER_UPDATE = OnTabsChanged, BANK_TABS_CHANGED = OnTabsChanged, PLAYERBANKSLOTS_CHANGED = OnTabsChanged,
	PLAYER_EQUIPMENT_CHANGED = OnChange, PLAYER_MONEY = OnChange,
	ACCOUNT_MONEY = function() QueueBank() end,
	BANKFRAME_OPENED = OpenBank, BANKFRAME_CLOSED = CloseBank,
	LOADING_SCREEN_ENABLED = OnLeaveWorld, PLAYER_LEAVING_WORLD = OnLeaveWorld,
	LOADING_SCREEN_DISABLED = OnEnterWorld, PLAYER_ENTERING_WORLD = OnEnterWorld,
	-- A visit that ended in a fight.
	PLAYER_LOGOUT = function()
		SaveBank()
		SaveNow()
	end,
}

--- Something was forgotten: what can be read now is read again, all of it. A bank must not be known by the one tab that changes next.
---@param owner string? @ only this one was forgotten
function Storage:ReadAgain(owner)
	if owner then found[owner] = nil else wipe(found) end
	if not reading then return end
	OnTabsChanged()
end

--- Listen, or not, as the settings say.
function Storage:UpdateReader()
	local wanted = self.enabled and self.db.profile.remember
	if not wanted then return self:StopReader() end
	if not reading then
		reading, held = true, false
		for event, handler in pairs(EVENTS) do self:RegisterEvent(event, handler) end
		Arrive()
		if IsAtBank() then OpenBank() end
	end
end

function Storage:StopReader()
	if not reading then return end
	local changed = SaveBank()
	reading, atBank = false, false
	if changed then self:Tell() end
	ForgetBank()
	for event in pairs(EVENTS) do self:UnregisterEvent(event) end
end
