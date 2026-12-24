--- What is on the page of a talk (gossip), and on the one of a character who has several quests. Here is also what a page is made of.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Dialogs = LUIm:GetModule("Dialogs") ---@type LUImDialogs

local bit, format, ipairs, issecretvalue, pairs, setmetatable, table, type = bit, string.format, ipairs, issecretvalue, pairs, setmetatable, table, type

local MOST_KEYS = 9

-- ####################################################################################################################
-- ##### Pages ########################################################################################################
-- ####################################################################################################################

---@class LUImDialogRow
---@field text string
---@field icon string|number|nil @ a file
---@field atlas string? @ instead of the file
---@field gray boolean? @ too easy for the player, or ignored
---@field pale boolean? @ the icon without its color
---@field spell number? @ for the tooltip
---@field number number? @ the key for it
---@field onClick function

---@class LUImDialogButton
---@field text string
---@field enabled boolean?
---@field onClick function

---@class LUImDialogPage
---@field title string?
---@field parts table[] @ {kind = "text", text, style}, {kind = "row", row} or {kind = "items", items}, from the top to the bottom
---@field grows boolean @ the window may become higher for it
---@field rewards table[]? @ parts of the same kinds that are always seen, below the ones that scroll
---@field into table[] @ where the next part goes: into parts or rewards
---@field targets function[] @ what the keys 1 to 9 do
---@field missing table<number, boolean> @ items that are not loaded yet
---@field main LUImDialogButton? @ the most likely thing to do; at the right, and Space does it
---@field other LUImDialogButton
local Page = {}
Page.__index = Page

---@param grows boolean? @ the window may become higher for it
---@return LUImDialogPage
function Dialogs.CreatePage(grows)
	local parts = {}
	return setmetatable({grows = grows == true, parts = parts, into = parts, targets = {}, missing = {}}, Page)
end

--- What is added from now on is a reward.
function Page:BeginRewards()
	self.rewards = {}
	self.into = self.rewards
end

