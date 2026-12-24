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
	return {
		{rows = {
			{kind = "text", text = L["The window of the bags shows all of it, and its search looks through it. Beside another addon for bags it opens with /luim items, or here. What the search looks through is set on the page of the bags."]},
			{kind = "buttons", buttons = {{text = L["Open the window"], onClick = function() Bags:Find() end}}},
		}},
		{title = L["Numbers in the tooltip"], rows = {
			Bags.CreateSettingRow(self, "toggle", L["Bags and bank"], "own", {desc = L["How many of an item you carry, and how many are in the bank."]}),
			Bags.CreateSettingRow(self, "toggle", L["Other characters"], "others", {desc = L["Who else has some, in the color of the class."]}),
			Bags.CreateSettingRow(self, "slider", L["Lines for characters"], "most", {min = 1, max = 20, step = 1, disabled = function() return not self.db.profile.others end,
				desc = L["Those who have the most. The others share one line."]}),
			Bags.CreateSettingRow(self, "toggle", L["All together"], "together", {disabled = function() return not self.db.profile.own and not self.db.profile.others end,
				desc = L["The last line, when there is more than one."]}),
		}},
		{title = L["Remembering"], rows = {
			Bags.CreateSettingRow(self, "toggle", L["Remember this character and its bank"], "remember",
				{desc = L["Saved on this computer only, for all characters of the account. Turned off, what is known stays until you forget it."]}),
		}},
		CreateKnownSection(self),
	}
end

-- What the installer asks for, and its picture, see installer/steps.lua.
Storage.info.choices = {
	{kind = "toggle", key = "own", name = L["Bags and bank"], desc = L["How many of an item you carry, and how many are in the bank."]},
	{kind = "toggle", key = "others", name = L["Other characters"], desc = L["Who else has some, in the color of the class."]},
}
-- A tooltip with the lines this module adds. Drawn large, because at its real size nobody could tell them apart.
function Storage.info.drawPreview(canvas, settings)
	local lines = {{0.6, 0.64, 0.21, 0.93}, {0.4, 1, 1, 1}}
	if settings.own then lines[#lines + 1] = {0.7, LUIm:GetColor(LUIm.playerClass)} end
	if settings.others then
		lines[#lines + 1] = {0.8, LUIm:GetColor("MAGE")}
		lines[#lines + 1] = {0.55, LUIm:GetColor("HUNTER")}
	end
	local box = canvas:Box(1, 0.04, 0.04, 0.04)
	box:SetSize(canvas:GetWidth() * 0.4, 14 + #lines * 12)
	box:SetPoint("CENTER", canvas, "CENTER", 0, 0)
	for i, line in ipairs(lines) do
		local text = canvas:Box(2, line[2], line[3], line[4])
		text:SetSize(box:GetWidth() * line[1] * 0.9, 5)
		text:SetPoint("TOPLEFT", box, "TOPLEFT", 10, 4 - i * 12)
	end
end
