--- The window: who talks at the top, the page in the middle, and the buttons at the bottom. It is always as large as the settings say, so that the buttons
--- are at the same place on every page; what does not fit is scrolled.
---
--- It is dragged by every empty place. So nothing that only lies there may take clicks, and what is there to be clicked lies above the window.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Dialogs = LUIm:GetModule("Dialogs") ---@type LUImDialogs
local UI = LUIm.UI

local CreateFrame, floor, ipairs, issecretvalue, max, min, pairs, pcall, type =
	CreateFrame, math.floor, ipairs, issecretvalue, math.max, math.min, pairs, pcall, type

local PAD = 18 -- around everything
local HEAD, PORTRAIT = 66, 40 -- the part with the name
local BUTTON, GAP = 34, 10 -- how high the buttons are, and the space between things
local FOOT = BUTTON + 2 * PAD - 6
local BAR = 14 -- at the right, for the bar to scroll with
local ABOVE = 10 -- levels above the window, see modules/bags/window.lua
local ROW, ROW_ICON = 30, 18 -- an answer
local ITEM, ITEM_EDGE = 36, 3 -- an icon, and the shadow around it that the scrolling area would cut off
local TOOL, SPOKEN = 20, 32 -- the button to close, and the room for one of the addon Spoken
-- A line of about 65 letters is easy to read, and one is about half as wide as the font is high.
local LINE = 33

local STYLES = {head = {1, 1, 1}, soft = {0.65, 0.65, 0.65}, warning = {1, 0.4, 0.4}, normal = {0.92, 0.92, 0.92}}

local texts, rows, items = {}, {}, {} -- made when they are first needed

-- ####################################################################################################################
-- ##### Tooltips #####################################################################################################
-- ####################################################################################################################

local function ShowSpell(owner, id)
	_G.GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	_G.GameTooltip:SetSpellByID(id)
	_G.GameTooltip:Show()
end

local function ShowItem(owner, item)
	if item.object == "spell" then return ShowSpell(owner, item.id) end
	if item.object ~= "item" and item.object ~= "currency" then return end
	local tooltip = _G.GameTooltip
	tooltip:SetOwner(owner, "ANCHOR_RIGHT")
	if item.object == "item" then tooltip:SetQuestItem(item.kind, item.index) else tooltip:SetQuestCurrency(item.kind, item.index) end
	if item.best then tooltip:AddLine(L["The most valuable of them."], 1, 0.82, 0) end
	tooltip:Show()
	if item.object == "item" and type(_G.GameTooltip_ShowCompareItem) == "function" then _G.GameTooltip_ShowCompareItem(tooltip) end
end

-- ####################################################################################################################
-- ##### Answers ######################################################################################################
-- ####################################################################################################################

local function PaintRow(button, hovered)
	local r, g, b = LUIm:GetAccent()
	if hovered then button.fill:SetColorTexture(r, g, b, 0.35) else button.fill:SetColorTexture(1, 1, 1, 0.06) end
	if hovered then
		button.text:SetTextColor(1, 1, 1)
	elseif button.row.gray then
		button.text:SetTextColor(0.6, 0.6, 0.6)
	else
		button.text:SetTextColor(0.92, 0.92, 0.92)
	end
end

local function CreateRow(parent)
	local button = CreateFrame("Button", nil, parent)
	button.fill = button:CreateTexture(nil, "BACKGROUND")
	button.fill:SetAllPoints(button)
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetPoint("LEFT", button, "LEFT", 8, 0)
	button.number = button:CreateFontString(nil, "ARTWORK")
	button.number:SetPoint("RIGHT", button, "RIGHT", -10, 0)
	button.number:SetTextColor(0.5, 0.5, 0.5)
	button.text = button:CreateFontString(nil, "ARTWORK")
	button.text:SetPoint("LEFT", button, "LEFT", 8 + ROW_ICON + 8, 0)
	button.text:SetJustifyH("LEFT")
	button.text:SetWordWrap(true)
	button:SetScript("OnClick", function() button.row.onClick() end)
	button:SetScript("OnEnter", function()
		PaintRow(button, true)
		if button.row.spell then ShowSpell(button, button.row.spell) end
	end)
	button:SetScript("OnLeave", function()
		PaintRow(button)
		UI:HideTooltip(button)
	end)
	return button
