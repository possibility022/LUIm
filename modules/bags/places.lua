--- What the window of the bags shows: the own bags, which can be used, or something that is only remembered, see modules/storage/: the bags and
--- the bank of any character, and the bank of the warband. A line below the title has the choice of the character and the places.
---
--- The own bags have the buttons of the game. Everything else has plain ones of LUIm in an area of its own, which only show a tooltip and a link. While that
--- area is shown the one with the buttons of the game is hidden as a whole, as when the window closes; nothing is done to the buttons, so it may happen in a
--- fight too.
---
--- With the bags of LUIm off, or beside another addon for bags, the same window opens with /luim items. Then the own bags are remembered ones too.
---
--- This file comes after modules/storage/ in the TOC. Without that module the window has only the own bags, and no line.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local Bank = LUIm:GetModule("Bank") ---@type LUImBank
local Storage = LUIm:GetModule("Storage") ---@type LUImStorage
local UI = LUIm.UI

local C_Timer, CreateFrame, floor, format, insert, ipairs, max, min, pairs, type, wipe =
	C_Timer, CreateFrame, math.floor, string.format, table.insert, ipairs, math.max, math.min, pairs, type, wipe

local ACCOUNT = Storage.ACCOUNT
local LEFT, TOP = 10, 36 -- of the line below the title, see PAD and TITLE in window.lua
local TABS, MENU = 34, 26 -- heights of the places and of the menu with the characters
local STRIP_ONE, STRIP_TWO = TABS + 6, TABS + MENU + 8 -- see Window:SetStrip: both beside each other, or the places below the menu
local CHOICE, LEAST = 170, 90 -- width of the menu
local BESIDE = 14
local HEIGHT, ALONE = 240, 420 -- of the remembered items: at least, and where the own bags are remembered too
local PALE = 0.8
local FIRST_KEY = 10 ^ 7 -- for the remembered items; the keys of places are smaller
local LATE = 0.2 -- seconds in which names that arrive are gathered

Bags.PLACES = {"bags", "bank"}
Bags.PLACE_TITLES = {bags = L["Bags"], bank = L["Bank"]}

-- ####################################################################################################################
-- ##### What Is Shown ################################################################################################
-- ####################################################################################################################

--- Whether there is more to show than the own bags.
---@return boolean
function Bags:HasPlaces() return Storage.enabled and Storage:HasItems() end

--- Whether the window shows the own bags with the buttons of the game.
---@return boolean
function Bags:IsOwn() return self.taken == true and self.place == "bags" and self.owner == Storage:GetOwn() end

--- The place that is shown. The warband has one only; `place` stays what was chosen for a character, for the way back.
---@return "bags"|"bank"
function Bags:GetShownPlace() return self.owner == ACCOUNT and "bank" or self.place end

--- Every time the window opens it begins with the own bags.
function Bags:ResetPlace()
	self.owner, self.place, self.lit, self.reveal, self.unfolded = Storage:GetOwn(), "bags", nil, nil, nil
end

-- ####################################################################################################################
-- ##### Remembered Items #############################################################################################
-- ####################################################################################################################

local missing = {} -- id -> the game does not know the item yet, and tells when it does

---@class LUImSavedItem : LUImItem
---@field saved number|string @ its key in the database

---@param item LUImSavedItem
---@param key number|string
---@param count number?
function Bags.DescribeSaved(item, key, count)
	wipe(item)
	item.saved, item.id, item.count = key, Storage.GetItemID(key), count
	item.link = type(key) == "number" and "item:" .. key or key
	item.bag, item.family = 0, 0
	Bags:DescribeItem(item)
	if not item.loaded then missing[item.id] = true end
end

function Bags.ShowSaved(frame, item)
	local tooltip = _G.GameTooltip
	tooltip:SetOwner(frame, "ANCHOR_RIGHT")
	-- Pets have a tooltip of their own.
	if item.link:find("|Hbattlepet:", 1, true) then
		if type(_G.BattlePetToolTip_ShowLink) == "function" then _G.BattlePetToolTip_ShowLink(item.link) end
		return
	end
	tooltip:SetHyperlink(item.link)
	tooltip:Show()
end

function Bags.HideSaved(frame)
	UI:HideTooltip(frame)
	if _G.BattlePetTooltip then _G.BattlePetTooltip:Hide() end
end

--- Into the chat, or to the dressing room.
---@return boolean? used
function Bags.LinkSaved(item) return _G.IsModifiedClick() and _G.HandleModifiedItemClick(item.link) end

