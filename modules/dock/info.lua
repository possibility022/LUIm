--- What the entries on the dock and the other bars show. bars.lua says what an entry can have. One is only there while `available` says that the
--- client has it, and listens to its events only while it is shown.
---
--- No function here opens a window of the game: from here that would taint the window. An entry for which a click should do it names a button of
--- the game as `native`; a protected button above the entry then clicks that one, as in the menu of the dock.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Dock = LUIm:GetModule("Dock") ---@type LUImDock

local floor, format, InCombatLockdown, ipairs, issecretvalue, max, min, select, sort, tostring, type =
	math.floor, string.format, InCombatLockdown, ipairs, issecretvalue, math.max, math.min, select, table.sort, tostring, type

local Number, tconcat = LUIm.WriteNumber, table.concat

-- Something the client may keep secret, or nil.
local function Readable(value)
	if not issecretvalue(value) then return value end
end

local function AddTitle(entry) GameTooltip:SetText(entry.title, 1, 1, 1) end

-- A name on the left and a value on the right.
local function AddRow(name, value, r, g, b) GameTooltip:AddDoubleLine(name, value, 1, 0.82, 0, r or 1, g or 1, b or 1) end

local function AddNote(text) GameTooltip:AddLine(text, nil, nil, nil, true) end

-- A menu of the game under the mouse. `fill` adds to it what can be chosen.
local function OpenMenu(cell, title, fill)
	local menus = _G.MenuUtil
	if InCombatLockdown() or not menus or type(menus.CreateContextMenu) ~= "function" then return end
	GameTooltip:Hide()
	menus.CreateContextMenu(cell, function(_, root)
		root:CreateTitle(title)
		fill(root)
	end)
end

-- ####################################################################################################################
-- ##### Bags #########################################################################################################
-- ####################################################################################################################

local function GetReagentBag() return _G.Enum.BagIndex and _G.Enum.BagIndex.ReagentBag end

-- The slots of a bag, those that are free, and whether anything fits in: there are bags for one kind of things only.
local function ReadBag(bag)
	local container = _G.C_Container
	local slots = Readable(container.GetContainerNumSlots(bag))
	if not slots or slots <= 0 then return 0, 0 end
	local free, family = container.GetContainerNumFreeSlots(bag)
	family = Readable(family)
	return slots, Readable(free) or 0, bag ~= GetReagentBag() and (family == nil or family == 0)
end

local function GetLastBag() return GetReagentBag() or _G.NUM_BAG_SLOTS or 4 end

Dock:AddEntry({
	id = "bags", title = L["Free bag slots"], icon = "bags", place = "dock", sample = "00",
	desc = L["Bags for one kind of things only, such as reagents, are not counted. While this is off, the menu of the dock has a button for the bags."],
	native = Dock.GetBagButton,
	available = function() return _G.C_Container ~= nil and type(_G.C_Container.GetContainerNumFreeSlots) == "function" end,
	events = {"BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD"},
	value = function()
		local all = 0
		for bag = 0, GetLastBag() do
			local _, free, general = ReadBag(bag)
			if general then all = all + free end
		end
		return tostring(all), all == 0 and "Warning" or nil
	end,
	tooltip = function(self)
		local clickable = Dock:IsClickable(self)
		if clickable then
			GameTooltip:SetText(_G.MicroButtonTooltipText(self.title, "TOGGLEBACKPACK"), 1, 1, 1) -- with the key
		else
			AddTitle(self)
		end
		for bag = 0, GetLastBag() do
			local slots, free, general = ReadBag(bag)
			if slots > 0 then
				local name = Readable(_G.C_Container.GetBagName(bag))
				if not name or name == "" then name = bag == 0 and _G.BACKPACK_TOOLTIP or format(L["Bag %d"], bag) end
				local shade = general and 1 or 0.6
				AddRow(name, format("%d / %d", free, slots), shade, shade, shade)
			end
		end
		if clickable then GameTooltip:AddLine(L["Click to open or close the bags."], 0.6, 0.6, 0.6) end
	end,
})

-- ####################################################################################################################
-- ##### Durability ###################################################################################################
-- ####################################################################################################################

