--- The window of the vendor: the frame of the bags (Bags.CreateWindow) with goods in it, as a list or as icons with prices, or with what was sold.
---
--- Right click buys one purchase, left click asks how many, Alt and a click puts it on the list for restocking.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local Vendor = LUIm:GetModule("Vendor") ---@type LUImVendor
local UI = LUIm.UI

local C_Timer, ceil, CreateFrame, floor, ipairs, issecretvalue, max, min, pairs, tostring, type =
	C_Timer, math.ceil, CreateFrame, math.floor, ipairs, issecretvalue, math.max, math.min, pairs, tostring, type

local ROOM = 86 -- of the window for everything but the goods: the title, the buttons, the search
local ACTIONS, NARROWEST = 36, 72 -- a line with buttons below the goods, and how wide a button has to be for its text
local LEAST_NAME = 60 -- what is left for the name of a good before its price is shortened
local BAR = 12 -- at the right, for the bar to scroll with
local EDGE = 3 -- the shadow of an icon, which the scrolling area would cut off
local MARGIN = 10 -- what stays free of the screen above and below
local FEWEST = 3 -- rows; with less in them the window would jump

local cells = {} -- made when they are first needed

-- ####################################################################################################################
-- ##### Clicks #######################################################################################################
-- ####################################################################################################################

local function AskStock(good)
	if good.special then return LUIm:Print(L["Only what costs money can be restocked."]) end
	if not good.id then return end
	UI:ShowDialog(Vendor.window.frame, {
		title = good.name, input = {value = tostring(Vendor.db.profile.stock[good.id] or ""), maxLetters = 5},
		text = L["How many should always be in your bags? LUIm buys what is missing at a vendor who has it. 0 takes it off the list."]
			.. (Vendor.db.profile.restock and "" or "\n" .. L["Restocking is turned off in the settings."]),
		buttons = {{text = _G.CANCEL or L["Cancel"]}, {text = L["Save"], style = "Primary", onClick = function(text)
			local count = UI:ParseNumber(text)
			if not count or count < 0 then return false end
			Vendor.db.profile.stock[good.id] = count >= 1 and floor(count) or nil
			LUIm.callbacks:Fire("OptionsChanged")
		end}},
	})
end

local function OnClick(cell, button)
	local good = cell.good
	if _G.CursorHasItem() then return Vendor:SellHeld() end
	if good.gone or _G.InRepairMode() then return end
	if _G.IsAltKeyDown() then
		if not good.sold then AskStock(good) end
		return
	end
	if good.link and _G.IsModifiedClick() and _G.HandleModifiedItemClick(good.link) then return end
	if good.sold then
		Vendor:BuyBack(good)
	elseif button == "RightButton" and not _G.IsShiftKeyDown() then
		Vendor:Order(good)
	else
		Vendor:AskNumber(good)
	end
end

local function OnEnter(cell)
	local good = cell.good
	cell.light:Show()
	local now = not good.gone and Vendor:Find(good)
	if not now then return end
	local tooltip = _G.GameTooltip
	tooltip:SetOwner(cell, "ANCHOR_RIGHT")
	if good.sold then
		tooltip:SetBuybackItem(now.index)
		tooltip:AddLine(L["Click to buy it back."], 0.6, 0.6, 0.6)
	else
		tooltip:SetMerchantItem(now.index)
		if type(_G.GameTooltip_ShowCompareItem) == "function" then _G.GameTooltip_ShowCompareItem(tooltip) end
		tooltip:AddLine(L["Right click: buy. Left click: choose how many. Alt: restock."], 0.6, 0.6, 0.6, true)
	end
	tooltip:Show()
	if not _G.InRepairMode() then _G.SetCursor(now.affordable and "BUY_CURSOR" or "BUY_ERROR_CURSOR") end
end

local function OnLeave(cell)
	cell.light:Hide()
	UI:HideTooltip(cell)
	if not _G.InRepairMode() then _G.ResetCursor() end
	Vendor.window:CheckMouse()
end

-- ####################################################################################################################
-- ##### Goods ########################################################################################################
-- ####################################################################################################################

