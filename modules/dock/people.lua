--- Friends and guild on the dock: how many are online, and a list of them that opens at the number, see panel.lua. Both lists share one panel and its
--- rows.
---
--- The data comes with the events of the game; the server is asked once when an entry is shown first and once when its list opens. Any value can
--- be secret: what cannot be read is left out. Names of Battle.net friends are only shown and never saved.
---
--- A click that opens the chat for a whisper must not run through code of an addon, which would taint the chat. So a row has a link to the
--- player, in a frame made from Blizzard's own template for links in a text: the click is answered by Blizzard's code alone. What can be clicked
--- of a link is what is drawn of it, so it is a see-through texture as wide as the row, over the columns.
---
--- Names of Battle.net friends are texts the client protects and only fills in when it draws them. Their length says nothing about their width.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Dock = LUIm:GetModule("Dock") ---@type LUImDock
local SetFont = LUIm.SetFont

local CreateFrame, C_Timer, floor, format, ipairs, issecretvalue, max, min, pairs, select, sort, tonumber, tostring, type =
	CreateFrame, C_Timer, math.floor, string.format, ipairs, issecretvalue, math.max, math.min, pairs, select, table.sort, tonumber, tostring, type

local PADDING, SPACE = 10, 12 -- around everything; between two columns
local ROW, FONT = 18, 11
local TITLE, TITLE_FONT = 20, 13
local HINT, HINT_FONT = 18, 10
local LEAST_ROWS = 5 -- if there are so many people; where they have no room the whole list gets smaller
local STEP = 3 -- rows for one step of the wheel
local MARK = 2 -- width of the mark that shows how far the list is scrolled
local MESSAGE_LINES = 4
local BLANK = "Interface\\AddOns\\" .. LUIm.name .. "\\media\\blank.tga" -- see-through, what the link of a row is made of
local LEAST_WIDTH = 300 -- of what is in the panel, whatever was measured

local WHITE, TEXT, MUTED = {1, 1, 1}, {0.8, 0.8, 0.8}, {0.6, 0.6, 0.6}

-- The columns, how wide they can be and have to be, their color, and the setting that turns one off. An empty one takes no space.
local COLUMNS = {
	{key = "name", width = 220, least = 150},
	{key = "level", width = 40},
	{key = "zone", width = 170, color = TEXT},
	{key = "note", width = 170, color = MUTED, setting = "peopleNotes"},
	{key = "rank", width = 120, color = MUTED, setting = "peopleRanks"},
}

---@class LUImPerson
---@field name string @ with colors
---@field class string? @ token, for the color of the name
---@field level number?
---@field zone string? @ or the game
---@field note string?
---@field rank string?
---@field order number? @ of the rank, 0 is the highest
---@field sorted string? @ the name without anything else
---@field link string? @ the start of the link that whispers
---@field invite string? @ name of the character to invite
---@field account number? @ or its number, for a friend on Battle.net

-- ####################################################################################################################
-- ##### Values #######################################################################################################
-- ####################################################################################################################

-- Something the client may keep secret, or nil. Always one value, because `tonumber` does not take none.
local function Readable(value)
	if issecretvalue(value) then return nil end
	return value
end

-- A text with something in it, or nil.
local function Word(value)
	if not issecretvalue(value) and type(value) == "string" and value ~= "" then return value end
end

local function Has(space, name) return space ~= nil and type(space[name]) == "function" end

local function Colored(text, r, g, b)
	return format("|cff%02x%02x%02x%s|r", floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5), text)
end

-- The friends list tells the class in the language of the client only.
local tokens
local function GetClass(name)
	if not tokens then
		tokens = {}
		for _, list in ipairs({_G.LOCALIZED_CLASS_NAMES_MALE or {}, _G.LOCALIZED_CLASS_NAMES_FEMALE or {}}) do
			for token, localized in pairs(list) do tokens[localized] = token end
		end
	end
	return name and tokens[name]