end

-- The height of a text. It could be secret, as the text itself; then there is room for a few lines.
local function GetTextHeight(text, size)
	local height = text:GetStringHeight()
	return issecretvalue(height) and size * 6 or height
end

local function DrawRow(button, row, width, settings)
	button.row = row
	button:SetWidth(width)
	if row.atlas then
		button.icon:SetAtlas(row.atlas)
	else
		button.icon:SetTexCoord(0, 1, 0, 1) -- it may have been a piece of an atlas before
		button.icon:SetTexture(row.icon)
	end
	button.icon:SetSize(ROW_ICON, ROW_ICON)
	button.icon:SetDesaturated(row.pale == true)
	button.icon:SetAlpha(row.gray and 0.6 or 1)
	LUIm.SetFont(button.number, settings.fontSize - 2)
	button.number:SetText(settings.keys and row.number or "")
	button.text:SetWidth(width - 8 - ROW_ICON - 8 - 30)
	LUIm.SetFont(button.text, settings.fontSize)
	button.text:SetText(row.text)
	local height = max(ROW, floor(GetTextHeight(button.text, settings.fontSize) + 12))
	button:SetHeight(height)
	PaintRow(button, button:IsMouseOver())
	return height
end

-- ####################################################################################################################
-- ##### Items ########################################################################################################
-- ####################################################################################################################

local function PaintCell(cell, hovered)
	local item = cell.item
	local r, g, b = LUIm:GetAccent()
	if item.chosen then
		cell.fill:SetColorTexture(r, g, b, 0.25)
	else
		cell.fill:SetColorTexture(1, 1, 1, hovered and item.onClick and 0.14 or 0.05)
	end
	for _, side in ipairs(cell.sides) do
		side:SetShown(item.chosen == true)
		side:SetColorTexture(r, g, b, 1)
	end
end

local function OnClickItem(cell)
	local item = cell.item
	if item.link and _G.IsModifiedClick() and _G.HandleModifiedItemClick(item.link) then return end
	if item.onClick then item.onClick() end
end

local function CreateCell(parent)
	local cell = CreateFrame("Button", nil, parent)
	cell.fill = cell:CreateTexture(nil, "BACKGROUND")
	cell.fill:SetAllPoints(cell)
	-- The edge of the chosen one.
	cell.sides = {}
	for i, points in ipairs({{"TOPLEFT", "TOPRIGHT"}, {"BOTTOMLEFT", "BOTTOMRIGHT"}, {"TOPLEFT", "BOTTOMLEFT"}, {"TOPRIGHT", "BOTTOMRIGHT"}}) do
		local side = cell:CreateTexture(nil, "BORDER")
		side:SetPoint(points[1], cell, points[1], 0, 0)
		side:SetPoint(points[2], cell, points[2], 0, 0)
		if i <= 2 then side:SetHeight(2) else side:SetWidth(2) end
		cell.sides[i] = side
	end
	cell.holder = CreateFrame("Frame", nil, cell)
	cell.holder:SetSize(ITEM, ITEM)
	cell.holder:SetPoint("LEFT", cell, "LEFT", 6, 0)
	cell.icon = LUIm:CreateIcon(cell.holder)
	cell.edge = LUIm:CreateIconEdge(cell.holder)
	cell.count = cell.holder:CreateFontString(nil, "OVERLAY")
	cell.count:SetPoint("BOTTOMRIGHT", cell.holder, "BOTTOMRIGHT", -3, 3)
	cell.best = cell.holder:CreateTexture(nil, "OVERLAY")
	cell.best:SetSize(16, 16)
	cell.best:SetPoint("TOPLEFT", cell.holder, "TOPLEFT", -2, 2)
	cell.best:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
	cell.number = cell:CreateFontString(nil, "ARTWORK")
	cell.number:SetPoint("RIGHT", cell, "RIGHT", -8, 0)
	cell.number:SetTextColor(0.5, 0.5, 0.5)
	cell.name = cell:CreateFontString(nil, "ARTWORK")
	cell.name:SetPoint("LEFT", cell.holder, "RIGHT", 10, 0)
	cell.name:SetJustifyH("LEFT")
	cell.name:SetWordWrap(true)
	cell.name:SetMaxLines(2)
	cell:SetScript("OnClick", OnClickItem)
	cell:SetScript("OnEnter", function()
		PaintCell(cell, true)
		ShowItem(cell, cell.item)
	end)
	cell:SetScript("OnLeave", function()
		PaintCell(cell)
		UI:HideTooltip(cell)
	end)
	return cell
