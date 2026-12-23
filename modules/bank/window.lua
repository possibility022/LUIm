--- The window of the bank: the one of the bags (Bags.CreateWindow), which scrolls here, with a line of tabs below the title.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local Bank = LUIm:GetModule("Bank") ---@type LUImBank
local UI = LUIm.UI

local ceil, CreateFrame, floor, ipairs, max, type = math.ceil, CreateFrame, math.floor, ipairs, math.max, type

local ALL = "Interface\\AddOns\\" .. LUIm.name .. "\\media\\icons\\bags.tga"
local TAB, GAP = 24, 6
local TABS_TOP = 36 -- below the title, see PAD and TITLE in the window of the bags
local ABOVE = 20 -- levels: more than an item button has parts

-- ####################################################################################################################
-- ##### Tabs #########################################################################################################
-- ####################################################################################################################

-- They only choose what this window shows. The tabs in the window of the game are left alone.
local tabs = {}

local function PaintTab(tab)
	local selected = Bank.tab == tab.bag
	tab.edge:SetShown(selected)
	tab.edge:SetVertexColor(LUIm:GetAccent())
	tab.icon:SetAlpha((selected or tab:IsMouseOver()) and 1 or 0.55)
end

local function CreateTab(window)
	local tab = CreateFrame("Button", nil, window.frame)
	tab:SetSize(TAB, TAB)
	tab.icon = LUIm:CreateIcon(tab)
	tab.edge = LUIm:CreateIconEdge(tab)
	tab.number = tab:CreateFontString(nil, "OVERLAY")
	tab.number:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -2, 2)
	LUIm.SetFont(tab.number, 11, "OUTLINE")
	tab:SetScript("OnClick", function()
		Bank.tab = tab.bag
		window.scroll:ScrollTo(0)
		Bank:Refresh(true)
	end)
	tab:SetScript("OnEnter", function()
		PaintTab(tab)
		UI:ShowTooltip(tab, tab.title, tab.text)
	end)
	tab:SetScript("OnLeave", function()
		PaintTab(tab)
		UI:HideTooltip(tab)
		window:CheckMouse()
	end)
	return tab
end

local function SetTab(window, index, columns, bag, title, icon, items)
	local tab = tabs[index] or CreateTab(window)
	tabs[index] = tab
	local free, total = 0, 0
	for _, item in ipairs(items) do
		if not bag or item.bag == bag then
			total = total + 1
			if not item.link then free = free + 1 end
		end
	end
	tab.bag, tab.title, tab.text = bag, title, L["%d of %d free"]:format(free, total)
	tab.icon:SetTexture(icon)
	tab.number:SetText(bag and index - 1 or "")
	local place = index - 1
	tab:ClearAllPoints()
	tab:SetPoint("TOPLEFT", window.frame, "TOPLEFT", 10 + place % columns * (TAB + GAP), -TABS_TOP - floor(place / columns) * (TAB + GAP))
	PaintTab(tab)
	tab:Show()
end

--- Show a button for each tab. A single one needs none.
---@param items LUImItem[] @ of the whole bank
---@param list table[] @ see Bank:ReadBank
function Bank:DrawTabs(items, list)
	local window, settings, count = self.window, self.db.profile, 0
	if #list > 1 then
		count = #list + 1
		local columns = max(1, floor((settings.columns * (settings.size + settings.space) - settings.space + GAP) / (TAB + GAP)))
		SetTab(window, 1, columns, nil, L["All tabs"], ALL, items)
		for i, tab in ipairs(list) do
			local name = tab.name
			if name == nil or name == "" then name = L["Tab %d"]:format(i) end
			local icon = tab.icon
			if icon == nil or icon == 0 or icon == "" then icon = ALL end -- a place for a bag that has none in it
			SetTab(window, i + 1, columns, tab.ID, name, icon, items)
		end
		window:SetStrip(ceil(count / columns) * (TAB + GAP) + 2)
	else
		window:SetStrip(0)
	end
	for i = count + 1, #tabs do tabs[i]:Hide() end
end

-- ####################################################################################################################
-- ##### Texts ########################################################################################################
-- ####################################################################################################################

--- Say which bank it is, and why there may be nothing in the window.
---@param readable boolean
---@param bought number @ tabs
---@param groups number @ that are shown
function Bank:Explain(readable, bought, groups)
	local window = self.window
	window.title:SetText(self.kind == _G.Enum.BankType.Account and L["Warband bank"] or L["Bank"])
	local text = ""
	if not readable then
		text = L["This bank cannot be used now. The window of the game says why."]
	elseif bought == 0 then
		text = L["There is no tab yet. They are bought in the window of the game."]
	elseif groups == 0 then
		text = window.search ~= "" and L["Nothing found."] or L["Nothing to show."]
	end
	window.empty:SetText(text)
end

-- ####################################################################################################################
-- ##### Shield #######################################################################################################
-- ####################################################################################################################

local function CanBeRefunded()
	local cursor, api = _G.C_Cursor, _G.C_Item
	if not cursor or type(cursor.GetCursorItem) ~= "function" or type(api.CanBeRefunded) ~= "function" then return false end
	local place = cursor.GetCursorItem()
	return place ~= nil and place:IsValid() and api.CanBeRefunded(place)
end

--- In the bank of the warband an item cannot be given back to a vendor any more. The window of the game asks before that, an item button like the ones
--- here does not. So while the mouse holds such an item, it cannot be laid down here.
function Bank:UpdateShield()
	if not self.open then return end
	local window = self.window
	local needed = self.kind == _G.Enum.BankType.Account and CanBeRefunded()
	if needed and not window.shield then
		local shield = CreateFrame("Frame", nil, window.frame)
		shield:SetAllPoints(window.view)
		shield:SetFrameLevel(window.content:GetFrameLevel() + ABOVE)
		shield:EnableMouse(true)
		shield.fill = shield:CreateTexture(nil, "BACKGROUND")
		shield.fill:SetAllPoints(shield)
		shield.fill:SetColorTexture(0, 0, 0, 0.85)
		shield.text = shield:CreateFontString(nil, "ARTWORK")
		shield.text:SetPoint("LEFT", shield, "LEFT", 10, 0)
		shield.text:SetPoint("RIGHT", shield, "RIGHT", -10, 0)
		shield.text:SetTextColor(0.9, 0.9, 0.9)
		LUIm.SetFont(shield.text, 13)
		shield.text:SetText(L["This item can still be given back to the vendor, but not from the bank of the warband. Lay it into the window of the game, which asks first."])
		window.shield = shield
	end
	if window.shield then window.shield:SetShown(needed) end
end

-- ####################################################################################################################
-- ##### Window #######################################################################################################
-- ####################################################################################################################

---@return LUImItemWindow
function Bank:CreateWindow()
	local window = Bags.CreateWindow({
		name = "LUImBank", title = L["Bank"], scroll = true,
		getSettings = function() return self.db.profile end,
		close = function() self:Dismiss() end,
		change = function() self:Refresh(true) end,
		search = function() self:Refresh(true) end,
	})
	Bags.AddOrderTool(window, self)
	Bags.AddMarkTool(window)
	LUIm:GetModule("Storage"):AddTool(window)
	window.empty = window.view:CreateFontString(nil, "ARTWORK")
	window.empty:SetPoint("LEFT", window.view, "LEFT", 10, 0)
	window.empty:SetPoint("RIGHT", window.view, "RIGHT", -10, 0)
	window.empty:SetTextColor(0.6, 0.6, 0.6)
	LUIm.SetFont(window.empty, 13)
	return window
end
