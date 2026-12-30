-- Run from the repository root with Lua 5.1: the currencies of the player's own choice, on the dock and in the window of the bags.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Load = dofile("tests/fixtures/addon.lua")
local Fixture = dofile("tests/fixtures/bags.lua")

-- The currencies of the character. The game itself shows one on its backpack, as it does in a narrow window.
local function Currencies(env)
	local list = {
		{name = "Season", isHeader = true},
		{currencyID = 11, name = "Badge", quantity = 12, iconFileID = 111, isShowInBackpack = true},
		{currencyID = 22, name = "Mark", quantity = 3, iconFileID = 222, isShowInBackpack = false},
		{currencyID = 33, name = "Coin", quantity = 4500, iconFileID = 333, isShowInBackpack = false},
	}
	local function Find(id)
		for _, info in ipairs(list) do
			if info.currencyID == id then return info end
		end
	end
	env.C_CurrencyInfo = {
		GetBackpackCurrencyInfo = function(index)
			for _, info in ipairs(list) do
				if info.isShowInBackpack then
					index = index - 1
					if index == 0 then return {name = info.name, quantity = info.quantity, iconFileID = info.iconFileID, currencyTypesID = info.currencyID} end
				end
			end
		end,
		GetCurrencyInfo = Find,
		GetCurrencyListSize = function() return #list end,
		GetCurrencyListInfo = function(i) return list[i] end,
	}
	return Find
end

local function Names(LUIm)
	local names = {}
	for i, currency in ipairs(LUIm.Currencies.GetShown()) do names[i] = currency.name end
	return table.concat(names, ", ")
end

for _, forever in ipairs({true, false}) do
	local options = {forever = forever, files = false}
	local game = Load(options)
	Fixture.Client(game, options)
	local env, ui = game.env, game.ui
	local Find = Currencies(env)
	game.LoadAddon()
	game.Login()
	ui.Update(0)
	ui.Update(0)
	local LUIm = game.LUIm
	local Own, bags = LUIm.Currencies, LUIm:GetModule("Bags")
	local window = bags.window

	local function Line()
		local texts = {}
		for _, entry in ipairs(window.currencies or {}) do
			if entry:IsVisible() then texts[#texts + 1] = entry.text:GetText() end
		end
		return table.concat(texts, " / ")
	end

	Check(Names(LUIm) == "Badge", "without a choice, what the game shows on the backpack: " .. Names(LUIm))
	env.ToggleAllBags() ui.Update(0)
	Check(Line() == "|T111:0|t 12", "it is in the window of the bags: " .. Line())

	Own.Set(33, true, false)
	Own.Set(22, true, false)
	Check(Names(LUIm) == "Badge, Mark, Coin", "more than the game shows: " .. Names(LUIm))
	Check(Line():find("|T222:0|t 3", 1, true) and Line():find("|T333:0|t 4", 1, true), "all of them are in the bags: " .. Line())
	local top = window.area.view:GetBottom()
	for _, entry in ipairs(window.currencies) do
		Check(entry:GetTop() <= top + 0.01 and entry:GetBottom() >= window.input.frame:GetTop() - 0.01, "between the items and the search")
		Check(entry:GetLeft() >= window.frame:GetLeft() and entry:GetRight() <= window.frame:GetRight(), "inside the window")
	end

	Find(22).quantity = 8
	ui.Fire("CURRENCY_DISPLAY_UPDATE") ui.Update(0)
	Check(Line():find("|T222:0|t 8", 1, true), "a new amount is shown: " .. Line())

	Own.Set(11, false, true)
	Check(Names(LUIm) == "Mark, Coin", "one of the game can be left out: " .. Names(LUIm))
	Own.Set(11, true, true)
	Check(LUIm.db.profile.currencies[11] == nil, "as the game has it, nothing is saved")

	bags.db.profile.currencies = false
	bags:Update()
	Check(Line() == "" and window.below == 0, "turned off in the bags: " .. Line())
	bags.db.profile.currencies = true
	bags:Update()
	Check(Line() ~= "" and window.below > 0, "and on again")

	-- The section of the settings: one row for each currency and none for a heading.
	local section = Own.CreateSection()
	Check(#section.rows == 3 and section.rows[1].get() == true and section.rows[2].get() == true, "the choice can be seen")
	section.rows[2].set(false)
	Check(not Names(LUIm):find("Mark"), "and changed")
	Check(not section.action.hidden(), "with a way back")
	section.action.onClick()
	Check(Names(LUIm) == "Badge" and section.action.hidden(), "to what the game shows: " .. Names(LUIm))

	-- A profile that is passed on keeps the choice, and nothing else gets in with it.
	local clean = LUIm.Sharing.core.currencies({[22] = true, [11] = false, [33] = "yes", name = true})
	Check(clean[22] == true and clean[11] == false and clean[33] == nil and clean.name == nil, "only ids with yes or no")

	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

print("Currency checks passed: " .. passed)
