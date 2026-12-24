--- The search beyond what the window of the bags shows: how much there is in the other places of all characters, as a number beside the search, and the list
--- of it, which unfolds beside the window. A click on a line goes to the place.
---
--- It looks at what modules/storage/ remembers and never reads a bag. The names of the items are asked for when the player searches for the first time.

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

local C_Timer, CreateFrame, floor, format, ipairs, max, min, pairs, sort, tremove, wipe =
	C_Timer, CreateFrame, math.floor, string.format, ipairs, math.max, math.min, pairs, table.sort, table.remove, wipe

local ACCOUNT = Storage.ACCOUNT
local DELAY = 0.3 -- seconds after the last letter
local SLICE = 250 -- items the game is asked about in one picture
local MOST, ROWS = 100, 10 -- lines, and how many of them can be seen at once
local WIDTH, WIDER, PAD, HEAD, BAR = 400, 16, 10, 22, 14 -- WIDER for every size of the font above the usual one
local ROW_ICON, USUAL, SMALLEST = 28, 12, 6
local GAP = 6 -- between the window and the list
local ABOVE = 40 -- levels of the list above the window. It may lie over it on a small screen

-- ####################################################################################################################
-- ##### What There Is ################################################################################################
-- ####################################################################################################################

---@class LUImStorageEntry
---@field key number|string
---@field owner string
---@field place string
---@field count number
---@field rank number @ the own character first, then the others by name, then the bank of the warband

local entries = {} ---@type LUImStorageEntry[] @ everything that is remembered, sorted by name as soon as all names are there
local revision -- the one of the data they were made for
local described = {} ---@type table<number|string, LUImSavedItem> @ kept as long as the game runs: it is the same for every character
local unknown = {} -- keys the game has not been asked about yet

