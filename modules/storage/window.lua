--- The window: what one character carries, wears or has in the bank, or the bank of the warband, drawn as by the bags, and the list of a search through
--- everything. It opens from the dock, from the windows of the bags and the bank, from the settings and with /luim items.
---
--- It has no title. The character and the places are there instead, in one line with the buttons; in a narrow window the places get a line of their own.
---
--- The items are only remembered. Their buttons are plain ones of LUIm: they show a tooltip and a link, and can do nothing else.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local Bank = LUIm:GetModule("Bank") ---@type LUImBank
local Dock = LUIm:GetModule("Dock") ---@type LUImDock
local Storage = LUIm:GetModule("Storage") ---@type LUImStorage
local UI = LUIm.UI

local C_Timer, CreateFrame, floor, format, ipairs, max, min, pairs, sort, tremove, type, wipe =
	C_Timer, CreateFrame, math.floor, string.format, ipairs, math.max, math.min, pairs, table.sort, table.remove, type, wipe

local ACCOUNT = Storage.ACCOUNT
-- What is needed below the line with the buttons, see Window:SetStrip: with everything in one line, and with the places below the character.
local STRIP_ONE, STRIP_TWO = 8, 42
local LEFT, CHOICE_TOP = 10, 7 -- the middle of the menu is the one of the buttons
local PLACES_ONE, PLACES_TWO = 3, 36 -- the top of the places
local CHOICE, LEAST = 220, 130 -- width of the menu with the characters, and in one line with the places
local BESIDE = 14 -- between two of them
local DATE = 8.5 -- room for the day, in heights of the font; always the same, so that the places do not move
local ROW, ROW_ICON = 30, 24 -- in the list of what was found
local BAR = 16 -- room for the bar beside them
local MOST = 100 -- rows
local SLICE = 250 -- items the game is asked about in one picture
local LATE = 0.2 -- seconds in which names that arrive are gathered
local FIRST_KEY = 10 ^ 7 -- for the items here; those of places are smaller

local TITLES = {bags = L["Bags"], bank = L["Bank"], worn = L["Worn"]}
local PLACES = {"bags", "bank", "worn"}

-- The bank of the warband is one place only. `place` stays what was chosen for a character, for the way back.
local function GetPlace(self) return self.owner == ACCOUNT and "bank" or self.place end

-- ####################################################################################################################
-- ##### Items ########################################################################################################
-- ####################################################################################################################

local missing = {} -- id -> the game does not know the item yet, and tells when it does

---@class LUImSavedItem : LUImItem
---@field saved number|string @ its key in the database

---@param item LUImSavedItem
---@param key number|string
---@param count number?
local function Describe(item, key, count)
	wipe(item)
	item.saved, item.id, item.count = key, Storage.GetItemID(key), count
	item.link = type(key) == "number" and "item:" .. key or key
	item.bag, item.family = 0, 0
	Bags:DescribeItem(item)
	if not item.loaded then missing[item.id] = true end
end

local function ShowItem(frame, item)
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

local function HideItem(frame)
	UI:HideTooltip(frame)
	if _G.BattlePetTooltip then _G.BattlePetTooltip:Hide() end
end

-- Into the chat, or to the dressing room.
local function UseLink(item) return _G.IsModifiedClick() and _G.HandleModifiedItemClick(item.link) end

local buttons = {}

local function GetButton(window, index)
	local button = buttons[index]
	if not button then
		button = CreateFrame("Button", nil, window.content)
		button.light = button:CreateTexture(nil, "OVERLAY")
		button.light:SetAllPoints(button)
		button.light:SetColorTexture(1, 1, 1, 0.2)
		button.light:Hide()
		button:SetScript("OnEnter", function()
			button.light:Show()
			ShowItem(button, Bags.GetItemOf(button))
		end)
		button:SetScript("OnLeave", function()
			button.light:Hide()
			HideItem(button)
		end)
		button:SetScript("OnClick", function() UseLink(Bags.GetItemOf(button)) end)
		buttons[index] = button
	end
	return button
end

-- ####################################################################################################################
-- ##### One Place ####################################################################################################
-- ####################################################################################################################

local items = {} ---@type LUImSavedItem[] @ used again for every drawing