end

local function WriteCount(item)
	local count = item.count or 1
	if item.have then return LUIm.WriteNumber(item.have) .. "/" .. LUIm.WriteNumber(count) end
	return count > 1 and LUIm.WriteNumber(count) or ""
end

local function DrawCell(cell, item, width, height, settings)
	cell.item = item
	cell:SetSize(width, height)
	cell.icon:SetTexture(item.icon)
	-- As in the window of the game: red is what the player cannot use.
	if item.usable then cell.icon:SetVertexColor(1, 1, 1) else cell.icon:SetVertexColor(1, 0.3, 0.3) end
	local r, g, b = 0.92, 0.92, 0.92
	cell.edge:SetShown(item.quality ~= nil and item.quality > 1)
	if item.quality then
		r, g, b = _G.C_Item.GetItemQualityColor(item.quality)
		cell.edge:SetVertexColor(r, g, b)
	end
	LUIm.SetFont(cell.count, 12, "OUTLINE")
	cell.count:SetText(WriteCount(item))
	if item.have and item.have < (item.count or 1) then cell.count:SetTextColor(1, 0.4, 0.4) else cell.count:SetTextColor(1, 1, 1) end
	cell.best:SetShown(item.best == true)
	LUIm.SetFont(cell.number, settings.fontSize - 2)
	cell.number:SetText(settings.keys and item.number or "")
	cell.name:SetWidth(width - ITEM - 16 - (item.number and settings.keys and 22 or 8))
	LUIm.SetFont(cell.name, settings.fontSize - 1)
	cell.name:SetText(item.name)
	cell.name:SetTextColor(r, g, b)
	PaintCell(cell, cell:IsMouseOver())
end

-- ####################################################################################################################
-- ##### Page #########################################################################################################
-- ####################################################################################################################

local function Take(list, index, create, parent)
	list[index] = list[index] or create(parent)
	list[index]:Show()
	return list[index]
end

local function CreatePageText(parent)
	local text = parent:CreateFontString(nil, "ARTWORK")
	text:SetJustifyH("LEFT")
	text:SetWordWrap(true)
	return text
end

local function PaintButton(button, info)
	button.frame:SetShown(info ~= nil)
	if not info then return end
	button:SetText(info.text)
	button:SetEnabled(info.enabled ~= false)
end

