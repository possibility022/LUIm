--- How the list of quests is drawn: the entries, the tabs, scrolling, and what a click does. Nothing in it is protected, so it works in fights too.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Quests = LUIm:GetModule("Quests") ---@type LUImQuests

local ceil, CreateFrame, floor, format, GetTime, InCombatLockdown, ipairs, max, min =
	math.ceil, CreateFrame, math.floor, string.format, GetTime, InCombatLockdown, ipairs, math.max, math.min
local type, wipe = type, wipe

local MEDIA = "Interface\\AddOns\\" .. LUIm.name .. "\\media\\icons\\"
local PADDING, INDENT = 8, 10
local ENTRY_GAP, LINE_GAP = 9, 2
local PICTURE, PLAY, ASIDE = 20, 18, 6 -- what is at the right of a title, and the space before it
local BAR, BAR_GAP = 12, 4
local TAB, TAB_SIDE, TAB_LINE = 22, 8, 2 -- at least that high: large letters need more
local SMALLEST = 6 -- letters of the tabs
local MARK = 2 -- how wide the thin line is that shows where the list is scrolled to
local STEP = 40 -- what one turn of the wheel scrolls

local TITLE, TEXT, DONE, QUIET = 0.95, 0.75, 0.5, 0.75

local SECTIONS = {
	{id = "quests", title = L["Quests"], read = Quests.ReadQuests, entries = {}},
	{id = "achievements", title = L["Achievements"], read = Quests.ReadAchievements, entries = {}},
}

local list, view, content -- the list, the part of it that scrolls, and what is in there
local wanted = "quests" -- the tab the player chose
local chosen, offset = wanted, 0 -- the one that is seen: another one while there is nothing in it
local contentHeight, viewHeight = 0, 0

-- ####################################################################################################################
-- ##### Clicks #######################################################################################################
-- ####################################################################################################################

local cover -- the secure button over the entry under the mouse
local hovered

local function PaintLight(block, lit)
	if block then block.light:SetShown(lit) end
end

-- Beside the entry, towards the middle of the screen.
local function PlaceTooltip(row)
	GameTooltip:SetOwner(row, "ANCHOR_NONE")
	GameTooltip:ClearAllPoints()
	local left, _, right = LUIm.GetArea(row)
	local toLeft = left and (left + right) / 2 > UIParent:GetWidth() / 2
	GameTooltip:SetPoint(toLeft and "TOPRIGHT" or "TOPLEFT", row, toLeft and "TOPLEFT" or "TOPRIGHT", toLeft and -PADDING or PADDING, 0)
end

local function ShowHint(row, ...)
	PlaceTooltip(row)
	GameTooltip:SetText(row.block.entry.title, 1, 1, 1)
	for i = 1, select("#", ...) do GameTooltip:AddLine((select(i, ...)), nil, nil, nil, true) end
	GameTooltip:Show()
end

local function HideHint(owner)
	if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

-- What the others in the group still have to do, as in the list of the game.
local function ShowGroup(row)
	if row.block.entry.kind ~= "quest" or not _G.IsInGroup() or type(GameTooltip.SetQuestPartyProgress) ~= "function" then return end
	PlaceTooltip(row)
	GameTooltip:SetQuestPartyProgress(row.block.entry.id)
end

--- Take the secure button away from the entry it lies over. It is never shown in a fight.
function Quests:HideCover()
	if not cover or not cover:IsShown() or InCombatLockdown() then return end
	local block = cover.block
	cover.block = nil
	cover:Hide()
	if not block then return end
	HideHint(block.row)
	if hovered == block then
		hovered = nil
		PaintLight(block, false)
	end
end

local function OnWheel(_, delta) Quests:Scroll(-delta * STEP) end

local function CreateCover()
	cover = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
	cover:SetFrameStrata("LOW")
	cover:SetFrameLevel(list:GetFrameLevel() + 50)
	cover:RegisterForClicks("AnyUp")
	cover:SetAttribute("useOnKeyDown", false) -- otherwise a setting of the game makes it wait for the press, which it never gets
	cover:SetAttribute("type", "click")
	cover:SetScript("OnLeave", function() Quests:HideCover() end)
	cover:SetScript("OnMouseWheel", OnWheel)
	cover:Hide()
end

