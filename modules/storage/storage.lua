--- All items: what every character of the account carries, wears and has in the bank, and the bank of the warband. This file has the settings and what is
--- saved. reader.lua reads what the character in play has, tooltip.lua writes the numbers into the tooltips, window.lua is the window to look at all of it
--- and to search it, options.lua has the page in the settings.
---
--- It only reads and uses none of LUIm's own windows for that, so it works beside any other addon for bags. Nothing here can move or use an item.
---
--- What is saved is in the part of the database for the whole account, not in a profile: a change, a reset or a copy of the profile leaves it alone.
---
---   global.characters["Name - Realm"] = {class, seen, money, bags = contents, worn = contents, bank = {[bag] = contents}, bankSeen}
---   global.account = {money, bank = {[bag] = contents}, bankSeen}
---
--- `contents` is {[key] = number of them}. The key is the id of the item, or a part of its link if there is more to know about it, see reader.lua. Without
--- `bags` or `bankSeen` nothing is known, which is not the same as nothing in it. The file can come from an earlier version or be damaged: everything is
--- checked once, when it is first needed, and what does not fit is dropped.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local huge, pairs, sort, tonumber, type = math.huge, pairs, table.sort, tonumber, type

---@class LUImStorage : LUImModule
---@field window LUImItemWindow? @ made when it is first opened
---@field revision number @ another one after every change of what is saved
local Storage = LUIm:NewModule("Storage", { -- first it was called "What Is Where"
	title = L["All Items"],
	desc = L["What all your characters have, in the tooltips and in a window with a search."],
	defaults = {profile = {
		remember = true, own = true, others = true,
		columns = 12, size = 36, space = 5, height = 420, fontSize = 12, opacity = 0.8, neon = "top",
		order = "usual", priceOf = "stack",
		groups = {favorite = false, new = false, quest = true, equipment = true, use = true, crafting = true},
		groupOrder = {"quest", "equipment", "use", "crafting", "rest", "keys", "junk"},
		junk = true, free = "none", folded = {},
		point = "CENTER", x = 0, y = 60, locked = false,
	}},
	options = function(self) return self:CreateSections() end,
	-- The window comes and goes, so it needs no room of its own on the screen.
})

Storage.revision = 0

--- The owner of the bank of the warband. The names of characters are "Name - Realm".
Storage.ACCOUNT = "account"
local ACCOUNT = Storage.ACCOUNT

--- Whether the client has what this module reads.
---@return boolean
function Storage:HasItems()
	local container, item = _G.C_Container, _G.C_Item
	return type(container) == "table" and type(container.GetContainerItemInfo) == "function" and type(item) == "table"
		and type(item.GetItemInfoInstant) == "function" and type(_G.GetInventoryItemLink) == "function"
end

-- ####################################################################################################################
-- ##### Items ########################################################################################################
-- ####################################################################################################################

--- A pet in a cage: the link is the one of the pet, and all of them are the same item.
Storage.CAGE = 82800

--- The id of the item behind a saved key, or nothing if it is none.
---@param key any
---@return number?
local function GetItemID(key)
	if type(key) == "number" then return key > 0 and key < huge and key or nil end
	if type(key) ~= "string" then return end
	local id = key:match("^item:(%d+)") or key:match("|Hkeystone:(%d+)")
	if id then return GetItemID(tonumber(id)) end
	return key:find("|Hbattlepet:", 1, true) and Storage.CAGE or nil
end
Storage.GetItemID = GetItemID

-- ####################################################################################################################
-- ##### Checking #####################################################################################################
-- ####################################################################################################################

local function Number(value) return type(value) == "number" and value >= 0 and value < huge and value or nil end

local function CheckContents(contents)
	if type(contents) ~= "table" then return end
	for key, count in pairs(contents) do
		if not GetItemID(key) or not Number(count) or count < 1 then contents[key] = nil end
	end
	return contents
end

local function CheckBank(record)
	record.money, record.bankSeen = Number(record.money), Number(record.bankSeen)
	if type(record.bank) ~= "table" then record.bank = nil end
	for bag, contents in pairs(record.bank or {}) do
		if type(bag) ~= "number" or not CheckContents(contents) then record.bank[bag] = nil end
	end
	-- Something was read, but not when.
	if record.bank and not record.bankSeen then record.bankSeen = 0 end
end

local function CheckCharacter(name, record)
	if type(name) ~= "string" or name == ACCOUNT or type(record) ~= "table" then return end
	CheckBank(record)
	record.seen, record.class = Number(record.seen), type(record.class) == "string" and record.class or nil
	record.bags, record.worn = CheckContents(record.bags), CheckContents(record.worn)
	return record
end

-- ####################################################################################################################
-- ##### Data #########################################################################################################
-- ####################################################################################################################

local data -- the part of the database, once it was checked
-- id -> {[owner] = how many in all places}. Made once and then changed together with the data, so that a tooltip only has to look one thing up.
local index = {}

local function Count(contents, owner, sign)
	for key, count in pairs(contents) do
		local id = GetItemID(key)
		local owners = index[id]
		if not owners then
			owners = {}
			index[id] = owners
		end
		local sum = (owners[owner] or 0) + sign * count
		owners[owner] = sum > 0 and sum or nil
	end
end

local function CountRecord(record, owner, sign)
	if record.bags then Count(record.bags, owner, sign) end
	if record.worn then Count(record.worn, owner, sign) end
	for _, contents in pairs(record.bank or {}) do Count(contents, owner, sign) end
