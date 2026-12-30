--- The currencies the player keeps an eye on, for the dock and the window of the bags. The game limits its own choice, "Show on Backpack", to what
--- fits on its backpack, which is one in a narrow window. So LUIm has a choice of its own beside it: what the game shows there is shown here too,
--- and any other currency can be added, or one of those left out.
---
--- Nothing of the game is changed: its currency list is only read.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local ipairs, issecretvalue, next, pairs, sort, type, wipe = ipairs, issecretvalue, next, pairs, table.sort, type, wipe

---@class LUImCurrency
---@field id number?
---@field name string
---@field quantity number
---@field icon number?

local Currencies = {}
LUIm.Currencies = Currencies

-- Id of a currency -> true or false, where the player wants it another way than the game has it.
LUIm.defaults.profile.currencies = {}
LUIm.Sharing.core.currencies = LUIm.Sharing.Map(LUIm.Sharing.Whole, function(value)
	if type(value) == "boolean" then return value end
end)

local function Has(name)
	local api = _G.C_CurrencyInfo
	return api ~= nil and type(api[name]) == "function"
end

--- Whether the client has currencies to show.
---@return boolean
function Currencies.IsAvailable() return Has("GetBackpackCurrencyInfo") end

local function IsReadable(name, quantity)
	return not issecretvalue(name) and not issecretvalue(quantity) and name ~= nil and quantity ~= nil
end

--- What is shown now: first what the game shows on the backpack, then what the player has added.
---@return LUImCurrency[]
function Currencies.GetShown()
	local list, seen = {}, {}
	if not Currencies.IsAvailable() then return list end
	local choice = LUIm.db.profile.currencies
	local index = 1
	local info = _G.C_CurrencyInfo.GetBackpackCurrencyInfo(index)
	while info do
		local id = info.currencyTypesID
		if id then seen[id] = true end
		if (not id or choice[id] ~= false) and IsReadable(info.name, info.quantity) then
			list[#list + 1] = {id = id, name = info.name, quantity = info.quantity, icon = info.iconFileID}
		end
		index = index + 1
		info = _G.C_CurrencyInfo.GetBackpackCurrencyInfo(index)
	end
	if not Has("GetCurrencyInfo") then return list end
	local added = {}
	for id, wanted in pairs(choice) do
		if wanted and not seen[id] then added[#added + 1] = id end
	end
	sort(added)
	for _, id in ipairs(added) do
		-- A currency this character has never seen may have no name.
		local currency = _G.C_CurrencyInfo.GetCurrencyInfo(id)
		if currency and IsReadable(currency.name, currency.quantity) and currency.name ~= "" then
			list[#list + 1] = {id = id, name = currency.name, quantity = currency.quantity, icon = currency.iconFileID}
		end
	end
	return list
end

-- What the currency window of the game lists, without its headings. What is below a folded heading is not there.
local function GetKnown()
	local list = {}
	if not Has("GetCurrencyListSize") or not Has("GetCurrencyListInfo") then return list end
	for i = 1, _G.C_CurrencyInfo.GetCurrencyListSize() do
		local info = _G.C_CurrencyInfo.GetCurrencyListInfo(i)
		if info and not info.isHeader and info.currencyID then list[#list + 1] = info end
	end
	return list
end

local function Changed()
	LUIm.callbacks:Fire("CurrenciesChanged")
end

--- Show a currency or not.
---@param id number
---@param shown boolean
---@param inGame boolean @ whether the game shows it on the backpack
function Currencies.Set(id, shown, inGame)
	local choice = LUIm.db.profile.currencies
	if shown == inGame then choice[id] = nil else choice[id] = shown end
	Changed()
end

--- The section of a settings page with the choice.
---@param rows table[]? @ rows that come before the currencies
---@return table section
function Currencies.CreateSection(rows)
	rows = rows or {}
	local known = GetKnown()
	for _, info in ipairs(known) do
		local id = info.currencyID
		local function InGame()
			for _, now in ipairs(GetKnown()) do
				if now.currencyID == id then return now.isShowInBackpack == true end
			end
			return info.isShowInBackpack == true
		end
		rows[#rows + 1] = {
			kind = "toggle", name = info.name,
			get = function()
				local wanted = LUIm.db.profile.currencies[id]
				if wanted == nil then return InGame() end
				return wanted
			end,
			set = function(value) Currencies.Set(id, value, InGame()) end,
		}
	end
	if #known == 0 then rows[#rows + 1] = {kind = "text", text = L["This character has no currencies yet."]} end
	return {
		title = L["Currencies"], rows = rows,
		note = L["For the dock and the bags. A currency under a folded heading of the game's currency window is not listed."],
		action = {
			text = L["Reset"], style = "Danger", confirm = L["Show the same currencies as the backpack of the game?"],
			hidden = function() return next(LUIm.db.profile.currencies) == nil end,
			onClick = function()
				wipe(LUIm.db.profile.currencies)
				Changed()
			end,
		},
	}
end

-- A change of "Show on Backpack" in the window of the game comes with no event that is sure.
if _G.hooksecurefunc then
	for _, name in ipairs({"SetCurrencyBackpack", "SetCurrencyBackpackByID"}) do
		if Has(name) then _G.hooksecurefunc(_G.C_CurrencyInfo, name, Changed) end
	end
end