local late, gathering = {}, false -- ids the game knows now

local function UseLate()
	gathering = false
	Bags:DescribeLate(late)
	wipe(late)
	if not Bags.open then return end
	if not Bags:IsOwn() then Bags:Refresh() end
	Bags:CountElsewhere()
end

--- The game knows an item now.
---@param id number
function Bags:OnSavedLoaded(id)
	if not missing[id] then return end
	missing[id], late[id] = nil, true
	if gathering then return end
	gathering = true
	C_Timer.After(LATE, UseLate)
end

-- ####################################################################################################################
-- ##### Line #########################################################################################################
-- ####################################################################################################################

local function WriteName(owner)
	local r, g, b = Storage:GetNameColor(owner)
	return format("|cff%02x%02x%02x%s|r", floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5), Storage:GetName(owner))
end

local function GetChoices()
	local choices, owners, own = {}, Storage:GetCharacters(), Storage:GetOwn()
	-- The own character is always there, if only to say that nothing is known yet.
	if owners[1] ~= own then insert(owners, 1, own) end
	if Bank:HasWarbandBank() then owners[#owners + 1] = ACCOUNT end
	for i, owner in ipairs(owners) do choices[i] = {value = owner, text = WriteName(owner)} end
	return choices
end

local function GetTabs(owner)
	local tabs = {}
	for _, place in ipairs(owner == ACCOUNT and {"bank"} or Bags.PLACES) do tabs[#tabs + 1] = {id = place, text = Bags.PLACE_TITLES[place]} end
	return tabs
end

local function CreateLine(window)
	window.choice = UI:CreateDropdown(window.frame, {
		items = GetChoices, width = CHOICE, onChange = function(owner) Bags:ShowPlace(owner, Bags.place) end,
		tooltip = function() return window.seen end,
	})
	window.places = UI:CreateTabs(window.frame, {tabs = GetTabs(), onSelect = function(place) Bags:ShowPlace(Bags.owner, place) end})
	window.needed = window.places:GetNaturalWidth()
end

--- The line with the character and the places, and below it the bags that are worn. It only changes with these and with the settings, never while things are looted or used.
function Bags:DrawLine()
	local window, frame = self.window, self.window.frame
	local wanted = self:HasPlaces()
	if wanted and not window.choice then CreateLine(window) end
	if window.choice then
		window.choice.frame:SetShown(wanted)
		window.places.frame:SetShown(wanted)
	end
	if not wanted then return window:SetStrip(self:DrawEquipped(0)) end

	local width = window:GetWantedWidth()
	local left = UI.Pixel:Floor(frame, width - window.needed - BESIDE) -- for the character, with both beside each other
	local single = left >= LEAST
	local choice, places = window.choice, window.places
	choice:SetWidth(min(CHOICE, single and left or width))
	choice:SetItems(GetChoices)
	choice:SetValue(self.owner)
	choice.frame:ClearAllPoints()
	choice.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", LEFT, single and -TOP - (TABS - MENU) / 2 or -TOP)
	places:SetTabs(GetTabs(self.owner), self:GetShownPlace())
	places.frame:ClearAllPoints()
	if single then
		places.frame:SetPoint("TOPLEFT", choice.frame, "TOPRIGHT", BESIDE, (TABS - MENU) / 2)
	else
		places.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", LEFT, -TOP - MENU - 2)
	end
	places.frame:SetPoint("RIGHT", frame, "RIGHT", -LEFT, 0)
	window:SetStrip(self:DrawEquipped(single and STRIP_ONE or STRIP_TWO))
end

-- ####################################################################################################################
-- ##### Lighting Up ##################################################################################################
-- ####################################################################################################################

local function IsLit(item) return (item.saved or item.link and Storage.Pack(item.link)) == Bags.lit end

--- Unfold the group of the item that was chosen in the list, once.
---@param sections LUImItemSection[]
function Bags:UnfoldLit(sections)
	if not self.lit or not self.reveal then return end
	for _, section in ipairs(sections) do
		for _, item in ipairs(section.items) do
			if IsLit(item) then self.db.profile.folded[section.id] = nil end
		end
	end
end

--- Lay a frame around that item.
---@param sections LUImItemSection[]
function Bags:LightUp(sections)
	local window, lit = self.window, nil
	local spot = window.spot
	if spot then spot:Hide() end
	if not self.lit then return end
	for _, section in ipairs(sections) do
		for _, item in ipairs(section.items) do
			local button = Bags.GetButton(item)
			if not lit and button and window.shown[button] and IsLit(item) then lit = button end
		end
	end
	if lit then
		if not spot then
			spot = CreateFrame("Frame", nil, window.content)
			spot.edge = UI:CreateEdge(spot, "OVERLAY")
			window.spot = spot
		end
		spot:SetParent(window.content)
		spot:SetFrameLevel(lit:GetFrameLevel() + 5)
		spot:ClearAllPoints()
		spot:SetAllPoints(lit)
		UI:PaintEdge(spot.edge, {Color = {LUIm:GetAccent()}, Size = 2, Outset = 2})
		spot:Show()
		if self.reveal and window.scroll then window.scroll:Reveal(window.content:GetTop() - lit:GetTop() - 6, lit:GetHeight() + 12) end
	end
	self.reveal = nil
end

-- ####################################################################################################################
-- ##### Drawing ######################################################################################################
-- ####################################################################################################################

local buttons = {} -- plain ones

local function GetButton(area, index)
	local button = buttons[index]
	if not button then
		button = CreateFrame("Button", nil, area.content)
		button.light = button:CreateTexture(nil, "OVERLAY")
		button.light:SetAllPoints(button)
		button.light:SetColorTexture(1, 1, 1, 0.2)
		button.light:Hide()
		button:SetScript("OnEnter", function()
			button.light:Show()
			Bags.ShowSaved(button, Bags.GetItemOf(button))
		end)
		button:SetScript("OnLeave", function()
			button.light:Hide()
			Bags.HideSaved(button)
		end)
		button:SetScript("OnClick", function() Bags.LinkSaved(Bags.GetItemOf(button)) end)
		buttons[index] = button
	end
	return button
end

local function CreateArea(window)
	local area = window:CreateArea(true)
	area.view:SetAlpha(PALE)
	area.empty = window.frame:CreateFontString(nil, "ARTWORK")
	area.empty:SetPoint("LEFT", area.view, "LEFT", 10, 0)
	area.empty:SetPoint("RIGHT", area.view, "RIGHT", -20, 0)
	area.empty:SetTextColor(0.6, 0.6, 0.6)
	LUIm.SetFont(area.empty, 13)
	return area
end

local function Explain(self, known, any)
	if not known then
		if self.owner == ACCOUNT then return L["Nothing is known yet. LUIm remembers the bank of the warband when you open it."] end
		if self.place == "bank" then return L["Nothing is known yet. LUIm remembers the bank of a character when you open it there."] end
		return L["Nothing is known yet. LUIm remembers a character while you play it."]
	end
	return any and "" or L["There is nothing here."]
end

local function WriteTime(time, form)
	if not time or time <= 0 then return "" end
	return L["as of %s"]:format(_G.date(form, time))
end

local items = {} ---@type LUImSavedItem[] @ used again for every drawing

--- Draw a place that is only remembered.
function Bags:DrawPlace()
	local window, owner, place = self.window, self.owner, self:GetShownPlace()
	window.remembered = window.remembered or CreateArea(window)
	local area = window.remembered
	-- As large as the own bags were: the places above the items stay under the mouse. They can have had longer rows than the settings say, see Window:Draw.
	local main, settings = window.main, self.db.profile
	local own = self.taken and main.height
	local same = own and main.wanted == settings.columns and main.step == settings.size + settings.space
	area.size = {columns = same and main.columns or settings.columns, height = (own and max(own + self:GetEquippedHeight() + (window.ownBelow or 0), HEIGHT) or ALONE) - area.edge, scale = same and main.scale or 1}
	window:UseArea(area)
	self:HideCurrencies()

	local contents, time = Storage:GetContents(owner, place)
	local shown = {}
	for key, count in pairs(contents or {}) do
		local index = #shown + 1
		local item = items[index] or {}
		items[index], shown[index] = item, item
		self.DescribeSaved(item, key, count)
		item.key = FIRST_KEY + index
		self.SetButton(item, GetButton(area, index))
	end
	local sections = self.Arrange(shown, self.db.profile)
	self:UnfoldLit(sections)
	window:Draw(sections)
	self:LightUp(sections)
	window.title:SetText(owner == ACCOUNT and L["Warband bank"] or Bags.PLACE_TITLES[place])
	window:SetStatus(contents and WriteTime(time, "%Y-%m-%d") or "")
	window.seen = contents and WriteTime(time, "%Y-%m-%d %H:%M") or ""
	window:FitTitle()
	local record = Storage:GetRecord(owner)
	local money = record and record.money
	window:SetInfo(money and LUIm.WriteMoney(money) or "", money and LUIm.WriteMoney(money, true))
	self:PlaceMore()
	area.empty:SetText(Explain(self, contents ~= nil, #sections > 0))
end

--- Go back to the area with the own bags.
function Bags:LeavePlace()
	local window = self.window
	if window.area == window.main then return end
	window:UseArea(window.main)
	window.remembered.empty:SetText("")
	window.title:SetText(L["Bags"])
	window.seen = nil
end

-- ####################################################################################################################
-- ##### Choosing #####################################################################################################
-- ####################################################################################################################

-- At the banker the real bank is there, in a window of its own beside the bags.
local function ShowBank(self, owner)
	local kinds = _G.Enum.BankType
	if not kinds or owner ~= ACCOUNT and owner ~= Storage:GetOwn() then return false end
	return Bank:ComeForward(owner == ACCOUNT and kinds.Account or kinds.Character, self.window.input:GetText())
end

--- Show a place, and light up an item in it.
---@param owner string
---@param place "bags"|"bank"
---@param key (number|string)? @ see Storage.Pack
function Bags:ShowPlace(owner, place, key)
	if not self.open then return end
	self.unfolded = nil
	if (place == "bank" or owner == ACCOUNT) and ShowBank(self, owner) then
		-- Beside it the own things stay where they are. What belongs to somebody else makes room for the own bags.
		if self.owner ~= Storage:GetOwn() then self:ResetPlace() end
		self:Refresh(true)
		return self:CountElsewhere()
	end
	self.owner = owner
	if owner ~= ACCOUNT then self.place = place end
	self.lit, self.reveal = key, key ~= nil
	if self.window.remembered then self.window.remembered.scroll:ScrollTo(0) end
	self:Refresh(true)
	self:CountElsewhere()
end

--- The own bags are needed, for a vendor for example, whatever the window shows.
function Bags:ShowOwn()
	if self.open and self.taken and not self:IsOwn() then self:ShowPlace(Storage:GetOwn(), "bags") end
end

-- ####################################################################################################################
-- ##### Following ####################################################################################################
-- ####################################################################################################################

local LISTENER = {} -- also while the module is off, so these are not its own callbacks

local function OnStorageChanged()
	-- The one that is shown may have been forgotten.
	if Bags.owner ~= ACCOUNT and not Storage:GetRecord(Bags.owner) then Bags.owner = Storage:GetOwn() end
	if Bags:IsOwn() and Bags.window.area == Bags.window.main then Bags:DrawLine() else Bags:Refresh(true) end
	Bags:CountElsewhere()
end

local function OnModulesChanged()
	if Bags:HasPlaces() then return Bags:Update() end
	if not Bags.taken then return Bags:Close() end
	Bags:ResetPlace()
	Bags:Update()
end

--- Hear of what changes while the window is open.
---@param open boolean
function Bags:FollowPlaces(open)
	if not open then
		UI:ReleaseEscape(LISTENER)
		return LUIm.UnregisterAllCallbacks(LISTENER)
	end
	LUIm.RegisterCallback(LISTENER, "StorageChanged", OnStorageChanged)
	LUIm.RegisterCallback(LISTENER, "ModulesChanged", OnModulesChanged)
	LUIm.RegisterCallback(LISTENER, "ColorsChanged", function() Bags:Update() end)
	LUIm.RegisterCallback(LISTENER, "FavoritesChanged", function() Bags:Refresh() end)
end

-- ####################################################################################################################
-- ##### Command ######################################################################################################
-- ####################################################################################################################

--- Open the window with the search ready to type. With a text it is searched for, and the list of what is found elsewhere is there at once.
---@param text string?
function Bags:Find(text)
	if not self:HasPlaces() then return LUIm:Print(L["\"All Items\" is turned off in the settings."]) end
	if self.open then
		self.window:Show()
	else
		self:PrepareWindow()
		self:SetOpen(true)
		if not self.open then return end
		-- The game knows nothing of this window, so Escape has to be told.
		UI:PushEscape(LISTENER, function() self:Close() end)
	end
	local input = self.window.input
	if text and text ~= "" then
		input:SetValue(text, true)
		self.window:Search(text)
		self.unfolded = true
		self:CountElsewhere()
	end
	-- The chat still has the keyboard right now.
	C_Timer.After(0, function() if self.open then input:Focus() end end)
end