local function CollectEntries()
	if revision == Storage.revision then return end
	revision = Storage.revision
	wipe(entries)
	wipe(unknown)
	local asked, owners = {}, Storage:GetCharacters()
	if Bank:HasWarbandBank() then owners[#owners + 1] = ACCOUNT end
	for _, owner in ipairs(owners) do
		for _, place in ipairs(Bags.PLACES) do
			-- The warband has a bank only.
			for key, count in pairs(Storage:GetContents(owner, place) or {}) do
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

local function IsSearching()
	return Bags.open and Bags.window.search ~= "" and Bags:HasPlaces() and (Bags.db.profile.searchElsewhere or Bags.unfolded == true)
end

local working = false

-- Thousands of items at once would stop the game for a moment: the names are asked for in pieces, one for each picture.
local function Work()
	working = false
	if not IsSearching() then return end
	for _ = 1, min(SLICE, #unknown) do
		local key = tremove(unknown)
		described[key] = {}
		Bags.DescribeSaved(described[key], key)
	end
	if #unknown > 0 then
		working = true
		return C_Timer.After(0, Work)
	end
	Bags:CountElsewhere()
end

--- Names that have arrived.
---@param ids table<number, boolean>
function Bags:DescribeLate(ids)
	for key, item in pairs(described) do
		if not item.loaded and ids[item.id] then
			self.DescribeSaved(item, key)
			entries.sorted = false
		end
	end
end

--- While the window was closed nobody listened: what had no name then is asked for again.
function Bags:AskAgain()
	for key, item in pairs(described) do
		if not item.loaded then described[key], revision = nil, nil end
	end
end

-- ####################################################################################################################
-- ##### Counting #####################################################################################################
-- ####################################################################################################################

local hits = {} ---@type LUImStorageEntry[] @ what fits, as many as the list has lines
local found, sum, places = 0, 0, 0 -- entries, items with their stacks, and places with something in them

local function Counts(entry, settings, owner, place, own)
	if entry.owner == owner and entry.place == place then return false end -- it is shown
	if entry.owner ~= own and entry.owner ~= ACCOUNT and not settings.searchOthers then return false end
	return entry.place ~= "bank" or settings.searchBanks
end

local function CollectHits()
	local settings, search = Bags.db.profile, Bags.window.search
	local owner, place, own = Bags.owner, Bags:GetShownPlace(), Storage:GetOwn()
	local seen = {}
	for _, entry in ipairs(entries) do
		if Counts(entry, settings, owner, place, own) and Bags.Matches(described[entry.key], search) then
			found, sum = found + 1, sum + entry.count
			if found <= MOST then hits[found] = entry end
			local where = entry.owner .. "/" .. entry.place
			if not seen[where] then seen[where], places = true, places + 1 end
		end
	end
end

-- Whether the shown place has something that is searched for, also in a folded group.
local function HasHere(window)
	for _, section in ipairs(window.sections or {}) do
		for _, item in ipairs(section.items) do
			if Bags.Matches(item, window.search) then return true end
		end
	end
	return false
end

local function IsUnfolded()
	if Bags.unfolded ~= nil then return Bags.unfolded end
	return Bags.db.profile.searchUnfold == "auto" and found > 0 and not HasHere(Bags.window)
end

-- ####################################################################################################################
-- ##### Number #######################################################################################################
-- ####################################################################################################################

local more -- the button with the number

local function PaintMore(hovered)
	if hovered then more.text:SetTextColor(1, 1, 1) else more.text:SetTextColor(LUIm:GetAccent()) end
end

local function CreateMore(window)
	more = CreateFrame("Button", nil, window.frame)
	more:SetFrameLevel(window.frame:GetFrameLevel() + 10)
	more.text = more:CreateFontString(nil, "ARTWORK")
	more.text:SetPoint("LEFT", more, "LEFT", 0, 0)
	more.text:SetWordWrap(false)
	more:SetScript("OnEnter", function()
		PaintMore(true)
		UI:ShowTooltip(more, L["Elsewhere"], IsUnfolded() and L["Click to fold the list."] or L["Click for a list of where it is."])
	end)
	more:SetScript("OnLeave", function()
		PaintMore()
		UI:HideTooltip(more)
		window:CheckMouse()
	end)
	more:SetScript("OnClick", function()
		Bags.unfolded = not IsUnfolded()
		UI:HideTooltip(more)
		Bags:DrawElsewhere()
	end)
end

--- Put the number between the search and the money. Where that is too narrow it is the number alone, and then the money makes room.
function Bags:PlaceMore()
	local window = self.window
	window:FitInfo()
	if not more or not more:IsShown() then return end
	local count = LUIm.WriteNumber(self.db.profile.searchCount == "places" and places or sum)
	local width, input, money = window.frame:GetWidth() - 2 * PAD, window.input.frame:GetWidth(), window.money:GetStringWidth()
	local room = width - input - 2 * PAD
	LUIm.SetFont(more.text, self.db.profile.fontSize)
	more.text:SetText(L["+%s elsewhere"]:format(count))
	if more.text:GetStringWidth() > room - money then more.text:SetText("+" .. count) end
	-- Even that can be too much for the narrowest windows.
	local needed = more.text:GetStringWidth()
	if needed > room then LUIm.SetFont(more.text, max(SMALLEST, floor(self.db.profile.fontSize * room / needed))) end
	window:FitInfo(more.text:GetStringWidth() + PAD)
	more:ClearAllPoints()
	more:SetPoint("LEFT", window.input.frame, "RIGHT", PAD, 0)
	more:SetSize(max(1, more.text:GetStringWidth()), window.input.frame:GetHeight())
end

-- ####################################################################################################################
-- ##### List #########################################################################################################
-- ####################################################################################################################

local list -- the frame
local rows = {}

-- A line has the name of the item and below it, over the whole width, where it is: the name of a character with its realm is long.
local function GetRowHeight(fontSize) return max(ROW_ICON + 8, 2 * fontSize + 12) end

local function CreateRow()
	local row = CreateFrame("Button", nil, list.scroll.child)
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
	row.count:SetPoint("BOTTOMRIGHT", row, "RIGHT", -4, 1)
	row.count:SetJustifyH("RIGHT")
	row.count:SetTextColor(0.9, 0.9, 0.9)
	row.name:SetPoint("BOTTOMLEFT", row, "LEFT", ROW_ICON + 12, 1)
	row.name:SetPoint("BOTTOMRIGHT", row.count, "BOTTOMLEFT", -6, 0)
	row.name:SetJustifyH("LEFT")
	row.where:SetPoint("TOPLEFT", row, "LEFT", ROW_ICON + 12, -1)
	row.where:SetPoint("TOPRIGHT", row, "RIGHT", -4, -1)
	row.where:SetJustifyH("LEFT")
	row:SetScript("OnEnter", function()
		row.light:Show()
		Bags.ShowSaved(row, described[row.entry.key])
	end)
	row:SetScript("OnLeave", function()
		row.light:Hide()
		Bags.HideSaved(row)
	end)
	row:SetScript("OnClick", function()
		local entry = row.entry
		if not Bags.LinkSaved(described[entry.key]) then Bags:ShowPlace(entry.owner, entry.place, entry.key) end
	end)
	return row
end

local function DrawRow(index, entry, settings)
	local fontSize = settings.fontSize
	local row, height = rows[index] or CreateRow(), GetRowHeight(fontSize)
	rows[index], row.entry = row, entry
	row:SetHeight(height)
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", list.scroll.child, "TOPLEFT", 0, -(index - 1) * height)
	row:SetPoint("TOPRIGHT", list.scroll.child, "TOPRIGHT", -BAR, -(index - 1) * height)
	Bags.SizeItemLook(row.look, ROW_ICON, fontSize)
	for _, name in ipairs({"name", "count"}) do LUIm.SetFont(row[name], fontSize) end
	LUIm.SetFont(row.where, fontSize - 1)
	local item = described[entry.key]
	Bags.PaintItem(row.look, item, settings)
	row.name:SetText(item.loaded and item.name or L["Item %d"]:format(item.id))
	local r, g, b = 0.8, 0.8, 0.8
	if item.quality then r, g, b = _G.C_Item.GetItemQualityColor(item.quality) end -- there is a fourth value, which is no opacity
	row.name:SetTextColor(r, g, b)
	row.count:SetText(LUIm.WriteNumber(entry.count))
	row.where:SetText(entry.owner == ACCOUNT and Storage:GetName(ACCOUNT) or format("%s, %s", Storage:GetName(entry.owner), Bags.PLACE_TITLES[entry.place]))
	row.where:SetTextColor(Storage:GetNameColor(entry.owner))
	row:Show()
end

local function CreateList(window)
	list = CreateFrame("Frame", nil, window.frame)
	window.list = list
	list:Hide()
	list:SetFrameLevel(window.frame:GetFrameLevel() + ABOVE)
	list:SetClampedToScreen(true)
	window:MakeMovable(list)
	list.panel = LUIm:CreatePanel(list)
	list.panel:SetAllPoints(list)
	list.title = list:CreateFontString(nil, "ARTWORK")
	list.title:SetPoint("TOPLEFT", list, "TOPLEFT", PAD, -PAD)
	list.title:SetTextColor(1, 1, 1)
	list.status = list:CreateFontString(nil, "ARTWORK")
	list.status:SetPoint("TOPRIGHT", list, "TOPRIGHT", -PAD, -PAD)
	list.status:SetTextColor(0.6, 0.6, 0.6)
	list.scroll = UI:CreateScroll(list)
	list.scroll.frame:SetPoint("TOPLEFT", list, "TOPLEFT", PAD - 3, -PAD - HEAD)
	list.scroll.frame:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -2, PAD)
	list.scroll.frame:SetMouseClickEnabled(false) -- a click between the lines is one on the list, which drags the window
	list.empty = list:CreateFontString(nil, "ARTWORK")
	list.empty:SetPoint("TOPLEFT", list, "TOPLEFT", PAD, -PAD - HEAD)
	list.empty:SetPoint("TOPRIGHT", list, "TOPRIGHT", -PAD, -PAD - HEAD)
	list.empty:SetJustifyH("LEFT")
	list.empty:SetTextColor(0.6, 0.6, 0.6)
end

-- Beside the window, on the side with more room.
local function PlaceList(frame)
	list:ClearAllPoints()
	local left, _, right = LUIm.GetArea(frame) -- the window can have another scale
	if left and left >= UIParent:GetWidth() - right then
		list:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", -GAP, 0)
	else
		list:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", GAP, 0)
	end
end

local shownSearch -- what the list was drawn for

local function DrawList(window, reading)
	if not list then CreateList(window) end
	local settings, shown = Bags.db.profile, min(found, MOST)
	local row = GetRowHeight(settings.fontSize)
	list:SetWidth(WIDTH + max(0, settings.fontSize - USUAL) * WIDER)
	list.panel:SetOpacity(max(settings.opacity, 0.8)) -- it can lie over other things
	LUIm.SetFont(list.title, settings.fontSize + 1)
	LUIm.SetFont(list.status, settings.fontSize)
	LUIm.SetFont(list.empty, settings.fontSize)
	list.title:SetText(L["Elsewhere"])
	list.status:SetText(found > MOST and L["%d of %d"]:format(MOST, found) or found > 0 and L["%d found"]:format(found) or "")
	list.empty:SetText(reading and L["The names of the items are being read..."] or found == 0 and L["Nothing found."] or "")
	for i = 1, shown do DrawRow(i, hits[i], settings) end
	for i = shown + 1, #rows do rows[i]:Hide() end
	list:SetHeight(2 * PAD + HEAD + max(1, min(shown, ROWS)) * row)
	PlaceList(window.frame)
	list.scroll:SetContentHeight(shown * row)
	if shownSearch ~= window.search then list.scroll:ScrollTo(0) end
	shownSearch = window.search
	list:Show()
end

--- Show the number, and the list if it is unfolded.
---@param reading boolean? @ the names are not all there yet
function Bags:DrawElsewhere(reading)
	local window, searching = self.window, IsSearching()
	if searching and found > 0 and not more then CreateMore(window) end
	if more then
		more:SetShown(searching and found > 0)
		PaintMore(more:IsMouseOver())
	end
	self:PlaceMore()
	if searching and IsUnfolded() then
		DrawList(window, reading)
	elseif list then
		list:Hide()
		shownSearch = nil
	end
end

-- ####################################################################################################################
-- ##### Searching ####################################################################################################
-- ####################################################################################################################

--- Work out what there is elsewhere.
function Bags:CountElsewhere()
	if not self.open then return end
	found, sum, places = 0, 0, 0
	wipe(hits)
	if not IsSearching() then return self:DrawElsewhere() end
	CollectEntries()
	if #unknown > 0 then
		if not working then
			working = true
			C_Timer.After(0, Work)
		end
		return self:DrawElsewhere(true)
	end
	if not entries.sorted then
		sort(entries, ByName)
		entries.sorted = true
	end
	CollectHits()
	self:DrawElsewhere()
end

local letters = 0

--- Something else is searched for: light it up in the window at once, and look elsewhere shortly after the last letter.
function Bags:OnSearch()
	self.window:PaintMatches()
	self.lit = nil
	if self.window.spot then self.window.spot:Hide() end
	letters = letters + 1
	if self.window.search == "" then
		self.unfolded = nil
		return self:CountElsewhere()
	end
	local last = letters
	C_Timer.After(DELAY, function()
		if last == letters then self:CountElsewhere() end
	end)
end
