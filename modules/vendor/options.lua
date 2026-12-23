--- The pages of the vendor in the settings window, with the lists of items.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Vendor = LUIm:GetModule("Vendor") ---@type LUImVendor
local UI = LUIm.UI

local CreateFrame, floor, ipairs, max, pairs, sort, tonumber = CreateFrame, math.floor, ipairs, math.max, pairs, table.sort, tonumber

local COPPER_PER_GOLD = 10000

local function Row(kind, name, key, row)
	row.kind, row.name = kind, name
	row.get = row.get or function() return Vendor.db.profile[key] end
	row.set = row.set or function(value)
		Vendor.db.profile[key] = value
		Vendor:Update()
	end
	return row
end

-- What LUIm does by itself begins at the next vendor, so nothing has to be updated.
local function Switch(name, key, desc)
	return Row("toggle", name, key, {desc = desc, set = function(value) Vendor.db.profile[key] = value end})
end

local function ResetPosition()
	local place, settings = Vendor.info.defaults.profile, Vendor.db.profile
	settings.point, settings.x, settings.y = place.point, place.x, place.y
	Vendor:Update()
	LUIm.callbacks:Fire("OptionsChanged")
end

function Vendor:CreateSections()
	local function IsGame() return self.db.profile.window ~= "luim" end
	return {
		{hidden = function() return IsGame() or self:GetObstacle() == nil end, rows = {{kind = "text", text = function() return self:GetObstacle() or "" end}}},
		{title = L["Window"], rows = {
			Row("dropdown", L["Window of vendors"], "window", {items = {{value = "luim", text = L["LUIm"]}, {value = "game", text = L["The one of the game"]}}}),
			Row("dropdown", L["Goods"], "view", {disabled = IsGame, items = {{value = "list", text = L["As a list"]}, {value = "icons", text = L["As icons with prices"]}},
				desc = L["A button in the window changes it too."]}),
			Row("dropdown", L["Equipment"], "filter", {disabled = IsGame, items = {{value = "class", text = L["For your class"]}, {value = "all", text = L["Everything"]}},
				desc = L["Only vendors with equipment for several classes leave something out."]}),
			Row("slider", L["Width of the list"], "width", {min = 260, max = 600, step = 5, disabled = function() return IsGame() or self.db.profile.view ~= "list" end}),
			Row("slider", L["Icons in a row"], "columns", {min = 4, max = 12, step = 1, disabled = function() return IsGame() or self.db.profile.view == "list" end}),
			Row("slider", L["Height of the window"], "height", {min = 260, max = 1000, step = 10, disabled = IsGame, desc = L["The window is lower when there are fewer goods."]}),
			Row("slider", L["Size of the icons"], "size", {min = 24, max = 56, step = 1, disabled = IsGame}),
			Row("slider", L["Space between the icons"], "space", {min = 2, max = 20, step = 1, disabled = function() return IsGame() or self.db.profile.view == "list" end}),
			Row("slider", L["Font size"], "fontSize", {min = 8, max = 18, step = 1, disabled = IsGame}),
			Row("slider", L["Background"], "opacity", {min = 0, max = 1, step = 0.05, percent = true, disabled = IsGame}),
			Row("dropdown", L["Neon line"], "neon", {disabled = IsGame, items = {
				{value = "top", text = L["Top"]}, {value = "bottom", text = L["Bottom"]}, {value = "both", text = L["Both"]}, {value = "none", text = L["None"]},
			}}),
		}},
		{title = L["Position"], hidden = IsGame, rows = {
			Row("toggle", L["Lock position"], "locked", {desc = L["Unlocked, the window can be dragged by its title, outside of combat."]}),
			Row("slider", L["Horizontal"], "x", {min = -2500, max = 2500, step = 1}),
			Row("slider", L["Vertical"], "y", {min = -1500, max = 1500, step = 1}),
			{kind = "buttons", buttons = {{text = L["Reset Position"], onClick = ResetPosition}}},
		}},
	}
end

-- ####################################################################################################################
-- ##### Lists of Items ###############################################################################################
-- ####################################################################################################################

local LINE, DROP = 34, 40