-- Slots of the character whose items wear out, and the global with their name. The one for ranged weapons is empty in Retail.
local SLOTS = {
	{1, "HEADSLOT"}, {3, "SHOULDERSLOT"}, {5, "CHESTSLOT"}, {6, "WAISTSLOT"}, {7, "LEGSSLOT"}, {8, "FEETSLOT"}, {9, "WRISTSLOT"},
	{10, "HANDSSLOT"}, {16, "MAINHANDSLOT"}, {17, "SECONDARYHANDSLOT"}, {18, "RANGEDSLOT"},
}
local ALERTS = 11 -- places of the figure the game shows for broken items; they have numbers of their own

-- In percent, or nil for an empty slot and for what does not wear out. Only what is broken has 0.
local function ReadDurability(slot)
	local current, highest = _G.GetInventoryItemDurability(slot)
	current, highest = Readable(current), Readable(highest)
	if not current or not highest or highest <= 0 then return end
	return current > 0 and max(1, floor(current / highest * 100)) or 0
end

-- What the game says itself: 0 nothing, 1 for something that is about to break (yellow), 2 for something broken (red).
local function ReadAlert()
	local highest = 0
	if type(_G.GetInventoryAlertStatus) ~= "function" then return highest end
	for i = 1, ALERTS do
		local status = Readable(_G.GetInventoryAlertStatus(i))
		if status == 1 or status == 2 then highest = max(highest, status) end
	end
	return highest
end

