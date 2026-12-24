-- Run from the repository root with Lua 5.1: the window for conversations. The frames of the game are stand-ins that do what they do in the client: they
-- open when they hear of a talk, and end it when they hide.
local passed = 0
local function Check(value, why) assert(value, why) passed = passed + 1 end
local Load, Bags = dofile("tests/fixtures/addon.lua"), dofile("tests/fixtures/bags.lua")
local ITEMS, Link = Bags.ITEMS, Bags.Link

-- options.profile: settings; options.prepare(game): before the addon is loaded
local function Start(options)
	options = options or {}
	local game = Load({files = false, forever = options.forever, width = options.width, height = options.height, savedVariables = {profileKeys = {["Player - Realm"] = "Default"},
		profiles = {Default = {layout = "lui", modules = options.modules}}, namespaces = {Dialogs = {profiles = {Default = options.profile}}}}})
	local env, ui, client = game.env, game.ui, Bags.Client(game)
	local server = {log = {}, talk = {quests = {}, active = {}, options = {}}, quest = {}, shift = false, now = 100, popups = {}, sounds = 0}
	game.server, game.client = server, client
	local function Log(name) return function(...) server.log[#server.log + 1] = table.concat({name, ...}, " ") end end
	function server.Took()
		local log = table.concat(server.log, ", ")
		server.log = {}
		return log
	end
	env.GetTime = function() return server.now end
	env.bit = {band = function(a, b) return a % (2 * b) >= b and b or 0 end}
	env.IsKeyDown = function(key) return server.down == key end
	env.IsShiftKeyDown = function() return server.shift end
	env.IsModifierKeyDown = function() return server.shift end
	env.IsModifiedClick = function() return false end
	env.GetCurrentKeyBoardFocus = function() return ui.Focus() end
	env.GetZoneText = function() return "Elwynn Forest" end
	env.UnitExists = function() return server.nobody ~= true end
	env.UnitName = function(unit) return (unit == "npc" or unit == "questnpc") and server.name or "Player" end
	env.SetPortraitTexture = function(texture, unit) texture:SetTexture("portrait of " .. unit) end
	env.SOUNDKIT = {IG_QUEST_LIST_OPEN = 1, IG_QUEST_LIST_CLOSE = 2}
	env.PlaySound = function() server.sounds = server.sounds + 1 end
	env.C_Texture = {GetAtlasInfo = function(name) return name == "legendaryavailablequesticon" and {} or nil end}
	env.Enum.QuestClassification = {Important = 0, Legendary = 1, Campaign = 2, Calling = 3, Meta = 4, Recurring = 5, Questline = 6, Normal = 7}
	env.Enum.QuestFrequency = {Default = 0, Daily = 1, Weekly = 2, ResetByScheduler = 3}
	env.Enum.GossipOptionRecFlags = {QuestLabelPrepend = 1, PlayMovieLabelPrepend = 2}
	env.Enum.PlayerInteractionType = {Gossip = 3, QuestGiver = 4, Merchant = 5}
	env.QUEST_PREPEND = "(Quest)"
	env.C_QuestInfoSystem = {GetQuestClassification = function(id) return id == 77 and 1 or 7 end, GetQuestRewardCurrencies = function() return server.quest.currencies or {} end,
		GetQuestRewardSpells = function() return {} end}
	env.C_QuestLog = env.C_QuestLog or {}
	env.C_QuestLog.IsComplete = function(id) return server.done == id end
	env.C_QuestLog.ShouldShowQuestRewards = function() return true end
	env.C_QuestLog.GetRequiredMoney = function() return server.quest.needsMoney or 0 end
	env.C_QuestOffer = {GetHideRequiredItems = function() return false end}
	env.C_Item.GetItemCount = function(id) return server.owned and server.owned[id] or 0 end

	-- ##### The frames of the game
	local manager = env.CreateFrame("Frame", "CustomGossipFrameManager", env.UIParent)
	local gossip = env.CreateFrame("Frame", "GossipFrame", env.UIParent)
	local quests = env.CreateFrame("Frame", "QuestFrame", env.UIParent)
	gossip:Hide()
	quests:Hide()
	function manager:GetHandler(kit) return kit == "own-window" and function() end or nil end
	manager:RegisterEvent("GOSSIP_SHOW")
	manager:RegisterEvent("GOSSIP_CLOSED")
	manager:SetScript("OnEvent", function(_, event) gossip:SetShown(event == "GOSSIP_SHOW") end)
	for _, event in ipairs({"QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_FINISHED"}) do quests:RegisterEvent(event) end
	quests:SetScript("OnEvent", function(_, event) quests:SetShown(event ~= "QUEST_FINISHED") end)
	gossip:SetScript("OnHide", function() env.C_GossipInfo.CloseGossip() end)
	quests:SetScript("OnHide", function() env.CloseQuest() end)

	-- ##### The functions of the client
	env.C_GossipInfo = {
		GetText = function() return server.talk.text end, GetOptions = function() return {unpack(server.talk.options)} end,
		GetAvailableQuests = function() return server.talk.quests end, GetActiveQuests = function() return server.talk.active end,
		GetFriendshipReputation = function() return server.talk.friend or {friendshipFactionID = 0} end,
		SelectOptionByIndex = Log("option"), SelectAvailableQuest = Log("available"), SelectActiveQuest = Log("active"),
		CloseGossip = function()
			if not server.talking then return end
			server.talking = nil
			Log("close talk")()
			ui.Fire("GOSSIP_CLOSED", false)
		end,
	}
	env.CloseQuest = function()
		if not server.questing then return end
		server.questing = nil
		Log("close quest")()
		ui.Fire("QUEST_FINISHED")
	end
	env.DeclineQuest = env.CloseQuest
	env.AcceptQuest, env.CompleteQuest, env.GetQuestReward, env.AcknowledgeAutoAcceptQuest = Log("accept"), Log("complete"), Log("reward"), Log("acknowledge")
	env.SelectActiveQuest, env.SelectAvailableQuest = Log("active"), Log("available")
	local quest = setmetatable({}, {__index = function(_, key) return server.quest[key] end})
	env.GetQuestID = function() return quest.id or 5 end
	env.GetTitleText = function() return quest.title or "The Missing Courier" end
	env.GetQuestText = function() return quest.text or "Find him." end
	env.GetObjectiveText = function() return quest.objective or "Bring 8 letters." end
	env.GetProgressText = function() return "Do you have them?" end
	env.GetRewardText = function() return "Well done." end
	env.GetGreetingText = function() return "Hello." end
	env.QuestFlagsPVP = function() return quest.pvp == true end
	env.QuestIsFromAdventureMap = function() return quest.map == true end
	env.QuestGetAutoAccept = function() return quest.auto == true end
	env.QuestIsFromAreaTrigger = function() return quest.area == true end
	env.AddAutoQuestPopUp = function(id, kind) server.popups[id] = kind return true end
	env.RemoveAutoQuestPopUp = function(id) server.popups[id] = nil end
	env.IsQuestCompletable = function() return quest.ready == true end
	env.GetNumQuestItems = function() return #(quest.required or {}) end
	env.IsQuestItemHidden = function(i) return quest.required[i].hidden and 1 or 0 end
	env.GetNumQuestCurrencies = function() return 0 end
	env.GetQuestMoneyToGet = function() return quest.price or 0 end
	env.GetNumQuestChoices = function() return #(quest.choice or {}) end
	env.GetNumQuestRewards = function() return #(quest.reward or {}) end
	env.GetQuestItemInfoLootType = function() return 0 end
	env.GetQuestItemInfo = function(kind, i)
		local item = quest[kind][i]
		if client.unloaded[item[1]] then return "", nil, item[2] or 1, nil, true, item[1] end
		return ITEMS[item[1]][1], item[1] * 100, item[2] or 1, ITEMS[item[1]][5], item.useless ~= true, item[1]
	end
	env.GetQuestItemLink = function(kind, i) return Link(quest[kind][i][1]) end
	env.GetRewardMoney = function() return quest.money or 0 end
	env.GetRewardXP = function() return quest.experience or 0 end
	env.GetNumActiveQuests = function() return #server.talk.active end
	env.GetNumAvailableQuests = function() return #server.talk.quests end
	env.GetActiveTitle = function(i) return server.talk.active[i].title, server.talk.active[i].isComplete end
	env.GetActiveQuestID = function(i) return server.talk.active[i].questID end
	env.IsActiveQuestTrivial = function() return false end
	env.GetAvailableTitle = function(i) return server.talk.quests[i].title end
	env.GetAvailableQuestInfo = function(i) return server.talk.quests[i].isTrivial, 0, false, false, server.talk.quests[i].questID end

	-- ##### What the server and the player do
	function server.Talk(talk, kit)
		server.talk = {text = talk.text or "Hello.", quests = talk.quests or {}, active = talk.active or {}, options = talk.options or {}, friend = talk.friend}
		server.talking = true
		ui.Fire("GOSSIP_SHOW", kit)
		ui.Update(0)
	end
	function server.Quest(event, info, ...)
		server.quest, server.questing = info or {}, true
		ui.Fire(event, ...)
		ui.Update(0)
	end
	function server.Finish() server.questing = nil ui.Fire("QUEST_FINISHED") ui.Update(0) end
	function server.Shift(down)
		server.shift = down
		ui.Fire("MODIFIER_STATE_CHANGED", "LSHIFT", down and 1 or 0)
		ui.Update(0)
	end
	if options.prepare then options.prepare(game) end
	game.LoadAddon()
	game.Login()
	ui.Update(0)
	local Dialogs = game.LUIm:GetModule("Dialogs")
	game.Dialogs = Dialogs
	function game.IsOpen() return Dialogs.window ~= nil and Dialogs.window.frame:IsVisible() end
	-- What stands in the text, from the top to the bottom.
	function game.Read()
		local list = {}
		for _, parts in ipairs({Dialogs.page.parts, Dialogs.page.rewards or {}}) do
			for _, part in ipairs(parts) do
				if part.kind == "text" then list[#list + 1] = part.text elseif part.kind == "row" then list[#list + 1] = "[" .. part.row.text .. "]" else
					for _, item in ipairs(part.items) do list[#list + 1] = "<" .. item.name .. ">" end
				end
			end
		end
		return table.concat(list, " ")
	end
	-- The frame on the screen for an answer or an item.
	function game.Find(text)
		for _, frame in ipairs(ui.frames) do
			local label = frame.kind == "Button" and (frame.row and frame.row.text or frame.item and frame.item.name)
			if label == text and frame:IsVisible() then return frame end
		end
		error("not on the screen: " .. text, 2)
	end
	local function GetListener()
		for _, frame in ipairs(ui.frames) do if frame.scripts.OnKeyDown and frame:IsVisible() then return frame end end
	end
	-- Press a key and let go. Returns whether the game got it too.
	function game.Key(key, holds)
		local listener = GetListener()
		if not listener or not listener.keyboard then return true end
		ui.Run(listener, "OnKeyDown", key)
		local passes = listener.passesKeys
		if not holds and listener:IsVisible() then ui.Run(listener, "OnKeyUp", key) end
		ui.Update(0)
		return passes
	end
	return game, Dialogs, server, ui
end

for _, forever in ipairs({false, true}) do
	local game, Dialogs, server, ui = Start({forever = forever})
	local env = game.env
	local function Main() ui.Click(Dialogs.window.main.frame) ui.Update(0) end
	local function Other() ui.Click(Dialogs.window.other.frame) ui.Update(0) end

	-- ##### Talking ##################################################################################################
	server.name = "Marshal Dughan"
	server.Talk({text = "What do |cff000040you|r want?", options = {{name = "Goods", icon = 1, orderIndex = 1}, {name = "|cffffff00Way|r", icon = 2, overrideIconID = 9, orderIndex = 0, flags = 1}},
		quests = {{title = "Wolves", questID = 77}}, active = {{title = "Letters", questID = 5, isComplete = false}}})
	Check(game.IsOpen() and not env.GossipFrame:IsShown() and server.talking, "LUIm shows the talk, and the game does not")
	Check(game.Read() == "What do |cff9999b2you|r want? [Wolves] [Letters] [(Quest) |cffffff00Way|r] [Goods]", "dark letters are made light, and the order is the one of the game: " .. game.Read())
	Check(Dialogs.window.name:GetText() == "Marshal Dughan" and Dialogs.window.portrait:GetTexture() == "portrait of npc" and Dialogs.window.place:GetText() == "Elwynn Forest", "it says who it is and where")
	Check(not game.Find("Goods").icon.coord or game.Find("Goods").icon.coord[2] == 1, "a file is drawn as a whole")
	Check(game.Find("Wolves").icon.atlas == "legendaryavailablequesticon" and game.Find("Letters").icon.gray == true and game.Find("(Quest) |cffffff00Way|r").icon:GetTexture() == 9, "each has its icon")
	Check(not Dialogs.window.main.frame:IsShown() and Dialogs.window.other.frame:IsShown(), "there is nothing to accept in a talk")
	Check(server.Took() == "", "nothing is chosen by itself")
	for _, row in ipairs({"Wolves", "Letters", "Goods"}) do Check(game.Find(row):GetHeight() >= 28, "an answer is high enough") end
	ui.Click(game.Find("Goods"))
	Check(server.Took() == "option 1", "an answer is chosen by its order")
	ui.Click(game.Find("Wolves"))
	ui.Click(game.Find("Letters"))
	Check(server.Took() == "available 77, active 5", "and a quest by its number")
	Other()
	Check(server.Took() == "close talk" and not game.IsOpen(), "goodbye ends the talk, once")

	-- A single answer waits for the player too.
	server.Talk({options = {{name = "Fly", orderIndex = 0, selectOptionWhenOnlyOption = true}}})
	Check(game.IsOpen() and server.Took() == "", "a single answer is not chosen by itself")
	-- Walking away.
	server.talking = nil
	ui.Fire("GOSSIP_CLOSED", false)
	Check(Dialogs.visit.over, "the page is over")
	ui.Click(game.Find("Fly"))
	Check(server.Took() == "", "and does nothing any more")
	ui.Update(0)
	Check(not game.IsOpen() and server.Took() == "", "walking away closes the window, and there is nothing left to end")

	-- ##### Quests ###################################################################################################
	server.Talk({quests = {{title = "Wolves", questID = 77}}})
	local left, bottom = Dialogs.window.main.frame:GetLeft(), Dialogs.window.main.frame:GetBottom()
	server.talking = nil
	ui.Fire("GOSSIP_CLOSED", true)
	ui.Update(0)
	Check(game.IsOpen(), "the window waits when the talk goes on")
	ui.Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 4)
	Check(game.IsOpen(), "for a quest")
	ui.Fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 5)
	Check(not game.IsOpen() and server.Took() == "", "but a vendor gets the room at once")
	server.Talk({quests = {{title = "Wolves", questID = 77}}})
	server.talking = nil
	ui.Fire("GOSSIP_CLOSED", true)
	server.Quest("QUEST_DETAIL", {reward = {{4, 3}}, choice = {{1}, {2}}, money = 1250, experience = 450, text = ("word "):rep(900)})
	ui.Update(1)
	Check(game.IsOpen() and not env.QuestFrame:IsShown() and Dialogs.visit.kind == "detail", "the quest comes into the same window")
	Check(game.Read():find("One of these rewards <Zweihänder> <Iron Helm> You also get <Bread> <12s 50c> <450 experience>", 1, true), "it says what there is to get: " .. game.Read():sub(-200))
	Check(game.Find("12s 50c").icon:GetTexture() == "Interface\\Icons\\INV_Misc_Coin_03" and game.Find("450 experience").icon:GetTexture() == "Interface\\Icons\\XP_Icon", "money and experience have a picture")
	local window = Dialogs.window
	Check(window.frame:GetTop() <= env.UIParent:GetHeight() and window.frame:GetBottom() >= 0 and window.frame:GetHeight() > 480 and window.scroll:GetRange() > 0, "a long quest makes the window as high as the screen")
	Check(window.scroll.frame:GetBottom() >= window.tray:GetTop() and game.Find("450 experience"):GetBottom() >= window.main.frame:GetTop(), "the rewards are between the text and the buttons")
	for _, name in ipairs({"Zweihänder", "Bread", "450 experience"}) do
		local parent = game.Find(name)
		while parent and parent ~= window.scroll.clip do parent = parent:GetParent() end
		Check(parent == nil, "and do not scroll: " .. name)
	end
	Dialogs.db.profile.grow = false
	Dialogs:Update()
	Check(window.main.frame:GetLeft() == left and window.main.frame:GetBottom() == bottom and window.frame:GetHeight() == 480 and window.tray:IsShown(), "it can keep its size, and then the buttons stay where they are")
	Check(window.scroll.frame:GetHeight() > 50, "and there is room for some of the text")
	Dialogs.db.profile.grow = true
	Dialogs:Update()
	Check(#Dialogs.page.targets == 0 and Dialogs.window.portrait:GetTexture() == "portrait of questnpc", "a reward cannot be chosen yet")
	Check(server.Took() == "", "nothing is accepted by itself")
	Main()
	Check(server.Took() == "accept", "but with a click")
	Dialogs:Leave()
	server.Took()
	server.Quest("QUEST_DETAIL", {})
	Other()
	Check(server.Took() == "close quest" and not game.IsOpen(), "declining only closes it")

	server.Quest("QUEST_DETAIL", {pvp = true})
	Main()
	Check(server.Took() == "" and Dialogs:IsAsking(), "a quest for PvP asks first")
	Check(game.Key("SPACE") == true and server.Took() == "", "not with a key, while a question is open")
	local Dialog = game.LUIm.UI.Dialog
	ui.Click(Dialog.buttons[2].frame)
	Check(server.Took() == "accept", "and then accepts")
	Main()
	server.Quest("QUEST_PROGRESS", {required = {{6, 8}, {5, 1, hidden = true}}})
	Check(not Dialogs:IsAsking(), "the question goes with its page")
	Check(game.Read() == "Do you have them? Needed <Copper Ore>" and game.Find("Copper Ore").count:GetText() == "0/8", "what is needed, and how much of it there is: " .. game.Read())
	Main()
	Check(server.Took() == "" and not Dialogs.window.main.frame:IsEnabled(), "it cannot go on without")
	server.quest.ready, server.owned = true, {[6] = 8}
	ui.Fire("QUEST_ITEM_UPDATE")
	ui.Update(0)
	Check(game.Find("Copper Ore").count:GetText() == "8/8" and server.Took() == "", "the page follows")
	Main()
	Check(server.Took() == "complete", "and goes on with a click")

	server.Quest("QUEST_COMPLETE", {choice = {{1}, {2}}, reward = {{4, 3}}})
	Main()
	Check(server.Took() == "" and not Dialogs.window.main.frame:IsEnabled(), "completing waits until a reward is chosen")
	ui.Click(game.Find("Iron Helm"))
	Check(server.Took() == "" and Dialogs.visit.chosen == 2 and game.Find("Iron Helm").tick:IsShown() and not game.Find("Zweihänder").tick:IsShown(), "the chosen one is marked, and nothing else happens")
	Check(game.Find("Iron Helm").sides[1]:IsShown() and game.Find("Zweihänder").sides[1]:IsShown() and not game.Find("Bread").sides[1]:IsShown(), "all that can be chosen have an edge")
	ui.Fire("QUEST_ITEM_UPDATE")
	ui.Update(0)
	Check(Dialogs.visit.chosen == 2, "it stays when the page is read again")
	Main()
	Check(server.Took() == "reward 2", "it is the one the player gets")
	Check(game.IsOpen(), "with full bags the window stays, because the quest is not over")
	server.Quest("QUEST_COMPLETE", {choice = {{1}, {2}}})
	Check(Dialogs.visit.chosen == nil, "the next quest has nothing chosen")
	server.Quest("QUEST_COMPLETE", {choice = {{1}}})
	Main()
	Check(server.Took() == "reward 1", "a single one is no choice")
	server.Quest("QUEST_COMPLETE", {reward = {{4, 3}, {6}}})
	Check(game.Read() == "Well done. Rewards <Bread> <Copper Ore>" and game.Find("Bread").count:GetText() == "3" and game.Find("Copper Ore"), "what everybody gets is shown without a choice: " .. game.Read())
	Main()
	Check(server.Took() == "reward 0", "and there may be none")
	server.Quest("QUEST_COMPLETE", {price = 5000})
	Main()
	Check(server.Took() == "" and Dialogs:IsAsking(), "a quest that costs money asks first")
	server.Finish()
	Check(not game.IsOpen() and not Dialogs:IsAsking() and server.Took() == "", "and nothing is paid when it is over")

	server.Quest("QUEST_GREETING")
	server.talk = {quests = {{title = "Wolves", questID = 77}}, active = {{title = "Letters", questID = 5, isComplete = true}}, options = {}}
	server.Quest("QUEST_GREETING")
	ui.Click(game.Find("Letters"))
	ui.Click(game.Find("Wolves"))
	Check(server.Took() == "active 1, available 1", "a character with several quests")
	ui.Escape()
	ui.Update(0)
	Check(server.Took() == "close quest" and not game.IsOpen(), "Escape closes the window")

	-- Quests that nobody gives.
	server.Quest("QUEST_DETAIL", {}, 1234)
	server.now = server.now + 1
	Check(game.IsOpen() and game.Key("SPACE") == true and server.Took() == "", "a quest from an item is shown, but no key accepts it: nobody has asked for it")
	Other()
	Check(server.Took() == "close quest", "it can be declined")
	ui.combat = true
	server.Quest("QUEST_DETAIL", {}, 1234)
	Check(server.popups[5] == "OFFER" and server.Took() == "close quest" and not game.IsOpen(), "in a fight it waits in the list of the objectives")
	server.popups[5] = nil
	server.Quest("QUEST_DETAIL", {auto = true, area = true})
	Check(server.popups[5] == "OFFER" and not game.IsOpen(), "one from a place as well")
	game.EndCombat()
	server.Took()
	server.nobody = true
	server.Quest("QUEST_DETAIL", {auto = true})
	Check(game.IsOpen() and not Dialogs.window.other.frame:IsShown() and Dialogs.window.portrait:GetTexture():find("BookIcon"), "from there it comes without a character, and is accepted already")
	Main()
	Check(server.Took() == "acknowledge", "so it only wants to be seen")
	server.Finish()
	Check(server.popups[5] == nil and not game.IsOpen(), "and is gone from the list")
	server.nobody = nil
	server.Quest("QUEST_DETAIL", {map = true})
	Check(not game.IsOpen() and server.Took() == "", "the map of adventures has a window for its quests")
	server.questing = nil

	-- ##### The windows of the game ##################################################################################
	server.Shift(true)
	server.Talk({})
	Check(not game.IsOpen() and env.GossipFrame:IsShown(), "with Shift the window of the game comes")
	server.Shift(false)
	server.Talk({})
	Check(not game.IsOpen() and env.GossipFrame:IsShown() and server.Took() == "", "and keeps the talk when Shift is let go")
	env.GossipFrame:Hide()
	ui.Update(0)
	Check(server.Took() == "close talk", "it ends the talk itself")
	server.Talk({})
	Check(game.IsOpen() and not env.GossipFrame:IsShown(), "the next one is for LUIm")
	server.Shift(true)
	server.Quest("QUEST_DETAIL")
	Check(not game.IsOpen() and env.QuestFrame:IsShown() and server.questing, "with Shift in the middle the game goes on")
	server.Shift(false)
	env.QuestFrame:Hide()
	ui.Update(0)
	server.talking = nil
	server.Took()

	server.Talk({options = {{name = "Floor 1", orderIndex = 0}}}, "own-window")
	Check(game.IsOpen() and game.Read():find("window of its own") and game.Find("Floor 1"), "a talk with a window of its own can be led here too")
	Other()
	server.Talk({options = {{name = "Floor 1", orderIndex = 0}}}, "own-window")
	Check(not game.IsOpen() and env.GossipFrame:IsShown(), "the next time the game shows it")
	env.GossipFrame:Hide()
	ui.Update(0)
	server.Talk({})
	Check(game.IsOpen(), "and then it is the turn of LUIm again")
	server.Talk({}, "own-window")
	Other()
	server.Quest("QUEST_DETAIL")
	Check(game.IsOpen() and not env.QuestFrame:IsShown(), "quests stay with LUIm meanwhile")
	Dialogs:SetEnabled(false)
	Dialogs:SetEnabled(true)
	ui.Update(0)
	server.Talk({})
	Check(game.IsOpen(), "and turning the module off forgets about it")
	Dialogs:Leave()
	ui.Update(0)
	server.Took()

	-- ##### In a fight ###############################################################################################
	ui.combat = true
	server.Talk({options = {{name = "Goods", orderIndex = 0}}})
	Check(game.IsOpen(), "a talk can begin in a fight")
	server.now = server.now + 1
	Check(game.Key("1") == true and server.Took() == "", "without keys")
	game.EndCombat()
	Check(game.Key("1") == true and server.Took() == "", "and right after it a key is still meant for the fight")
	server.now = server.now + 1
	Check(game.Key("1") == false and server.Took() == "option 0", "then they are there")
	ui.Fire("PLAYER_REGEN_DISABLED")
	ui.combat = true
	Check(game.Key("1") == true and server.Took() == "", "until the next one")
	game.EndCombat()
	Dialogs:Leave()
	ui.Update(0)
	server.Took()

	-- ##### Turning it off ###########################################################################################
	server.Talk({})
	Dialogs:SetEnabled(false)
	ui.Update(0)
	Check(server.Took() == "close talk" and not game.IsOpen(), "turning the module off ends the talk")
	server.Talk({})
	Check(env.GossipFrame:IsShown() and not game.IsOpen(), "and gives the windows back")
	env.GossipFrame:Hide()
	Dialogs:SetEnabled(true)
	ui.Update(0)
	server.Talk({})
	Check(game.IsOpen(), "it can be turned on again")
	Check(#ui.errors == 0, tostring(ui.errors[1]))
end

-- ##### Keys #########################################################################################################
local game, Dialogs, server, ui = Start()
local TALK = {options = {{name = "One", orderIndex = 0}, {name = "Two", orderIndex = 1}}}
server.Talk(TALK)
Check(game.Key("2") == true and server.Took() == "", "a key in the first moment was meant for something else")
server.now = server.now + 1
Check(game.Key("2") == false and server.Took() == "option 1", "2 is the second answer")
Check(game.Key("3") == true and game.Key("SPACE") == true and game.Key("W") == true and server.Took() == "", "every other key is for the game")
game.Key("1", true)
game.Key("1", true)
Check(server.Took() == "option 0", "a key that is held down counts once")
server.shift = true
Check(game.Key("2") == true and server.Took() == "", "Shift and a number is for the bars")
server.shift = false
local box = game.env.CreateFrame("EditBox", nil, game.env.UIParent)
box:SetFocus()
Check(game.Key("2") == true and server.Took() == "", "never while somebody types")
box:ClearFocus()
-- The first repeat of a key comes later than the first moment.
Dialogs:Leave()
ui.Update(0)
server.Took()
server.down = "SPACE"
server.Quest("QUEST_DETAIL", {})
server.down = nil
server.now = server.now + 0.5
game.Key("SPACE", true)
Check(server.Took() == "", "a key that is down when the window opens does not count")
-- Jumping while a quest comes up.
Dialogs:Leave()
ui.Update(0)
server.Took()
server.Quest("QUEST_DETAIL", {})
game.Key("SPACE", true)
server.now = server.now + 1
game.Key("SPACE", true)
Check(server.Took() == "", "a key that was held down before does not accept a quest")
Check(game.Key("SPACE") == true and game.Key("SPACE") == false and server.Took() == "accept", "only when it is pressed anew")
server.Quest("QUEST_COMPLETE", {choice = {{1}, {2}}})
Check(game.Key("SPACE") == true and server.Took() == "", "Space completes nothing without a reward")
Check(game.Key("2") == false and Dialogs.visit.chosen == 2 and server.Took() == "", "a number only chooses it")
game.Key("SPACE")
Check(server.Took() == "reward 2", "then it does")
Dialogs.db.profile.keys = false
Dialogs:Update()
server.now = server.now + 1
Check(game.Key("SPACE") == true and server.Took() == "" and game.Find("Iron Helm").number:GetText() == "", "they can be turned off")
Dialogs.db.profile.keys = true

-- ##### Rewards ######################################################################################################
Dialogs.db.profile.value = true
server.Quest("QUEST_COMPLETE", {choice = {{1}, {2}}})
Check(game.Find("Zweihänder").best:IsShown() and not game.Find("Iron Helm").best:IsShown() and Dialogs.visit.chosen == nil, "the most valuable one is marked and not chosen")
server.Quest("QUEST_COMPLETE", {choice = {{4, 1}, {4, 1}}})
Check(not game.Find("Bread").best:IsShown(), "none when they are worth the same")
game.client.unloaded[1] = true
server.Quest("QUEST_COMPLETE", {choice = {{1}, {2}}})
Check(not game.Find("Iron Helm").best:IsShown() and game.client.asked[1], "nor while one of them is not known")
game.client.unloaded[1] = nil
ui.Fire("GET_ITEM_INFO_RECEIVED", 1, true)
ui.Update(0)
Check(game.Find("Zweihänder").best:IsShown(), "it comes when the item is loaded")
game.client.unloaded[2] = true
server.Quest("QUEST_COMPLETE", {choice = {{1}, {2}}})
for _ = 1, 2 do
	game.client.asked[2] = nil
	ui.Fire("GET_ITEM_INFO_RECEIVED", 2, true)
	ui.Update(0)
end
Check(game.client.asked[2] == nil, "an item that stays unknown is not asked for without an end")
game.client.unloaded[2] = nil

-- ##### Window #######################################################################################################
local window, settings = Dialogs.window, Dialogs.db.profile
local frame = window.frame
server.Talk({text = "Hello.", options = TALK.options})
settings.scale = 1.25
Dialogs:Update()
local function Place() return frame:GetLeft() * settings.scale, frame:GetTop() * settings.scale end
local x, y = Place()
Check(math.abs(x - 16) < 0.5 and math.abs(y - (game.env.UIParent:GetHeight() - 116)) < 0.5, "the place does not depend on the scale")
-- By the empty place beside the name, below the text, and between the buttons at the bottom.
for _, place in ipairs({{200, 8}, {200, 380}, {100, 474}}) do
	local fromX, fromY = Place()
	ui.Drag(frame, fromX + place[1] * 1.25, fromY - place[2] * 1.25, 40, -10)
	local toX, toY = Place()
	Check(math.abs(toX - fromX - 40) < 1 and math.abs(toY - fromY + 10) < 1, "it is dragged by every empty place: " .. place[2])
end
settings.locked = true
local before = Place()
ui.Drag(frame, before + 200, select(2, Place()) - 10, 40, 0)
Check(Place() == before, "unless it is locked")
local middle = game.Find("One")
Check(ui.GetTarget(frame, (middle:GetLeft() + 50) * 1.25, (middle:GetBottom() + 5) * 1.25) == middle, "an answer gets its clicks")
settings.locked, settings.scale = false, 1
server.name = game.SECRET
local SetText = window.name.SetText
window.name.SetText = function(self, text) self.secret = text == game.SECRET end
server.Talk(TALK)
Check(window.name.secret and #ui.errors == 0, "a name can be secret: " .. tostring(ui.errors[1]))
window.name.SetText, server.name = SetText, "Somebody"
server.Talk({friend = {friendshipFactionID = 3, reaction = "Buddy", standing = 1300, reactionThreshold = 1000, nextThreshold = 2000}})
Check(window.place:GetText() == "Elwynn Forest   Buddy 300/1000", "a friend says how far it is: " .. window.place:GetText())
local before = #ui.frames
for _ = 1, 3 do server.Talk(TALK) server.Quest("QUEST_COMPLETE", {choice = {{1}, {2}}}) end
Check(#ui.frames == before, "frames are used again")
server.Finish()
server.talking = nil

-- ##### Look #########################################################################################################
do
	server.Talk({text = "Look at this.", options = TALK.options})
	local function Spacing()
		for _, one in ipairs(ui.frames) do
			for _, region in ipairs(one.regions) do if region.kind == "FontString" and region:IsVisible() and region.text == "Look at this." then return region.spacing end end
		end
	end
	local size = settings.fontSize
	Check(Spacing() == math.floor(size * 0.3), "the space between the lines is as it was: " .. tostring(Spacing()))
	settings.lineSpace = 0
	Dialogs:Update()
	Check(Spacing() == 0, "none")
	settings.lineSpace = 1
	Dialogs:Update()
	Check(Spacing() == size, "a whole line")
	settings.lineSpace = 0.3
	local left, top, below = window.name:GetLeft(), window.name:GetTop(), window.place:GetBottom()
	Check(window.portrait:IsShown() and math.abs(left - window.portrait:GetRight() - 12) < 0.01, "the name is beside the portrait")
	settings.portrait = false
	Dialogs:Update()
	Check(not window.portrait:IsShown() and window.name:GetLeft() == window.portrait:GetLeft(), "without the portrait the name begins at the side")
	Check(window.name:GetTop() == top and window.place:GetBottom() == below, "at the same height")
	settings.portrait = true
	Dialogs:Update()
	Check(window.portrait:IsShown() and window.name:GetLeft() == left, "and with it again")
	settings.neon = "both"
	Dialogs:Update()
	Check(window.neon.lines.top:IsShown() and window.neon.lines.bottom:IsShown(), "both lines")
	settings.neon = "top"
	Dialogs:Update()
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	server.Finish()
	server.talking = nil
end

-- ##### Little room ##################################################################################################
-- The lowest screens the client has are 768 units high, less with a scale of the interface above 1; the window may be scaled too.
local MANY = {{1}, {2}, {4}, {6}, {1}, {2}}
local function CheckRoom(height, scale, why)
	server.Finish()
	game.env.UIParent.rect[4] = height
	settings.scale = scale
	server.Quest("QUEST_DETAIL", {text = ("word "):rep(900), choice = MANY, reward = {{4, 3}, {6}}, money = 1250, experience = 450})
	Check(window.frame:GetHeight() * scale <= height and window.frame:GetBottom() >= -0.5 and window.frame:GetTop() * scale <= height + 0.5, why .. ": the window is on the screen")
	return window.tray:IsShown() and window.scroll.frame:GetHeight() or 0
end
local before = game.env.UIParent.rect[4]
Check(CheckRoom(768, 1, "768") > 50, "all rewards are seen, with a part of the text")
Check(CheckRoom(620, 1, "620") > 50, "on a lower one too")
Check(CheckRoom(768, 1.25, "768 at 125 %") > 50, "and with a larger window")
Check(CheckRoom(768, 2, "768 at 200 %") == 0 and window.scroll:GetRange() > 0 and game.Find("450 experience"), "without room for them they follow the text")
settings.scale, game.env.UIParent.rect[4] = 1, before
Dialogs:Update()
server.Quest("QUEST_DETAIL", {reward = {{4, 3}}})
Check(window.frame:GetHeight() == 480 and window.scroll:GetRange() == 0 and window.tray:IsShown(), "a short quest leaves the window as it is")
local fromX, fromY = Place()
ui.Drag(frame, window.tray:GetRight() - 4, window.tray:GetTop() - 4, 30, -10)
local toX, toY = Place()
Check(math.abs(toX - fromX - 30) < 1 and math.abs(toY - fromY + 10) < 1, "it is dragged by the area of the rewards too")
server.Quest("QUEST_DETAIL", {})
Check(not window.tray:IsShown() and window.scroll.frame:GetHeight() > 300, "without rewards the text has all of it")
server.Finish()

-- ##### Example ######################################################################################################
local preview = Dialogs.info.preview
Check(not preview.isShown(Dialogs) and preview.isPossible(Dialogs), "nothing is shown")
preview.set(Dialogs, true)
Check(preview.isShown(Dialogs) and game.IsOpen() and server.Took() == "", "the example needs nobody")
ui.Fire("QUEST_FINISHED")
ui.Update(1)
Check(game.IsOpen(), "and does not end with a quest")
ui.Click(game.Find("A robe"))
Check(Dialogs.window.main.frame:IsEnabled(), "a reward can be tried")
server.Talk(TALK)
Check(Dialogs.visit.kind == "gossip", "a real talk goes first")
Check(not preview.isPossible(Dialogs) and not preview.isShown(Dialogs), "which leaves no room for the example")
preview.set(Dialogs, true)
preview.set(Dialogs, false)
Check(Dialogs.visit.kind == "gossip" and server.Took() == "", "and is not ended by the button")
Dialogs:Leave()
ui.Update(0)
preview.set(Dialogs, true)
preview.set(Dialogs, false)
Check(not game.IsOpen(), "the button closes the example")
Check(#ui.errors == 0, tostring(ui.errors[1]))

-- ##### Settings #####################################################################################################
game.env.SlashCmdList.LUIM("")
local options = game.LUIm.Options.window
Check(options:OpenPage("module:Dialogs"), "the settings have a page")
ui.Update(1)
local shows = options.footerLeft[1]
Check(shows.frame:IsShown() and shows:GetText() == "Show Preview", "it can be seen from there")
ui.Click(shows.frame)
ui.Update(0)
Check(shows:GetText() == "End Preview", "and closed")
Check(game.IsOpen() and Dialogs.visit.kind == "example" and #ui.errors == 0, "with a button for the example: " .. tostring(ui.errors[1]))
Dialogs:Leave()
ui.Update(0)
Check(shows:GetText() == "Show Preview", "the button follows when the window is closed by hand")
server.Talk(TALK)
ui.Update(0)
Check(not shows.frame:IsShown(), "it is not there during a talk")
server.Finish()
Dialogs:Leave()
ui.Update(1)
Check(shows.frame:IsShown() and #ui.errors == 0, "and is again after it: " .. tostring(ui.errors[1]))

-- ##### Other addons #################################################################################################
game, Dialogs, server, ui = Start({prepare = function(game) game.client.addons.Immersion = true end})
server.Talk({})
Check(not game.IsOpen() and game.env.GossipFrame:IsShown() and Dialogs:GetObstacle():find("Immersion"), "another addon for conversations keeps the window away, and the settings say why")
game, Dialogs, server, ui = Start({prepare = function(game) game.env.QuestFrame:UnregisterAllEvents() end})
Check(Dialogs:GetObstacle() ~= nil and game.env.CustomGossipFrameManager:IsEventRegistered("GOSSIP_SHOW"), "so does one that LUIm does not know")
game = Load()
game.Login()
Check(game.LUIm:GetModule("Dialogs"):GetObstacle() ~= nil and #game.ui.errors == 0, "a client without these windows is left alone: " .. tostring(game.ui.errors[1]))

-- ##### Spoken #######################################################################################################
game, Dialogs, server, ui = Start({prepare = function(game)
	game.controls = {}
	game.env.Spoken = {IsCompatible = function(_, version) return version == 1 end, CreateControl = function(_, parent, kind)
		local control = game.env.CreateFrame("Button", nil, parent)
		control:SetSize(24, 24)
		game.controls[kind] = control
		return control
	end}
end})
server.Talk({})
Check(game.controls.stop:IsVisible() and game.controls.pause:IsVisible() and game.controls.stop:GetRight() < Dialogs.window.close:GetLeft(), "the buttons of Spoken stand beside the one to close")
Dialogs.db.profile.spoken = false
Dialogs:Update()
Check(not game.controls.stop:IsVisible(), "unless they are not wanted")
Check(#ui.errors == 0, tostring(ui.errors[1]))

-- ##### Values nobody planned for ####################################################################################
for _, screen in ipairs({{1365, 768}, {1024, 768}}) do
	game, Dialogs, server, ui = Start({width = screen[1], height = screen[2]})
	local settings, parent = Dialogs.db.profile, game.env.UIParent
	local LONG = ("Words of somebody who likes to talk. "):rep(60)
	local PAGES = {
		talk = function()
			local options = {}
			for i = 1, 12 do options[i] = {name = i == 1 and LONG:sub(1, 300) or "Answer " .. i, icon = i, orderIndex = i} end
			server.Talk({text = LONG, options = options})
		end,
		quest = function()
			server.Quest("QUEST_DETAIL", {title = "A title that is much longer than any quest should ever have", text = LONG, money = 123456, experience = 45000,
				choice = {{1}, {2}, {3}, {4}, {5}, {6}}, reward = {{1, 20}, {2, 5}}})
		end,
		progress = function()
			server.owned = {[1] = 12345}
			server.Quest("QUEST_PROGRESS", {required = {{1, 20000}, {2, 5}}, ready = true})
		end,
	}
	local function CheckWindow(why)
		local window = Dialogs.window
		local frame = window.frame
		Check(frame:IsShown(), why .. ": it is open")
		local scale = frame:GetScale()
		Check(frame:GetLeft() * scale >= -0.01 and frame:GetRight() * scale <= parent:GetWidth() + 0.01 and frame:GetBottom() * scale >= -0.01
			and frame:GetTop() * scale <= parent:GetHeight() + 0.01, why .. ": all of it is on the screen")
		Check(window.name:GetBottom() >= window.place:GetTop() - 0.01, why .. ": the name is above the place")
		Check(window.place:GetBottom() >= window.lines.TOP:GetTop(), why .. ": and both are above the line")
		Check(window.scroll.frame:GetTop() <= window.lines.TOP:GetBottom() and window.scroll.frame:GetHeight() >= settings.fontSize, why .. ": there is room to read")
		Check(window.main.frame:GetLeft() >= window.other.frame:GetRight(), why .. ": the buttons are beside each other")
		if window.tray:IsShown() then
			Check(window.tray:GetTop() <= window.scroll.frame:GetBottom() and window.tray:GetBottom() >= window.main.frame:GetTop(), why .. ": the rewards are between text and buttons")
		end
		for _, area in ipairs({window.text, window.rewards}) do
			for _, cell in ipairs(area.items) do
				if cell:IsVisible() then
					Check(cell.name:GetWidth() > 0 and cell:GetRight() <= frame:GetRight() and cell.count:GetLeft() >= frame:GetLeft(), why .. ": an item is in the window")
					Check(cell.count:GetStringWidth() <= cell.holder:GetWidth(), why .. ": its number is on its icon")
				end
			end
			for _, row in ipairs(area.rows) do
				if row:IsVisible() then Check(row.text:GetHeight() <= row:GetHeight() and row.number:GetLeft() >= row.text:GetRight() - 0.01, why .. ": an answer has room") end
			end
		end
	end
	for name, Open in pairs(PAGES) do
		Open()
		CheckWindow(name .. ", by default")
		Check(Dialogs.window.head == 66, "the head is as it always was")
		dofile("tests/fixtures/sweep.lua")(ui, Check, Dialogs:CreateSections(), function() return {window = Dialogs.window.frame} end, function(why) CheckWindow(name .. ", " .. why) end)
		for _, scale in ipairs({0.5, 1, 2}) do
			for _, width in ipairs({360, 480, 800}) do
				for _, height in ipairs({300, 900}) do
					for _, font in ipairs({10, 24}) do
						for _, point in ipairs({"TOPLEFT", "CENTER", "BOTTOMRIGHT"}) do
							settings.scale, settings.width, settings.height, settings.fontSize, settings.titleSize, settings.point = scale, width, height, font, font == 10 and 12 or 36, point
							Dialogs:Update()
							CheckWindow(("%s: scale %.1f, %d x %d, font %d, %s"):format(name, scale, width, height, font, point))
						end
					end
				end
			end
		end
		Dialogs:Leave()
		ui.Update(1)
		game.LUIm:ResetModule(Dialogs)
		settings = Dialogs.db.profile
	end
	-- Another resolution while somebody talks.
	settings.scale, settings.width = 2, 800
	PAGES.talk()
	parent:SetSize(900, 700)
	ui.Fire("DISPLAY_SIZE_CHANGED")
	ui.Update(0)
	CheckWindow("on a screen that became smaller")
	Check(Dialogs.info.sharing.width(360) == 360 and Dialogs.info.sharing.width(300) == nil and Dialogs.info.sharing.height(900) == 900, "a text of somebody else has the limits of the page")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

print("Dialog checks passed: " .. passed)