--- Draw the page into the window, which stays where it is.
function Dialogs:DrawPage()
	local window, page, settings = self.window, self.page, self.db.profile
	local child, size = window.scroll.child, settings.fontSize
	local width = settings.width - 2 * PAD - BAR
	local used = {texts = 0, rows = 0, items = 0}
	local top, before = 0, nil

	local function Place(region, height, gap)
		region:ClearAllPoints()
		region:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -top)
		top, before = top + height + gap, region
	end
	local function AddText(text, fontSize, r, g, b)
		used.texts = used.texts + 1
		local region = Take(texts, used.texts, CreatePageText, child)
		region:SetWidth(min(width, floor(size * LINE)))
		LUIm.SetFont(region, fontSize)
		region:SetSpacing(floor(fontSize * 0.3))
		region:SetText(text)
		region:SetTextColor(r, g, b)
		Place(region, GetTextHeight(region, fontSize), GAP + 2)
	end

	if page.title then
		local r, g, b = LUIm:GetAccent()
		AddText(page.title, settings.titleSize, r, g, b)
	end
	for _, part in ipairs(page.parts) do
		if part.kind == "text" then
			local color = STYLES[part.style or "normal"]
			if part.style == "head" and before then top = top + 6 end
			AddText(part.text, part.style == "head" and size + 2 or size, color[1], color[2], color[3])
		elseif part.kind == "row" then
			used.rows = used.rows + 1
			local button = Take(rows, used.rows, CreateRow, child)
			Place(button, DrawRow(button, part.row, width, settings), 4)
		else
			local columns = width >= 340 and 2 or 1
			local each, height = floor((width - (columns - 1) * 6) / columns), max(ITEM + 2 * ITEM_EDGE + 2, 2 * size + 10)
			for i, item in ipairs(part.items) do
				used.items = used.items + 1
				local cell = Take(items, used.items, CreateCell, child)
				DrawCell(cell, item, each, height, settings)
				cell:ClearAllPoints()
				cell:SetPoint("TOPLEFT", child, "TOPLEFT", (i - 1) % columns * (each + 6), -top)
				if i % columns == 0 or i == #part.items then top = top + height + 6 end
			end
			top = top + 6
		end
	end
	for i = used.texts + 1, #texts do texts[i]:Hide() end
	for i = used.rows + 1, #rows do rows[i]:Hide() end
	for i = used.items + 1, #items do items[i]:Hide() end
	window.scroll:SetContentHeight(top)
	PaintButton(window.main, page.main)
	PaintButton(window.other, page.other)
end

-- ####################################################################################################################
-- ##### Who Talks ####################################################################################################
-- ####################################################################################################################

-- A friend of the character says how far the friendship is.
local function WriteFriendship()
	local talk = _G.C_GossipInfo
	local info = type(talk.GetFriendshipReputation) == "function" and talk.GetFriendshipReputation(0)
	if not info or not info.friendshipFactionID or info.friendshipFactionID <= 0 or not info.reaction then return end
	if not info.nextThreshold then return info.reaction end
	return ("%s %d/%d"):format(info.reaction, info.standing - info.reactionThreshold, info.nextThreshold - info.reactionThreshold)
end

local function GetUnit(self)
	local visit = self.visit
	return visit and (visit.kind == "gossip" and "npc" or visit.kind ~= "example" and "questnpc") or nil
end

function Dialogs:UpdatePortrait()
	local window, unit = self.window, GetUnit(self)
	if unit and _G.UnitExists(unit) then
		_G.SetPortraitTexture(window.portrait, unit)
	else
		window.portrait:SetTexture("Interface\\QuestFrame\\UI-QuestLog-BookIcon")
	end
end

local function UpdateHead(self)
	local window, unit = self.window, GetUnit(self)
	self:UpdatePortrait()
	-- The name can be secret; a text takes it all the same.
	local name = unit and _G.UnitName(unit)
	if issecretvalue(name) or name then window.name:SetText(name) else window.name:SetText(self.visit.kind == "example" and L["Somebody"] or "") end
	local place, friend = _G.GetZoneText(), self.visit.kind == "gossip" and WriteFriendship()
	window.place:SetText(friend and place .. "   " .. friend or place)
end

-- ####################################################################################################################
-- ##### Spoken #######################################################################################################
-- ####################################################################################################################