Dock:AddEntry({
	id = "durability", title = L["Durability"], icon = "durability", place = "dock", sample = "100%",
	desc = L["The lowest value of all your items."],
	available = function() return type(_G.GetInventoryItemDurability) == "function" end,
	native = function() return _G.CharacterMicroButton end,
	events = {"UPDATE_INVENTORY_DURABILITY", "UPDATE_INVENTORY_ALERTS", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD"},
	value = function()
		local lowest
		for _, slot in ipairs(SLOTS) do
			local percent = ReadDurability(slot[1])
			if percent then lowest = min(lowest or percent, percent) end
		end
		if not lowest then return end
		local alert, settings = ReadAlert(), Dock.db.profile
		if lowest == 0 or alert == 2 then return lowest .. "%", "Bad", settings.durabilityPulse and "fast" or nil end
		if lowest < settings.durabilityLimit or alert == 1 then return lowest .. "%", "Warning", settings.durabilityPulse and "slow" or nil end
		return lowest .. "%"
	end,
	tooltip = function(self)
		AddTitle(self)
		for _, slot in ipairs(SLOTS) do
			local percent = ReadDurability(slot[1])
			if percent then
				local color = percent == 0 and "Bad" or percent < Dock.db.profile.durabilityLimit and "Warning" or percent < 100 and "Medium" or "Good"
				AddRow(_G[slot[2]] or slot[2], percent .. "%", LUIm:GetColor(color))
			end
		end
		if Dock:IsClickable(self) then GameTooltip:AddLine(L["Click to open or close the character window."], 0.6, 0.6, 0.6) end
	end,
})

function Dock:CreateDurabilitySection()
	local rows = self:CreateRows(function()
		if self.enabled then self:RefreshEntry(self.entriesById.durability) end
	end)
	return self:CreateContentSection(L["Durability"], {"durability"}, {
		rows.Slider(L["Low below this value (percent)"], "durabilityLimit", 10, 50,
			{desc = L["From here on the number has another color and pulses. Also when the game itself shows its figure for damaged items."]}),
		rows.Toggle(L["Pulse when it is low"], "durabilityPulse",
			{desc = L["Icon and number pulse slowly while an item is about to break, and fast while one is broken. A bar that is only there under the mouse shows itself then."]}),
	})
end

-- ####################################################################################################################
-- ##### Gold #########################################################################################################
-- ####################################################################################################################

local function ReadMoney() return Readable(_G.GetMoney()) end

Dock:AddEntry({
	id = "gold", title = L["Gold"], icon = "gold", place = "bar", sample = "0g",
	desc = L["Your money. The tooltip shows what you earned and spent since the login."],
	available = function() return type(_G.GetMoney) == "function" end,
	events = {"PLAYER_MONEY", "PLAYER_ENTERING_WORLD"},
	earned = 0, spent = 0,
	start = function(self) self.last = ReadMoney() end,
	onEvent = function(self, event)
		local money = ReadMoney()
		if not money then return end
		-- Early in a login the money may not be known yet, which is nothing that was earned.
		local change = event == "PLAYER_MONEY" and money - (self.last or money) or 0
		if change > 0 then self.earned = self.earned + change else self.spent = self.spent - change end
		self.last = money
	end,
	value = function()
		local money = ReadMoney()
		return money and LUIm.WriteMoney(money, not Dock.db.profile.goldWhole)
	end,
	tooltip = function(self)
		AddTitle(self)
		local money = ReadMoney()
		if money then AddRow(L["Money"], LUIm.WriteMoney(money)) end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(L["Since the login"], 1, 1, 1)
		AddRow(L["Earned"], LUIm.WriteMoney(self.earned), LUIm:GetColor("Good"))
		AddRow(L["Spent"], LUIm.WriteMoney(self.spent), LUIm:GetColor("Bad"))
		local result = self.earned - self.spent
		AddRow(result < 0 and L["Loss"] or L["Profit"], LUIm.WriteMoney(result < 0 and -result or result))
	end,
})

-- ####################################################################################################################
-- ##### Frames and Latency ###########################################################################################
-- ####################################################################################################################

local PERFORMANCE, FRAMES, LATENCY = L["%d fps  %d ms"], L["%d fps"], L["%d ms"]

local function WritePerformance(frames, latency)
	local shows = Dock.db.profile.performanceShows
	if shows == "frames" then return frames and format(FRAMES, frames) end
	if shows == "latency" then return latency and format(LATENCY, latency) end
	return frames and latency and format(PERFORMANCE, frames, latency)
end

Dock:AddEntry({
	id = "performance", title = L["Frames and latency"], icon = "performance", place = "bar", sample = function() return WritePerformance(144, 144) end,
	desc = L["Frames per second, and the latency to the server of the world."],
	available = function() return type(_G.GetFramerate) == "function" and type(_G.GetNetStats) == "function" end,
	timer = true,
	value = function()
		return WritePerformance(Readable(_G.GetFramerate()), Readable((select(4, _G.GetNetStats()))))
	end,
	tooltip = function(self)
		AddTitle(self)
		local frames = Readable(_G.GetFramerate())
		local incoming, outgoing, home, world = _G.GetNetStats()
		if frames then AddRow(L["Frames per second"], format("%d", frames)) end
		if Readable(home) then AddRow(L["Latency, home"], format("%d ms", home)) end
		if Readable(world) then AddRow(L["Latency, world"], format("%d ms", world)) end
		if Readable(incoming) then AddRow(L["Received"], format("%.1f KB/s", incoming)) end
		if Readable(outgoing) then AddRow(L["Sent"], format("%.1f KB/s", outgoing)) end
	end,
})

-- ####################################################################################################################
-- ##### Instances ####################################################################################################
-- ####################################################################################################################

local ASK_AGAIN = 10 -- seconds until the server is asked once more
local asked

local function AskForInstances()
	local now = _G.GetTime()
	if asked and now - asked < ASK_AGAIN then return end
	asked = now
	_G.RequestRaidInfo()
end

local function ByName(a, b) return a.name < b.name end

-- The instances the character is saved to: {name, reset = seconds, progress?}.
local function ReadInstances()
	local list = {}
	for i = 1, Readable(_G.GetNumSavedInstances()) or 0 do
		local name, _, reset, _, locked, extended, _, _, _, difficulty, bosses, killed = _G.GetSavedInstanceInfo(i)
		name, reset, difficulty, bosses, killed = Readable(name), Readable(reset), Readable(difficulty), Readable(bosses), Readable(killed)
		if name and reset and reset > 0 and (Readable(locked) or Readable(extended)) then
			if difficulty and difficulty ~= "" then name = format("%s (%s)", name, difficulty) end
			list[#list + 1] = {name = name, reset = reset, progress = bosses and killed and bosses > 0 and format("%d/%d", killed, bosses) or nil}
		end
	end
	if type(_G.GetSavedWorldBossInfo) == "function" then
		for i = 1, Readable(_G.GetNumSavedWorldBosses()) or 0 do
			local name, _, reset = _G.GetSavedWorldBossInfo(i)
			name, reset = Readable(name), Readable(reset)
			if name and reset and reset > 0 then list[#list + 1] = {name = name, reset = reset} end
		end
	end
	sort(list, ByName)
	return list
end

Dock:AddEntry({
	id = "instances", title = L["Saved instances"], icon = "instances", place = "bar", sample = "0",
	desc = L["Number of dungeons and raids you are saved to. The tooltip shows for how long."],
	available = function() return type(_G.GetNumSavedInstances) == "function" and type(_G.RequestRaidInfo) == "function" end,
	events = {"UPDATE_INSTANCE_INFO", "PLAYER_ENTERING_WORLD"},
	start = AskForInstances, open = AskForInstances,
	onEvent = function(_, event)
		if event == "PLAYER_ENTERING_WORLD" then AskForInstances() end
	end,
	value = function() return tostring(#ReadInstances()) end,
	tooltip = function(self)
		AddTitle(self)
		local list = ReadInstances()
		if #list == 0 then return AddNote(L["You are not saved to any instance."]) end
		for _, instance in ipairs(list) do
			local name = instance.progress and format("%s  %s", instance.name, instance.progress) or instance.name
			AddRow(name, _G.SecondsToTime(instance.reset, true))
		end
	end,
})

-- ####################################################################################################################
-- ##### Mail #########################################################################################################
-- ####################################################################################################################

local function HasNewMail() return Readable(_G.HasNewMail()) == true end

Dock:AddEntry({
	id = "mail", title = L["Mail"], icon = "mail", place = "off", sample = "0",
	desc = L["Tells about new mail. Without it, the number of letters when you last looked into the mailbox."],
	available = function() return type(_G.HasNewMail) == "function" end,
	events = {"UPDATE_PENDING_MAIL", "MAIL_INBOX_UPDATE", "PLAYER_ENTERING_WORLD"},
	onEvent = function(self, event)
		if event ~= "MAIL_INBOX_UPDATE" then return end
		local shown, all = _G.GetInboxNumItems()
		self.count = Readable(all) or Readable(shown)
	end,
	value = function(self)
		if HasNewMail() then return L["New"], "Warning" end
		return self.count and tostring(self.count)
	end,
	tooltip = function(self)
		AddTitle(self)
		if not HasNewMail() then return AddNote(L["No new mail."]) end
		AddNote(L["New mail from:"])
		if type(_G.GetLatestThreeSenders) ~= "function" then return end
		for _, sender in ipairs({_G.GetLatestThreeSenders()}) do
			if Readable(sender) then GameTooltip:AddLine(sender, 1, 1, 1) end
		end
	end,
})

-- ####################################################################################################################
-- ##### Move Speed ###################################################################################################
-- ####################################################################################################################

local BASE_SPEED = 7 -- yards per second, which is 100 %

Dock:AddEntry({
	id = "speed", title = L["Move speed"], icon = "speed", place = "off", sample = "100%",
	desc = L["In percent; while you stand still, how fast you would run. In a fight the game can keep it secret."],
	available = function() return type(_G.GetUnitSpeed) == "function" end,
	timer = true,
	value = function()
		local speed, run = _G.GetUnitSpeed("player")
		speed, run = Readable(speed), Readable(run)
		if speed == 0 then speed = run end
		return speed and format("%d%%", speed / BASE_SPEED * 100 + 0.5)
	end,
	tooltip = function(self)
		AddTitle(self)
		AddNote(self.desc)
	end,
})

-- ####################################################################################################################
-- ##### Memory #######################################################################################################
-- ####################################################################################################################

local LONGEST_LIST = 20
local KB_PER_MB = 1024

local function WriteMemory(size)
	if size >= KB_PER_MB then return format("%.1f MB", size / KB_PER_MB) end
	return format("%d KB", size)
end

local function BySize(a, b) return a.size > b.size end

Dock:AddEntry({
	id = "memory", title = L["Memory of the addons"], icon = "memory", place = "off", sample = "100.0 MB",
	desc = L["Measuring takes long, so it is only done when the tooltip opens, outside of combat."],
	available = function() return type(_G.UpdateAddOnMemoryUsage) == "function" and type(_G.GetAddOnMemoryUsage) == "function" end,
	open = function(self)
		if InCombatLockdown() then return end
		_G.UpdateAddOnMemoryUsage()
		local addons, list, all = _G.C_AddOns, {}, 0
		for i = 1, addons.GetNumAddOns() do
			if addons.IsAddOnLoaded(i) then
				local name, title = addons.GetAddOnInfo(i)
				local size = Readable(_G.GetAddOnMemoryUsage(i)) or 0
				list[#list + 1] = {title = title or name, size = size}
				all = all + size
			end
		end
		sort(list, BySize)
		self.list, self.all = list, all
	end,
	value = function(self) return self.all and WriteMemory(self.all) end,
	tooltip = function(self)
		AddTitle(self)
		if not self.list then return AddNote(L["Not measured yet. That is not done in combat."]) end
		local rest = self.all
		for i = 1, min(#self.list, LONGEST_LIST) do
			local addon = self.list[i]
			AddRow(addon.title, WriteMemory(addon.size))
			rest = rest - addon.size
		end
		if #self.list > LONGEST_LIST then AddRow(format(L["%d others"], #self.list - LONGEST_LIST), WriteMemory(rest)) end
		GameTooltip:AddLine(" ")
		AddRow(L["All"], WriteMemory(self.all))
	end,
})

-- ####################################################################################################################
-- ##### Currencies ###################################################################################################
-- ####################################################################################################################

-- Those of core/currencies.lua. One stands beside the icon of the entry; more than one have icons of their own.
local function WriteCurrencies(list)
	if #list < 2 then return list[1] and Number(list[1].quantity) end
	local parts = {}
	for i, currency in ipairs(list) do parts[i] = format("|T%s:0|t %s", currency.icon or "", Number(currency.quantity)) end
	return tconcat(parts, "  ")
end

Dock:AddEntry({
	id = "currencies", title = L["Currencies"], icon = "currencies", place = "off", sample = "0",
	desc = L["The currencies you show on the backpack of the game, and those you add in the tab \"Contents\"."],
	available = LUIm.Currencies.IsAvailable,
	events = {"CURRENCY_DISPLAY_UPDATE", "PLAYER_ENTERING_WORLD"},
	value = function() return WriteCurrencies(LUIm.Currencies.GetShown()) end,
	tooltip = function(self)
		AddTitle(self)
		local list = LUIm.Currencies.GetShown()
		if #list == 0 then return AddNote(L["None is chosen. Choose them in the settings of the dock, on the page \"Information\"."]) end
		for _, currency in ipairs(list) do
			AddRow(currency.icon and format("|T%s:0|t %s", currency.icon, currency.name) or currency.name, Number(currency.quantity))
		end
	end,
})

LUIm.RegisterCallback("LUImDockCurrencies", "CurrenciesChanged", function()
	if Dock.enabled then Dock:RefreshEntry(Dock.entriesById.currencies) end
end)

-- ####################################################################################################################
-- ##### Talents and Loot #############################################################################################
-- ####################################################################################################################

local function GetClassID() return (select(3, UnitClass("player"))) end

-- Name and id of a specialization by its number, by default the one in use.
local function GetSpec(index)
	local specs = _G.C_SpecializationInfo
	index = index or Readable(specs.GetSpecialization())
	if not index or index <= 0 then return end
	local id, name = specs.GetSpecializationInfo(index)
	name = Readable(name)
	if name ~= "" then return name, Readable(id) end -- a new character has one without a name
end

-- Forever has talents too, but no specializations to choose from. Only that client has a function to ask for it.
local function HasSpecs()
	local specs = _G.C_SpecializationInfo
	if not specs or type(specs.GetSpecialization) ~= "function" or type(specs.SetSpecialization) ~= "function" then return false end
	return type(specs.IsSpecSelectionEnabled) ~= "function" or specs.IsSpecSelectionEnabled(GetClassID()) == true
end

-- Add all specializations of the class to a menu.
local function AddSpecs(root, isChosen, choose)
	for i = 1, _G.C_SpecializationInfo.GetNumSpecializationsForClassID(GetClassID()) do
		local name, id = GetSpec(i)
		if name then
			root:CreateRadio(name, function() return isChosen(i, id) end, function()
				if not InCombatLockdown() then choose(i, id) end
			end)
		end
	end
end

local SPEC_EVENTS = {"PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "PLAYER_ENTERING_WORLD"}

Dock:AddEntry({
	id = "talents", title = L["Specialization"], icon = "talents", place = "off",
	desc = L["A click opens a menu to choose another one."],
	available = HasSpecs,
	events = SPEC_EVENTS,
	value = function() return (GetSpec()) end,
	click = function(self, cell)
		local specs = _G.C_SpecializationInfo
		OpenMenu(cell, self.title, function(root)
			AddSpecs(root, function(index) return index == Readable(specs.GetSpecialization()) end, function(index) specs.SetSpecialization(index) end)
		end)
	end,
	tooltip = function(self)
		AddTitle(self)
		AddNote(self.desc)
	end,
})

-- The specialization loot is for; 0 is always the one in use.
local function GetLootSpec()
	local id = Readable(_G.GetLootSpecialization())
	if not id or id == 0 then return (GetSpec()) end
	return Readable((select(2, _G.GetSpecializationInfoByID(id))))
end

Dock:AddEntry({
	id = "loot", title = L["Loot specialization"], icon = "loot", place = "off",
	desc = L["A click opens a menu to choose another one."],
	available = function()
		return HasSpecs() and type(_G.GetLootSpecialization) == "function" and type(_G.HasLootSpecializations) == "function" and _G.HasLootSpecializations() == true
	end,
	events = {"PLAYER_LOOT_SPEC_UPDATED", SPEC_EVENTS[1], SPEC_EVENTS[2], SPEC_EVENTS[3]},
	value = GetLootSpec,
	click = function(self, cell)
		OpenMenu(cell, self.title, function(root)
			root:CreateRadio(L["The one in use"], function() return Readable(_G.GetLootSpecialization()) == 0 end, function() _G.SetLootSpecialization(0) end)
			AddSpecs(root, function(_, id) return id == Readable(_G.GetLootSpecialization()) end, function(_, id) _G.SetLootSpecialization(id) end)
		end)
	end,
	tooltip = function(self)
		AddTitle(self)
		if Readable(_G.GetLootSpecialization()) == 0 then AddNote(L["The one in use"]) end
		AddNote(self.desc)
	end,
})

-- ####################################################################################################################
-- ##### Equipment Sets ###############################################################################################
-- ####################################################################################################################

local function EachSet(func)
	for _, id in ipairs(_G.C_EquipmentSet.GetEquipmentSetIDs()) do
		local name, _, _, equipped = _G.C_EquipmentSet.GetEquipmentSetInfo(id)
		name = Readable(name)
		if name then func(name, Readable(equipped) == true, id) end
	end
end

Dock:AddEntry({
	id = "sets", title = L["Equipment set"], icon = "sets", place = "off",
	desc = L["A click opens a menu to put on another one."],
	available = function()
		local sets = _G.C_EquipmentSet
		return sets ~= nil and type(sets.CanUseEquipmentSets) == "function" and sets.CanUseEquipmentSets() == true
	end,
	events = {"EQUIPMENT_SETS_CHANGED", "EQUIPMENT_SWAP_FINISHED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD"},
	value = function()
		local worn
		EachSet(function(name, equipped) worn = worn or equipped and name or nil end)
		return worn
	end,
	click = function(self, cell)
		OpenMenu(cell, self.title, function(root)
			EachSet(function(name, _, id)
				root:CreateRadio(name, function() return Readable((select(4, _G.C_EquipmentSet.GetEquipmentSetInfo(id)))) == true end, function()
					if not InCombatLockdown() then _G.C_EquipmentSet.UseEquipmentSet(id) end
				end)
			end)
		end)
	end,
	tooltip = function(self)
		AddTitle(self)
		local any = false
		EachSet(function(name, equipped)
			any = true
			if equipped then GameTooltip:AddLine(name, LUIm:GetColor("Good")) else GameTooltip:AddLine(name, 1, 1, 1) end
		end)
		AddNote(any and self.desc or L["There are none. They are made in the character window."])
	end,
})