-- A frame around the item that was chosen in the list.
local function LightUp(window, sections, key)
	local spot = window.spot
	spot:Hide()
	if not key then return end
	for _, section in ipairs(sections) do
		for _, item in ipairs(section.items) do
			local button = Bags.GetButton(item)
			if item.saved == key and button:IsShown() then
				spot:ClearAllPoints()
				spot:SetAllPoints(button)
				local r, g, b = LUIm:GetAccent()
				UI:PaintEdge(spot.edge, {Color = {r, g, b}, Size = 2, Outset = 2})
				spot:SetFrameLevel(button:GetFrameLevel() + 5)
				spot:Show()
				return button
			end
		end
	end
end

local function WriteTime(time, form)
	if not time or time <= 0 then return "" end
	return L["as of %s"]:format(_G.date(form, time))
end

local function Explain(self, known, any)
	if not known then
		if self.owner == ACCOUNT then return L["Nothing is known yet. LUIm remembers the bank of the warband when you open it."] end
		if self.place == "bank" then return L["Nothing is known yet. LUIm remembers the bank of a character when you open it there."] end
		return L["Nothing is known yet. LUIm remembers a character while you play it."]
	end
	if any then return "" end
	return self.window.search ~= "" and L["Nothing found."] or L["There is nothing here."]
end

