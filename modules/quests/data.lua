--- What is in the list of quests: read from the game, in its order and with its choice of what is left out. Only functions of the client are asked. The
--- ones the game wrote in Lua keep what they found, and would keep it in the name of LUIm.
---
--- The tables of the entries are used again at the next reading, which happens in fights too.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Quests = LUIm:GetModule("Quests") ---@type LUImQuests

local GetTime, ipairs, next, sort, tostring, type, wipe = GetTime, ipairs, next, table.sort, tostring, type, wipe

---@class LUImQuestLine
---@field text string
---@field done boolean?
---@field color string? @ key of a color
---@field percent number? @ a bar below the text

---@class LUImQuestEntry
---@field kind "quest"|"achievement"
---@field id number
---@field title string
---@field level string? @ as it is written
---@field levelNumber number?
---@field color string? @ key of the color of the title
---@field followed boolean @ the arrow and the map show the way to it
---@field index number? @ in the quest log
---@field item string? @ link of an item to use for it
---@field picture number|string? @ of the item
---@field lines LUImQuestLine[]
---@field count number @ of the lines
---@field timerStart number? @ when a limited time began
---@field timer number? @ how long it is

-- ####################################################################################################################
-- ##### Entries ######################################################################################################
-- ####################################################################################################################

local function Has(holder, name) return holder ~= nil and type(holder[name]) == "function" end

-- Ask a function of the client that may be missing.
local function Ask(holder, name, ...)
	if Has(holder, name) then return holder[name](...) end
end

local function CreateEntry() return {lines = {}, count = 0} end

local function Begin(entry, kind, id, title)
	entry.kind, entry.id, entry.title, entry.count = kind, id, title, 0
	entry.level, entry.levelNumber, entry.color, entry.index = nil, nil, nil, nil
	entry.item, entry.picture, entry.timer, entry.timerStart = nil, nil, nil, nil
	entry.followed = false
	return entry
end

local function AddLine(entry, text, color, done, percent)
	if not text or text == "" then return end
	local count = entry.count + 1
	local line = entry.lines[count] or {}
	entry.lines[count], entry.count = line, count
	line.text, line.color, line.done, line.percent = text, color, done, percent
end

-- ####################################################################################################################
-- ##### Quests #######################################################################################################
-- ####################################################################################################################

--- Whether this client can tell what is watched.
---@return boolean
function Quests.HasQuests()
	local log = _G.C_QuestLog
	return Has(log, "GetNumQuestWatches") and Has(log, "GetQuestIDForQuestWatchIndex") and Has(log, "GetLogIndexForQuestID")
end

local known = {} -- what does not change while a quest is in the log

function Quests:ForgetQuests() wipe(known) end

-- The kinds of quests that say so in their title in Forever. In Retail the game has pictures for that, and says nothing in its list.
local TAGS = {QUEST_INFO_ELITE_ID = "ELITE", QUEST_INFO_DUNGEON_ID = "CALENDAR_TYPE_DUNGEON", QUEST_INFO_PVP_ID = "CALENDAR_TYPE_PVP", QUEST_INFO_RAID_ID = "RAID"}

local function GetTag(id)
	local constants = LUIm.IsForever and _G.Constants and _G.Constants.QuestConsts
	local tag = constants and Ask(_G.C_QuestLog, "GetQuestTagInfo", id)
	if not tag then return end
	for key, text in next, TAGS do
		if tag.tagID ~= nil and constants[key] == tag.tagID then return _G[text] end
	end
end

local function GetQuest(id)
	local quest = known[id]
	if quest then return quest end
	local log, classes = _G.C_QuestLog, _G.Enum.QuestClassification
	local index = log.GetLogIndexForQuestID(id)
	local info = index and Ask(log, "GetInfo", index)
	if not info then return end -- not in the log yet
	quest = {
		hidden = info.isTask or Ask(log, "IsQuestBounty", id) or false,
		campaign = classes ~= nil and Ask(_G.C_QuestInfoSystem, "GetQuestClassification", id) == classes.Campaign,
		-- The game puts these before all the others.
		calling = Ask(log, "IsQuestCalling", id) or false, first = info.overridesSortOrder or false,
		byClick = info.isAutoComplete or false,
		inOrder = _G.IsQuestSequenced and _G.IsQuestSequenced(id) or false,
		elite = LUIm.IsForever and Ask(log, "IsEliteQuest", id) or false, tag = GetTag(id),
	}
	known[id] = quest
	return quest