--- The number of an item in what the player typed: the number itself or a link.
---@param text string
---@return number?
local function ParseItem(text)
	local id = tonumber(text) or tonumber(text:match("item:(%d+)"))
	if id and id > 0 and _G.C_Item.GetItemInfoInstant(id) then return id end
end

local function AddItem(info, id)
	local list = Vendor.db.profile[info.key]
	if list[id] then return end
	list[id] = info.value
	-- One item cannot be in both.
	if info.other then Vendor.db.profile[info.other][id] = nil end
	LUIm.callbacks:Fire("OptionsChanged")
	Vendor:QueueRefresh()
end

local function CreateLine(object, info)
	local frame = CreateFrame("Frame", nil, object.frame)
	local line = {frame = frame}
	line.icon = frame:CreateTexture(nil, "ARTWORK")
	line.icon:SetSize(LINE - 10, LINE - 10)
	line.icon:SetPoint("LEFT", frame, "LEFT", 0, 0)
	line.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	line.name = UI:CreateText(frame, "Label")
	line.name:SetPoint("LEFT", line.icon, "RIGHT", 10, 0)
	line.remove = UI:CreateIconButton(frame, {icon = "close", size = 24, glyph = 12, tooltip = L["Take it off the list"], onClick = function()
		Vendor.db.profile[info.key][line.id] = nil
		LUIm.callbacks:Fire("OptionsChanged")
		Vendor:QueueRefresh()
	end})
	line.remove.frame:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
	if info.numbers then
		line.count = UI:CreateInput(frame, {numeric = true, min = 1, max = 99999, width = 70, align = "RIGHT", maxLetters = 5, tooltip = L["How many should be in your bags"],
			onCommit = function(value) Vendor.db.profile[info.key][line.id] = max(floor(value), 1) end})
		line.count.frame:SetPoint("RIGHT", line.remove.frame, "LEFT", -8, 0)
	end
	frame:EnableMouse(true)
	frame:SetScript("OnEnter", function()
		_G.GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
		_G.GameTooltip:SetItemByID(line.id)
		_G.GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function() UI:HideTooltip(frame) end)
	return line
end

-- The setting is a table of ids. The row of the page has a place to drop an item on, and a line for each item.
local function CreateItemList(info)
	return function(parent)
		local frame = CreateFrame("Frame", nil, parent)
		local lines, shown = {}, 0
		local object = {frame = frame, lines = lines}
		local function Drop()
			local kind, id = _G.GetCursorInfo()
			if kind ~= "item" or not id then return end
			_G.ClearCursor() -- the item goes back to where it was
			AddItem(info, id)
		end
		local drop = CreateFrame("Button", nil, frame)
		object.drop = drop
		drop:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
		drop:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
		drop:SetHeight(DROP - 8)
		drop.fill = drop:CreateTexture(nil, "BACKGROUND")
		drop.fill:SetAllPoints(drop)
		drop.fill:SetColorTexture(1, 1, 1, 0.05)
		drop.text = UI:CreateText(drop, "InputHelp")
		drop.text:SetPoint("CENTER", drop, "CENTER", 0, 0)
		drop.text:SetText(L["Lay an item from your bags down here"])
		drop:SetScript("OnReceiveDrag", Drop)
		drop:SetScript("OnClick", Drop)
		drop:SetScript("OnEnter", function() drop.fill:SetColorTexture(1, 1, 1, 0.1) end)
		drop:SetScript("OnLeave", function() drop.fill:SetColorTexture(1, 1, 1, 0.05) end)

		-- Names that arrive later. The client answers to everyone who asks for an item, so only the missing ones count.
		local missing = {}
		frame:SetScript("OnEvent", function(_, _, id, success)
			if success and missing[id] then object:Refresh() end
		end)
		frame:SetScript("OnHide", function() frame:UnregisterEvent("GET_ITEM_INFO_RECEIVED") end)

		function object:Refresh()
			local list, items = Vendor.db.profile[info.key], {}
			missing = {}
			frame:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
			for id in pairs(list) do
				local name, _, quality = _G.C_Item.GetItemInfo(id)
				if not name then
					missing[id] = true
					frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
					_G.C_Item.RequestLoadItemDataByID(id)
				end
				items[#items + 1] = {id = id, name = name or L["Item %d"]:format(id), quality = quality}
			end
			sort(items, function(a, b)
				if a.name ~= b.name then return a.name < b.name end
				return a.id < b.id
			end)
			for i, item in ipairs(items) do
				local line = lines[i] or CreateLine(self, info)
				lines[i] = line
				line.id = item.id
				line.frame:ClearAllPoints()
				line.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -DROP - (i - 1) * LINE)
				line.frame:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -DROP - (i - 1) * LINE)
				line.frame:SetHeight(LINE)
				line.icon:SetTexture((select(5, _G.C_Item.GetItemInfoInstant(item.id))))
				line.name:SetText(item.name)
				local r, g, b = 0.8, 0.8, 0.8
				if item.quality then r, g, b = _G.C_Item.GetItemQualityColor(item.quality) end -- there is a fourth value, which is no opacity
				line.name:SetTextColor(r, g, b)
				if line.count then line.count:SetValue(list[item.id]) end
				line.frame:Show()
			end
			for i = #items + 1, #lines do lines[i].frame:Hide() end
			local resized = #items ~= shown
			shown = #items
			return resized
		end
		function object:Measure() return DROP + shown * LINE end
		object:Refresh()
		return object
	end