-- It has a place on the screen and is not tied to the entry: that would protect the list.
local function PlaceCover(row, button)
	if not cover then CreateCover() end
	local left, bottom, right, top = LUIm.GetArea(row)
	local _, viewBottom, _, viewTop = LUIm.GetArea(view)
	if not left or not viewBottom then return false end
	bottom, top = max(bottom, viewBottom), min(top, viewTop)
	if top - bottom < 1 then return false end
	cover:ClearAllPoints()
	cover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
	cover:SetSize(right - left, top - bottom)
	cover:SetAttribute("clickbutton", button)
	cover:EnableMouseWheel(contentHeight > viewHeight)
	cover.block = row.block
	cover:Show()
	return true
end

local function OnEnter(row)
	local entry = row.block.entry
	if not entry then return end
	if hovered ~= row.block then PaintLight(hovered, false) end
	hovered = row.block
	PaintLight(hovered, true)
	if not Quests.fighting and not InCombatLockdown() then
		local button = Quests.GetGameButton(entry)
		if button and PlaceCover(row, button) then return ShowGroup(row) end
	end
	ShowHint(row, L["The game cannot open this from here at the moment. In a fight it never can."],
		entry.kind == "quest" and L["Click to follow the quest, Shift-click to take it off the list."] or L["Shift-click to take it off the list."])
end

local function OnLeave(row)
	if cover and cover:IsShown() and cover.block == row.block then return end -- the mouse is on the cover now
	HideHint(row)
	if hovered == row.block then hovered = nil end
	PaintLight(row.block, false)
end

-- Only when there is no secure button over it: in a fight, or when the game has no button for this one.
local function OnClick(row, button)
	local entry = row.block.entry
	if not entry or button ~= "LeftButton" then return end
	if IsShiftKeyDown() then Quests.StopWatching(entry) else Quests.Follow(entry) end
end

-- ####################################################################################################################
-- ##### Entries ######################################################################################################
-- ####################################################################################################################

local blocks, headings = {}, {}

local function CreateText(parent)
	local text = parent:CreateFontString(nil, "ARTWORK")
	text:SetJustifyH("LEFT")
	return text
end

-- An objective can be long; it takes as many lines as it needs.
local function CreateWrapped(parent)
	local text = CreateText(parent)
	text:SetWordWrap(true)
	return text
end

local function CreatePlay(block)
	local play = CreateFrame("Button", nil, block)
	play:SetSize(PLAY, PLAY)
	LUIm:CreateBackdrop(play, {padding = 3, edge = 4, inset = 2}) -- as an icon has it
	play.icon = play:CreateTexture(nil, "ARTWORK")
	play.icon:SetSize(PLAY - 6, PLAY - 6)
	play.icon:SetPoint("CENTER", play, "CENTER", 0, 0)
	play:SetScript("OnClick", function() Quests.TogglePlaying(block.entry) end)
	play:SetScript("OnEnter", function()
		play.icon:SetVertexColor(1, 1, 1)
		GameTooltip:SetOwner(play, "ANCHOR_LEFT")
		GameTooltip:SetText(play.playing and L["Stop reading aloud"] or L["Read aloud"], 1, 1, 1)
		GameTooltip:Show()
	end)
	play:SetScript("OnLeave", function()
		play.icon:SetVertexColor(LUIm:GetAccent())
		HideHint(play)
	end)
	return play
end

local function OnTimer(bar, elapsed)
	bar.wait = bar.wait - elapsed
	if bar.wait > 0 then return end
	bar.wait = 0.1
	local left = max(0, bar.start + bar.duration - GetTime())
	bar:SetValue(left)
	bar.text:SetText(format("%d:%02d", floor(left / 60), floor(left % 60)))
	if left > 0 then return end
	bar:SetScript("OnUpdate", nil)
	if elapsed > 0 then Quests:Refresh() end -- it is too late now
end

local function CreateBlock()
	local block = CreateFrame("Frame", nil, content)
	block.light = block:CreateTexture(nil, "BACKGROUND")
	block.light:SetColorTexture(1, 1, 1, 0.06)
	block.light:SetPoint("TOPLEFT", block, "TOPLEFT", 2, 3)
	block.light:SetPoint("BOTTOMRIGHT", block, "BOTTOMRIGHT", -2, -3)
	block.light:Hide()
	block.rail = block:CreateTexture(nil, "ARTWORK")
	block.rail:SetPoint("TOPLEFT", block, "TOPLEFT", 3, 0)
	block.rail:SetPoint("BOTTOMLEFT", block, "BOTTOMLEFT", 3, 0)
	block.rail:SetWidth(2)
	block.title = CreateWrapped(block)
	block.title:SetPoint("TOPLEFT", block, "TOPLEFT", PADDING, 0)
	block.lines, block.bars = {}, {}
	local row = CreateFrame("Button", nil, block)
	row.block, block.row = block, row
	row:SetPoint("TOPLEFT", block, "TOPLEFT", 0, 0)
	row:SetPoint("BOTTOMLEFT", block, "BOTTOMLEFT", 0, 0)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:SetScript("OnEnter", OnEnter)
	row:SetScript("OnLeave", OnLeave)
	row:SetScript("OnClick", OnClick)
	return block