--- Whether the addon Spoken is there, which reads the texts out. It begins by itself, and has buttons for others to stop and to repeat it.
---@return boolean
function Dialogs:HasSpoken()
	local spoken = _G.Spoken
	if type(spoken) ~= "table" or type(spoken.IsCompatible) ~= "function" or type(spoken.CreateControl) ~= "function" then return false end
	local ok, compatible = pcall(spoken.IsCompatible, spoken, 1)
	return ok and compatible == true
end

local function UpdateSpoken(self)
	local window, wanted = self.window, self.db.profile.spoken and self:HasSpoken()
	if wanted and not window.spoken then
		window.spoken = CreateFrame("Frame", nil, window.frame)
		window.spoken:SetFrameLevel(window.frame:GetFrameLevel() + ABOVE)
		window.spoken:SetAllPoints(window.close)
		for i, kind in ipairs({"stop", "pause"}) do
			local ok, control = pcall(_G.Spoken.CreateControl, _G.Spoken, window.spoken, kind)
			if ok and control then control:SetPoint("CENTER", window.spoken, "CENTER", -i * SPOKEN, 0) end
		end
	end
	if window.spoken then window.spoken:SetShown(wanted == true) end
	window.name:SetPoint("TOPRIGHT", window.frame, "TOPRIGHT", -PAD - TOOL - 4 - (wanted and 2 * SPOKEN or 0), -PAD + 2)
end

-- ####################################################################################################################
-- ##### Window #######################################################################################################
-- ####################################################################################################################

-- The place counts in units of the screen, whatever the scale of the window.
local function GetPlace()
	local settings = Dialogs.db.profile
	return LUIm.KeepOnScreen(settings.point, settings.x, settings.y, settings.width * settings.scale, settings.height * settings.scale)
end

local function PlaceWindow(window)
	local settings = Dialogs.db.profile
	local x, y = GetPlace()
	window.frame:ClearAllPoints()
	window.frame:SetPoint(settings.point, UIParent, settings.point, x / settings.scale, y / settings.scale)
end

local function MakeMovable(window, handle)
	LUIm.MakeDraggable(handle, function()
		if not Dialogs.db.profile.locked then return GetPlace() end
	end, function(x, y)
		local settings = Dialogs.db.profile
		x, y = LUIm.KeepOnScreen(settings.point, x, y, settings.width * settings.scale, settings.height * settings.scale)
		settings.x, settings.y = floor(x + 0.5), floor(y + 0.5)
		PlaceWindow(window)
	end)
end

local function CreateClose(frame)
	local close = CreateFrame("Button", nil, frame)
	close:SetFrameLevel(frame:GetFrameLevel() + ABOVE)
	close:SetSize(TOOL, TOOL)
	close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD + 4, -PAD + 4)
	close.icon = close:CreateTexture(nil, "ARTWORK")
	close.icon:SetAllPoints(close)
	close.icon:SetTexture(UI:Icon("close"))
	close.icon:SetVertexColor(0.75, 0.75, 0.75)
	close:SetScript("OnEnter", function()
		close.icon:SetVertexColor(LUIm:GetAccent())
		UI:ShowTooltip(close, _G.CLOSE or L["Close"])
	end)
	close:SetScript("OnLeave", function()
		close.icon:SetVertexColor(0.75, 0.75, 0.75)
		UI:HideTooltip(close)
	end)
	close:SetScript("OnClick", function() Dialogs:Leave() end)
	return close
end

local function CreateFootButton(frame, key, style, point)
	local button = UI:CreateButton(frame, {text = "", style = style, width = 100, height = BUTTON, onClick = function()
		local info = Dialogs.page and Dialogs.page[key]
		if info then info.onClick() end
	end})
	button.frame:SetFrameLevel(frame:GetFrameLevel() + ABOVE)
	button.frame:SetPoint(point, frame, point, point == "BOTTOMLEFT" and PAD or -PAD, PAD)
	return button
end

