-- Run from the repository root with Lua 5.1: friends and guild on the dock, and the panel with their lists.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Load = dofile("tests/fixtures/addon.lua")

local function Near(a, b) return math.abs(a - b) < 0.01 end
local function Close(a, b) return math.abs(a - b) < 1 end -- the panel is put on whole pixels
local LINKS = "InlineHyperlinkFrameTemplate"

local function Member(name, rank, order, zone, more)
	local member = {name = name .. "-Realm", rank = rank, order = order, zone = zone, level = 60, online = true, status = 0, class = "MAGE", note = ""}
	for key, value in pairs(more or {}) do member[key] = value end
	return member
end

-- What the game knows about friends and guild. Tests change it and fire the event the game would.
local function Client(game, options)
	local env = game.env
	local client = {guild = "Heroes", message = "Raid tonight", asked = {friends = 0, guild = 0}, invited = {}, read = 0, realm = {}, net = {}, members = {
		Member("Zed", "Member", 3, "Westfall"),
		Member("Anna", "Member", 3, "Westfall", {status = 1, note = "alt of Bea"}),
		Member("Gone", "Master", 0, "Westfall", {online = false}),
		Member("Bea", "Member", 3, "Duskwood", {level = 12, class = "WARRIOR", status = 2}),
		Member("Boss", "Master", 0, "Westfall"),
	}}
	env.IsInGuild = function() return client.guild ~= nil end
	env.GetGuildInfo = function() return client.guild end
	env.GetNumGuildMembers = function()
		local online = 0
		for _, member in ipairs(client.members) do if member.online == true then online = online + 1 end end
		return #client.members, client.secretCount and game.SECRET or online, online
	end
	env.GetGuildRosterInfo = function(i)
		local m = client.members[i]
		return m.name, m.rank, m.order, m.level, "Magier", m.zone, m.note, "", m.online, m.status, m.class
	end
	env.Ambiguate = function(name) return (name:gsub("%-Realm$", "")) end
	env.C_GuildInfo = {
		GuildRoster = function() client.asked.guild = client.asked.guild + 1 end,
		GetMOTD = function()
			assert(not client.locked, "blocked")
			return client.message
		end,
	}
	env.C_ChatInfo = {InChatMessagingLockdown = function() return client.locked == true end}
	env.BNET_CLIENT_WOW = "WoW"
	env.BNFeaturesEnabled = function() return true end
	env.BNGetNumFriends = function() return #client.net, 0 end
	env.C_BattleNet = {
		IsBattleNetFriendsListEnabled = function() return not client.noNet end,
		GetFriendAccountInfo = function(i)
			client.read = client.read + 1
			return client.net[i]
		end,
		InviteFriend = function(id) client.invited[#client.invited + 1] = id end,
	}
	env.C_FriendList = {
		IsLegacyFriendSystemEnabled = function() return not client.noRealm end,
		ShowFriends = function() client.asked.friends = client.asked.friends + 1 end,
		GetNumFriends = function() return #client.realm end,
		GetFriendInfoByIndex = function(i) return client.realm[i] end,
	}
	env.C_PartyInfo = {InviteUnit = function(name) client.invited[#client.invited + 1] = name end}
	env.C_XMLUtil = {GetTemplateInfo = function(name) return name == LINKS and not options.noTemplate and {} or nil end}
	env.IsAltKeyDown = function() return client.alt == true end
	env.C_EventUtils = {IsEventValid = function(event) return event ~= "SOCIAL_UI_FRIENDS_LIST_SYSTEM_STATUS_UPDATED" end}
	return client
end

local function Friend(account, id, game)
	game.isOnline = game.isOnline == nil or game.isOnline
	game.clientProgram = game.clientProgram or "WoW"
	return {accountName = account, bnetAccountID = id, note = "", gameAccountInfo = game}
end

local function Start(options)
	options = options or {}
	local game = Load(options)
	local client = Client(game, options)
	if options.prepare then options.prepare(game, client) end
	game.Login()
	game.ui.Update(0)
	return game, game.LUIm:GetModule("Dock"), client
end

local function Has(dock, id) return dock.entryCells[id] ~= nil and dock.entryCells[id]:IsVisible() end
local function Text(dock, id) return dock.entryCells[id].label:GetText() end

-- The rows as they are seen: columns separated by "/", without colors and links.
local function Rows(game)
	local lines = {}
	for _, row in ipairs(game.env.LUImDockPeople.rows) do
		if row:IsVisible() then
			local parts = {}
			if row.header:GetText() ~= "" then parts[1] = "[" .. row.header:GetText() .. "]" end
			for _, text in ipairs(row.texts) do
				if text:IsVisible() then
					parts[#parts + 1] = (text:GetText():gsub("|H.-|h", ""):gsub("|h", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
				end
			end
			lines[#lines + 1] = table.concat(parts, "/")
		end
	end
	return table.concat(lines, "\n")
end
local function CheckOnScreen(game, why)
	local panel, screen = game.env.LUImDockPeople, game.env.UIParent
	local scale = panel:GetScale()
	Check(panel:GetLeft() * scale >= -0.01 and panel:GetRight() * scale <= screen:GetWidth() + 0.01 and panel:GetBottom() * scale >= -0.01
		and panel:GetTop() * scale <= screen:GetHeight() + 0.01, why .. ": on the screen")
	for _, row in ipairs(panel.rows) do
		if row:IsVisible() then
			Check(row:GetBottom() > panel:GetBottom() and row:GetLeft() > panel:GetLeft() and row:GetRight() < panel:GetRight(), why .. ": rows inside")
		end
	end
end

-- ##### Guild ########################################################################################################
for _, forever in ipairs({false, true}) do
	local game, dock, client = Start({forever = forever})
	local ui, env = game.ui, game.env
	local guild = dock.entryCells.guild
	Check(Has(dock, "friends") and Has(dock, "guild") and Text(dock, "guild") == "4" and Text(dock, "friends") == "0", "both numbers")
	Check(Near(dock.entryCells.friends:GetRight(), guild:GetLeft()) and Near(guild:GetRight(), dock.frame:GetRight()), "friends, then the guild, at the right end")
	Check(client.asked.guild == 1 and client.asked.friends == 1, "the server is asked once")
	Check(not env.LUImDockPeople, "no list in advance")

	ui.Enter(guild)
	local panel = env.LUImDockPeople
	Check(panel:IsVisible() and client.asked.guild == 2, "it opens under the mouse and asks once")
	Check(panel.title:GetText() == "Heroes" and panel.count:GetText() == "4 / 5" and panel.message:GetText() == "Raid tonight" and panel.message:IsVisible(), "guild and message of the day")
	Check(Rows(game) == "Boss/60/Westfall//Master\nBea DND/12/Duskwood//Member\nAnna AFK/60/Westfall/alt of Bea/Member\nZed/60/Westfall//Member", "by rank, zone and name:\n" .. Rows(game))
	Check(Close(panel:GetTop(), dock.frame:GetBottom() - 4), "below the dock")
	CheckOnScreen(game, "guild")
	local r = game.LUIm:GetColor("WARRIOR")
	Check(panel.rows[2].texts[1].textColor[1] == r, "in the color of the class")
	Check(not panel.mark:IsShown(), "nothing to scroll")

	-- Closing.
	ui.Leave(guild)
	ui.Update(0.2)
	Check(panel:IsVisible(), "not at once")
	ui.Enter(panel.rows[1])
	ui.Update(0.2)
	Check(panel:IsVisible() and panel.rows[1].hover:IsShown(), "the mouse is on it")
	ui.Leave(panel.rows[1])
	ui.Enter(guild)
	ui.Update(0.4)
	Check(panel:IsVisible() and client.asked.guild == 2, "back on the cell: still open, no other question")
	ui.Leave(guild)
	ui.Update(0.4)
	Check(not panel:IsVisible() and not next(panel.events), "gone, and it listens to nothing")

	-- New data while it is open. Many events are one update.
	ui.Enter(guild)
	client.members[3].online = true
	client.read = 0
	ui.Fire("GUILD_ROSTER_UPDATE", true)
	ui.Fire("GUILD_ROSTER_UPDATE", true)
	Check(Text(dock, "guild") == "4", "in the next frame")
	ui.Update(0)
	Check(Text(dock, "guild") == "5" and panel.count:GetText() == "5 / 5" and Rows(game):find("^Boss.-\nGone"), "number and list follow")
	Check(client.asked.guild == 3, "without another question")

	-- Secrets and a locked chat.
	client.members[1].name, client.members[2].zone, client.members[2].note, client.members[4].level = game.SECRET, game.SECRET, game.SECRET, game.SECRET
	client.secretCount, client.locked, client.message = true, true, "never read"
	ui.Fire("GUILD_ROSTER_UPDATE")
	ui.Update(0)
	Check(Text(dock, "guild") == "\226\128\147" and Rows(game) == "Boss/60/Westfall/Master\nGone/60/Westfall/Master\nAnna AFK/60//Member\nBea DND//Duskwood/Member", "what cannot be read is left out:\n" .. Rows(game))
	Check(panel.message:GetText() == "Raid tonight", "the message from before")
	client.locked, client.message = false, game.SECRET
	ui.Fire("GUILD_MOTD")
	ui.Update(0)
	Check(not panel.message:IsShown(), "a secret one is left out")

	-- Without a guild there is no cell; with a new one it comes back.
	client.guild = nil
	ui.Fire("PLAYER_GUILD_UPDATE", "player")
	Check(not Has(dock, "guild") and not panel:IsVisible() and not dock.entriesById.guild.frame.events, "no guild, no cell, no list")
	client.guild, client.secretCount = "Others", nil
	ui.Fire("PLAYER_GUILD_UPDATE", "player")
	Check(Has(dock, "guild"), "a new guild")
	dock:SetEnabled(false)
	client.guild = nil
	dock:SetEnabled(true)
	Check(not Has(dock, "guild"), "left while the dock was off")
	client.guild = "Others"
	ui.Fire("PLAYER_GUILD_UPDATE", "player")
	Check(Has(dock, "guild"), "and joined again")
	dock:MoveEntry("guild", "off")
	local update, updates = dock.Update, 0
	dock.Update = function(...) updates = updates + 1 return update(...) end
	ui.Fire("PLAYER_GUILD_UPDATE", "player")
	Check(updates == 0 and not Has(dock, "guild"), "nothing to do for an entry that is off")
	dock.Update = update
	Check(#ui.errors == 0, ui.errors[1])
end

-- ##### Friends and clicks ###########################################################################################
do
	local function Prepare(game, client)
		client.net = {
			Friend("Kim", 11, {wowProjectID = 1, characterName = "Hero", classFilename = "WARRIOR", characterLevel = 33, areaName = "Westfall", gameAccountID = 101}),
			Friend("Lee", 12, {wowProjectID = 5, characterName = "Old", classFilename = "MAGE", richPresence = "Orgrimmar", gameAccountID = 102}),
			Friend("Max", 13, {clientProgram = "Pro", characterName = "Max#1", richPresence = "In a match", gameAccountID = 103}),
			Friend("Nia", 14, {clientProgram = "App"}),
			Friend("Off", 15, {isOnline = false}),
			Friend(game.SECRET, 16, {clientProgram = "App"}),
		}
		client.realm = {{name = "Rolf", connected = true, className = "Magier", level = 20, area = "Duskwood", notes = "tank"}, {name = "Away", connected = false}}
	end
	local game, dock, client = Start({prepare = Prepare})
	local ui, env = game.ui, game.env
	local friends = dock.entryCells.friends
	Check(Text(dock, "friends") == "5", "everybody who is online: " .. Text(dock, "friends"))
	ui.Enter(friends)
	local panel = env.LUImDockPeople
	Check(Rows(game) == "Kim (Hero)/33/Westfall/\nRolf/20/Duskwood/tank\n[Other games and the app]\nLee (Old)//WoW: Orgrimmar/\nMax//In a match/\nNia//In the app/",
		"those in this game first:\n" .. Rows(game))
	Check(panel.count:GetText() == "5 / 8" and not panel.message:IsShown() and client.asked.friends == 2, "their number")
	CheckOnScreen(game, "friends")
	local r = game.LUIm:GetColor("MAGE")
	Check(panel.rows[2].texts[1].textColor[1] == r, "the class of a friend of the realm")

	-- The whole row is the link: a see-through texture as wide and high as the row, and the columns are plain.
	for i, start in ipairs({"|HBNplayer:Kim:11|h", "|Hplayer:Rolf|h"}) do
		local row = panel.rows[i]
		local path, height, width = row.link:GetText():match("^" .. start:gsub("|", "%%|") .. "|T(.-):(%d+):(%d+)|t|h$")
		Check(path and path:find("LUIm\\media\\blank.tga", 1, true), "a link of nothing to be seen: " .. row.link:GetText())
		Check(Near(tonumber(height), row:GetHeight()) and Close(tonumber(width), row:GetWidth()), "as large as the row: " .. width .. " " .. row:GetWidth())
		for _, text in ipairs(row.texts) do Check(not (text:GetText() or ""):find("|H"), "no link in the columns") end
	end
	Check(panel.rows[3].link:GetText() == "", "none for a header")
	Check(io.open("media/blank.tga", "rb"), "the texture is there")

	-- A click on a link belongs to Blizzard's code: the row only has to be made from its template, and must not touch its answer.
	local row = panel.rows[1]
	Check(row.template == LINKS and not row:GetScript("OnHyperlinkClick"), "nothing of ours on the link")
	Check(row.hyperlinks == true, "links react")
	ui.Click(row)
	Check(#client.invited == 0, "a click that is not on the link does nothing of ours")
	client.alt = true
	ui.Fire("MODIFIER_STATE_CHANGED", "LALT", 1)
	Check(row.hyperlinks == false, "with Alt the row reacts")
	ui.Click(row)
	ui.Click(panel.rows[2])
	ui.Click(panel.rows[3])
	ui.Click(panel.rows[4])
	Check(#client.invited == 2 and client.invited[1] == 101 and client.invited[2] == "Rolf", "only who plays this game is invited")
	client.alt = false
	ui.Fire("MODIFIER_STATE_CHANGED", "LALT", 0)
	Check(row.hyperlinks == true, "and back")

	-- One list at a time, in the same panel.
	ui.Leave(friends)
	ui.Enter(dock.entryCells.guild)
	Check(panel.title:GetText() == "Heroes" and panel.rows[1].texts[1]:GetText():find("Boss") and not panel.rows[3].header:IsVisible() or panel.rows[3].header:GetText() == "", "the guild in place of the friends")
	ui.Leave(dock.entryCells.guild)
	ui.Update(0.4)

	-- Many events, one count.
	client.read = 0
	for _ = 1, 20 do ui.Fire("BN_FRIEND_INFO_CHANGED", 1) end
	Check(client.read == 0, "nothing is read yet")
	ui.Update(0)
	Check(client.read == #client.net, "everybody is read once")

	-- One value that cannot be read costs only that value. The status in the game counts as well.
	client.net[1].gameAccountInfo.characterLevel, client.net[1].gameAccountInfo.isGameAFK = game.SECRET, true
	client.net[2].isDND = true
	ui.Fire("BN_FRIEND_INFO_CHANGED", 1)
	ui.Update(0)
	ui.Enter(friends)
	Check(Text(dock, "friends") == "5" and Rows(game):find("^Kim %(Hero%) AFK//Westfall/\n") and Rows(game):find("Lee %(Old%) DND"), "a secret level:\n" .. Rows(game))
	client.net[1].gameAccountInfo.characterLevel, client.net[1].gameAccountInfo.isGameAFK, client.net[2].isDND = 33, nil, nil
	ui.Leave(friends)
	ui.Update(0.4)

	-- Settings.
	local settings = dock.db.profile
	settings.peopleOthers, settings.peopleNotes, settings.peopleRanks = false, false, false
	dock:Update()
	Check(Text(dock, "friends") == "2", "without other games")
	ui.Enter(friends)
	Check(Rows(game) == "Kim (Hero)/33/Westfall\nRolf/20/Duskwood", "the list as well, without notes:\n" .. Rows(game))
	ui.Leave(friends)
	ui.Enter(dock.entryCells.guild)
	Check(Rows(game):find("^Boss/60/Westfall\n"), "without ranks")
	ui.Leave(dock.entryCells.guild)
	ui.Update(0.4)

	-- By a click.
	settings.peopleByClick = true
	local asked = client.asked.friends
	ui.Enter(friends)
	Check(not panel:IsVisible() and env.GameTooltip:IsShown() and client.asked.friends == asked, "only a hint under the mouse")
	ui.Click(friends)
	Check(panel:IsVisible() and not env.GameTooltip:IsShown(), "a click opens it")
	ui.Click(friends)
	Check(not panel:IsVisible(), "and closes it")
	ui.Click(friends)
	ui.Leave(friends)
	ui.Update(0.4)
	Check(not panel:IsVisible(), "it closes without the mouse too")

	-- Only one of the two systems.
	client.noNet = true
	ui.Fire("LEGACY_FRIEND_SYSTEM_STATUS_UPDATED")
	ui.Fire("FRIENDLIST_UPDATE")
	ui.Update(0)
	Check(Text(dock, "friends") == "1", "only friends of the realm")
	client.noRealm = true
	ui.Fire("LEGACY_FRIEND_SYSTEM_STATUS_UPDATED")
	Check(not Has(dock, "friends"), "no friends list at all")
	client.noNet = false
	ui.Fire("LEGACY_FRIEND_SYSTEM_STATUS_UPDATED")
	Check(Has(dock, "friends") and Text(dock, "friends") == "1", "only those of Battle.net")

	-- Turned off.
	settings.peopleByClick = false
	ui.Enter(friends)
	Check(panel:IsVisible(), "open")
	dock:SetEnabled(false)
	Check(not panel:IsVisible() and not dock.entriesById.friends.running, "nothing is left of it")
	ui.Update(1)
	Check(#ui.errors == 0, ui.errors[1])
	local function Search(value)
		if type(value) == "table" then
			for key, inner in pairs(value) do if Search(key) or Search(inner) then return true end end
		end
		return value == "Kim" or value == "Rolf" or value == "Boss-Realm"
	end
	Check(not Search(env.LUImDB), "no name is saved")
end

-- ##### A long list, and other places ################################################################################
do
	local function Prepare(_, client)
		client.members = {}
		for i = 1, 60 do client.members[i] = Member(string.format("M%02d", i), "Member", 3, "Westfall") end
	end
	local game, dock = Start({prepare = Prepare})
	local ui, env = game.ui, game.env
	local guild = dock.entryCells.guild
	ui.Enter(guild)
	local panel = env.LUImDockPeople
	Check(#panel.rows == 25 and panel.mark:IsShown() and Rows(game):find("^M01"), "as many rows as are seen")
	CheckOnScreen(game, "long")
	ui.Wheel(panel.rows[4], -1)
	Check(Rows(game):find("^M04") and #panel.rows == 25, "scrolled")
	for _ = 1, 30 do ui.Wheel(panel, -1) end
	Check(Rows(game):find("^M36") and Rows(game):find("M60/[^\n]*$"), "to the end")
	Check(Near(panel.mark:GetBottom(), panel.rows[25]:GetBottom()), "the mark too")
	ui.Fire("GUILD_ROSTER_UPDATE")
	ui.Update(0)
	Check(Rows(game):find("^M36"), "new data do not move it")
	ui.Leave(guild)
	ui.Update(0.4)
	ui.Enter(guild)
	Check(Rows(game):find("^M01"), "the next time from the start")
	ui.Leave(guild)
	ui.Update(0.4)

	-- A dock in the lower half, and little room.
	dock.db.profile.y, dock.db.profile.scale = -600, 1.5
	dock:Update()
	ui.Enter(guild)
	Check(Close(panel:GetBottom() * 1.5, dock.frame:GetTop() * 1.5 + 4) and panel:GetScale() == 1.5, "above it, in its scale")
	CheckOnScreen(game, "above")
	ui.Leave(guild)
	ui.Update(0.4)

	-- A column at the right edge.
	dock.db.profile.y, dock.db.profile.scale = 0, 1
	dock:MoveEntry("guild", "new")
	dock:MoveBar(#dock:GetArrangement().bars, env.UIParent:GetWidth() - 10, 40)
	local bar = guild.bar
	Check(bar.column, "a column")
	ui.Enter(guild)
	Check(panel:GetRight() <= bar:GetLeft() - 3, "beside it")
	CheckOnScreen(game, "beside")
	ui.Leave(guild)

	-- In a fight it works as well.
	ui.combat = true
	ui.Update(0.4)
	ui.Enter(guild)
	Check(panel:IsVisible() and not panel.protected, "in a fight")
	Check(#ui.errors == 0, ui.errors[1])
end

-- Nobody is there, and a client without the template for links.
do
	local game, dock, client = Start({noTemplate = true, prepare = function(_, client) client.message = "" end})
	local ui, env = game.ui, game.env
	ui.Enter(dock.entryCells.friends)
	local panel = env.LUImDockPeople
	Check(panel.empty:IsVisible() and Rows(game) == "" and not panel.mark:IsShown(), "nobody")
	ui.Wheel(panel, -1)
	CheckOnScreen(game, "empty")
	ui.Leave(dock.entryCells.friends)
	ui.Enter(dock.entryCells.guild)
	Check(not panel.rows[1].template and panel.rows[1].link:GetText() == "" and panel.hint:GetText():find("^Alt"), "no links, no promise")
	Check(not panel.message:IsShown() and not panel.empty:IsShown(), "no message")
	client.alt = true
	ui.Click(panel.rows[1])
	Check(client.invited[1] == "Boss-Realm", "invited by the full name")
	Check(#ui.errors == 0, ui.errors[1])
end

-- ##### Which row is lit #############################################################################################
do
	local game, dock, client = Start()
	local ui, env = game.ui, game.env
	ui.Enter(dock.entryCells.guild)
	local panel = env.LUImDockPeople
	local rows = panel.rows
	local function Lit()
		local names = {}
		for i, row in ipairs(rows) do if row.hover:IsShown() then names[#names + 1] = i end end
		return table.concat(names, " ")
	end
	local function Run(row, event, over)
		row.hovered = over
		ui.Run(row, event)
	end
	Check(Lit() == "", "none at first")
	ui.Leave(dock.entryCells.guild)
	Run(rows[2], "OnEnter", true)
	Check(Lit() == "2", "under the mouse")
	-- The mouse goes on a link: the client says that it left the row, but it is still there.
	Run(rows[2], "OnLeave", true)
	Run(rows[2], "OnHyperlinkEnter", true)
	Check(Lit() == "2", "over a link of it")
	ui.Update(1)
	Check(panel:IsVisible(), "and the list stays open")
	Run(rows[2], "OnHyperlinkLeave", true)
	Check(Lit() == "2", "beside the link again")
	-- Straight onto a link, without a word about the row.
	Run(rows[2], "OnHyperlinkLeave", false)
	Run(rows[3], "OnHyperlinkEnter", true)
	Check(Lit() == "3", "only that one")
	-- The new row is heard of before the old one is left.
	rows[3].hovered = false
	Run(rows[4], "OnEnter", true)
	Run(rows[3], "OnLeave", false)
	Check(Lit() == "4", "in the other order")
	Run(rows[4], "OnHyperlinkLeave", false)
	Check(Lit() == "", "none is left over")
	ui.Update(1)
	Check(not panel:IsVisible(), "from a link out of the list, which closes")

	-- Drawn anew under the mouse.
	ui.Enter(dock.entryCells.guild)
	Run(rows[1], "OnEnter", true)
	client.members[1].online = false
	ui.Fire("GUILD_ROSTER_UPDATE")
	ui.Update(0)
	Check(Lit() == "1", "new data leave it")
	rows[1].hovered, rows[2].hovered = false, true
	ui.Fire("GUILD_ROSTER_UPDATE")
	ui.Update(0)
	Check(Lit() == "2", "and find the mouse")
	rows[2].hovered = false
	ui.Leave(dock.entryCells.guild)
	ui.Update(1)
	Check(Lit() == "", "closed")
	Check(#ui.errors == 0, ui.errors[1])
end

-- ##### How wide the list is #########################################################################################
do
	-- The columns fill the row from its left to its right end.
	local function CheckColumns(game, why)
		local panel = game.env.LUImDockPeople
		Check(panel:GetWidth() >= 320, why .. ": not too narrow: " .. panel:GetWidth())
		for _, row in ipairs(panel.rows) do
			if row:IsVisible() and row.person then
				local right
				for _, text in ipairs(row.texts) do
					if text:IsShown() then
						Check(Near(text:GetLeft(), right and right + 12 or row:GetLeft()), why .. ": one beside the other: " .. text:GetLeft() .. " " .. (right or row:GetLeft()))
						right = text:GetRight()
					end
				end
				Check(Near(right, row:GetRight()), why .. ": to the end of the row: " .. right .. " " .. row:GetRight())
			end
		end
		CheckOnScreen(game, why)
		return panel
	end
	local function Cut(panel)
		for _, row in ipairs(panel.rows) do
			if row:IsVisible() and row.person and row.texts[1]:IsTruncated() then return true end
		end
		return false
	end
	local function Names(count, length)
		return function(game, client)
			for i = 1, count do
				game.ui.protectedNames["f" .. i] = ("N"):rep(length)
				client.net[i] = Friend("|Kf" .. i .. "|k", i, {clientProgram = "App"})
			end
		end
	end
	-- Protected names of friends who are only in the app.
	for _, count in ipairs({0, 1, 3, 40}) do
		local game, dock = Start({prepare = Names(count, 20)})
		game.ui.Enter(dock.entryCells.friends)
		local panel = CheckColumns(game, count .. " friends")
		Check(count == 0 or panel.widths[1] >= 150 and not Cut(panel), count .. " friends: every name can be read")
		Check(#game.ui.errors == 0, game.ui.errors[1])
	end
	-- Even where nothing can be measured, the texts say themselves that they are cut off.
	for length, cut in pairs({[36] = false, [60] = true}) do
		local game, dock = Start({prepare = function(game, client)
			Names(30, 10)(game, client)
			game.ui.protectedNames.f29 = ("N"):rep(length)
			client.net[1].gameAccountInfo = {isOnline = true, clientProgram = "WoW", wowProjectID = 1, characterLevel = 60, areaName = ("Z"):rep(30), gameAccountID = 1}
			client.net[1].note = ("o"):rep(28)
		end})
		game.ui.Enter(dock.entryCells.friends)
		local panel = game.env.LUImDockPeople
		panel.measure.GetWidth = function() return 0 end
		dock:RedrawPanel(dock.entriesById.friends)
		local before = panel:GetWidth()
		Check(panel.widths[1] == 150 and not Cut(panel), "enough for those that are seen")
		for _ = 1, 9 do game.ui.Wheel(panel, -1) end
		CheckColumns(game, "scrolled to a long name")
		Check(panel.widths[1] == 220 and panel:GetWidth() == before + 70 and Cut(panel) == cut, "wider, but not without end")
		Check(#game.ui.errors == 0, game.ui.errors[1])
	end
	local game, dock = Start()
	game.ui.Enter(dock.entryCells.guild)
	CheckColumns(game, "the guild")
	Check(#game.ui.errors == 0, game.ui.errors[1])
end

-- ##### A click opens the window of the game #########################################################################
do
	local opened = {}
	local game, dock = Start({prepare = function(game)
		for name, id in pairs({QuickJoinToastButton = "friends", GuildMicroButton = "guild"}) do
			game.env.CreateFrame("Button", name, game.env.UIParent):SetScript("OnClick", function(_, button) opened[#opened + 1] = id .. " " .. button end)
		end
	end})
	local ui, env = game.ui, game.env
	local settings = dock.db.profile
	for _, id in ipairs({"friends", "guild"}) do
		local cell = dock.entryCells[id]
		opened = {}
		ui.Enter(cell.button)
		local panel = env.LUImDockPeople
		Check(panel:IsVisible() and cell.button.protected and not panel.protected and not cell.protected, id .. ": the list opens under the mouse, through the button")
		ui.Click(cell.button)
		Check(#opened == 1 and opened[1] == id .. " LeftButton" and not panel:IsVisible(), id .. ": a click opens the window, and the list is out of the way")
		ui.Click(cell.button, "RightButton")
		Check(#opened == 2 and not panel:IsVisible(), id .. ": so does the other button")
		ui.Leave(cell.button)
		-- In a fight it is the same: the click is the one of the player.
		ui.combat = true
		ui.Enter(cell.button)
		ui.Click(cell.button)
		Check(#opened == 3 and not panel:IsVisible(), id .. ": in a fight")
		ui.Leave(cell.button)
		game.EndCombat()
		-- A button that is disabled opens nothing.
		dock.entriesById[id].native():Disable()
		ui.Enter(cell.button)
		ui.Click(cell.button)
		Check(#opened == 3 and panel:IsVisible(), id .. ": the game does not allow it")
		dock.entriesById[id].native():Enable()
		ui.Leave(cell.button)
		ui.Update(1)
	end

	-- With lists that open by a click the left button is for the list.
	settings.peopleByClick = true
	dock:Update()
	local panel = env.LUImDockPeople
	for _, id in ipairs({"friends", "guild"}) do
		local cell = dock.entryCells[id]
		opened = {}
		ui.Enter(cell.button)
		Check(not panel:IsVisible() and env.GameTooltip.lines[2] == "Left-click for the list, right-click for the window of the game.", id .. ": the tooltip says it")
		ui.Click(cell.button)
		Check(#opened == 0 and panel:IsVisible() and panel.cell == cell, id .. ": left opens the list")
		ui.Click(cell.button)
		Check(#opened == 0 and not panel:IsVisible(), id .. ": and closes it")
		ui.Click(cell.button)
		ui.Click(cell.button, "RightButton")
		Check(#opened == 1 and opened[1] == id .. " RightButton" and not panel:IsVisible(), id .. ": right opens the window")
		ui.Leave(cell.button)
	end
	settings.peopleByClick = false
	dock:Update()
	ui.Click(dock.entryCells.guild.button)
	Check(#opened == 2, "back to every button")
	Check(#ui.errors == 0, ui.errors[1])
end

-- ##### A Bar That Is Off #############################################################################################
do
	local game, dock = Start()
	dock:MoveEntry("guild", 2)
	dock:MoveEntry("friends", 2)
	dock:SetBarTo(2, "off")
	Check(not dock.entriesById.guild.running and not dock.entriesById.friends.running, "entries on it read nothing")
	local updates, update = 0, dock.Update
	dock.Update = function(...) updates = updates + 1 return update(...) end
	game.ui.Fire("PLAYER_GUILD_UPDATE", "player")
	Check(updates == 0, "and are not missed with every event: " .. updates)
	dock:SetBarTo(2, "dock")
	Check(dock.entriesById.guild.running and dock.entriesById.friends.running, "they start with the bar")
	Check(#game.ui.errors == 0, game.ui.errors[1])
end

-- ##### Rows and Order ###############################################################################################
do
	local game, dock, client = Start()
	local ui, env, settings = game.ui, game.env, dock.db.profile
	client.members[2].level = 40
	for i = 1, 40 do client.members[#client.members + 1] = Member(("Many%02d"):format(i), "Recruit", 9, "Zone", {level = 1}) end
	ui.Fire("GUILD_ROSTER_UPDATE")
	local rows = {}
	for _, row in ipairs(dock:CreatePeopleSection().rows) do rows[row.name] = row end
	local section = dock:CreatePeopleSection()
	dock:MoveEntry("friends", "off")
	Check(not section.fold() and not section.rows[1].disabled(), "one of the two is enough")
	local place = dock:FindEntry("guild")
	dock:MoveEntry("guild", "off")
	Check(section.fold() and section.rows[1].disabled() and section.note():find("Places", 1, true), "without both there is nothing to set")
	dock:MoveEntry("guild", place)
	dock:MoveEntry("friends", place, "guild")
	local guild = dock.entryCells.guild
	local function Names(count)
		ui.Leave(guild)
		ui.Update(1)
		ui.Enter(guild)
		local list = {}
		for line in Rows(game):gmatch("[^\n]+") do
			for _, name in ipairs({"Zed", "Anna", "Bea", "Boss"}) do
				if line:find(name, 1, true) and not line:find("alt of " .. name, 1, true) or line:find(name .. "/", 1, true) then list[#list + 1] = name break end
			end
			if #list == count then break end
		end
		return table.concat(list, " ")
	end
	Check(rows["Rows"].get() == 25 and Names(4) == "Boss Bea Anna Zed", "by rank, then the zone: " .. Names(4))
	Check(env.LUImDockPeople.shownRows == 25, "25 rows")
	rows["Order of the guild"].set("level")
	Check(Names(4) == "Boss Zed Anna Bea", "by level: " .. Names(4))
	rows["Rows"].set(40)
	rows["Order of the guild"].set("name")
	Names(1)
	CheckOnScreen(game, "the longest list")
	Check(env.LUImDockPeople.shownRows > 25, "more rows: " .. env.LUImDockPeople.shownRows)
	Check(Rows(game):find("^[^\n]*Anna"), "by name: " .. Rows(game):sub(1, 40))
	rows["Order of the guild"].set("zone")
	Check(Names(1) == "Bea", "by place: " .. Names(1))
	rows["Rows"].set(5.5)
	Names(1)
	Check(env.LUImDockPeople.shownRows == 5 and #ui.errors == 0, "a number from a text of somebody else")
	rows["Rows"].set(5)
	Names(1)
	Check(env.LUImDockPeople.shownRows == 5, "the shortest")
	CheckOnScreen(game, "the shortest list")
	game.LUIm.db:SetProfile("Other")
	ui.Update(0)
	Check(Names(4) == "Boss Bea Anna Zed" and env.LUImDockPeople.shownRows == 25 and settings ~= dock.db.profile, "another profile")
	dock:SetEnabled(false)
	rows["Rows"].set(10)
	dock:SetEnabled(true)
	ui.Update(0)
	guild = dock.entryCells.guild
	Names(1)
	Check(env.LUImDockPeople.shownRows == 10 and #ui.errors == 0, "chosen while the dock was off: " .. tostring(ui.errors[1]))
end

-- ##### Values Nobody Planned For ####################################################################################
do
	local long = ("Long words "):rep(8)
	local game, dock, client = Start({prepare = function(_, client)
		client.message = long:rep(6)
		for i = 1, 60 do client.members[#client.members + 1] = Member("Somebodywithalongname" .. i, long, 3, long, {note = long}) end
	end})
	local ui, env = game.ui, game.env
	local guild = dock.entryCells.guild
	local function Open()
		ui.Update(0)
		ui.Leave(guild)
		ui.Update(1)
		ui.Enter(guild)
	end
	dock:MoveEntry("guild", "new")
	for _, scale in ipairs({0.5, 1, 2}) do
		for _, size in ipairs({0.5, 1, 2}) do
			for _, rows in ipairs({5, 40}) do
				for _, y in ipairs({0, -1000}) do
					local settings = dock.db.profile
					settings.scale, settings.peopleRows, settings.y = scale, rows, y
					dock:SetBar(3, "size", size)
					Open()
					local why = ("scale %.1f x %.1f, %d rows, y %d"):format(scale, size, rows, y)
					Check(env.LUImDockPeople:IsVisible() and env.LUImDockPeople.shownRows >= 5, why .. ": it is there, with a few rows at least")
					CheckOnScreen(game, why)
					local panel, bar = env.LUImDockPeople, dock.bars[3]
					local above = panel:GetBottom() * panel:GetScale() >= bar:GetTop() * bar:GetScale() - 1
					Check(above or panel:GetTop() * panel:GetScale() <= bar:GetBottom() * bar:GetScale() + 1, why .. ": and not over its bar")
				end
			end
		end
	end
	client.members = {}

	-- A bar that is only there under the mouse stays while its list is open.
	dock.db.profile.scale, dock.db.profile.y = 1, -6
	dock:SetBar(3, "size", 1)
	dock:SetBar(3, "hover", true)
	ui.Leave(guild)
	ui.Update(1)
	local bar = dock.bars[3]
	Check(bar:GetAlpha() == 0 and not env.LUImDockPeople:IsShown(), "there is nothing to see")
	ui.Enter(guild)
	Check(bar:GetAlpha() == 1 and env.LUImDockPeople:IsVisible(), "bar and list")
	ui.Leave(guild)
	env.LUImDockPeople.hovered = true
	ui.Update(1)
	Check(env.LUImDockPeople:IsVisible() and bar:GetAlpha() == 1, "the mouse is on the list: it does not hang at nothing")
	env.LUImDockPeople.hovered = nil
	env.LUImDockPeople:CloseSoon()
	ui.Update(1)
	Check(not env.LUImDockPeople:IsShown() and bar:GetAlpha() == 0, "both go together")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

print("Friends and guild checks passed: " .. passed)