end

local function AddObjectives(entry, index, inOrder)
	if not (_G.GetNumQuestLeaderBoards and _G.GetQuestLogLeaderBoard) then return end
	for i = 1, _G.GetNumQuestLeaderBoards(index) or 0 do
		local text, kind, done = _G.GetQuestLogLeaderBoard(i, index, true)
		-- One after the other: what is done is of no use any more.
		if not (done and (inOrder or Quests.db.profile.hideDone)) then
			AddLine(entry, text, nil, done, not done and kind == "progressbar" and _G.GetQuestProgressBarPercent and _G.GetQuestProgressBarPercent(entry.id) or nil)
		end
	end
end

local function AddCompletion(entry, quest)
	local waypoint = Ask(_G.C_QuestLog, "GetNextWaypointText", entry.id)
	if quest.byClick then
		AddLine(entry, _G.QUEST_WATCH_QUEST_COMPLETE, "Good")
		AddLine(entry, _G.QUEST_WATCH_CLICK_TO_COMPLETE)
		return
	end
	local text = _G.GetQuestLogCompletionText and _G.GetQuestLogCompletionText(entry.index)
	if text and text ~= "" then
		if entry.followed then AddLine(entry, waypoint) end
		AddLine(entry, text, "Good")
	else
		AddLine(entry, waypoint or _G.QUEST_WATCH_QUEST_READY or L["Ready to be handed in"], "Good")
	end
end

local function AddTimer(entry)
	if LUIm.IsForever then return end -- the game shows none there either
	local total, elapsed = Ask(_G.C_QuestLog, "GetTimeAllowed", entry.id)
	if total and elapsed and elapsed < total then entry.timer, entry.timerStart = total, GetTime() - elapsed end
end

local function AddMoney(entry)
	local needed = Ask(_G.C_QuestLog, "GetRequiredMoney", entry.id)
	if not needed or needed <= 0 then return end
	Quests.needsMoney = true
	local money = _G.GetMoney()
	if money < needed then AddLine(entry, LUIm.WriteMoney(money) .. " / " .. LUIm.WriteMoney(needed)) end
end

local function AddItem(entry, complete)
	if not _G.GetQuestLogSpecialItemInfo then return end
	local link, picture, _, whenComplete = _G.GetQuestLogSpecialItemInfo(entry.index)
	if link and (not complete or whenComplete) then entry.item, entry.picture = link, picture end
end

local function ReadQuest(entry, id, quest)
	local log = _G.C_QuestLog
	Begin(entry, "quest", id, log.GetTitleForQuestID(id) or "")
	entry.index = log.GetLogIndexForQuestID(id)
	entry.followed = Ask(_G.C_SuperTrack, "GetSuperTrackedQuestID") == id
	if quest.tag then entry.title = entry.title .. " (" .. quest.tag .. ")" end
	local level = Ask(log, "GetQuestDifficultyLevel", id)
	if level and level > 0 then entry.levelNumber, entry.level = level, "[" .. tostring(level) .. (quest.elite and "+" or "") .. "]" end

	local complete = log.IsComplete(id)
	AddItem(entry, complete)
	if complete then
		AddCompletion(entry, quest)
	elseif log.IsFailed(id) then
		entry.color = "Bad"
		AddLine(entry, _G.FAILED or L["Failed"], "Bad")
	else
		if entry.followed then AddLine(entry, Ask(log, "GetNextWaypointText", id)) end
		AddObjectives(entry, entry.index, quest.inOrder)
		AddMoney(entry)
		AddTimer(entry)
	end
end

local order = {} -- numbers of the watched quests

-- The campaign has a section of its own in the game, before the others.
local FIRST = {"campaign", "calling", "first"}

local function IsBefore(a, b)
	local first, second = known[a], known[b]
	for _, key in ipairs(FIRST) do
		if first[key] ~= second[key] then return first[key] end
	end
	return order[a] < order[b]
end

local pools = {quest = {}, achievement = {}}
local ids = {}

