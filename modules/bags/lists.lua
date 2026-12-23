--- Lists of items in the settings: the favorites, and those of the vendor.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local UI = LUIm.UI

local CreateFrame, floor, ipairs, max, pairs, sort, tonumber = CreateFrame, math.floor, ipairs, math.max, pairs, table.sort, tonumber

local LINE, DROP = 34, 40

--- The number of an item in what the player typed: the number itself or a link.
---@param text string
---@return number?
local function ParseItem(text)
	local id = tonumber(text) or tonumber(text:match("item:(%d+)"))
	if id and id > 0 and _G.C_Item.GetItemInfoInstant(id) then return id end
end

local function AddItem(info, id)
	local list = info.getList()
	if list[id] then return end
	list[id] = info.numbers and 1 or true
	if info.onAdd then info.onAdd(id) end
	LUIm.callbacks:Fire("OptionsChanged")
	info.onChange()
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
		info.getList()[line.id] = nil
		LUIm.callbacks:Fire("OptionsChanged")
		info.onChange()
	end})
	line.remove.frame:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
	if info.numbers then
		line.count = UI:CreateInput(frame, {numeric = true, min = 1, max = 99999, width = 70, align = "RIGHT", maxLetters = 5, tooltip = L["How many should be in your bags"],
			onCommit = function(value) info.getList()[line.id] = max(floor(value), 1) end})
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
			local list, items = info.getList(), {}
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

--- A section of a settings page with a list of items, which are added by laying them down or by their number.
---@param info {title: string, note: string?, getList: function, onAdd: function?, onChange: function, numbers: boolean?} @ getList: () the table in the settings, id of the item -> true or a number; onAdd: (id); numbers: each item has a number, which can be changed
---@return table section
function Bags.CreateListSection(info)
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