end

local function CreateListSection(info)
	return {title = info.title, note = info.note, rows = {
		{kind = "custom", keywords = info.title, create = CreateItemList(info)},
		{kind = "input", name = L["Or its number"], help = L["Number or link"], get = function() return "" end, set = function(text)
			if text == "" then return end
			local id = ParseItem(text)
			if not id then return false end
			AddItem(info, id)
		end},
	}}
end

-- ####################################################################################################################
-- ##### By Itself ####################################################################################################
-- ####################################################################################################################

local function IsOff(key) return function() return not Vendor.db.profile[key] end end

local function CreateSellSections()
	return {
		{rows = {
			Switch(L["Sell junk by itself"], "sell", L["Gray items, one after the other. A button in the window of the vendor does it once."]),
			{kind = "text", text = L["Never sold by itself either: items of an equipment set, what is restocked, and what can still be given back for what it has cost."]},
		}},
		CreateListSection({key = "keep", other = "also", value = true, title = L["Never sell"],
			note = L["Exceptions: these stay, whatever they are."]}),
		CreateListSection({key = "also", other = "keep", value = true, title = L["Sell as well"], note = L["These are sold although they are not junk: all you carry of them, at every vendor."]}),
	}
end

local function CreateRepairSections()
	return {{rows = {
		Switch(L["Repair by itself"], "repair", L["Everything, at each vendor who can."]),
		Row("input", L["Up to a price, in gold"], "limit", {
			numeric = true, min = 0, max = 100000, disabled = IsOff("repair"), desc = L["Above it only a line in the chat says what it would cost. 0 is no limit. 0.5 is 50 silver."],
			get = function() return Vendor.db.profile.limit / COPPER_PER_GOLD end,
			set = function(value) Vendor.db.profile.limit = floor(value * COPPER_PER_GOLD + 0.5) end,
		}),
		Row("toggle", L["Money of the guild first"], "guild", {disabled = IsOff("repair"), set = function(value) Vendor.db.profile.guild = value end,
			desc = L["Where your rank allows it and there is enough. Otherwise you pay yourself."]}),
	}}}
end

local function CreateStockSections()
	return {
		{rows = {
			Switch(L["Restock by itself"], "restock", L["Buys what is missing from the list below, as long as there is room and money."]),
			{kind = "text", text = L["It never buys more than what is missing, and only for money. What a vendor sells by five or by two hundred may leave a few missing."]},
		}},
		CreateListSection({key = "stock", value = 1, numbers = true, title = L["Always in the bags"],
			note = L["Alt and a click on the goods of a vendor does the same."]}),
	}
end

function Vendor:CreatePages()
	return {{title = L["By itself"], pages = {
		{id = "vendor:sell", title = L["Junk"], desc = L["What a vendor buys from you. Holding Shift while you open a vendor leaves all of this out."], sections = CreateSellSections},
		{id = "vendor:repair", title = L["Repairs"], desc = L["Holding Shift while you open a vendor leaves all of this out."], sections = CreateRepairSections},
		{id = "vendor:stock", title = L["Restocking"], desc = L["Holding Shift while you open a vendor leaves all of this out."], sections = CreateStockSections},
	}}}
end