local function CreateCell(parent)
	local cell = CreateFrame("Button", nil, parent)
	cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	cell.light = cell:CreateTexture(nil, "BACKGROUND")
	cell.light:SetAllPoints(cell)
	cell.light:SetColorTexture(1, 1, 1, 0.08)
	cell.light:Hide()
	cell.holder = CreateFrame("Frame", nil, cell)
	cell.look = Bags.CreateItemLook(cell.holder)
	cell.name = cell:CreateFontString(nil, "ARTWORK")
	cell.name:SetJustifyH("LEFT")
	cell.name:SetWordWrap(false)
	cell.price = cell:CreateFontString(nil, "ARTWORK")
	cell.price:SetWordWrap(false)
	cell:SetScript("OnClick", OnClick)
	cell:SetScript("OnReceiveDrag", function() Vendor:SellHeld() end)
	cell:SetScript("OnEnter", OnEnter)
	cell:SetScript("OnLeave", OnLeave)
	return cell
end

---@return number width
---@return number height
---@return number columns
local function GetCellSize(settings)
	if settings.view == "list" then return settings.width - BAR, settings.size + 2 * EDGE + 2, 1 end
	-- Below the icon there is room for "99g" and for silver with copper.
	local width = max(settings.size + settings.space, floor(settings.fontSize * 5.2))
	local most = max(1, floor((UIParent:GetWidth() - 2 * MARGIN - BAR - 20) / width))
	return width, settings.size + settings.fontSize + settings.space + 6, min(settings.columns, most)
end

local function PlaceCell(cell, settings, width)
	local size, list = settings.size, settings.view == "list"
	cell.holder:ClearAllPoints()
	cell.name:ClearAllPoints()
	cell.price:ClearAllPoints()
	cell.holder:SetSize(size, size)
	LUIm.SetFont(cell.name, settings.fontSize)
	LUIm.SetFont(cell.price, list and settings.fontSize or settings.fontSize - 1)
	Bags.SizeItemLook(cell.look, size, settings.fontSize)
	cell.name:SetShown(list)
	if list then
		cell.holder:SetPoint("LEFT", cell, "LEFT", EDGE, 0)
		cell.price:SetPoint("RIGHT", cell, "RIGHT", -6, 0)
		cell.price:SetWidth(0)
		cell.price:SetJustifyH("RIGHT")
		cell.name:SetPoint("LEFT", cell.holder, "RIGHT", 9, 0)
		cell.name:SetPoint("RIGHT", cell.price, "LEFT", -8, 0)
	else
		cell.holder:SetPoint("TOP", cell, "TOP", 0, -EDGE)
		cell.price:SetPoint("TOP", cell.holder, "BOTTOM", 0, -4)
		cell.price:SetWidth(width)
		cell.price:SetJustifyH("CENTER")
	end
end

local function WriteName(good)
	local name = good.name
	if good.left == 0 then return name .. " " .. L["(sold out)"] end
	if good.left > 0 then return name .. " " .. L["(%d left)"]:format(good.left) end
	return name
end

local function PaintCell(cell, list)
	local good = cell.good
	local r, g, b = 1, 1, 1
	local quality = good.quality
	if quality then r, g, b = _G.C_Item.GetItemQualityColor(quality) end
	-- A currency has no link of an item, and is no empty place either.
	local item = {link = good.link or "", icon = good.icon, count = good.count, quality = quality, quest = good.quest, rank = good.rank,
		class = good.class, level = good.level}
	Bags.PaintItem(cell.look, item, Vendor.db.profile)
	cell.look.icon:SetDesaturated(good.left == 0 or good.gone == true)
	-- As in the window of the game: red is what the player cannot use.
	if good.usable and good.purchasable then cell.look.icon:SetVertexColor(1, 1, 1) else cell.look.icon:SetVertexColor(1, 0.3, 0.3) end
	cell:SetAlpha((good.gone or good.left == 0) and 0.4 or 1)
	cell.price:SetText(Vendor.WritePrice(good, nil, nil, not list))
	if list and cell:GetWidth() - cell.holder:GetWidth() - 30 - cell.price:GetStringWidth() < LEAST_NAME then
		cell.price:SetText(Vendor.WritePrice(good, nil, nil, true)) -- all of it is in the tooltip
	end
	if good.affordable then cell.price:SetTextColor(0.9, 0.9, 0.9) else cell.price:SetTextColor(1, 0.35, 0.35) end
	if list then
		cell.name:SetText(WriteName(good))
		cell.name:SetTextColor(r, g, b)
	end
end

