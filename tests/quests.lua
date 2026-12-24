-- Run from the repository root with Lua 5.1: the list of quests. The quests, the list of the game, Spoken and the items are stand-ins. The one of the
-- frames in ouf.lua fails when something protected is changed in combat.
local passed = 0
local function Check(value, why) assert(value, why) passed = passed + 1 end
local Load = dofile("tests/fixtures/addon.lua")

local ACHIEVEMENT = 2

-- options.profile: settings; options.quests: quests by their number; options.watched: their numbers; options.achievements; options.spoken;
-- options.bare: a client without quests; options.noTracker: without the list of the game
local function Start(options)
	options = options or {}
	local game = Load({files = false, forever = options.forever, width = options.width or 1920, height = options.height or 1080, scale = 768 / (options.height or 1080), savedVariables = {
		profileKeys = {["Player - Realm"] = "Default"}, profiles = {Default = {layout = options.layout or "lui", modules = options.modules}},
		namespaces = {Quests = {profiles = {Default = options.profile}}}}})
	local env, ui = game.env, game.ui
	local log = {}
	game.now, game.quests, game.watched, game.achievements = 100, options.quests or {}, options.watched or {}, options.achievements or {}
	game.followed, game.popups, game.money = 0, 0, 0
	local function Log(...) log[#log + 1] = table.concat({...}, " ") end
	function game.Took()
		local all = table.concat(log, ", ")
		for i = #log, 1, -1 do log[i] = nil end
		return all
	end
	env.GetTime = function() return game.now end
	env.GetMoney = function() return game.money end
	env.IsShiftKeyDown = function() return game.shift == true end
	env.IsInInstance = function() return game.arena == true, game.arena and "arena" or "none" end
	env.IsInGroup = function() return game.grouped == true end
	env.GameTooltip.SetQuestPartyProgress = function(tooltip, id) Log("party", id) tooltip:SetText("Party") tooltip:Show() end
	if options.bare then return game end

	-- ##### The quests
	env.Enum.QuestClassification = {Campaign = 2, Normal = 7}
	env.Enum.ContentTrackingType, env.Enum.ContentTrackingStopType = {Achievement = ACHIEVEMENT}, {Manual = 2}
	env.Constants = env.Constants or {}
	env.Constants.QuestConsts = {QUEST_INFO_DUNGEON_ID = 81}
	env.CALENDAR_TYPE_DUNGEON = "Dungeon"
	local ids = {}
	local function Index(id)
		ids = {}
		for number in pairs(game.quests) do ids[#ids + 1] = number end
		table.sort(ids)
		for i, number in ipairs(ids) do if number == id then return i end end
	end
	local function At(index) return game.quests[ids[index]] end
	env.C_QuestLog = {
		GetNumQuestWatches = function() return #game.watched end,
		GetQuestIDForQuestWatchIndex = function(i) return game.watched[i] end,
		GetLogIndexForQuestID = Index,
		GetInfo = function(index) local quest = At(index) return {isTask = quest.task, isAutoComplete = quest.byClick, overridesSortOrder = quest.first or false} end,
		GetTitleForQuestID = function(id) return game.quests[id].title end,
		GetQuestDifficultyLevel = function(id) return game.quests[id].level or 0 end,
		GetQuestTagInfo = function(id) return game.quests[id].tag and {tagID = game.quests[id].tag} end,
		IsEliteQuest = function(id) return game.quests[id].elite == true end,
		IsQuestCalling = function(id) return game.quests[id].calling == true end,
		IsComplete = function(id) return game.quests[id].complete == true end,
		IsFailed = function(id) return game.quests[id].failed == true end,
		GetNextWaypointText = function(id) return game.quests[id].waypoint end,
		GetRequiredMoney = function(id) return game.quests[id].money or 0 end,
		GetTimeAllowed = function(id) return game.quests[id].time, game.quests[id].time and 10 end,
		RemoveQuestWatch = function(id) Log("unwatch", id) end,
	}
	env.C_QuestInfoSystem = {GetQuestClassification = function(id) return game.quests[id].campaign and 2 or 7 end}
	env.C_SuperTrack = {GetSuperTrackedQuestID = function() return game.followed end, SetSuperTrackedQuestID = function(id) Log("follow", id) game.followed = id end}
	env.C_PlayerInfo = {IsPlayerNPERestricted = function() return game.new == true end}
	env.IsQuestSequenced = function(id) return game.quests[id].inOrder == true end
	env.GetNumQuestLeaderBoards = function(index) return #(At(index).objectives or {}) end
	env.GetQuestLogLeaderBoard = function(i, index) return unpack(At(index).objectives[i]) end
	env.GetQuestProgressBarPercent = function(id) return game.quests[id].percent end
	env.GetQuestLogCompletionText = function(index) return At(index).completion end
	env.QUEST_WATCH_QUEST_READY, env.FAILED = "Ready for turn-in", "Failed"
	env.QUEST_WATCH_QUEST_COMPLETE, env.QUEST_WATCH_CLICK_TO_COMPLETE = "Quest Complete", "(click to complete)"
	env.GetQuestLogSpecialItemInfo = function(index)
		local quest = At(index)
		if quest.item then return "|cffffffff|Hitem:" .. quest.item .. "::::|h[Item]|h|r", quest.item * 10, quest.charges or 1, quest.itemWhenComplete end
	end
	env.GetQuestLogSpecialItemCooldown = function(index)
		local quest = At(index)
		if quest.cooldown == "secret" then return game.SECRET, game.SECRET, 1 end
		return quest.cooldown or 0, quest.cooldown and 30 or 0, 1
	end

	-- ##### Achievements
	env.C_ContentTracking = {
		GetTrackedIDs = function(kind)
			local list = {}
			if kind == ACHIEVEMENT then for id in pairs(game.achievements) do list[#list + 1] = id end end
			table.sort(list)
			return list
		end,
		StopTracking = function(kind, id, how) Log("stop", kind, id, how) end,
	}
	env.GetAchievementInfo = function(id)
		local achievement = game.achievements[id]
		if achievement then return id, achievement.title, 10, false, nil, nil, nil, "Do it all", 0, 1, nil, false, achievement.earned == true end
	end
	env.GetAchievementNumCriteria = function(id) return #(game.achievements[id].criteria or {}) end
	env.GetAchievementCriteriaInfo = function(id, i)
		local criterion = game.achievements[id].criteria[i]
		return criterion.text, 0, criterion.done == true, 1, 5, nil, criterion.bar and 1 or 0, nil, "1 / 5", i, criterion.wrong ~= true, criterion.time, criterion.time and 5
	end
	env.IsAchievementEligible = function() return true end

	-- ##### The list of the game. Its own functions write into it, so LUIm may not call them; the engine's ones are fine as long as no place is changed.
	env.GetNumAutoQuestPopUps = function() return game.popups end
	if not options.noTracker then
		local tracker = env.CreateFrame("Frame", "ObjectiveTrackerFrame", env.UIParent)
		tracker:SetFrameStrata("LOW")
		tracker.rect = {1650, 300, 260, 500}
		tracker.modules, tracker.usedBy = {}, {}
		tracker.Header, tracker.NineSlice = env.CreateFrame("Frame", nil, tracker), env.CreateFrame("Frame", nil, tracker)
		local function AddHeader(header)
			header.Text, header.Background = header:CreateFontString(), header:CreateTexture()
			header.Text:SetFontObject(env.GameFontNormal)
			header.Text:SetTextColor(1, 0.8, 0, 1)
		end
		AddHeader(tracker.Header)
		for _, name in ipairs({"SetPoint", "ClearAllPoints", "SetScale", "Hide", "Show", "SetShown", "SetParent", "SetHeight", "SetSize", "SetWidth"}) do
			tracker[name] = function() error("the list of the game itself is not touched: " .. name) end
		end
		for _, name in ipairs({"ScenarioObjectiveTracker", "CampaignQuestObjectiveTracker", "QuestObjectiveTracker", "AchievementObjectiveTracker", "ProfessionsRecipeTracker"}) do
			local section = env.CreateFrame("Frame", name, tracker)
			section.hasContents, section.usedBlocks = false, {}
			section.Header = env.CreateFrame("Frame", nil, section)
			AddHeader(section.Header)
			function section.Update() game.updates = (game.updates or 0) + 1 end
			function section.SetPoint() error("the game measures its list by its sections: " .. name) end
			tracker.modules[#tracker.modules + 1] = section
		end
		for _, name in ipairs({"ObjectiveTrackerLineFont", "ObjectiveTrackerHeaderFont"}) do
			env[name] = {parentFont = name .. "12"}
			env[name].SetFont = function(font, file, size) font.file, font.size = file, size return true end
			env[name].GetFontObject = function(font) return font.parentFont end
			env[name].SetFontObject = function(font, parent) font.parentFont, font.file, font.size = parent, nil, nil end
		end
		env.ObjectiveTrackerManager = {SetTextSize = function(_, size)
			env.ObjectiveTrackerLineFont:SetFontObject("ObjectiveTrackerLineFont" .. size)
			env.ObjectiveTrackerHeaderFont:SetFontObject("ObjectiveTrackerHeaderFont" .. size)
		end}
		function game.HasParts() return env.QuestObjectiveTracker:GetParent() == tracker and tracker.Header:GetParent() == tracker and tracker.NineSlice:GetParent() == tracker end
		-- The game makes an entry with its button.
		function game.AddBlock(name, id)
			local block = env.CreateFrame("Frame", nil, env[name])
			block.HeaderButton = env.CreateFrame("Button", nil, block)
			block.HeaderButton:SetScript("OnClick", function(_, button) Log("game", id, button) end)
			env[name].usedBlocks.Template = env[name].usedBlocks.Template or {}
			env[name].usedBlocks.Template[id] = block
			return block
		end
	end

	if options.spoken then
		local spoken = {stories = options.spoken, callbacks = {}, shows = true}
		function spoken:Supports(what) return what == "story:quest" end
		function spoken:HasStory(kind, id) return kind == "quest" and self.stories[id] == true end
		function spoken:PlayStory(_, id) self.playing = id Log("play", id) self:Tell("AUDIO_CHANGED") return true end
		function spoken:StopStory(_, id) self.playing = nil Log("silence", id) self:Tell("AUDIO_CHANGED") return true end
		function spoken:IsPlayingStory(_, id) return self.playing == id end
		function spoken:ShowsPlayButtons(place) return place ~= "tracker" or self.shows end
		function spoken:RegisterCallback(event, func) local handle = {event, func} self.callbacks[handle] = true return handle end
		function spoken:UnregisterCallback(handle) self.callbacks[handle] = nil end
		function spoken:Tell(event) for handle in pairs(self.callbacks) do if handle[1] == event then handle[2]() end end end
		env.Spoken = spoken
	end
	return game
end

local function Login(options)
	local game = Start(options)
	-- A section of the page in the settings.
	function game.Section(title)
		for _, section in ipairs(game.module:CreateSections()) do if section.title == title then return section end end
	end
	local env, ui = game.env, game.ui
	game.LoadAddon()
	game.Login()
	ui.Update(0.01)
	Check(#ui.errors == 0, "it starts: " .. tostring(ui.errors[1]))
	local module = game.LUIm:GetModule("Quests")
	game.module, game.settings = module, module.db.profile

	function game.Tell(event, ...)
		ui.Fire(event or "QUEST_LOG_UPDATE", ...)
		ui.Update(0.01)
		Check(#ui.errors == 0, "no error after " .. tostring(event) .. ": " .. tostring(ui.errors[1]))
	end
	function game.Fight()
		ui.Fire("PLAYER_REGEN_DISABLED")
		ui.combat = true
	end
	-- Everything of a kind below the list that can be seen, from the top to the bottom.
	local function Collect(frame, found)
		for _, region in ipairs(frame.regions) do
			if region.kind == "FontString" and region:IsVisible() and (region.text or "") ~= "" then found[#found + 1] = region end
		end
		for _, child in ipairs(frame.children) do Collect(child, found) end
		return found
	end
	function game.Texts()
		local found = module.list:IsVisible() and Collect(module.list, {}) or {}
		table.sort(found, function(a, b)
			local first, second = a:GetTop(), b:GetTop()
			if math.abs(first - second) > 0.5 then return first > second end
			return a:GetLeft() < b:GetLeft()
		end)
		local texts = {}
		for i, region in ipairs(found) do texts[i] = region.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
		return table.concat(texts, "/"), found
	end
	-- The part of an entry that takes the mouse.
	function game.Row(id)
		for _, frame in ipairs(ui.frames) do
			if frame.block and frame.block.entry and frame.block.entry.id == id and frame:IsVisible() and frame.block.row == frame then return frame end
		end
	end
	function game.Tab(title)
		for _, frame in ipairs(module.list.children) do if frame.kind == "Button" and frame:IsShown() and frame.text:GetText() == title then return frame end end
	end
	function game.Cover()
		for _, frame in ipairs(ui.frames) do if frame.kind == "Button" and frame:IsVisible() and frame.attributes and frame.attributes.clickbutton and frame.block then return frame end end
	end
	-- The mouse goes over an entry. The client tells the entry that it left it as soon as something else lies over it.
	function game.Hover(id)
		local row = game.Row(id)
		ui.Enter(row)
		local cover = game.Cover()
		if cover then ui.Leave(row) end
		return cover or row
	end
	function game.Items()
		local all = {}
		for i = 1, 20 do
			local button = env["LUImQuestItem" .. i]
			if button and button:IsVisible() then all[#all + 1] = button.attributes.item end
		end
		return table.concat(all, " ")
	end
	return game
end

local function Near(a, b) return math.abs(a - b) < 0.6 end

local function CreateQuests()
	return {
		[11] = {title = "Wolves", level = 12, objectives = {{"3/10 Wolf slain", "monster", false}, {"Pelts: 5/5", "item", true}}, item = 501},
		[12] = {title = "The Mine", level = 14, elite = true, tag = 81, complete = true},
		[13] = {title = "Chapter One", campaign = true, objectives = {{"Speak to the king", "event", false}}, waypoint = "Go to the city"},
	}
end

for _, forever in ipairs({false, true}) do
	-- ##### What is written ########################################################################################
	local game = Login({forever = forever, quests = CreateQuests(), watched = {11, 12, 13}})
	local module, ui, env, LUIm = game.module, game.ui, game.env, game.LUIm
	local suffix, tag = forever and "+" or "", forever and " (Dungeon)" or ""
	local function Is(text, why) local seen = game.Texts() Check(seen == text, why .. ": " .. seen) end
	Is("Chapter One/Speak to the king/[12] Wolves/3/10 Wolf slain/Pelts: 5/5/[14" .. suffix .. "] The Mine" .. tag .. "/Ready for turn-in", "the campaign first, then the order of the game")
	Check(not game.HasParts() and env.ScenarioObjectiveTracker:GetParent() == env.ObjectiveTrackerFrame, "the parts of the game's list that LUIm draws are hidden, the others stay")
	Check(not env.QuestObjectiveTracker:IsVisible() and env.QuestObjectiveTracker:IsShown(), "without telling the game that they are")

	local attic, tracker = env.QuestObjectiveTracker:GetParent(), env.ObjectiveTrackerFrame
	Check(attic:GetLeft() == tracker:GetLeft() and attic:GetTop() == tracker:GetTop() and attic:GetWidth() == tracker:GetWidth(), "what the game ties to their parent is at the same place")

	game.settings.levels = false
	module:Update()
	Check(game.Texts():find("/Wolves/", 1, true), "without the levels")
	game.settings.levels = true
	game.followed = 13
	game.Tell("SUPER_TRACKING_CHANGED")
	Check(game.Texts():find("Chapter One/Go to the city/Speak", 1, true), "the way to the quest that is followed")
	Check(game.Row(13).block.rail:IsShown() and not game.Row(11).block.rail:IsShown(), "which has a line at its side")

	game.quests[11].failed = true
	game.quests[12].completion = "Return to the elder"
	game.Tell()
	Check(game.Texts():find("Wolves/Failed/", 1, true) and game.Texts():find("Return to the elder", 1, true), "failed, and where to go when it is done")
	game.quests[11].failed = nil
	game.quests[12].byClick = true
	game.Tell("QUEST_ACCEPTED")
	Check(game.Texts():find("Quest Complete/(click to complete)", 1, true), "one that is handed in by a click")
	game.quests[11].inOrder = true
	game.Tell("QUEST_ACCEPTED")
	Check(not game.Texts():find("Pelts", 1, true), "one step after the other: what is done is gone")
	game.quests[11].inOrder = nil

	game.quests[11].money, game.money = 50000, 20000
	game.Tell("QUEST_ACCEPTED")
	local before = game.Texts()
	Check(before:find("/ ", 1, true), "money that is needed: " .. before)
	game.money = 60000
	game.Tell("PLAYER_MONEY")
	Check(game.Texts() ~= before, "until there is enough")
	game.quests[11].money = nil

	-- Bars.
	game.quests[11].objectives[1] = {"Clear the cave", "progressbar", false}
	game.quests[11].percent, game.quests[11].time = 40, 130
	game.Tell()
	Check(game.Texts():find("Clear the cave/40%", 1, true), "progress is a bar below its text")
	Check((game.Texts():find("2:00", 1, true) ~= nil) == not forever, "time that is left, where the game shows it too")
	if not forever then
		game.now = 160
		ui.Update(0.2)
		Check(game.Texts():find("1:00", 1, true), "it goes down")
	end
	game.quests[11].percent, game.quests[11].time = nil, nil
	game.quests[11].objectives[1] = {"3/10 Wolf slain", "monster", false}

	game.quests[14] = {title = "Bonus", task = true}
	game.watched = {11, 12, 13, 14}
	game.Tell("QUEST_ACCEPTED")
	Check(not game.Texts():find("Bonus", 1, true), "tasks of a place are no quests")
	game.arena = true
	game.Tell()
	Check(game.Texts() == "" and not module.list:IsShown(), "no quests in arenas, and nothing is left of the list")
	game.arena = false
	game.Tell()

	-- ##### Place ##################################################################################################
	local frame, list = module.frame, module.list
	Check(Near(list:GetTop(), frame:GetTop()) and Near(list:GetTop(), 674) and Near(frame:GetRight(), 1920 - 221), "it begins at the top of its place: " .. list:GetTop() .. " " .. frame:GetTop() .. " " .. frame:GetRight())
	local height = list:GetHeight()
	Check(height > 60 and height < 360, "and is as high as what is in it: " .. height)
	local _, found = game.Texts()
	local last = 10000
	for _, text in ipairs(found) do
		Check(text:GetTop() <= last + 0.5 and text:GetLeft() >= list:GetLeft() and text:GetRight() <= list:GetRight() + 0.5 and text:GetBottom() >= list:GetBottom(), "texts are inside and do not overlap: " .. text.text)
		last = text:GetBottom()
	end
	module.db.profile.direction = "up"
	module:Update()
	Check(Near(list:GetBottom(), frame:GetBottom()) and Near(list:GetHeight(), height), "up: the lower edge stays")
	Check(game.Texts():find("^Chapter One"), "in the same order")
	module.db.profile.direction = "auto"
	module.db.profile.y = -700
	module:Update()
	Check(module:GrowsUp() and Near(list:GetBottom(), frame:GetBottom()), "near the lower edge of the screen it does so by itself")
	module.db.profile.y = -406
	module:Update()
	Check(not module:GrowsUp(), "and not further up")
	Check(#ui.errors == 0, "so far: " .. tostring(ui.errors[1]))

	-- ##### Clicks #################################################################################################
	local blockOf = game.AddBlock("QuestObjectiveTracker", 11)
	local cover = game.Hover(11)
	local row = game.Row(11)
	Check(cover ~= row and cover.attributes.clickbutton == blockOf.HeaderButton and cover.attributes.type == "click", "a secure button lies over the entry")
	Check(Near(cover:GetLeft(), row:GetLeft()) and Near(cover:GetTop(), row:GetTop()) and Near(cover:GetHeight(), row:GetHeight()) and Near(cover:GetWidth(), row:GetWidth()), "exactly over it")
	Check(row.block.light:IsShown(), "which stays lit")
	Check(cover.points[1][2] == env.UIParent and cover:GetParent() == env.UIParent, "but is not tied to it")
	Check(not cover:IsVisible() or cover:GetFrameLevel() > row:GetFrameLevel(), "it is above it")
	ui.Click(cover, "LeftButton")
	ui.Click(cover, "RightButton")
	Check(game.Took() == "game 11 LeftButton, game 11 RightButton", "clicks go to the button of the game")
	ui.Leave(cover)
	Check(not game.Cover() and not row.block.light:IsShown(), "it goes with the mouse")
	game.grouped = true
	cover = game.Hover(11)
	Check(game.Took() == "party 11" and env.GameTooltip:IsShown(), "in a group the tooltip says how far the others are")
	ui.Leave(cover)
	Check(not env.GameTooltip:IsShown(), "until the mouse leaves")
	game.grouped = false
	Check(game.Hover(12) == game.Row(12), "without a button of the game there is none")
	Check(env.GameTooltip:IsShown(), "and that is said")
	ui.Click(game.Row(12))
	Check(game.Took() == "follow 12", "then a click follows the quest")
	game.Tell("SUPER_TRACKING_CHANGED")
	ui.Click(game.Row(12))
	Check(game.Took() == "follow 0", "or not any more")
	game.shift = true
	ui.Click(game.Row(12))
	Check(game.Took() == "unwatch 12", "with Shift it leaves the list")
	game.new = true
	ui.Click(game.Row(12))
	Check(game.Took() == "", "which new players may not")
	game.new, game.shift = false, false
	ui.Leave(game.Row(12))
	Check(not env.GameTooltip:IsShown(), "the tooltip is gone")

	-- In a fight.
	game.Hover(11)
	game.Fight()
	Check(not game.Cover(), "a fight takes the secure button away in time")
	row = game.Hover(11)
	Check(row == game.Row(11), "and there is none in it")
	ui.Click(row, "RightButton")
	Check(game.Took() == "", "a right click does nothing then")
	game.shift = true
	ui.Click(row)
	Check(game.Took() == "unwatch 11", "but Shift works")
	game.shift = false
	ui.Leave(row)

	-- ##### Items ##################################################################################################
	Check(game.Items() == "item:501", "a button for the item: " .. game.Items())
	local item = env.LUImQuestItem1
	Check(item.attributes.type == "item" and item.attributes.useOnKeyDown == false, "a secure one")
	Check(item:GetRight() < list:GetLeft() and Near(item:GetTop(), frame:GetTop()), "beside the list, towards the middle of the screen")
	local parent = item
	while parent do
		for _, point in ipairs(parent.points) do Check(point[2] ~= list and point[2] ~= frame, "not tied to the list") end
		Check(parent ~= list and parent ~= frame, "and not in it")
		parent = parent.parent
	end
	Check(game.Row(11).block.picture:IsShown() and game.Row(11).block.picture.icon:GetTexture() == 5010 and not game.Row(13).block.picture, "the quest has the picture")
	game.quests[11].charges, game.quests[11].cooldown = 4, 90
	game.Tell("BAG_UPDATE_COOLDOWN")
	Check(item.count:GetText() == "4" and item.cooldown.cooldown[1] == 90, "how many and how long, also in a fight")
	game.quests[11].cooldown, game.quests[11].charges = "secret", game.SECRET
	game.Tell("BAG_UPDATE_COOLDOWN")
	Check(item.cooldown.cooldown[1] == 90 and item.count:GetText() == tostring(game.SECRET), "what is secret is not looked at")
	game.quests[11].cooldown, game.quests[11].charges = nil, nil
	game.quests[13].item = 502
	game.quests[11].item = nil
	game.Tell()
	Check(game.Items() == "item:501" and item.icon.gray, "in a fight the button stays, gray when there is nothing to use")
	Check(game.Row(13).block.picture:IsShown() and not game.Row(11).block.picture:IsShown(), "the list follows at once")
	game.EndCombat()
	ui.Update(0.01)
	Check(game.Items() == "item:502" and not item.icon.gray, "afterwards the buttons do too: " .. game.Items())
	game.quests[11].item, game.quests[12].item = 501, 503
	game.Tell()
	Check(game.Items() == "item:502 item:501", "in the order of the list, without the item of a quest that is done: " .. game.Items())
	Check(env.LUImQuestItem2:GetTop() < env.LUImQuestItem1:GetBottom(), "one below the other")
	module.db.profile.direction = "up"
	module:Update()
	Check(Near(env.LUImQuestItem2:GetBottom(), frame:GetBottom()) and env.LUImQuestItem1:GetBottom() > env.LUImQuestItem2:GetTop(), "up: the last one is at the lower edge")
	module.db.profile.direction = "auto"
	module.db.profile.items = false
	module:Update()
	Check(game.Items() == "" and not game.Row(11).block.picture:IsShown(), "without them")
	module.db.profile.items = true
	module:Update()

	-- ##### Achievements and tabs ##################################################################################
	Check(not game.Tab("Quests"), "no tabs for quests alone")
	game.achievements = {[70] = {title = "Explorer", criteria = {{text = "North"}, {text = "South", done = true}, {text = "Paint", bar = true}, {text = "East", wrong = true}}}, [71] = {title = "Fast"}}
	game.Tell("CONTENT_TRACKING_UPDATE", ACHIEVEMENT, 70, true)
	local quests, achievements = game.Tab("Quests"), game.Tab("Achievements")
	Check(quests and achievements and quests.line:IsShown() and not achievements.line:IsShown(), "two tabs, with a line under the active one")
	Check(quests.line:GetHeight() == 2, "of 2")
	Check(game.Texts():find("^Quests/Achievements/Chapter One") and not game.Texts():find("Explorer", 1, true), "only the active one is seen")
	Check(Near(quests:GetTop(), list:GetTop()) and achievements:GetLeft() >= quests:GetRight() - 0.5, "at the top")
	ui.Click(achievements)
	Is("Quests/Achievements/Explorer/North/1/5 Do it all/East/Fast/Do it all", "what is left to do")
	Check(game.Items() == "item:502 item:501", "the items stay")
	module.db.profile.direction = "up"
	module:Update()
	Check(Near(game.Tab("Quests"):GetBottom(), list:GetBottom()), "up: the tabs are at the bottom")
	module.db.profile.direction = "auto"
	module:Update()
	game.Tell("TRACKED_ACHIEVEMENT_UPDATE", 71, 1, 10, 70)
	Check(game.Texts():find("1:00", 1, true), "an achievement with a limited time")
	game.AddBlock("AchievementObjectiveTracker", 70)
	cover = game.Hover(70)
	ui.Click(cover)
	Check(game.Took() == "game 70 LeftButton", "a click goes to the game")
	ui.Leave(cover)
	game.shift = true
	ui.Click(game.Hover(71))
	Check(game.Took() == "stop 2 71 2", "without its button Shift takes it off the list")
	game.shift = false
	game.now = game.now + 100
	ui.Update(0.2)
	ui.Update(0.01)
	local _, late = game.Texts()
	Check(not game.Texts():find("0:00", 1, true) and late[#late].textColor[1] == 0.8, "the time is over: it is red and has no bar any more")
	game.achievements = {}
	game.Tell("TRACKED_ACHIEVEMENT_LIST_CHANGED")
	Check(not game.Tab("Quests") and game.Texts():find("^Chapter One"), "back to the quests when there are none left")
	game.achievements = {[70] = {title = "Explorer"}}
	game.Tell("TRACKED_ACHIEVEMENT_LIST_CHANGED")
	Check(game.Tab("Achievements").line:IsShown(), "what the player chose is seen again when there is something in it")
	ui.Click(game.Tab("Quests"))
	game.arena = true
	game.Tell()
	Check(game.Texts():find("^Explorer"), "in an arena only the achievement is left")
	game.arena = false
	game.Tell()
	Check(game.Tab("Quests").line:IsShown(), "and after it the quests are back")
	module.db.profile.tabs = false
	game.achievements = {[70] = {title = "Explorer"}}
	module:Update()
	Check(game.Texts():find("^Quests/Chapter One.*/Achievements/Explorer/Do it all$") and not game.Tab("Quests"), "without tabs they are below each other: " .. game.Texts())
	module.db.profile.tabs = true
	game.achievements = {}
	game.Tell()

	-- ##### Scrolling ##############################################################################################
	Check(not list.wheel and not list.mark:IsShown(), "what fits is not scrolled")
	local function Note() return game.Section("Scrolling").rows[3].text() end
	local natural = list:GetHeight()
	Check(Note():find("changes nothing: the list needs " .. math.ceil(natural) .. " and may be 360", 1, true), "and the page says that the setting changes nothing: " .. Note())
	module.db.profile.height = 80
	module:Update()
	Check(Near(list:GetHeight(), 80) and list.wheel and list.mark:IsShown() and Near(list.mark:GetTop(), list:GetTop()), "what does not fit is")
	Check(Note():find("may be 80 high: the mouse wheel", 1, true), "the page says that too: " .. Note())
	local first = game.Row(13):GetTop()
	game.Fight()
	ui.Wheel(list, -1)
	Check(Near(game.Row(13):GetTop(), first + 40), "with the wheel, also in a fight")
	for _ = 1, 20 do ui.Wheel(list, -1) end
	Check(Near(list.mark:GetBottom(), list:GetBottom()) and Near(game.Row(12):GetBottom(), list:GetBottom() + 8), "to its end")
	for _ = 1, 20 do ui.Wheel(list, 1) end
	Check(Near(game.Row(13):GetTop(), first), "and back")
	game.EndCombat()
	row = game.Row(11)
	Check(row:GetBottom() < list:GetBottom() and row:GetTop() > list:GetBottom(), "one of the entries is cut")
	cover = game.Hover(11)
	Check(cover ~= row and Near(cover:GetBottom(), list:GetBottom()), "and its button only reaches as far as can be seen")
	ui.Wheel(cover, -1)
	Check(not game.Cover(), "scrolling takes it away")
	module.db.profile.scrolling = false
	module:Update()
	Check(list:GetHeight() > 80 and not list.mark:IsShown() and Near(list:GetTop(), frame:GetTop()), "without scrolling it is as long as it has to be")
	Check(Near(list:GetHeight(), natural) and Note():find("With scrolling it would end at 80", 1, true), "the page says what the setting would do: " .. Note())
	module.db.profile.scrolling, module.db.profile.height = true, 360
	module:Update()

	-- ##### The list of the game ###################################################################################
	Check(env.ObjectiveTrackerLineFont.size == 13 and env.ObjectiveTrackerHeaderFont.size == 14, "its fonts are the ones of LUIm")
	env.ScenarioObjectiveTracker.hasContents = true
	env.ScenarioObjectiveTracker:Update()
	Check(module.list:IsShown(), "not in the middle of its work")
	ui.Update(0.01)
	ui.Update(0.01)
	Check(game.HasParts() and not module.list:IsShown() and module.showsGame and game.Items() == "", "a scenario: the whole list of the game is there, and only that")
	Check(tracker.NineSlice:GetFrameLevel() == tracker:GetFrameLevel(), "its background is behind it")
	Check(env.ScenarioObjectiveTracker.Header.Background.color[4] == 0, "with the look of LUIm")
	env.ScenarioObjectiveTracker.hasContents = false
	game.Fight()
	env.ScenarioObjectiveTracker:Update()
	ui.Update(0.01)
	ui.Update(0.01)
	Check(not game.HasParts() and module.list:IsShown(), "and gone after it, also in a fight")
	env.QuestObjectiveTracker.protected = true
	game.popups = 1
	game.Tell("QUEST_AUTOCOMPLETE", 11)
	Check(not module.list:IsShown() and not game.HasParts(), "another addon can have protected it: then it waits for the end of the fight")
	game.EndCombat()
	ui.Update(0.01)
	Check(game.HasParts(), "a quest that can be handed in by a click on it")
	env.QuestObjectiveTracker.protected = nil
	game.popups = 0
	game.Tell()
	Check(not game.HasParts() and module.list:IsShown(), "back again")
	game.popups = 1
	env.QuestObjectiveTracker:Update()
	ui.Update(0.01)
	ui.Update(0.01)
	Check(game.HasParts() and not module.list:IsShown(), "a quest that is offered, without any event")
	game.popups = 0
	env.QuestObjectiveTracker:Update()
	ui.Update(0.01)
	ui.Update(0.01)
	Check(not game.HasParts(), "until it is taken")
	env.ObjectiveTrackerManager:SetTextSize(16)
	Check(env.ObjectiveTrackerLineFont.size == 13, "a change in the Edit Mode does not take the font away")

	-- ##### Off and on #############################################################################################
	game.Fight()
	LUIm.db.profile.modules.Quests = false
	LUIm:UpdateModules()
	Check(not module.frame:IsShown() and game.HasParts() and game.Items() ~= "", "off: the list of the game is back at once, the buttons go after the fight")
	game.EndCombat()
	ui.Update(0.01)
	Check(game.Items() == "", "which they do")
	Check(env.ObjectiveTrackerLineFont.file == nil and env.ObjectiveTrackerLineFont.parentFont == "ObjectiveTrackerLineFont16", "with the font it has in the Edit Mode now")
	Check(env.ScenarioObjectiveTracker.Header.Background.color[4] == 1 and env.ScenarioObjectiveTracker.Header.Text.textColor[2] == 0.8, "and its headers")
	env.ScenarioObjectiveTracker:Update()
	ui.Update(0.01)
	Check(not module.frame:IsShown(), "nothing listens any more")
	env.ObjectiveTrackerManager:SetTextSize(18)
	LUIm.db.profile.modules.Quests = true
	LUIm:UpdateModules()
	ui.Update(0.01)
	Check(module.list:IsVisible() and not game.HasParts() and game.Items() == "item:502 item:501", "on again")

	LUIm.db.profile.modules.Quests = false
	LUIm:UpdateModules()
	Check(env.ObjectiveTrackerLineFont.parentFont == "ObjectiveTrackerLineFont18", "a size that was chosen in between is not forgotten")
	LUIm.db.profile.modules.Quests = true
	LUIm:UpdateModules()
	ui.Update(0.01)

	-- ##### Moving #################################################################################################
	module.db.profile.unlocked = true
	module:Update()
	Check(module.mover:IsVisible() and Near(module.mover:GetHeight(), 360), "unlocked, the whole place can be seen")
	ui.Drag(module.mover, module.mover:GetLeft() + 20, module.mover:GetBottom() + 20, -500, 10)
	Check(module.db.profile.x == -721 and module.db.profile.y == -396 and Near(list:GetRight(), 1920 - 721), "and dragged: " .. module.db.profile.x)
	Check(env.LUImQuestItem1:GetRight() < list:GetLeft(), "with the items")
	module.db.profile.x = -1600
	module:Update()
	Check(env.LUImQuestItem1:GetLeft() > list:GetRight(), "which are on the other side at the other side of the screen")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

-- ##### In fights, and what is done ###################################################################################
do
	local game = Login({quests = CreateQuests(), watched = {11, 12, 13}})
	local module, settings, list = game.module, game.settings, game.module.list
	local function EndFight()
		game.ui.combat = false
		game.Tell("PLAYER_REGEN_ENABLED")
	end
	local function StartFight()
		game.Fight()
		game.ui.Update(0.01)
	end
	local items = game.Items()
	Check(items == "item:501" and list:IsShown() and not list.neon.lines.top:IsShown(), "the list, without lines: " .. items)
	StartFight()
	Check(list:IsShown(), "it stays in fights by default")
	EndFight()

	settings.fights = "hide"
	module:Update()
	Check(list:IsShown(), "outside of a fight it is there")
	StartFight()
	Check(not list:IsShown() and game.Items() == items, "hidden in a fight, but not the items")
	game.Tell()
	Check(not list:IsShown(), "also when something about a quest changes")
	EndFight()
	Check(list:IsShown() and game.Items() == items, "and back after it")

	settings.fights = "boss"
	module:Update()
	StartFight()
	Check(list:IsShown(), "a usual fight is no boss")
	game.Tell("ENCOUNTER_START", 1, "Boss", 1, 5)
	Check(not list:IsShown(), "a boss is")
	game.Tell("ENCOUNTER_END", 1, "Boss", 1, 5, 1)
	Check(list:IsShown(), "until it is over")
	EndFight()
	game.env.IsEncounterInProgress = function() return true end
	game.Tell("PLAYER_ENTERING_WORLD")
	Check(not list:IsShown(), "after a reload in the middle of it")
	game.env.IsEncounterInProgress = function() return game.SECRET end
	game.Tell("PLAYER_ENTERING_WORLD")
	Check(list:IsShown(), "what is secret hides nothing")
	game.env.IsEncounterInProgress = nil
	game.Tell("ENCOUNTER_START", 1, "Boss", 1, 5)
	game.Tell("PLAYER_ENTERING_WORLD")
	Check(list:IsShown(), "nor does a boss that was left behind")
	game.Tell("ENCOUNTER_START", 1, "Boss", 1, 5)
	game.LUIm.db:SetProfile("Other")
	game.ui.Update(0.01)
	Check(list:IsShown(), "another profile shows it")
	game.LUIm.db:SetProfile("Default")
	game.ui.Update(0.01)
	Check(not list:IsShown(), "this one does not")
	module:SetEnabled(false)
	game.Tell("ENCOUNTER_END", 1, "Boss", 1, 5, 1)
	module:SetEnabled(true)
	game.ui.Update(0.01)
	Check(list:IsShown(), "turned off it missed the end, and does not wait for it")
	settings = module.db.profile
	settings.fights = "show"

	settings.hideDone = true
	module:Update()
	Check(not game.Texts():find("Pelts", 1, true) and game.Texts():find("Wolf slain", 1, true) and game.Texts():find("Ready for turn-in", 1, true), "finished objectives are gone, a finished quest is not: " .. game.Texts())
	settings.hideDone = false
	settings.neon = "both"
	module:Update()
	Check(game.Texts():find("Pelts", 1, true) and list.neon.lines.top:IsShown() and list.neon.lines.bottom:IsShown(), "and there again, with lines")
	Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
end

-- ##### Spoken #######################################################################################################
local game = Login({forever = true, quests = CreateQuests(), watched = {11, 12}, spoken = {[11] = true}})
local function Play(id) return game.Row(id).block.play end
Check(Play(11):IsShown() and not Play(12), "a play button for what can be heard")
Check(game.Row(11):GetRight() <= Play(11):GetLeft() and Play(11):GetRight() < game.Row(11).block.picture:GetLeft(), "beside the title and the item, and not under the secure button")
game.ui.Click(Play(11))
game.ui.Update(0.01)
Check(game.Took() == "play 11" and Play(11).icon:GetTexture():find("stop"), "it plays")
game.ui.Click(Play(11))
game.ui.Update(0.01)
Check(game.Took() == "silence 11" and Play(11).icon:GetTexture():find("play$"), "and stops")
game.env.Spoken.shows = false
game.env.Spoken:Tell("PLAY_BUTTONS_SWITCHED")
game.ui.Update(0.01)
Check(not Play(11):IsShown(), "the setting of Spoken counts")
game.env.Spoken.shows = true
game.module.db.profile.spoken = false
game.module:Update()
Check(not Play(11):IsShown(), "and the one of LUIm")
game.LUIm.db.profile.modules.Quests = false
game.LUIm:UpdateModules()
Check(next(game.env.Spoken.callbacks) == nil, "off, LUIm does not listen to it")
Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))

-- ##### Compact ######################################################################################################
game = Login({quests = CreateQuests(), watched = {11, 12}, profile = {point = "BOTTOMRIGHT", y = 446, height = 230, direction = "up"}, layout = "compact"})
Check(game.module:GrowsUp() and Near(game.module.list:GetBottom(), 446), "in Compact it grows up")

-- With both layouts it covers no other frame of LUIm on a screen that is 1080 high. In arenas there are no quests, so the list can be where their enemies are.
for _, layout in ipairs({"lui", "compact"}) do
	local areas = game.LUIm:GetAreas(function(module) return module.enabled end, function(module) return game.LUIm:GetLayoutSettings(module, layout) end)
	local own
	for _, area in ipairs(areas) do if area.title == "Quests" then own = area end end
	Check(own and own.right - own.left == 250 + 34, layout .. ": with the strip of the items")
	for _, area in ipairs(areas) do
		if area ~= own and area.title ~= "Arena Enemies" then
			Check(area.left >= own.right or area.right <= own.left or area.bottom >= own.top or area.top <= own.bottom, layout .. ": the list covers " .. area.title)
		end
	end
end

-- ##### Without something ############################################################################################
game = Login({bare = true})
Check(not game.module.frame, "a client without quests")
game.Section("Scrolling").rows[1].set(false)
game = Login({noTracker = true, quests = CreateQuests(), watched = {11}})
Check(game.Texts():find("Wolves", 1, true), "without a list of the game")
game = Login({quests = CreateQuests(), watched = {}})
Check(not game.module.list:IsShown() and not game.HasParts(), "nothing is watched, nothing is shown")
Check(game.Section("Scrolling").rows[3].text():find("shows no list", 1, true), "and the page speaks of none")

-- ##### Values nobody planned for ####################################################################################
for _, screen in ipairs({{1920, 1080}, {1024, 768}}) do
	local many, watched = {}, {}
	for i = 1, 14 do
		many[i] = {title = i % 3 == 0 and "A quest with a name that is much longer than the list is wide" or "Quest " .. i, level = i, item = 100 + i, charges = i,
			objectives = {{"Wolves slain: " .. i .. "/20", "monster", false}}, percent = i % 4 == 0 and 50 or nil}
		watched[i] = i
	end
	local game = Login({width = screen[1], height = screen[2], quests = many, watched = watched, achievements = {[70] = {title = "Explorer", criteria = {{text = "North"}}}}})
	local module, ui, settings = game.module, game.ui, game.settings
	local width, height = game.env.UIParent:GetWidth(), game.env.UIParent:GetHeight()
	local function Inside(region, why)
		Check(region:GetLeft() >= -0.01 and region:GetRight() <= width + 0.01 and region:GetBottom() >= -0.01 and region:GetTop() <= height + 0.01, why .. ": it is on the screen")
	end
	local function CheckList(why)
		local list = module.list
		if not list:IsShown() then return end
		Inside(list, why .. ": the list")
		local before
		for _, tab in ipairs(list.children) do
			if tab.kind == "Button" and tab.line and tab:IsShown() then
				Check(tab:GetLeft() >= list:GetLeft() - 0.01 and tab:GetRight() <= list:GetRight() + 0.01, why .. ": the tabs are on the list")
				Check(tab.text:GetHeight() + 2 <= tab:GetHeight() and (not before or tab:GetLeft() >= before - 0.01), why .. ": a tab has room for its letters")
				before = tab:GetRight()
			end
		end
		local _, texts = game.Texts()
		for _, text in ipairs(texts) do Check(text:GetLeft() >= list:GetLeft() and text:GetRight() <= list:GetRight() + 0.01, why .. ": a text is on the list: " .. text.text) end
		local buttons, count = {}, 0
		for i = 1, 12 do buttons[i] = game.env["LUImQuestItem" .. i] end
		for i, button in ipairs(buttons) do
			if button:IsVisible() then
				count = count + 1
				Inside(button, why .. ": the button of an item")
				Check(button:GetRight() <= module.frame:GetLeft() or button:GetLeft() >= module.frame:GetRight(), why .. ": and beside the list")
				for other = 1, i - 1 do
					other = buttons[other]
					Check(button:GetRight() <= other:GetLeft() + 0.01 or button:GetLeft() >= other:GetRight() - 0.01 or button:GetTop() <= other:GetBottom() + 0.01
						or button:GetBottom() >= other:GetTop() - 0.01, why .. ": and not on another one")
				end
			end
		end
		Check(count == (settings.items and 12 or 0), why .. ": every item has its button: " .. count)
	end
	CheckList("by default")
	dofile("tests/fixtures/sweep.lua")(ui, Check, module:CreateSections(), function() return {list = module.list} end, CheckList)
	settings.items, settings.tabs, settings.fights = true, true, "show"
	for _, point in ipairs({"TOPLEFT", "TOPRIGHT", "BOTTOMRIGHT", "CENTER"}) do
		for _, direction in ipairs({"auto", "down", "up"}) do
			for _, long in ipairs({80, 1200}) do
				for _, size in ipairs({16, 60}) do
					for _, font in ipairs({8, 24}) do
						settings.point, settings.x, settings.y, settings.direction, settings.scrolling = point, 0, 0, direction, long == 1200
						settings.height, settings.itemSize, settings.fontSize, settings.width = long, size, font, size == 16 and 160 or 500
						module:Update()
						CheckList(("%s, %s, %d high, items of %d, font %d"):format(point, direction, long, size, font))
					end
				end
			end
		end
	end
	settings.point, settings.scrolling, settings.direction, settings.fontSize, settings.width = "TOPRIGHT", true, "down", 24, 160
	module:Update()
	Check(module:GetRoom() == height, "a list higher than the screen could not be read to its end")
	local rule = module.info.sharing
	Check(rule.height(1200) == 1200 and rule.height(3000) == nil and rule.width(160) == 160 and rule.width(120) == nil and rule.fontSize(100) == nil, "a text of somebody else has the limits of the page")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

print("Quest checks passed: " .. passed)