end

local function PlacePicture(block, entry, x)
	local wanted = Quests.db.profile.items and entry.item ~= nil
	if wanted and not block.picture then
		block.picture = CreateFrame("Frame", nil, block)
		block.picture:SetSize(PICTURE, PICTURE)
		block.picture.icon = LUIm:CreateIcon(block.picture)
	end
	if not block.picture then return x end
	block.picture:SetShown(wanted)
	if not wanted then return x end
	block.picture:ClearAllPoints()
	block.picture:SetPoint("TOPRIGHT", block, "TOPRIGHT", -x, 0)
	block.picture.icon:SetTexture(entry.picture)
	return x + PICTURE + ASIDE
end

local function PlacePlay(block, entry, x)
	local wanted = Quests.HasStory(entry)
	if wanted and not block.play then block.play = CreatePlay(block) end
	if not block.play then return x end
	block.play:SetShown(wanted)
	if not wanted then return x end
	block.play:ClearAllPoints()
	block.play:SetPoint("TOPRIGHT", block, "TOPRIGHT", -x, -1)
	block.play.playing = Quests.IsPlaying(entry)
	block.play.icon:SetTexture(MEDIA .. (block.play.playing and "stop" or "play"))
	block.play.icon:SetVertexColor(LUIm:GetAccent())
	return x + PLAY + ASIDE
end

local function PlaceBar(block, index, y, width)
	local bar = block.bars[index]
	if not bar then
		bar = LUIm:CreateBar(block)
		bar:SetHeight(BAR)
		bar.text = bar:CreateFontString(nil, "OVERLAY")
		bar.text:SetPoint("CENTER", bar, "CENTER", 0, 0)
		bar.text:SetTextColor(1, 1, 1)
		block.bars[index] = bar
	end
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", block, "TOPLEFT", PADDING + INDENT, -y)
	bar:SetWidth(width - INDENT)
	bar:SetScript("OnUpdate", nil)
	LUIm.SetFont(bar.text, 10, "OUTLINE")
	bar:Show()
	return bar, y + BAR + BAR_GAP
end

local function PaintText(text, color, brightness)
	if color then text:SetTextColor(LUIm:GetColor(color)) else text:SetTextColor(brightness, brightness, brightness) end
end

local function GetTitle(entry)
	if not Quests.db.profile.levels or not entry.level then return entry.title end
	local r, g, b = LUIm:GetLevelColor(entry.levelNumber)
	return format("|cff%02x%02x%02x%s|r %s", r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5, entry.level, entry.title)
end

-- Write an entry into its block and return how high it is. The block has its place and its width already: a text is measured by them.
local function FillBlock(block, entry, whole)
	local size = Quests.db.profile.fontSize
	block.entry = entry
	block.rail:SetShown(entry.followed)
	block.rail:SetColorTexture(LUIm:GetAccent())
	local aside = PlacePlay(block, entry, PlacePicture(block, entry, PADDING))
	block.row:SetWidth(whole - (aside > PADDING and aside or 0))
	local width = whole - PADDING - aside

	block.title:SetWidth(width)
	LUIm.SetFont(block.title, size)
	block.title:SetText(GetTitle(entry))
	PaintText(block.title, entry.color, TITLE)
	local y, bars = ceil(block.title:GetStringHeight()) + LINE_GAP, 0
	for i = 1, entry.count do
		local line, text = entry.lines[i], block.lines[i]
		if not text then
			text = CreateWrapped(block)
			block.lines[i] = text
		end
		text:ClearAllPoints()
		text:SetPoint("TOPLEFT", block, "TOPLEFT", PADDING + INDENT, -y)
		text:SetWidth(width - INDENT)
		LUIm.SetFont(text, size - 1)
		text:SetText(line.text)
		PaintText(text, line.color, line.done and DONE or TEXT)
		text:Show()
		y = y + ceil(text:GetStringHeight()) + LINE_GAP
		if line.percent then
			bars = bars + 1
			local bar
			bar, y = PlaceBar(block, bars, y, width)
			bar:SetBarColor(LUIm:GetAccent())
			bar:SetMinMaxValues(0, 100)
			bar:SetValue(line.percent)
			bar.text:SetFormattedText("%d%%", line.percent)
		end
	end
	for i = entry.count + 1, #block.lines do block.lines[i]:Hide() end
	if entry.timer then
		bars = bars + 1
		local bar
		bar, y = PlaceBar(block, bars, y, width)
		bar:SetBarColor(LUIm:GetColor("Warning"))
		bar:SetMinMaxValues(0, entry.timer)
		bar.start, bar.duration, bar.wait = entry.timerStart, entry.timer, 0
		bar:SetScript("OnUpdate", OnTimer)
		OnTimer(bar, 0)
	end
	for i = bars + 1, #block.bars do block.bars[i]:Hide() end
	return max(y - LINE_GAP, aside > PADDING and PICTURE or 0)