end

local function AddAway(name, afk, dnd)
	local mark = Readable(afk) and L["AFK"] or Readable(dnd) and L["DND"]
	return mark and name .. " " .. Colored(mark, MUTED[1], MUTED[2], MUTED[3]) or name
end

-- ##### Guild ########################################################################################################

local function CountGuild()
	return Readable((select(2, _G.GetNumGuildMembers())))
end

-- The orders of the guild. By rank, then zone and name, is what the old LUI had.
local ORDERS = {name = function(a, b) return a.sorted < b.sorted end}
function ORDERS.zone(a, b)
	if a.zone ~= b.zone then return (a.zone or "") < (b.zone or "") end
	return a.sorted < b.sorted
end
function ORDERS.rank(a, b)
	if a.order ~= b.order then return a.order < b.order end
	return ORDERS.zone(a, b)
end
function ORDERS.level(a, b)
	local first, second = a.level or 0, b.level or 0
	if first ~= second then return first > second end
	return a.sorted < b.sorted
end

local message -- of the day, as it was read last

-- Not in the fights in which the client locks the chat: there it is secret or blocked.
local function ReadMessage()
	local chat, guild = _G.C_ChatInfo, _G.C_GuildInfo
	if not Has(chat, "InChatMessagingLockdown") or not chat.InChatMessagingLockdown() then
		message = Has(guild, "GetMOTD") and Word(guild.GetMOTD()) or nil
	end
	return message
end

