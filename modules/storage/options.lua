--- The page of "All Items" in the settings window.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local Bank = LUIm:GetModule("Bank") ---@type LUImBank
local Storage = LUIm:GetModule("Storage") ---@type LUImStorage

local C_Timer, format, insert, ipairs = C_Timer, string.format, table.insert, ipairs

local PAGE = "module:Storage"

local function WriteDay(time)
	if not time then return L["never"] end
	if time <= 0 then return "?" end
	return _G.date("%Y-%m-%d", time)
end

local function RebuildPage()
	local window = LUIm.Options.window
	if window:GetPage() == PAGE and not window:IsBusy() then window:RebuildPage() end
end

-- The page has a row for each of them. The question whether one is to be forgotten is still open right now.
function Storage:OnCharactersChanged()
	local window = LUIm.Options.window
	if not window then return end
	window:ForgetSections()
	C_Timer.After(0, RebuildPage)
end

local function CreateKnownSection(self)
	local section = {title = L["Known characters"], note = L["A character is known after playing it once, its bank after opening it once."], rows = {}}
	local function Add(owner, name)
		section.rows[#section.rows + 1] = {
			kind = "buttons", wide = true,
			name = function()
				local record = self:GetRecord(owner) or {}
				if owner == self.ACCOUNT then return format("%s  |cff999999%s|r", name, WriteDay(record.bankSeen)) end
				return format("%s  |cff999999%s, %s|r", name, WriteDay(record.seen), L["bank: %s"]:format(WriteDay(record.bankSeen)))
			end,
			buttons = {{text = L["Forget"], onClick = function() self:Forget(owner) end, confirm = function()
				local text = L["Forget what is saved about \"%s\"?"]:format(name)
				if owner == self:GetOwn() and self.db.profile.remember then
					text = text .. " " .. L["As you are playing this character it is known again soon, but its bank only after the next visit."]
				end
				return text
			end}},
		}
	end
	local characters = self:GetCharacters()
	for _, owner in ipairs(characters) do Add(owner, owner) end
	if Bank:HasWarbandBank() and self:GetRecord(self.ACCOUNT).bankSeen then Add(self.ACCOUNT, L["Warband bank"]) end
	if #section.rows == 0 then
		section.rows[1] = {kind = "text", text = L["None yet."]}
	else
		insert(section.rows, {kind = "buttons", buttons = {{
			text = L["Forget all"], style = "Danger", onClick = function() self:ForgetAll() end,
			confirm = Bank:HasWarbandBank() and L["Forget everything that is saved about all characters and the bank of the warband? This cannot be undone."]
				or L["Forget everything that is saved about all characters? This cannot be undone."],
		}}})
	end
	return section
end

function Storage:CreateSections()
	if not self:HasItems() then return {{rows = {{kind = "text", text = L["This game does not have what this module needs."]}}}} end
	local look = Bags.CreateWindowSection(self)
	look.rows[1].min = 10 -- there have to be the characters and the places above them
	insert(look.rows, 4, Bags.CreateSettingRow(self, "slider", L["Height"], "height",
		{min = 200, max = 1400, step = 10, desc = L["At most. What does not fit can be scrolled."]}))
	return {
		{rows = {
			{kind = "text", text = L["Works beside every addon for bags. The window opens from the dock, from the bags and the bank of LUIm, with /luim items, and here."]},
			{kind = "buttons", buttons = {{text = L["Open the window"], onClick = function() self:Open() end}}},
		}},
		{title = L["Numbers in the tooltip"], rows = {
			Bags.CreateSettingRow(self, "toggle", L["Bags and bank"], "own", {desc = L["How many of an item you carry, and how many are in the bank."]}),
			Bags.CreateSettingRow(self, "toggle", L["Other characters"], "others", {desc = L["Who else has some, in the color of the class."]}),
		}},
		{title = L["Remembering"], rows = {
			Bags.CreateSettingRow(self, "toggle", L["Remember this character and its bank"], "remember",
				{desc = L["Saved on this computer only, for all characters of the account. Turned off, what is known stays until you forget it."]}),
		}},
		CreateKnownSection(self),
		look,
		Bags.CreateOrderSection(self, L["Only how the items are shown."]),
		Bags.CreatePositionSection(self),
	}
end