end

local function GetData()
	if data then return data end
	data = Storage.db.global
	if type(data) ~= "table" then
		data = {}
		Storage.db.sv.global = data
	end
	if type(data.characters) ~= "table" then data.characters = {} end
	for name, record in pairs(data.characters) do
		if CheckCharacter(name, record) then CountRecord(record, name, 1) else data.characters[name] = nil end
	end
	if type(data.account) ~= "table" then data.account = {} end
	CheckBank(data.account)
	CountRecord(data.account, ACCOUNT, 1)
	return data
end

--- The character in play.
---@return string
function Storage:GetOwn() return LUIm.db.keys.char end

--- What is saved about a character or the account. It is only to be read.
---@param owner string
---@return table?
function Storage:GetRecord(owner)
	local saved = GetData()
	if owner == ACCOUNT then return saved.account end
	return saved.characters[owner]
end

--- How many of an item everybody has.
---@param id number
---@return table<string, number>? owners @ only to be read
function Storage:GetCounts(id)
	GetData()
	return index[id]
end

--- The known characters: the one in play first, then by name.
---@return string[]
function Storage:GetCharacters()
	local names, own = {}, self:GetOwn()
	for name in pairs(GetData().characters) do names[#names + 1] = name end
	sort(names, function(a, b)
		if (a == own) ~= (b == own) then return a == own end
		return a < b
	end)
	return names
end

--- The name of a character without the realm, if no other one has the same.
---@param owner string
---@return string
function Storage:GetName(owner)
	if owner == ACCOUNT then return L["Warband bank"] end
	local name = owner:match("^(.-) %- ")
	if not name then return owner end
	for other in pairs(GetData().characters) do
		if other ~= owner and other:match("^(.-) %- ") == name then return owner end
	end
	return name
end

--- The color of its class.
---@param owner string
---@return number r, number g, number b
function Storage:GetNameColor(owner)
	local record = self:GetRecord(owner)
	return LUIm:GetColor(record and record.class)
end

--- What is in a place. The tabs of a bank are put together.
---@param owner string
---@param place "bags"|"worn"|"bank"
---@return table<number|string, number>? contents @ only to be read. Nothing if it is not known, which is not the same as empty
---@return number? time @ of the last look, 0 if that is not known
function Storage:GetContents(owner, place)
	local record = self:GetRecord(owner)
	if not record then return end
	if place ~= "bank" then return record[place], record.seen or 0 end
	if not record.bankSeen then return end
	local all = {}
	for _, contents in pairs(record.bank or {}) do
		for key, count in pairs(contents) do all[key] = (all[key] or 0) + count end
	end
	return all, record.bankSeen
end

-- ####################################################################################################################
-- ##### Changing #####################################################################################################
-- ####################################################################################################################

local function IsSame(a, b)
	for key, count in pairs(a) do
		if b[key] ~= count then return false end
	end
	for key in pairs(b) do
		if a[key] == nil then return false end
	end
	return true
end

--- Tell everybody that something else is saved now.
function Storage:Tell()
	self.revision = self.revision + 1
	LUIm.callbacks:Fire("StorageChanged")
end

--- The record of the character in play or of the account, to write into. It is made if there is none.
---@param owner string
---@return table
function Storage:OpenRecord(owner)
	local record = self:GetRecord(owner)
	if not record then
		record = {class = LUIm.playerClass}
		GetData().characters[owner] = record
		self:OnCharactersChanged()
	end
	return record
end

--- Save what is in a place.
---@param owner string
---@param place "bags"|"worn"|"bank"
---@param contents table<number|string, number> @ belongs to the database from now on
---@param bag number? @ of the bank
---@return boolean changed
function Storage:Save(owner, place, contents, bag)
	local record = self:OpenRecord(owner)
	local holder, name = record, place
	if place == "bank" then
		record.bank = record.bank or {}
		holder, name = record.bank, bag
	end
	local before = holder[name]
	if before and IsSame(before, contents) then return false end
	if before then Count(before, owner, -1) end
	Count(contents, owner, 1)
	holder[name] = contents
	return true
end

--- Forget a character, or the bank of the warband.
---@param owner string
function Storage:Forget(owner)
	local saved, record = GetData(), self:GetRecord(owner)
	if not record then return end
	CountRecord(record, owner, -1)
	if owner == ACCOUNT then saved.account = {} else saved.characters[owner] = nil end
	self:ReadAgain(owner)
	self:Tell()
	self:OnCharactersChanged()
end

function Storage:ForgetAll()
	local saved = GetData()
	saved.characters, saved.account = {}, {}
	index = {}
	self:ReadAgain()
	self:Tell()
	self:OnCharactersChanged()
end

-- ####################################################################################################################
-- ##### Module #######################################################################################################
-- ####################################################################################################################

--- Bring everything up to date after a change of the settings.
function Storage:Update()
	if not self.enabled then return end
	self:UpdateReader()
	self:UpdateWindow()
end

function Storage:OnEnable()
	if not self:HasItems() then return end
	LUIm.RegisterCallback(self, "ColorsChanged", "Update")
	self:HookTooltip()
	self:UpdateReader()
end

function Storage:OnDisable()
	self:StopReader()
	self:Close()
end

function Storage:OnProfileChanged() if self:HasItems() then self:Update() end end