-- While the mouse is on the goods each one keeps its place, so that a click never hits another one than the player aimed at. What is gone leaves its
-- place empty, and what is new comes at the end.
local function Keep(before, now)
	local rest, result = {}, {}
	for _, good in ipairs(now) do
		rest[good.sign] = rest[good.sign] or {}
		table.insert(rest[good.sign], good)
	end
	for i, good in ipairs(before) do
		local same = rest[good.sign] and table.remove(rest[good.sign], 1)
		if not same then good.gone = true end
		result[i] = same or good
	end
	for _, good in ipairs(now) do
		local left = rest[good.sign]
		if left[1] == good then result[#result + 1] = table.remove(left, 1) end
	end
	return result
end

local function Filter(list, text)
	if text == "" then return list end
	local found = {}
	for _, good in ipairs(list) do
		if good.words:find(text, 1, true) then found[#found + 1] = good end
	end
	return found
end

local GetActions -- see below

local function Draw(self, list)
	local window, settings = self.window, self.db.profile
	local width, height, columns = GetCellSize(settings)
	local rows = ceil(#list / columns)
	-- In a narrow window the buttons need two lines.
	window.twoLines = columns * width + BAR < #GetActions(self) * NARROWEST
	local actions = window.twoLines and 2 * ACTIONS or ACTIONS
	local most = min(settings.height, UIParent:GetHeight() - 2 * MARGIN) - ROOM - actions
	local area = max(min(max(rows, FEWEST) * height, most), height)
	window.frame:SetSize(columns * width + BAR + 20, area + ROOM + actions)
	window.scroll.frame:SetPoint("BOTTOMRIGHT", window.content, "BOTTOMRIGHT", 0, actions)
	window.input:SetWidth(floor(columns * width * 0.42))
	window.title:SetWidth(window.frame:GetWidth() - 24 - #window.tools * 24)
	window:Place()
	self.list = list
	for i, good in ipairs(list) do
		local cell = cells[i] or CreateCell(window.scroll.child)
		cells[i] = cell
		cell.good = good
		cell:ClearAllPoints()
		cell:SetSize(width, height)
		cell:SetPoint("TOPLEFT", window.scroll.child, "TOPLEFT", (i - 1) % columns * width, -floor((i - 1) / columns) * height)
		PlaceCell(cell, settings, width)
		PaintCell(cell, settings.view == "list")
		cell:Show()
	end
	for i = #list + 1, #cells do cells[i]:Hide() end
	window.empty:SetShown(#list == 0)
	window.empty:SetText(self.showSold and L["Nothing was sold."] or L["Nothing to show."])
	window.scroll:SetContentHeight(rows * height)
end

-- ####################################################################################################################
-- ##### Buttons ######################################################################################################
-- ####################################################################################################################

local function SellJunk()
	local _, count, value = Vendor:FindJunk()
	if count == 0 then return end
	Vendor.Ask(L["Sell junk?"], L["%d items for %s."]:format(count, LUIm.WriteMoney(value)), L["Sell"], function() Vendor:SellJunk() end)
end

local function Repair(guild)
	if not Vendor.GetRepairCost() then return end
	if guild then _G.RepairAllItems(true) else _G.RepairAllItems() end
	LUIm.PlaySound("ITEM_REPAIR")
end

local function WriteRepair()
	local cost = Vendor.GetRepairCost()
	return cost and L["Repair everything for %s."]:format(LUIm.WriteMoney(cost)) or L["Nothing is broken."]
end

local function CreateActions(window)
	local function Create(tooltip, onClick)
		local button = UI:CreateButton(window.frame, {text = "", width = 80, onClick = onClick, tooltip = tooltip})
		button.frame:HookScript("OnLeave", function() window:CheckMouse() end)
		return button
	end
	window.actions = {
		sold = Create(function() return Vendor.showSold and L["Back to the goods."] or L["What you have sold here and can buy back."] end, function()
			Vendor.showSold = not Vendor.showSold
			window.scroll:ScrollTo(0)
			Vendor:Refresh(true)
		end),
		junk = Create(function() return L["Gray items, and the ones on your list. Items on the list of exceptions stay."] end, SellJunk),
		repair = Create(WriteRepair, function() Repair() end),
		guild = Create(function() return L["With the money of the guild."] .. "\n" .. WriteRepair() end, function() Repair(true) end),
	}
end

local ORDER = {"sold", "junk", "repair", "guild"}

-- The names of those this vendor needs.
function GetActions(self)
	local canRepair, shown = _G.CanMerchantRepair() == true, {}
	local visible = {sold = true, junk = self.IsBuying(), repair = canRepair, guild = canRepair and _G.CanGuildBankRepair() == true}
	for _, name in ipairs(ORDER) do
		if visible[name] then shown[#shown + 1] = name end
	end
	return shown
end

local function UpdateActions(self)
	local window, shown, cost = self.window, GetActions(self), self.GetRepairCost()
	local actions = window.actions
	for _, name in ipairs(ORDER) do actions[name].frame:Hide() end
	local lines = window.twoLines and 2 or 1
	local columns = ceil(#shown / lines)
	local gap, width = 6, window.frame:GetWidth() - 20
	local each = floor((width - (columns - 1) * gap) / columns)
	for i, name in ipairs(shown) do
		local button, place = actions[name], i - 1
		button:SetWidth(each)
		button.frame:ClearAllPoints()
		button.frame:SetPoint("BOTTOMLEFT", window.frame, "BOTTOMLEFT", 10 + place % columns * (each + gap), 48 + (lines - 1 - floor(place / columns)) * ACTIONS)
		button.frame:Show()
	end
	actions.sold:SetText(self.showSold and L["Goods"] or L["Sold (%d)"]:format(_G.GetNumBuybackItems()))
	local _, junk = self:FindJunk()
	actions.junk:SetText(L["Sell junk"])
	actions.junk:SetEnabled(junk > 0 and not self:IsWorking())
	actions.repair:SetText(L["Repair"])
	actions.repair:SetEnabled(cost ~= nil)
	actions.guild:SetText(L["Guild"])
	actions.guild:SetEnabled(cost ~= nil and self.GetGuildMoney() > 0)
end

-- What the vendor takes besides money, and the money.
local function UpdateMoney(self)
	local text = ""
	local list = _G.C_MerchantFrame.GetMerchantCurrencies
	for _, id in ipairs(type(list) == "function" and list() or {}) do
		local info = _G.C_CurrencyInfo.GetCurrencyInfo(id)
		if info and not issecretvalue(info.quantity) then text = ("%s%s|T%s:0|t "):format(text, LUIm.WriteNumber(info.quantity), tostring(info.iconFileID)) end
	end
	local money = self.GetPurse()
	self.window:SetInfo(text .. LUIm.WriteMoney(money), LUIm.WriteMoney(money, true))
end

-- ####################################################################################################################
-- ##### Filter #######################################################################################################
-- ####################################################################################################################

-- Vendors with equipment can leave out what is for other classes. The client does that, for the window of the game too.
---@return boolean
function Vendor.HasFilter()
	if type(_G.SetMerchantFilter) ~= "function" or not _G.LE_LOOT_FILTER_ALL or not _G.LE_LOOT_FILTER_CLASS then return false end
	local rules, rule = _G.C_GameRules, _G.Enum.GameRule and _G.Enum.GameRule.MerchantFilterDisabled
	return not (rules and rule and rules.IsGameRuleActive(rule))
end

function Vendor:ApplyFilter()
	if self.HasFilter() then _G.SetMerchantFilter(self.db.profile.filter == "class" and _G.LE_LOOT_FILTER_CLASS or _G.LE_LOOT_FILTER_ALL) end
end

-- ####################################################################################################################
-- ##### Window #######################################################################################################
-- ####################################################################################################################

local function Switch(key, first, second)
	local settings = Vendor.db.profile
	settings[key] = settings[key] == first and second or first
	LUIm.callbacks:Fire("OptionsChanged")
end

local function CreateWindow()
	local window = Bags.CreateWindow({
		name = "LUImVendor", title = L["Vendor"],
		getSettings = function() return Vendor.db.profile end,
		close = function() Vendor:Leave() end,
		change = function() Vendor:Refresh(true) end,
		search = function() Vendor:Refresh(true) end,
	})
	window:AddTool({
		icon = function() return Vendor.db.profile.view == "list" and "bags" or "menu" end,
		title = function() return Vendor.db.profile.view == "list" and L["Show as icons"] or L["Show as a list"] end,
		onClick = function()
			Switch("view", "list", "icons")
			window.scroll:ScrollTo(0)
			Vendor:Refresh(true)
		end,
	})
	if Vendor.HasFilter() then
		window:AddTool({
			icon = "character",
			title = function() return Vendor.db.profile.filter == "class" and L["Shown: for your class"] or L["Shown: everything"] end,
			text = function() return Vendor.db.profile.filter == "class" and L["Click to show what is for other classes too."] or L["Click to show only what is for your class."] end,
			onClick = function()
				Switch("filter", "class", "all")
				Vendor:ApplyFilter()
				Vendor:Refresh(true)
			end,
		})
	end
	window.repair = window:AddTool({
		icon = "durability", title = L["Repair one item"],
		text = L["Then click the item, in the bags or in the window of your character. Click here again to stop."],
		onClick = function()
			if _G.InRepairMode() then _G.HideRepairCursor() elseif _G.CanMerchantRepair() then _G.ShowRepairCursor() end
		end,
	})
	window.title:SetJustifyH("LEFT")
	window.title:SetWordWrap(false)
	window.scroll = UI:CreateScroll(window.content)
	window.scroll.frame:SetPoint("TOPLEFT", window.content, "TOPLEFT", 0, 0)
	window.scroll.frame:SetPoint("BOTTOMRIGHT", window.content, "BOTTOMRIGHT", 0, ACTIONS)
	-- Something from the bags can be laid down anywhere on the goods.
	window.scroll.frame:EnableMouse(true)
	window.scroll.frame:SetScript("OnReceiveDrag", function() Vendor:SellHeld() end)
	window.scroll.frame:SetScript("OnMouseUp", function() Vendor:SellHeld() end)
	window.scroll.frame:SetScript("OnLeave", function() window:CheckMouse() end)
	window:MakeMovable(window.scroll.frame) -- it keeps the clicks for that, so the window below does not get them
	window.empty = window.scroll.frame:CreateFontString(nil, "ARTWORK")
	window.empty:SetPoint("CENTER", window.scroll.frame, "CENTER", 0, 0)
	window.empty:SetTextColor(0.6, 0.6, 0.6)
	LUIm.SetFont(window.empty, 12)
	CreateActions(window)
	return window
end

--- Bring the window up to date.
---@param anew boolean? @ arrange everything, also under the mouse: the player asked for it
function Vendor:Refresh(anew)
	if not self.open then return end
	local window = self.window
	local list = Filter(self.showSold and self:ReadSold() or self:ReadGoods(), window.search)
	window.late = not anew and self.list ~= nil and window.scroll.frame:IsMouseOver()
	Draw(self, window.late and Keep(self.list, list) or list)
	window.repair:SetShown(_G.CanMerchantRepair() == true)
	UpdateActions(self)
	UpdateMoney(self)
end

local queued = false

local function RunRefresh()
	queued = false
	Vendor:Refresh()
end

--- Several changes at once are drawn together, in the next picture.
function Vendor:QueueRefresh()
	if queued or not self.open then return end
	queued = true
	C_Timer.After(0, RunRefresh)
end

function Vendor:OnItemLoaded(_, id, success)
	if not success then return end -- drawing it would ask for it again, without an end
	for _, good in ipairs(self.list or {}) do
		if good.id == id and not good.loaded or good.unknown then return self:QueueRefresh() end
	end
end

-- Only while the window is open.
local EVENTS = {
	MERCHANT_UPDATE = "QueueRefresh", MERCHANT_FILTER_ITEM_UPDATE = "QueueRefresh", PLAYER_MONEY = "QueueRefresh", BAG_UPDATE_DELAYED = "QueueRefresh",
	CURRENCY_DISPLAY_UPDATE = "QueueRefresh", UPDATE_INVENTORY_DURABILITY = "QueueRefresh", GUILDBANK_UPDATE_MONEY = "QueueRefresh",
	GET_ITEM_INFO_RECEIVED = "OnItemLoaded",
}

--- A vendor was opened, and the window of the game is hidden.
function Vendor:OpenWindow()
	self.window = self.window or CreateWindow()
	local window = self.window
	-- The name can be secret; a text takes it all the same.
	local name = _G.UnitName("npc")
	if issecretvalue(name) or name then window.title:SetText(name) else window.title:SetText(L["Vendor"]) end
	self.open, self.showSold, self.list = true, false, nil
	for event, handler in pairs(EVENTS) do self:RegisterEvent(event, handler) end
	self:ApplyFilter()
	window:Show()
	window.scroll:ScrollTo(0)
	self:Refresh(true)
	LUIm.PlaySound("IG_CHARACTER_INFO_OPEN")
	-- The window of the game would open them. LUIm opens its own only.
	Bags:OpenFor(self)
end

--- The visit is over. Also what the window of the game does when it closes.
function Vendor:CloseWindow()
	if not self.open then return end
	self.open, self.list = nil, nil
	for event in pairs(EVENTS) do self:UnregisterEvent(event) end
	self.window:Hide()
	if _G.InRepairMode() then _G.HideRepairCursor() end
	_G.ResetCursor()
	-- The question whether something is given back for what it has cost belongs to the vendor.
	if _G.StaticPopup_Visible("CONFIRM_REFUND_TOKEN_ITEM") then _G.StaticPopup_Hide("CONFIRM_REFUND_TOKEN_ITEM") end
	LUIm.PlaySound("IG_CHARACTER_INFO_CLOSE")
	Bags:CloseFor(self)
end