---@param list LUImQuestEntry[] @ is filled
function Quests:ReadQuests(list)
	wipe(list)
	wipe(ids)
	wipe(order)
	self.needsMoney = false
	local _, place = _G.IsInInstance()
	if place == "arena" then return end
	local log, pool = _G.C_QuestLog, pools.quest
	for i = 1, log.GetNumQuestWatches() do
		local id = log.GetQuestIDForQuestWatchIndex(i)
		local quest = id and GetQuest(id)
		if quest and not quest.hidden and not order[id] and not Ask(log, "IsQuestDisabledForSession", id) then
			ids[#ids + 1], order[id] = id, i
		end
	end
	sort(ids, IsBefore)
	for i, id in ipairs(ids) do
		pool[i] = pool[i] or CreateEntry()
		ReadQuest(pool[i], id, known[id])
		list[i] = pool[i]
	end
end

-- ####################################################################################################################
-- ##### Achievements #################################################################################################
-- ####################################################################################################################

local MOST_CRITERIA = 5 -- as in the game
local PROGRESS_BAR = 0x1 -- the flag of a criterion that counts, when the client does not name it

local limited = {} -- achievements without criteria that have to be done in a limited time

function Quests:OnAchievementTimer(_, id, _, elapsed, duration)
	if elapsed and duration and _G.GetAchievementNumCriteria(id) == 0 then
		limited[id] = limited[id] or {}
		limited[id].start, limited[id].duration = GetTime() - elapsed, duration
	end
	self:Refresh()
end

local function HasFlag(flags, flag) return type(flags) == "number" and flags % (2 * flag) >= flag end

local function ReadCriterion(entry, id, index, description)
	local text, kind, done, _, _, _, flags, asset, quantity, _, eligible, duration, elapsed = _G.GetAchievementCriteriaInfo(id, index)
	if done then return end
	if entry.count == MOST_CRITERIA then return AddLine(entry, "...") end
	if description and quantity and HasFlag(flags, _G.EVALUATION_TREE_FLAG_PROGRESS_BAR or PROGRESS_BAR) then
		text = quantity:gsub(" / ", "/") .. " " .. description
	elseif asset and kind == _G.CRITERIA_TYPE_ACHIEVEMENT then
		local _, name = _G.GetAchievementInfo(asset)
		text = name or text
	end
	AddLine(entry, text, not eligible and "Bad" or nil)
	if duration and elapsed and elapsed < duration then entry.timer, entry.timerStart = duration, GetTime() - elapsed end
end

local function ReadAchievement(entry, id, name, description)
	Begin(entry, "achievement", id, name)
	local count = _G.GetAchievementNumCriteria(id) or 0
	for i = 1, count do
		if entry.count > MOST_CRITERIA then break end
		ReadCriterion(entry, id, i, description)
	end
	if count > 0 then return end
	local limit, failed = limited[id], false
	if limit then
		failed = GetTime() - limit.start > limit.duration
		if not failed then entry.timer, entry.timerStart = limit.duration, limit.start end
	end
	AddLine(entry, description, (failed or not Ask(_G, "IsAchievementEligible", id)) and "Bad" or nil)
end

---@param list LUImQuestEntry[] @ is filled
function Quests:ReadAchievements(list)
	wipe(list)
	local kinds, pool = _G.Enum.ContentTrackingType, pools.achievement
	local tracked = kinds and Ask(_G.C_ContentTracking, "GetTrackedIDs", kinds.Achievement)
	if not tracked or not _G.GetAchievementInfo then return end
	for _, id in ipairs(tracked) do
		local _, name, _, _, _, _, _, description, _, _, _, _, earned = _G.GetAchievementInfo(id)
		if name and not earned then
			local count = #list + 1
			pool[count] = pool[count] or CreateEntry()
			ReadAchievement(pool[count], id, name, description)
			list[count] = pool[count]
		end
	end
end

-- ####################################################################################################################
-- ##### What Can Be Done with an Entry ###############################################################################
-- ####################################################################################################################

--- Take an entry off the list. New players may not do that with quests.
---@param entry LUImQuestEntry
function Quests.StopWatching(entry)
	if entry.kind == "achievement" then
		local stop, kinds = _G.Enum.ContentTrackingStopType, _G.Enum.ContentTrackingType
		Ask(_G.C_ContentTracking, "StopTracking", kinds.Achievement, entry.id, stop and stop.Manual)
	elseif not Ask(_G.C_PlayerInfo, "IsPlayerNPERestricted") then
		Ask(_G.C_QuestLog, "RemoveQuestWatch", entry.id)
	end
end

--- Let the arrow and the map show the way to a quest, or stop that.
---@param entry LUImQuestEntry
function Quests.Follow(entry)
	if entry.kind == "quest" then Ask(_G.C_SuperTrack, "SetSuperTrackedQuestID", entry.followed and 0 or entry.id) end
end