end

local function PlaceHeading(index, title, y)
	local heading = headings[index]
	if not heading then
		heading = CreateText(content)
		heading:SetWordWrap(false)
		headings[index] = heading
	end
	heading:ClearAllPoints()
	heading:SetPoint("TOPLEFT", content, "TOPLEFT", PADDING, -y)
	heading:SetWidth(Quests.db.profile.width - 2 * PADDING)
	LUIm.SetFont(heading, Quests.db.profile.fontSize)
	heading:SetText(title)
	heading:SetTextColor(LUIm:GetAccent())
	heading:Show()
	return y + ceil(heading:GetStringHeight()) + ENTRY_GAP
end

-- ####################################################################################################################
-- ##### Tabs #########################################################################################################
-- ####################################################################################################################

local tabs = {}

local function PaintTab(tab, active)
	local bright = (active or tab.lit) and 1 or QUIET
	tab.text:SetTextColor(bright, bright, bright)
	tab.line:SetShown(active)
	tab.line:SetColorTexture(LUIm:GetAccent())
end

local function CreateTab(section)
	local tab = CreateFrame("Button", nil, list)
	tab.text = CreateText(tab)
	tab.text:SetPoint("LEFT", tab, "LEFT", TAB_SIDE, 0)
	tab.text:SetWordWrap(false)
	tab.line = tab:CreateTexture(nil, "ARTWORK")
	tab.line:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", TAB_SIDE, 1)
	tab.line:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -TAB_SIDE, 1)
	tab.line:SetHeight(TAB_LINE)
	tab:SetScript("OnEnter", function()
		tab.lit = true
		PaintTab(tab, section.id == chosen)
	end)
	tab:SetScript("OnLeave", function()
		tab.lit = false
		PaintTab(tab, section.id == chosen)
	end)
	tab:SetScript("OnClick", function()
		wanted = section.id
		if chosen == wanted then return end
		offset = 0
		Quests:Draw()
	end)
	return tab
end

-- Draw a tab for each section that has something, when there are several. Returns the height they take.
local function DrawTabs(count, up)
	local settings = Quests.db.profile
	local tabbed = count > 1 and settings.tabs
	local x, size, needed = 0, settings.fontSize, 0
	for i, section in ipairs(SECTIONS) do
		local shown = tabbed and #section.entries > 0
		if shown then
			local tab = tabs[i] or CreateTab(section)
			tabs[i] = tab
			tab:ClearAllPoints()
			tab:SetPoint(up and "BOTTOMLEFT" or "TOPLEFT", list, up and "BOTTOMLEFT" or "TOPLEFT", x, 0)
			LUIm.SetFont(tab.text, size)
			tab.text:SetText(section.title)
			needed = needed + ceil(tab.text:GetStringWidth())
		end
		if tabs[i] then tabs[i]:SetShown(shown) end
	end
	if not tabbed then return 0 end
	-- Large letters in a narrow list: the tabs get smaller ones, so that they stay on it.
	local room = settings.width - 2 * TAB_SIDE * count
	if needed > room then size = max(SMALLEST, floor(size * room / needed)) end
	local height = max(TAB, ceil(size * 1.2) + 6)
	for i, section in ipairs(SECTIONS) do
		local tab = tabs[i]
		if tab and tab:IsShown() then
			LUIm.SetFont(tab.text, size)
			local width = ceil(tab.text:GetStringWidth()) + 2 * TAB_SIDE
			tab:SetPoint(up and "BOTTOMLEFT" or "TOPLEFT", list, up and "BOTTOMLEFT" or "TOPLEFT", x, 0)
			tab:SetSize(width, height)
			PaintTab(tab, section.id == chosen)
			x = x + width
		end
	end
	return height
end

-- ####################################################################################################################
-- ##### Scrolling ####################################################################################################
-- ####################################################################################################################