local function DrawPlace(self)
	local window = self.window
	local place = GetPlace(self)
	local contents, time = self:GetContents(self.owner, place)
	local shown, count = {}, 0
	for key, number in pairs(contents or {}) do
		count = count + 1
		local item = items[count] or {}
		items[count] = item
		Describe(item, key, number)
		item.key = FIRST_KEY + count
		item.bound = place == "worn" -- of the others it is not known; the price of the auction house stays
		if Bags.Matches(item, window.search) then
			shown[#shown + 1] = item
			Bags.SetButton(item, GetButton(window, #shown))
		end
	end
	local sections = Bags.Arrange(shown, self.db.profile)
	if self.lit and self.reveal then
		-- A group that is folded would hide it.
		for _, section in ipairs(sections) do
			for _, item in ipairs(section.items) do
				if item.saved == self.lit then self.db.profile.folded[section.id] = nil end
			end
		end
	end
	window:Draw(sections)
	local lit = LightUp(window, sections, self.lit)
	if lit and self.reveal then window.scroll:Reveal(window.content:GetTop() - lit:GetTop() - 6, lit:GetHeight() + 12) end
	self.reveal = nil
	window:SetStatus(contents and WriteTime(time, "%Y-%m-%d") or "")
	window.seen = contents and WriteTime(time, "%Y-%m-%d %H:%M") or ""
	local record = self:GetRecord(self.owner)
	window:SetInfo(record and record.money and LUIm.WriteMoney(record.money, true) or "")
	window.empty:SetText(Explain(self, contents ~= nil, #sections > 0))
end

-- ####################################################################################################################
-- ##### Everywhere ###################################################################################################
-- ####################################################################################################################

---@class LUImStorageEntry
---@field key number|string
---@field owner string
---@field place string
---@field count number
---@field rank number @ the own character first, then the others by name, then the bank of the warband

local entries = {} ---@type LUImStorageEntry[] @ everything there is, sorted by name as soon as all names are there
local revision -- the one of the data they were made for
local described = {} ---@type table<number|string, LUImSavedItem> @ kept as long as the game runs: it is the same for every character
local unknown = {} -- keys the game has not been asked about yet

local function CollectEntries(self)
	if revision == self.revision then return end
	revision = self.revision
	wipe(entries)
	wipe(unknown)
	local asked = {}
	local owners = self:GetCharacters()
	if Bank:HasWarbandBank() then owners[#owners + 1] = ACCOUNT end
	for _, owner in ipairs(owners) do
		for _, place in ipairs(PLACES) do
			for key, count in pairs(self:GetContents(owner, place) or {}) do
				entries[#entries + 1] = {key = key, owner = owner, place = place, count = count, rank = #entries}
				if not described[key] and not asked[key] then
					asked[key] = true
					unknown[#unknown + 1] = key
				end
			end
		end
	end
	entries.sorted = false
end

local function ByName(a, b)
	local left, right = described[a.key].name, described[b.key].name
	if left ~= right then return left < right end
	return a.rank < b.rank
end

local working = false

-- Thousands of items at once would stop the game for a moment: the names are asked for in pieces, one for each picture.
local function Work()
	working = false
	if not Storage.open or not Storage.everywhere then return end
	for _ = 1, min(SLICE, #unknown) do
		local key = tremove(unknown)
		described[key] = {}
		Describe(described[key], key)
	end
	if #unknown > 0 then
		working = true
		return C_Timer.After(0, Work)
	end
	Storage:Refresh()
end

local function CreateRow(window)
	local row = CreateFrame("Button", nil, window.content)
	row:SetHeight(ROW)
	row.light = row:CreateTexture(nil, "BACKGROUND")
	row.light:SetAllPoints(row)
	row.light:SetColorTexture(1, 1, 1, 0.08)
	row.light:Hide()
	row.holder = CreateFrame("Frame", nil, row)
	row.holder:SetSize(ROW_ICON, ROW_ICON)
	row.holder:SetPoint("LEFT", row, "LEFT", 3, 0)
	row.look = Bags.CreateItemLook(row.holder)
	for _, name in ipairs({"name", "count", "where"}) do
		row[name] = row:CreateFontString(nil, "ARTWORK")
		row[name]:SetWordWrap(false)
	end
	row.where:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.where:SetJustifyH("RIGHT")
	row.count:SetPoint("RIGHT", row.where, "LEFT", -10, 0)
	row.count:SetWidth(46)
	row.count:SetJustifyH("RIGHT")
	row.count:SetTextColor(0.9, 0.9, 0.9)
	row.name:SetPoint("LEFT", row.holder, "RIGHT", 9, 0)
	row.name:SetPoint("RIGHT", row.count, "LEFT", -8, 0)
	row.name:SetJustifyH("LEFT")
	row:SetScript("OnEnter", function()
		row.light:Show()
		ShowItem(row, described[row.entry.key])
	end)
	row:SetScript("OnLeave", function()
		row.light:Hide()
		HideItem(row)
	end)
	row:SetScript("OnClick", function()
		local entry = row.entry
		if not UseLink(described[entry.key]) then Storage:ShowPlace(entry.owner, entry.place, entry.key) end
	end)
	return row
end

local rows = {}
local hits = {} ---@type LUImStorageEntry[] @ those that are shown

local function DrawRow(self, index, entry)
	local window, settings = self.window, self.db.profile
	local row = rows[index] or CreateRow(window)
	rows[index] = row
	row.entry = entry
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", window.content, "TOPLEFT", 0, -(index - 1) * ROW)
	row:SetPoint("TOPRIGHT", window.content, "TOPRIGHT", -BAR, -(index - 1) * ROW)
	row.where:SetWidth(floor(settings.columns * (settings.size + settings.space) * 0.38))
	Bags.SizeItemLook(row.look, ROW_ICON, settings.fontSize)
	for _, name in ipairs({"name", "count", "where"}) do LUIm.SetFont(row[name], settings.fontSize) end
	local item = described[entry.key]
	Bags.PaintItem(row.look, item)
	row.name:SetText(item.loaded and item.name or L["Item %d"]:format(item.id))
	local r, g, b = 0.8, 0.8, 0.8
	if item.quality then r, g, b = _G.C_Item.GetItemQualityColor(item.quality) end -- there is a fourth value, which is no opacity
	row.name:SetTextColor(r, g, b)
	row.count:SetText(LUIm.WriteNumber(entry.count))
	row.where:SetText(entry.owner == ACCOUNT and self:GetName(ACCOUNT) or format("%s, %s", self:GetName(entry.owner), TITLES[entry.place]))
	row.where:SetTextColor(self:GetNameColor(entry.owner))
	row:Show()
end

local function DrawEverywhere(self)
	local window, search = self.window, self.window.search
	CollectEntries(self)
	if #unknown > 0 and not working then
		working = true
		C_Timer.After(0, Work)
	elseif #unknown == 0 and not entries.sorted then
		sort(entries, ByName)
		entries.sorted = true
	end
	window.spot:Hide()
	local count = 0
	wipe(hits)
	if search ~= "" and #unknown == 0 then
		for _, entry in ipairs(entries) do
			if Bags.Matches(described[entry.key], search) then
				count = count + 1
				if count <= MOST then hits[count] = entry end
			end
		end
	end
	-- As high as the list, or it would jump to its beginning whenever something changes.
	window:Draw({}, max(self.db.profile.height, #hits * ROW))
	for i, entry in ipairs(hits) do DrawRow(self, i, entry) end
	for i = count + 1, #rows do rows[i]:Hide() end
	window.scroll:SetContentHeight(min(count, MOST) * ROW)
	window:SetInfo("")
	window:SetStatus(count > MOST and L["%d of %d"]:format(MOST, count) or count > 0 and L["%d found"]:format(count) or "")
	local text = ""
	if #entries == 0 then
		text = L["Nothing is known yet. LUIm remembers a character while you play it."]
	elseif #unknown > 0 then
		text = L["The names of the items are being read..."]
	elseif search == "" then
		text = L["Type a part of the name. Everything that is known is searched, on all characters."]
	elseif count == 0 then
		text = L["Nothing found."]
	end
	window.empty:SetText(text)
end

-- ####################################################################################################################
-- ##### Names that Arrive Late #######################################################################################
-- ####################################################################################################################

local late = {} -- ids the game knows now
local gathering = false

local function UseLate()
	gathering = false
	for key, item in pairs(described) do
		if not item.loaded and late[item.id] then
			Describe(item, key)
			entries.sorted = false
		end
	end
	wipe(late)
	Storage:Refresh()
end

-- While the window was closed nobody listened: what had no name then is asked for again.
local function AskAgain()
	for key, item in pairs(described) do
		if not item.loaded then described[key], revision = nil, nil end
	end
end

local function OnItemLoaded(_, _, id, success)
	if not success or not missing[id] then return end
	missing[id], late[id] = nil, true
	if gathering then return end
	gathering = true
	C_Timer.After(LATE, UseLate)
end

-- ####################################################################################################################
-- ##### Choosing #####################################################################################################
-- ####################################################################################################################

local function WriteName(self, owner)
	local r, g, b = self:GetNameColor(owner)
	return format("|cff%02x%02x%02x%s|r", floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5), self:GetName(owner))
end

local function GetChoices()
	local self, choices = Storage, {}
	local owners = self:GetCharacters()
	-- The own character is always there, if only to say that nothing is known yet.
	if owners[1] ~= self:GetOwn() then table.insert(owners, 1, self:GetOwn()) end
	if Bank:HasWarbandBank() then owners[#owners + 1] = ACCOUNT end
	for i, owner in ipairs(owners) do choices[i] = {value = owner, text = WriteName(self, owner)} end
	return choices
end

-- Another view: it begins at the top. With a key that item is lit up and scrolled to.
local function Show(self, owner, place, everywhere, key)
	self.owner, self.everywhere = owner, everywhere or false
	if owner ~= ACCOUNT then self.place = place end
	self.lit, self.reveal = key, key ~= nil
	self.window.scroll:ScrollTo(0)
	self:Refresh()
end

--- Show a place and light up an item in it.
---@param owner string
---@param place "bags"|"worn"|"bank"
---@param key (number|string)?
function Storage:ShowPlace(owner, place, key)
	local window = self.window
	window.input:SetValue("", true)
	window.search = ""
	Show(self, owner, place, false, key)
end

local function DrawStrip(self)
	local window, settings, frame = self.window, self.db.profile, self.window.frame
	local width = settings.columns * (settings.size + settings.space) - settings.space
	local tabs = {}
	for _, place in ipairs(self.owner == ACCOUNT and {"bank"} or PLACES) do tabs[#tabs + 1] = {id = place, text = TITLES[place]} end
	window.places:SetTabs(tabs, GetPlace(self))
	-- The one place of the warband does not change the lines: nothing is to jump when the character changes.
	if #tabs == #PLACES or not window.needed then window.needed = window.places:GetNaturalWidth() end

	window.room = width + BAR - window:GetToolWidth() - BESIDE
	local left = UI.Pixel:Floor(frame, window.room - window.needed - BESIDE) -- for the character, with everything in one line
	local single = left >= LEAST
	window.choice:SetWidth(min(CHOICE, single and max(LEAST, left - BESIDE - DATE * settings.fontSize) or window.room))
	window.choice:SetItems(GetChoices)
	window.choice:SetValue(self.owner)
	window.places.frame:ClearAllPoints()
	if single then
		window.places.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", LEFT + window.choice.frame:GetWidth() + BESIDE, -PLACES_ONE)
		window.places.frame:SetPoint("TOPRIGHT", frame, "TOPLEFT", LEFT + window.room, -PLACES_ONE)
	else
		window.places.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", LEFT, -PLACES_TWO)
		window.places.frame:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -LEFT, -PLACES_TWO)
	end
	window:SetStrip((single or self.everywhere) and STRIP_ONE or STRIP_TWO)
	window.order:SetShown(not self.everywhere) -- the list of what was found is sorted by name
	window.places.frame:SetShown(not self.everywhere)
	window.choice.frame:SetShown(not self.everywhere)
	window.scope:SetShown(self.everywhere)
	window.switch:SetValue(self.everywhere)
	window.switchText:SetShown(width >= 360)
	LUIm.SetFont(window.switchText, settings.fontSize)
	LUIm.SetFont(window.scope, settings.fontSize)
end

-- The day or the number of what was found, at the right end of the line with the places. It stays away if it would touch something; the time is also in
-- the tooltip of the menu.
local function PlaceStatus(self)
	local window = self.window
	local status, places = window.status, window.places.frame
	local width, room = status:GetStringWidth(), window.room
	status:ClearAllPoints()
	if self.everywhere then
		status:SetPoint("RIGHT", window.frame, "TOPLEFT", LEFT + room, -CHOICE_TOP - 13)
		window.scope:SetWidth(max(1, width > 0 and room - width - BESIDE or room))
		return status:Show()
	end
	status:SetPoint("RIGHT", places, "RIGHT", 0, 0)
	status:SetShown(window.places:GetNaturalWidth() + BESIDE + width <= places:GetWidth())
end

-- ####################################################################################################################
-- ##### Window #######################################################################################################
-- ####################################################################################################################

local function CreateWindow(self)
	local window = Bags.CreateWindow({
		name = "LUImStorage", scroll = true,
		getSettings = function() return self.db.profile end,
		close = function() self:Close() end,
		change = function() self:Refresh() end,
		search = function()
			self.lit = nil
			if self.open and self.everywhere then self.window.scroll:ScrollTo(0) end
			self:Refresh()
		end,
	})
	local frame = window.frame
	frame:SetFrameStrata("HIGH") -- above the bags and the bank, which it can be opened from
	window.order = Bags.AddOrderTool(window, self)

	window.choice = UI:CreateDropdown(frame, {
		items = GetChoices, width = CHOICE, onChange = function(owner) Show(self, owner, self.place) end,
		tooltip = function() return window.seen end,
	})
	window.choice.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", LEFT, -CHOICE_TOP)
	window.places = UI:CreateTabs(frame, {tabs = {}, onSelect = function(place) Show(self, self.owner, place) end})
	window.scope = frame:CreateFontString(nil, "ARTWORK")
	window.scope:SetPoint("LEFT", frame, "TOPLEFT", LEFT, -CHOICE_TOP - 13)
	window.scope:SetJustifyH("LEFT")
	window.scope:SetWordWrap(false)
	window.scope:SetTextColor(0.8, 0.8, 0.8)
	LUIm.SetFont(window.scope, 12)
	window.scope:SetText(L["On all characters. A click opens the place."])

	window.switch = UI:CreateToggle(frame, {
		tooltip = function()
			if Bank:HasWarbandBank() then return L["Search everywhere: the bags, the bank and what is worn of all characters, and the bank of the warband."] end
			return L["Search everywhere: the bags, the bank and what is worn of all characters."]
		end,
		onChange = function(everywhere) Show(self, self.owner, self.place, everywhere) end,
	})
	window.switch.frame:SetPoint("LEFT", window.input.frame, "RIGHT", 10, 0)
	window.switchText = frame:CreateFontString(nil, "ARTWORK")
	window.switchText:SetPoint("LEFT", window.switch.frame, "RIGHT", 7, 0)
	window.switchText:SetTextColor(0.8, 0.8, 0.8)
	LUIm.SetFont(window.switchText, 12)
	window.switchText:SetText(L["Everywhere"])

	window.spot = CreateFrame("Frame", nil, window.content)
	window.spot.edge = UI:CreateEdge(window.spot, "OVERLAY")
	window.spot:Hide()
	window.empty = window.view:CreateFontString(nil, "ARTWORK")
	window.empty:SetPoint("LEFT", window.view, "LEFT", 10, 0)
	window.empty:SetPoint("RIGHT", window.view, "RIGHT", -20, 0)
	window.empty:SetTextColor(0.6, 0.6, 0.6)
	LUIm.SetFont(window.empty, 13)
	return window
end

--- Draw everything.
function Storage:Refresh()
	if not self.open then return end
	-- The one that was shown may have been forgotten.
	if self.owner ~= ACCOUNT and not self:GetRecord(self.owner) then self.owner = self:GetOwn() end
	DrawStrip(self)
	if self.everywhere then
		DrawEverywhere(self)
	else
		for _, row in ipairs(rows) do row:Hide() end
		DrawPlace(self)
	end
	PlaceStatus(self)
end

function Storage:UpdateWindow()
	if not self.window then return end
	self.window:Paint()
	self:Refresh()
end

-- Only while the window is open.
local EVENTS = {
	GET_ITEM_INFO_RECEIVED = OnItemLoaded,
	UI_SCALE_CHANGED = Storage.Refresh, DISPLAY_SIZE_CHANGED = Storage.Refresh,
}

--- Open the window, or bring it to the front.
---@param search string? @ look for this everywhere
function Storage:Open(search)
	if not self.enabled or not self:HasItems() then return LUIm:Print(L["\"All Items\" is turned off in the settings."]) end
	self.window = self.window or CreateWindow(self)
	local window = self.window
	if not self.open then
		self.open = true
		AskAgain()
		self.owner, self.place, self.everywhere, self.lit = self:GetOwn(), "bags", false, nil
		for event, handler in pairs(EVENTS) do self:RegisterEvent(event, handler) end
		LUIm.RegisterCallback(self, "StorageChanged", "Refresh")
		LUIm.RegisterCallback(self, "FavoritesChanged", "Refresh")
		UI:PushEscape(self, function() self:Close() end)
	end
	window:Show()
	if search and search ~= "" then
		window.input:SetValue(search, true)
		window.search = UI:Fold(search)
		return Show(self, self.owner, self.place, true)
	end
	self:Refresh()
end

function Storage:Close()
	if not self.open then return end
	self.open = nil
	for event in pairs(EVENTS) do self:UnregisterEvent(event) end
	LUIm.UnregisterCallback(self, "StorageChanged")
	LUIm.UnregisterCallback(self, "FavoritesChanged")
	UI:ReleaseEscape(self)
	self.window:Hide()
end

function Storage:Toggle()
	if self.open then self:Close() else self:Open() end
end

-- ####################################################################################################################
-- ##### Ways to Open It ##############################################################################################
-- ####################################################################################################################

--- The button for it in the window of the bags or the bank. What is searched for there is searched for everywhere.
---@param window LUImItemWindow
function Storage:AddTool(window)
	local tool = window:AddTool({
		icon = "storage", title = L["All Items"], text = L["The bank from anywhere, the other characters, and a search through everything."],
		onClick = function() self:Open(window.input:GetText()) end,
	})
	-- It is the last one, so nothing has to move.
	window.frame:HookScript("OnShow", function() tool:SetShown(self.enabled and self:HasItems()) end)
end

local function IsThere() return Storage:IsWanted() and Storage:HasItems() end

Dock:AddEntry({
	id = "storage", title = L["All Items"], icon = "storage", place = "dock",
	desc = L["Opens the window with the bank and the other characters."],
	available = IsThere,
	tooltip = function(self)
		_G.GameTooltip:SetText(self.title, 1, 1, 1)
		_G.GameTooltip:AddLine(L["The bank from anywhere, the other characters, and a search through everything."], nil, nil, nil, true)
		_G.GameTooltip:AddLine(L["Click to open."], 0.6, 0.6, 0.6)
	end,
	click = function() Storage:Toggle() end,
})

local wasThere
LUIm.RegisterCallback(EVENTS, "ModulesChanged", function()
	local now = IsThere()
	if wasThere ~= nil and wasThere ~= now and Dock.enabled then Dock:Update() end
	wasThere = now
end)
