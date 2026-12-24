--- The pages of the bank in the settings window. Most of it is the same as for the bags, with values of its own.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local Bank = LUIm:GetModule("Bank") ---@type LUImBank

local insert = table.insert

-- One window at the bank or two.
local function CreateChoice(self)
	return {hidden = function() return not self:HasChoice() end, rows = {
		Bags.CreateSettingRow(self, "dropdown", L["At the bank"], "window", {
			items = {{value = "luim", text = L["Only this window"]}, {value = "game", text = L["The one of the game too"]}},
			desc = L["It counts from the next visit on."],
		}),
	}}
end

function Bank:CreateSections()
	local look = Bags.CreateWindowSection(self)
	insert(look.rows, 4, Bags.CreateSettingRow(self, "slider", L["Height"], "height",
		{min = 200, max = 1400, step = 10, desc = L["At most. What does not fit can be scrolled."]}))
	return {
		Bags.CreateObstacleSection(self),
		CreateChoice(self),
		{hidden = function() return self:IsAlone() end, rows = {{kind = "text", text = L["The window of the game stays open beside this one. It decides which bank is shown and where a right click in the bags puts an item, and has the tabs to buy, the money and the button that deposits everything."]}}},
		look,
		Bags.CreateItemSection(self),
		Bags.CreateOrderSection(self, L["Only how the items are shown. They stay in their places in the bank."]),
		Bags.CreatePositionSection(self),
	}
end

local function CreateGroups()
	return Bags.CreateGroupSections(Bank, {new = true, keys = true}, L["Gray items. Turned off they are in the bank, but not in the window."])
end

function Bank:CreatePages()
	return {{title = L["Contents"], pages = {
		{id = "bank:groups", title = L["Groups"], desc = L["A click on the title of a group in the window folds it."], sections = CreateGroups},
	}}}
end

-- What the installer asks for, and its picture, see installer/steps.lua.
Bank.info.choices = Bags.CreateChoices(24)
Bank.info.drawPreview = Bags.DrawWindow