local function ShowPart()
	local most = max(0, contentHeight - viewHeight)
	offset = max(0, min(offset, most))
	view:SetVerticalScroll(offset)
	list:EnableMouseWheel(most > 0) -- without anything to scroll the wheel belongs to the camera
	list.mark:SetShown(most > 0)
	if most == 0 then return end
	local length = max(16, floor(viewHeight * viewHeight / contentHeight + 0.5))
	list.mark:SetSize(MARK, length)
	list.mark:ClearAllPoints()
	list.mark:SetPoint("TOPRIGHT", view, "TOPRIGHT", -2, -(viewHeight - length) * offset / most)
	list.mark:SetColorTexture(LUIm:GetAccent())
end

---@param distance number @ down when it is positive
function Quests:Scroll(distance)
	self:HideCover() -- another entry is under the mouse now
	offset = offset + distance
	ShowPart()
end

-- ####################################################################################################################
-- ##### List #########################################################################################################
-- ####################################################################################################################

---@param holder Frame
function Quests:CreateList(holder)
	list = CreateFrame("Frame", nil, holder)
	list:SetFrameLevel(holder:GetFrameLevel() + 2)
	list:Hide()
	list.panel = LUIm:CreatePanel(list)
	list.panel:SetAllPoints(list)
	list.neon = LUIm:CreateNeonSides(list)
	list:SetScript("OnMouseWheel", OnWheel)
	view = CreateFrame("ScrollFrame", nil, list)
	content = CreateFrame("Frame", nil, view)
	view:SetScrollChild(content)
	list.mark = list:CreateTexture(nil, "OVERLAY")
	self.list = list
end

-- Read what is in the sections, and decide which one is seen. Returns how many have something.
local function ReadSections()
	local count, first, found, before = 0, nil, false, chosen
	for _, section in ipairs(SECTIONS) do
		section.read(Quests, section.entries)
		if #section.entries > 0 then
			count = count + 1
			first = first or section.id
			found = found or section.id == wanted
		end
	end
	chosen = found and wanted or first or chosen
	if chosen ~= before then offset = 0 end
	return count
end

local function DrawEntries(width, count)
	local tabbed = Quests.db.profile.tabs
	local y, used, titles = PADDING, 0, 0
	for _, section in ipairs(SECTIONS) do
		if #section.entries > 0 and (not tabbed or section.id == chosen) then
			if count > 1 and not tabbed then
				titles = titles + 1
				y = PlaceHeading(titles, section.title, y)
			end
			for _, entry in ipairs(section.entries) do
				used = used + 1
				local block = blocks[used] or CreateBlock()
				blocks[used] = block
				block:ClearAllPoints()
				block:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
				block:SetWidth(width)
				block:Show()
				local height = FillBlock(block, entry, width)
				block:SetHeight(height)
				y = y + height + ENTRY_GAP
			end
		end
	end
	for i = used + 1, #blocks do blocks[i]:Hide() end
	for i = titles + 1, #headings do headings[i]:Hide() end
	return y - ENTRY_GAP + PADDING
end

--- Read everything and draw it. Runs in fights too.
function Quests:Draw()
	self:HideCover()
	local count = ReadSections()
	local shown = count > 0 and not self.showsGame
	self.shown, self.needed = shown, nil
	local seen = shown and not self:IsQuiet()
	list:SetShown(seen)
	self:UpdateItems()
	if not seen then return end
	local settings, up = self.db.profile, self:GrowsUp()
	local side = up and "BOTTOM" or "TOP"
	list:ClearAllPoints()
	list:SetPoint(side .. "LEFT", self.frame, side .. "LEFT", 0, 0)
	list:SetWidth(settings.width)
	list.panel:SetOpacity(settings.opacity)
	list.neon:Show(settings.neon)
	list.neon:SetColor(LUIm:GetAccent())
	content:SetWidth(settings.width)
	local head = DrawTabs(count, up)
	contentHeight = DrawEntries(settings.width, count)
	content:SetHeight(contentHeight)
	self.needed = contentHeight + head
	viewHeight = min(contentHeight, max(TAB, floor(self:GetRoom()) - head))
	list:SetHeight(viewHeight + head)
	view:ClearAllPoints()
	view:SetPoint("TOPLEFT", list, "TOPLEFT", 0, up and 0 or -head)
	view:SetSize(settings.width, viewHeight)
	ShowPart()
end

--- The quests with an item to use, in the order of the list.
---@param into LUImQuestEntry[] @ is filled
function Quests:GetQuestsWithItems(into)
	wipe(into)
	for _, entry in ipairs(SECTIONS[1].entries) do
		if entry.item then into[#into + 1] = entry end
	end
end