local function CreateWindow()
	local frame = CreateFrame("Frame", "LUImDialogs", UIParent)
	local window = {frame = frame, lines = {}}
	frame:Hide()
	frame:SetFrameStrata("MEDIUM") -- as the windows of the game
	frame:SetToplevel(true)
	MakeMovable(window, frame)
	window.panel = LUIm:CreatePanel(frame)
	window.panel:SetAllPoints(frame)
	for _, side in ipairs({"top", "bottom"}) do
		local line = LUIm:CreateNeonLine(frame)
		line:SetPoint(side:upper() .. "LEFT", frame, side:upper() .. "LEFT", 0, 0)
		line:SetPoint(side:upper() .. "RIGHT", frame, side:upper() .. "RIGHT", 0, 0)
		window.lines[side] = line
	end
	window.portrait = frame:CreateTexture(nil, "ARTWORK")
	window.portrait:SetSize(PORTRAIT, PORTRAIT)
	window.portrait:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -PAD + 4)
	window.close = CreateClose(frame)
	window.name = frame:CreateFontString(nil, "ARTWORK")
	window.name:SetPoint("TOPLEFT", window.portrait, "TOPRIGHT", 12, -2)
	window.name:SetJustifyH("LEFT")
	window.name:SetWordWrap(false)
	window.name:SetTextColor(1, 1, 1)
	window.place = frame:CreateFontString(nil, "ARTWORK")
	window.place:SetPoint("BOTTOMLEFT", window.portrait, "BOTTOMRIGHT", 12, 2)
	window.place:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -PAD, -PAD + 6 - PORTRAIT)
	window.place:SetJustifyH("LEFT")
	window.place:SetWordWrap(false)
	window.place:SetTextColor(0.65, 0.65, 0.65)
	for _, y in ipairs({-HEAD, FOOT}) do
		local side = y < 0 and "TOP" or "BOTTOM"
		local line = frame:CreateTexture(nil, "ARTWORK")
		line:SetHeight(1)
		line:SetPoint(side .. "LEFT", frame, side .. "LEFT", PAD, y)
		line:SetPoint(side .. "RIGHT", frame, side .. "RIGHT", -PAD, y)
		line:SetColorTexture(1, 1, 1, 0.12)
	end
	window.scroll = UI:CreateScroll(frame)
	window.scroll.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -HEAD - GAP)
	window.scroll.frame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PAD, FOOT + GAP)
	MakeMovable(window, window.scroll.frame) -- it has the mouse for the wheel, so the window below does not get the clicks
	window.other = CreateFootButton(frame, "other", "Plain", "BOTTOMLEFT")
	window.main = CreateFootButton(frame, "main", "Primary", "BOTTOMRIGHT")
	return window
end

--- What depends on the settings and the colors only.
function Dialogs:PaintWindow()
	local window, settings = self.window, self.db.profile
	window.frame:SetScale(settings.scale)
	window.frame:SetSize(settings.width, settings.height)
	PlaceWindow(window)
	window.panel:SetOpacity(settings.opacity)
	for side, line in pairs(window.lines) do
		line:SetShown(settings.neon == side or settings.neon == "both")
		line:SetColor(LUIm:GetAccent())
	end
	LUIm.SetFont(window.name, settings.fontSize + 2)
	LUIm.SetFont(window.place, settings.fontSize - 2)
	local each = floor((settings.width - 2 * PAD - GAP) / 2)
	window.main:SetWidth(each)
	window.other:SetWidth(each)
	UpdateSpoken(self)
end

--- Show the current page from its beginning.
---@param opened boolean @ there was no window before
function Dialogs:OpenWindow(opened)
	self.window = self.window or CreateWindow()
	local window = self.window
	if opened then self:PaintWindow() end
	UpdateHead(self)
	self:DrawPage()
	window.scroll:ScrollTo(0)
	if not opened then return end
	window.frame:Show()
	window.frame:Raise()
	UI:PushEscape(self, function() self:Leave() end)
	self:UpdateKeys()
end

function Dialogs:CloseWindow()
	UI:ReleaseEscape(self)
	self.window.frame:Hide()
end