local function ReadGuild()
	local list = {}
	local total = Readable((_G.GetNumGuildMembers())) or 0
	for i = 1, total do
		local fullName, rank, rankIndex, level, _, zone, note, _, online, status, class = _G.GetGuildRosterInfo(i)
		fullName = Word(fullName)
		if fullName and Readable(online) then
			local name = _G.Ambiguate and _G.Ambiguate(fullName, "guild") or fullName
			status = Readable(status)
			list[#list + 1] = {
				name = AddAway(name, status == 1, status == 2), sorted = name, class = Readable(class), level = Readable(level), zone = Word(zone),
				note = Word(note), rank = Word(rank), order = Readable(rankIndex) or 99, link = "|Hplayer:" .. fullName .. "|h", invite = fullName,
			}
		end
	end
	sort(list, ORDERS[Dock.db.profile.guildOrder] or ORDERS.rank)
	return {people = list, title = Word((_G.GetGuildInfo("player"))) or L["Guild"], online = #list, total = total, message = ReadMessage()}
end

-- ##### Friends ######################################################################################################

local function HasBattleNet()
	local net = _G.C_BattleNet
	if not Has(net, "GetFriendAccountInfo") or type(_G.BNGetNumFriends) ~= "function" then return false end
	if type(_G.BNFeaturesEnabled) == "function" and not _G.BNFeaturesEnabled() then return false end
	return not Has(net, "IsBattleNetFriendsListEnabled") or net.IsBattleNetFriendsListEnabled() ~= false
end

local function HasRealmFriends()
	local friends = _G.C_FriendList
	if not Has(friends, "GetFriendInfoByIndex") then return false end
	return not Has(friends, "IsLegacyFriendSystemEnabled") or friends.IsLegacyFriendSystemEnabled() == true
end

-- What a friend in another game or in another version of this one is doing.
local function DescribeGame(game, client)
	local presence = Word(game.richPresence)
	if client == _G.BNET_CLIENT_WOW then return presence and format(L["WoW: %s"], presence) or L["WoW"] end
	return presence or (client == "App" or client == "BSAp") and L["In the app"] or client
end

local function ReadAccount(info, game, here, client)
	local account, character = Word(info.accountName), Word(game.characterName)
	local class = Word(game.classFilename) or GetClass(Word(game.className))
	if client ~= _G.BNET_CLIENT_WOW then character = nil end -- in other games it is something else
	local name = account or character
	if not name then return end
	if account and character then name = format("%s (%s)", account, Colored(character, LUIm:GetColor(class))) end
	local id = Readable(info.bnetAccountID)
	return {
		name = AddAway(name, Readable(info.isAFK) or game.isGameAFK, Readable(info.isDND) or game.isGameBusy), level = here and tonumber(Readable(game.characterLevel)) or nil,
		zone = here and (Word(game.areaName) or Word(game.richPresence)) or not here and DescribeGame(game, client) or nil, note = Word(info.note),
		link = account and id and format("|HBNplayer:%s:%s|h", account, id) or nil, account = here and Readable(game.gameAccountID) or nil,
	}
end

-- Those who are online: in this game into `list`, the others into `others` if there is one. Returns how many friends there are.
local function ReadBattleNet(list, others)
	local total = Readable((_G.BNGetNumFriends())) or 0
	for i = 1, total do
		local info = _G.C_BattleNet.GetFriendAccountInfo(i)
		local game = info and info.gameAccountInfo
		if game and Readable(game.isOnline) then
			local client = Word(game.clientProgram)
			local here = client ~= nil and client == _G.BNET_CLIENT_WOW and Readable(game.wowProjectID) == _G.WOW_PROJECT_ID
			local target = here and list or others
			if target then target[#target + 1] = ReadAccount(info, game, here, client) end
		end
	end
	return total
end

local function ReadRealmFriends(list)
	local total = Readable(_G.C_FriendList.GetNumFriends()) or 0
	for i = 1, total do
		local info = _G.C_FriendList.GetFriendInfoByIndex(i)
		local name = info and Word(info.name)
		if name and Readable(info.connected) then
			list[#list + 1] = {
				name = AddAway(name, info.afk, info.dnd), class = GetClass(Word(info.className)), level = Readable(info.level), zone = Word(info.area),
				note = Word(info.notes), link = "|Hplayer:" .. name .. "|h", invite = name,
			}
		end
	end
	return total
end

local function ReadFriends()
	local list, others, total = {}, Dock.db.profile.peopleOthers and {} or nil, 0
	if HasBattleNet() then total = total + ReadBattleNet(list, others) end
	if HasRealmFriends() then total = total + ReadRealmFriends(list) end
	local online = #list
	if others and #others > 0 then
		online = online + #others
		list[#list + 1] = {header = L["Other games and the app"]}
		for _, person in ipairs(others) do list[#list + 1] = person end
	end
	return {people = list, title = L["Friends"], online = online, total = total}
end

-- ####################################################################################################################
-- ##### List #########################################################################################################
-- ####################################################################################################################

local panel
local content = {people = {}} -- what is in it now
local offset = 0 -- rows that are scrolled out at the top

-- Blizzard's template answers the click on a link. Without it there are no whispers.
local LINKS = "InlineHyperlinkFrameTemplate"
local hasLinks

local function Invite(person)
	if person.account and Has(_G.C_BattleNet, "InviteFriend") then
		_G.C_BattleNet.InviteFriend(person.account)
	elseif person.invite and Has(_G.C_PartyInfo, "InviteUnit") then
		_G.C_PartyInfo.InviteUnit(person.invite)
	end
end

-- With Alt the click is for the row and not for the link.
local function UpdateLinks()
	if not hasLinks then return end
	local enabled = not _G.IsAltKeyDown()
	for _, row in ipairs(panel.rows) do row:SetHyperlinksEnabled(enabled) end
end

local lit -- the row under the mouse

local function Light(row)
	if lit then lit.hover:Hide() end
	lit = row
	if lit then lit.hover:Show() end
end

-- What the client tells about the mouse is not enough: over a link it may say that the row was left, and nothing at all when the list is
-- scrolled or drawn anew. So whenever something changes the rows are asked.
local function UpdateLight()
	for i = 1, panel.shownRows or 0 do
		local row = panel.rows[i]
		if row and row:IsMouseOver() then return Light(row.person and row) end
	end
	Light(nil)
end

local function LeaveRow()
	UpdateLight()
	panel:CloseSoon()
end

local function CreateRow(index)
	local row = CreateFrame("Button", nil, panel, hasLinks and LINKS or nil)
	local function EnterRow() Light(row.person and row) end
	if hasLinks then
		-- Those of the template would show a tooltip, which there is none of for a player. OnHyperlinkClick has to stay Blizzard's.
		row:SetScript("OnHyperlinkEnter", EnterRow)
		row:SetScript("OnHyperlinkLeave", LeaveRow)
	end
	row:SetHeight(ROW)
	row.hover = row:CreateTexture(nil, "BACKGROUND")
	row.hover:SetAllPoints(row)
	row.hover:SetColorTexture(1, 1, 1, 0.1)
	row.hover:Hide()
	row.texts = {}
	row.link = Dock.CreateText(row) -- without a width, so that it is never cut off
	SetFont(row.link, FONT)
	row.link:SetPoint("LEFT", row, "LEFT", 0, 0)
	for i in ipairs(COLUMNS) do
		row.texts[i] = Dock.CreateText(row)
		row.texts[i]:SetJustifyH("LEFT")
		SetFont(row.texts[i], FONT)
	end
	row.header = Dock.CreateText(row)
	SetFont(row.header, HINT_FONT)
	row.header:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 3)
	row:SetScript("OnEnter", EnterRow)
	row:SetScript("OnLeave", LeaveRow)
	row:SetScript("OnClick", function()
		if row.person and _G.IsAltKeyDown() then Invite(row.person) end
	end)
	panel.rows[index] = row
	return row
end

-- What a column says about somebody.
local function GetText(person, key)
	local text = person[key]
	if key == "level" then return text and text > 0 and tostring(text) or "" end
	return text or ""
end

local function PaintText(text, person, column)
	if column.key == "name" and person.class then
		text:SetTextColor(LUIm:GetColor(person.class))
	elseif column.key == "level" and person.level then
		text:SetTextColor(LUIm:GetLevelColor(person.level))
	else
		local color = column.color or WHITE
		text:SetTextColor(color[1], color[2], color[3])
	end
end

local function FillRow(row, person)
	row.person = not person.header and person or nil
	row.header:SetText(person.header or "")
	row.header:SetTextColor(LUIm:GetAccent())
	local link = hasLinks and person.link
	row.link:SetText(link and format("%s|T%s:%d:%d|t|h", link, BLANK, ROW, panel.rowWidth) or "")
	for i, column in ipairs(COLUMNS) do
		local text, width = row.texts[i], panel.widths[i]
		text:SetShown(width > 0 and not person.header)
		if width > 0 and not person.header then
			text:SetText(GetText(person, column.key))
			PaintText(text, person, column)
		end
	end
end

-- Show the part of the list that is scrolled to, in the columns as they are.
local function FillRows()
	local people, shown = content.people, panel.shownRows
	offset = max(0, min(offset, #people - shown))
	for i = 1, shown do FillRow(panel.rows[i], people[offset + i]) end
	local scrolled = #people > shown
	panel.mark:SetShown(scrolled)
	if scrolled then
		local length = shown * ROW
		panel.mark:SetSize(MARK, max(8, length * shown / #people))
		panel.mark:ClearAllPoints()
		panel.mark:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -(PADDING - MARK) / 2, -(panel.top + (length - panel.mark:GetHeight()) * offset / (#people - shown)))
	end
	UpdateLight()
end

-- Give the columns all the space they can have in which a text is cut off now. Returns whether there are any.
local function WidenColumns()
	local found = false
	for i, column in ipairs(COLUMNS) do
		if panel.widths[i] > 0 and panel.needs[i] < column.width then
			for index = 1, panel.shownRows do
				local text = panel.rows[index].texts[i]
				if text:IsShown() and Readable(text:IsTruncated()) then
					panel.needs[i], found = column.width, true
					break
				end
			end
		end
	end
	return found
end

local function CreateLine(size, color)
	local text = Dock.CreateText(panel)
	SetFont(text, size)
	text:SetTextColor(color[1], color[2], color[3])
	return text
end

local function GetPanel()
	if panel then return panel end
	local templates = _G.C_XMLUtil
	hasLinks = Has(templates, "GetTemplateInfo") and templates.GetTemplateInfo(LINKS) ~= nil
	panel = Dock.CreatePanel("LUImDockPeople")
	panel.rows, panel.needs, panel.widths = {}, {}, {} -- what the columns need, and what they have
	panel.title = CreateLine(TITLE_FONT, WHITE)
	panel.title:SetPoint("TOPLEFT", panel, "TOPLEFT", PADDING, -PADDING)
	panel.count = CreateLine(FONT, WHITE)
	panel.count:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PADDING, -PADDING - 1)
	panel.message = CreateLine(FONT, TEXT)
	panel.message:SetPoint("TOPLEFT", panel, "TOPLEFT", PADDING, -PADDING - TITLE)
	panel.message:SetJustifyH("LEFT")
	panel.message:SetWordWrap(true)
	panel.message:SetMaxLines(MESSAGE_LINES)
	panel.empty = CreateLine(FONT, MUTED)
	panel.empty:SetText(L["Nobody is online."])
	panel.hint = CreateLine(HINT_FONT, MUTED)
	panel.hint:SetText(hasLinks and L["Click to whisper, Alt-click to invite"] or L["Alt-click to invite"])
	panel.hint:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", PADDING, PADDING - 2)
	panel.measure = CreateLine(FONT, WHITE)
	panel.measure:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
	panel.measure:Hide()
	panel.mark = panel:CreateTexture(nil, "ARTWORK")
	panel:EnableMouseWheel(true)
	panel:SetScript("OnMouseWheel", function(_, delta)
		offset = offset - delta * STEP
		FillRows()
		if WidenColumns() then panel:Redraw() end -- wider, so it may need another place
	end)
	panel:SetScript("OnShow", function() panel:RegisterEvent("MODIFIER_STATE_CHANGED") end)
	panel:SetScript("OnHide", function()
		panel:UnregisterEvent("MODIFIER_STATE_CHANGED")
		Light(nil)
	end)
	panel:SetScript("OnEvent", UpdateLinks)
	return panel
end

-- A text without a width of its own takes the one of what is drawn, which is right for protected names too. The game measures them like this.
local function MeasureText(text)
	local measure = panel.measure
	measure:SetWidth(0)
	measure:SetText(text)
	return max(Readable(measure:GetWidth()) or 0, Readable(measure:GetUnboundedStringWidth()) or 0)
end

-- How wide each column has to be for everybody on the list, so that nothing moves while it is scrolled.
local function MeasureColumns()
	local settings = Dock.db.profile
	for i, column in ipairs(COLUMNS) do
		local width = 0
		if not column.setting or settings[column.setting] then
			for _, person in ipairs(content.people) do
				if not person.header then
					width = max(width, MeasureText(GetText(person, column.key)))
				end
			end
		end
		width = min(column.width, floor(width + 1.5))
		if column.key == "name" and #content.people > 0 then width = max(width, column.least) end
		panel.needs[i] = width > 1 and width or 0
	end
end

-- Give the columns what they need, and what is left over of the least width: first to the name, then to the last one. So they always fill the row.
-- Returns the width of a row.
local function FitColumns(least)
	local widths, last, sum = panel.widths, 1, -SPACE
	for i, need in ipairs(panel.needs) do
		widths[i] = need
		if need > 0 then last, sum = i, sum + need + SPACE end
	end
	local spare = least - sum
	if widths[1] == 0 or spare <= 0 then return max(least, sum) end
	local more = min(spare, COLUMNS[1].width - widths[1])
	widths[1] = widths[1] + more
	widths[last] = widths[last] + spare - more
	return least
end

local function PlaceRow(row, index)
	row:ClearAllPoints()
	row:SetPoint("TOPLEFT", panel, "TOPLEFT", PADDING, -(panel.top + (index - 1) * ROW))
	row:SetPoint("RIGHT", panel, "RIGHT", -PADDING, 0)
	local x = 0
	for i, text in ipairs(row.texts) do
		local width = panel.widths[i]
		text:ClearAllPoints()
		text:SetPoint("LEFT", row, "LEFT", x, 0)
		text:SetWidth(max(1, width))
		if width > 0 then x = x + width + SPACE end
	end
end

-- Sizes and places for the widths of the columns, and everything written into them.
local function ArrangeContent()
	local people = content.people
	local width = FitColumns(floor(max(LEAST_WIDTH, panel.hint:GetUnboundedStringWidth(),
		panel.title:GetUnboundedStringWidth() + SPACE + panel.count:GetUnboundedStringWidth()) + 0.5))

	panel.rowWidth = width -- of a row
	panel.top = PADDING + TITLE
	panel.message:SetShown(content.message ~= nil)
	if content.message then
		panel.message:SetWidth(width)
		panel.message:SetText(content.message)
		panel.top = panel.top + floor(panel.message:GetStringHeight() + 0.5) + 6
	end
	local bottom = HINT + PADDING
	local fitting = max(LEAST_ROWS, min(floor(Dock.db.profile.peopleRows), floor((panel:GetRoom() - panel.top - bottom) / ROW)))
	local shown = min(fitting, #people)
	panel.shownRows = shown
	panel.empty:SetShown(shown == 0)
	panel.empty:ClearAllPoints()
	panel.empty:SetPoint("TOPLEFT", panel, "TOPLEFT", PADDING, -panel.top - 2)
	panel:SetSize(width + 2 * PADDING, panel.top + max(1, shown) * ROW + bottom)

	for i = 1, shown do
		local row = panel.rows[i] or CreateRow(i)
		PlaceRow(row, i)
		row:Show()
	end
	for i = shown + 1, #panel.rows do panel.rows[i]:Hide() end
	FillRows()
	UpdateLinks()
end

local function Draw(entry)
	content = entry.read()
	panel.title:SetText(content.title)
	panel.count:SetText(format("%d / %d", content.online, content.total))
	panel.count:SetTextColor(LUIm:GetAccent())
	panel.mark:SetColorTexture(LUIm:GetAccent())
	MeasureColumns()
	ArrangeContent()
	if WidenColumns() then ArrangeContent() end
end

-- ####################################################################################################################
-- ##### Entries ######################################################################################################
-- ####################################################################################################################

-- Many of the events come in groups, one for each friend. All of them are answered once, in the next frame.
local function OnEvent(entry)
	if entry.waiting then return end
	entry.waiting = true
	C_Timer.After(0, entry.update)
end

---@param entry table @ {id, title, desc, icon, native, available, events, read(), number(), ask()}
local function AddPeople(entry)
	entry.place, entry.sample = "dock", "00"
	entry.getPanel, entry.draw, entry.onEvent = GetPanel, Draw, OnEvent
	entry.byClick = function() return Dock.db.profile.peopleByClick end
	entry.start = function(self)
		self.count = nil
		self.ask()
	end
	entry.opened = function(self)
		offset = 0
		FillRows()
		self.ask()
	end
	entry.update = function()
		entry.waiting, entry.count = nil, nil
		if not entry.running then return end
		Dock:RefreshEntry(entry)
		Dock:RedrawPanel(entry)
	end
	-- Kept until the next event, because counting friends means to read all of them.
	entry.value = function(self)
		local others = Dock.db.profile.peopleOthers
		if not self.count or self.others ~= others then self.count, self.others = self.number(), others end
		return self.count and tostring(self.count)
	end
	Dock:AddPanelEntry(entry)
end

AddPeople({
	id = "friends", title = L["Friends"], icon = "friends", native = function() return _G.QuickJoinToastButton end,
	desc = L["Friends who are online, those on Battle.net and those of the realm, with a list of them."],
	available = function() return HasBattleNet() or HasRealmFriends() end,
	events = {"FRIENDLIST_UPDATE", "BN_CONNECTED", "BN_DISCONNECTED", "BN_FRIEND_LIST_SIZE_CHANGED", "BN_FRIEND_INFO_CHANGED",
		"BN_FRIEND_ACCOUNT_ONLINE", "BN_FRIEND_ACCOUNT_OFFLINE", "PLAYER_ENTERING_WORLD"},
	read = ReadFriends,
	number = function() return ReadFriends().online end,
	ask = function()
		if HasRealmFriends() and Has(_G.C_FriendList, "ShowFriends") then _G.C_FriendList.ShowFriends() end
	end,
})

AddPeople({
	id = "guild", title = L["Guild"], icon = "guild", native = function() return _G.GuildMicroButton end,
	desc = L["Members of your guild who are online, with a list of them. Only there while you are in a guild."],
	available = function() return type(_G.IsInGuild) == "function" and type(_G.GetGuildRosterInfo) == "function" and _G.IsInGuild() == true end,
	events = {"GUILD_ROSTER_UPDATE", "GUILD_MOTD", "PLAYER_ENTERING_WORLD"},
	read = ReadGuild,
	number = CountGuild,
	ask = function()
		if Has(_G.C_GuildInfo, "GuildRoster") then _G.C_GuildInfo.GuildRoster() end
	end,
})

-- An entry that is not there listens to nothing, so the dock itself waits for a guild and for the friends lists.
local EVENTS = {"PLAYER_GUILD_UPDATE", "LEGACY_FRIEND_SYSTEM_STATUS_UPDATED", "SOCIAL_UI_FRIENDS_LIST_SYSTEM_STATUS_UPDATED"}

function Dock:OnPeopleChanged()
	for _, id in ipairs({"friends", "guild"}) do
		local entry = self.entriesById[id]
		local wanted = not self:IsEntryOff(id) and self:IsEntryAvailable(entry)
		if wanted ~= (entry.running == true) then return self:Update() end
	end
end

--- Called when the dock is turned on.
function Dock:WatchPeople()
	local utils = _G.C_EventUtils
	for _, event in ipairs(EVENTS) do
		if not utils or utils.IsEventValid(event) then self:RegisterEvent(event, "OnPeopleChanged") end
	end
end

-- ####################################################################################################################
-- ##### Settings #####################################################################################################
-- ####################################################################################################################

function Dock:CreatePeopleSection()
	local rows = self:CreateRows()
	return self:CreateContentSection(L["Friends and guild"], {"friends", "guild"}, {
		rows.Toggle(L["Notes"], "peopleNotes", {desc = L["A column with your notes about friends and the public notes of the guild."]}),
		rows.Toggle(L["Ranks"], "peopleRanks", {desc = L["A column with the rank in the guild."]}),
		rows.Toggle(L["Friends in other games"], "peopleOthers", {desc = L["Below the others, with what they play, and counted in the number. Also those who only have the app open."]}),
		rows.Slider(L["Rows"], "peopleRows", 5, 40, {desc = L["At most. What does not fit is scrolled with the mouse wheel. A list never gets higher than the screen."]}),
		rows.Dropdown(L["Order of the guild"], "guildOrder",
			{{value = "rank", text = L["Rank"]}, {value = "name", text = L["Name"]}, {value = "level", text = L["Level"]}, {value = "zone", text = L["Place"]}}),
		rows.Toggle(L["Open by a click"], "peopleByClick",
			{desc = L["The left button opens the list, the right one the window of the game. Otherwise the lists open under the mouse, and every click opens the window."]}),
	})
end