---@param text string? @ nothing happens without one
---@param style "head"|"reward"|"soft"|"warning"|nil
function Page:AddText(text, style)
	if not issecretvalue(text) and (text == nil or text == "") then return end
	self.into[#self.into + 1] = {kind = "text", text = Dialogs.Read(text), style = style}
end

---@param row LUImDialogRow
function Page:AddRow(row)
	row.number = self:AddTarget(row.onClick)
	self.into[#self.into + 1] = {kind = "row", row = row}
end

---@param items LUImDialogItem[]
function Page:AddItems(items)
	if #items > 0 then self.into[#self.into + 1] = {kind = "items", items = items} end
end

--- Give something the next key.
---@return number?
function Page:AddTarget(func)
	if #self.targets == MOST_KEYS then return end
	self.targets[#self.targets + 1] = func
	return #self.targets
end

-- ####################################################################################################################
-- ##### Icons of Quests ##############################################################################################
-- ####################################################################################################################

-- Which picture of the game a quest has, by its kind. The game has a function for it, but that one keeps what it has read in a table of the game.
local OFFERED = {
	Campaign = "CampaignAvailableQuestIcon", Legendary = "legendaryavailablequesticon", Calling = "CampaignAvailableDailyQuestIcon",
	Important = "importantavailablequesticon", Meta = "Wrapperavailablequesticon", Recurring = "Recurringavailablequesticon",
}
local DONE = {
	Campaign = "CampaignActiveQuestIcon", Legendary = "legendaryactivequesticon", Calling = "CampaignActiveDailyQuestIcon",
	Important = "importantactivequesticon", Meta = "Wrapperactivequesticon", Recurring = "Recurringactivequesticon",
}
local OPEN = {
	Campaign = "CampaignInProgressQuestIcon", Legendary = "legendaryInProgressquesticon", Calling = "CampaignInProgressQuestIcon",
	Important = "importantInProgressquesticon", Meta = "WrapperInProgressquesticon", Recurring = "RepeatableInProgressquesticon",
	Normal = "SideInProgressquesticon",
}
local OFFERED_FILE, ACTIVE_FILE = "Interface\\GossipFrame\\AvailableQuestIcon", "Interface\\GossipFrame\\ActiveQuestIcon"

---@param quest {questID: number, questInfoID: number?, frequency: number?}
local function GetKind(quest)
	local kinds, system = _G.Enum.QuestClassification, _G.C_QuestInfoSystem
	local kind = kinds and system and type(system.GetQuestClassification) == "function" and system.GetQuestClassification(quest.questID, quest.questInfoID)
	for name in pairs(OFFERED) do
		if kind and kinds[name] == kind then return name end
	end
	local often, frequency = _G.Enum.QuestFrequency, quest.frequency
	if often and frequency and (frequency == often.Daily or frequency == often.Weekly or frequency == often.ResetByScheduler) then return "Recurring" end
	return "Normal"
end

local function SetQuestIcon(row, list, file, kind)
	local atlas = list[kind]
	if atlas and _G.C_Texture.GetAtlasInfo(atlas) then row.atlas = atlas else row.icon = file end
	return row
end

---@param quest table @ title, questID, isComplete, isTrivial and isIgnored as from C_GossipInfo
---@param active boolean @ the player has it already
---@param onClick function
---@return LUImDialogRow
local function DescribeQuest(quest, active, onClick)
	local row = {text = Dialogs.Read(quest.title), gray = quest.isTrivial == true or quest.isIgnored == true, onClick = onClick}
	local kind = GetKind(quest)
	if not active then return SetQuestIcon(row, OFFERED, OFFERED_FILE, kind) end
	local complete = quest.isComplete
	if complete == nil then complete = _G.C_QuestLog.IsComplete(quest.questID) end
	if complete then return SetQuestIcon(row, DONE, ACTIVE_FILE, kind) end
	-- Without a picture of its own, a quest that is not done has a gray question mark.
	SetQuestIcon(row, OPEN, ACTIVE_FILE, kind)
	row.pale = row.icon ~= nil
	return row
end

-- ####################################################################################################################
-- ##### Talk #########################################################################################################
-- ####################################################################################################################

-- Do something of the page, unless the game has ended it.
local function Choose(visit, func, ...)
	if not Dialogs:IsCurrent(visit) then return end
	LUIm.PlaySound("IG_QUEST_LIST_SELECT")
	func(...)
end

local function CreateGoodbye()
	return {text = _G.GOODBYE or L["Goodbye"], onClick = function() Dialogs:Leave() end}
end

-- The game says with a word before the answer that it belongs to a quest, or shows a film.
local function WriteOption(option)
	local flags, text = _G.Enum.GossipOptionRecFlags, option.name
	if not flags or type(option.flags) ~= "number" or issecretvalue(text) then return text end
	local words = {}
	if flags.QuestLabelPrepend and bit.band(option.flags, flags.QuestLabelPrepend) ~= 0 then words[#words + 1] = _G.QUEST_PREPEND end
	if flags.PlayMovieLabelPrepend and bit.band(option.flags, flags.PlayMovieLabelPrepend) ~= 0 then words[#words + 1] = _G.PLAY_MOVIE_PREPEND end
	if #words == 0 then return text end
	return format(_G.GOSSIP_OPTION_PREPEND or "%s %s", table.concat(words, " "), text)
end

local function IsBefore(first, second) return (first.orderIndex or 0) < (second.orderIndex or 0) end

function Dialogs.builders:gossip(visit)
	local talk, page = _G.C_GossipInfo, Dialogs.CreatePage()
	page.other = CreateGoodbye()
	page:AddText(talk.GetText())
	if visit.special then page:AddText(L["The game has a window of its own for this conversation. You can choose here, or close this and talk once more to see it."], "soft") end
	for _, quest in ipairs(talk.GetAvailableQuests()) do
		page:AddRow(DescribeQuest(quest, false, function() Choose(visit, talk.SelectAvailableQuest, quest.questID) end))
	end
	for _, quest in ipairs(talk.GetActiveQuests()) do
		page:AddRow(DescribeQuest(quest, true, function() Choose(visit, talk.SelectActiveQuest, quest.questID) end))
	end
	local options = talk.GetOptions()
	table.sort(options, IsBefore)
	for _, option in ipairs(options) do
		page:AddRow({text = Dialogs.Read(WriteOption(option)), icon = option.overrideIconID or option.icon, spell = option.spellID, onClick = function()
			Choose(visit, talk.SelectOptionByIndex, option.orderIndex or 0)
		end})
	end
	return page
end

-- ####################################################################################################################
-- ##### Several Quests ###############################################################################################
-- ####################################################################################################################

function Dialogs.builders:greeting(visit)
	local page = Dialogs.CreatePage()
	page.other = CreateGoodbye()
	page:AddText(_G.GetGreetingText())
	for i = 1, _G.GetNumActiveQuests() do
		local title, complete = _G.GetActiveTitle(i)
		page:AddRow(DescribeQuest({title = title, questID = _G.GetActiveQuestID(i), isComplete = complete == true, isTrivial = _G.IsActiveQuestTrivial(i)}, true,
			function() Choose(visit, _G.SelectActiveQuest, i) end))
	end
	for i = 1, _G.GetNumAvailableQuests() do
		local trivial, frequency, _, _, id, _, _, info = _G.GetAvailableQuestInfo(i)
		page:AddRow(DescribeQuest({title = _G.GetAvailableTitle(i), questID = id, questInfoID = info, frequency = frequency, isTrivial = trivial}, false,
			function() Choose(visit, _G.SelectAvailableQuest, i) end))
	end
	return page
end
