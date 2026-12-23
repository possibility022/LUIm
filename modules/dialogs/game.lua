--- Which window comes up when somebody talks: the one of LUIm or the one of the game.
---
--- The windows of the game are not hidden. They open when their frames hear of a talk, so LUIm lets those frames no longer hear of it, with a function that
--- the client has for this. Nothing is opened then, nothing can close and end the talk with it, and no field of the game is written. It is allowed in a
--- fight as well: the frames are not protected. To give the windows back, the frames are told to listen again.
---
--- - Never hide or move GossipFrame or QuestFrame: when they hide they end the talk.
--- - Never call a function that the game wrote in Lua, except to read something: what it writes would be tainted. That is also why LUIm cannot open their
---   windows. It can only decide before a talk begins who will hear of it.
--- - So Shift gives them back while it is held down. And for a talk with a window of its own in the game, which LUIm only learns of when it has begun, LUIm
---   shows the answers in its own window and lets the game have the next one.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Dialogs = LUIm:GetModule("Dialogs") ---@type LUImDialogs

local C_Timer, InCombatLockdown, ipairs, pairs, type = C_Timer, InCombatLockdown, ipairs, pairs, type

-- The frame that opens windows for a talk, and the one for quests. That a talk is over they still hear, to close what is open.
local TALK = {name = "CustomGossipFrameManager", events = {"GOSSIP_SHOW"}}
local QUESTS = {name = "QuestFrame", events = {"QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE"}}
local KINDS = {QUEST_GREETING = "greeting", QUEST_PROGRESS = "progress", QUEST_COMPLETE = "reward"}
local NEEDED = {"CustomGossipFrameManager", "GossipFrame", "QuestFrame", "C_GossipInfo", "AcceptQuest", "CloseQuest", "CompleteQuest", "GetQuestReward"}
-- Addons that have windows for the same.
local OTHERS = {"DialogueUI", "Immersion", "DialogueNarrator", "Dialogue_Narrator", "Palaver"}

local taken = {} -- TALK and QUESTS, while the frame of the game does not hear of them
local once -- "waiting" while the game shall have the next talk, "showing" while it has it

--- Whether the client has what this module is made for.
---@return boolean
function Dialogs:HasTalks()
	for _, name in ipairs(NEEDED) do
		if _G[name] == nil then return false end
	end
	return true
end

-- ####################################################################################################################
-- ##### Taking and Giving Back #######################################################################################
-- ####################################################################################################################

local function IsListening(listener)
	for _, event in ipairs(listener.events) do
		if not _G[listener.name]:IsEventRegistered(event) then return false end
	end
	return true
end

--- Why the window of LUIm stays away although the module is on.
---@return string?
function Dialogs:GetObstacle()
	if not self:HasTalks() then return L["This version of the game has other windows for conversations."] end
	for _, name in ipairs(OTHERS) do
		if _G.C_AddOns.IsAddOnLoaded(name) then return L["The addon %s shows the conversations. Turn it off to have the window of LUIm."]:format(name) end
	end
	if not taken[TALK] and not IsListening(TALK) or not taken[QUESTS] and not IsListening(QUESTS) then
		return L["Another addon has taken the windows of the game away and shows the conversations."]
	end
end

-- What is open in the game goes on there, so nothing is taken meanwhile.
local function SetTaken(listener, wanted)
	if wanted == (taken[listener] or false) or wanted and (_G.GossipFrame:IsShown() or _G.QuestFrame:IsShown()) then return end
	local frame = _G[listener.name]
	for _, event in ipairs(listener.events) do
		if wanted then frame:UnregisterEvent(event) else frame:RegisterEvent(event) end
	end
	taken[listener] = wanted
end

--- Decide who hears of the next talk.
function Dialogs:Follow()
	if not self:HasTalks() then return end
	local wanted = self.enabled and self:GetObstacle() == nil
	if not wanted then once = nil end
	local now = wanted and not _G.IsShiftKeyDown()
	SetTaken(TALK, now and not once)
	SetTaken(QUESTS, now)
	if not wanted then self:Leave() end
end

-- ####################################################################################################################
-- ##### Events #######################################################################################################
-- ####################################################################################################################

function Dialogs:RegisterGame()
	self:RegisterEvent("MODIFIER_STATE_CHANGED", "OnModifier")
	self:RegisterEvent("GOSSIP_SHOW", "OnGossip")
	self:RegisterEvent("GOSSIP_CLOSED", "OnGossipClosed")
	for event in pairs(KINDS) do self:RegisterEvent(event, "OnQuest") end
	self:RegisterEvent("QUEST_DETAIL", "OnDetail")
	self:RegisterEvent("QUEST_FINISHED", "OnQuestFinished")
end

function Dialogs:OnModifier(_, key)
	if key == "LSHIFT" or key == "RSHIFT" then self:Follow() end
end

-- Whether the game has a window of its own for this kind of talk.
local function IsSpecial(kit)
	local manager = _G.CustomGossipFrameManager
	return kit ~= nil and type(manager.GetHandler) == "function" and manager:GetHandler(kit) ~= nil
end

function Dialogs:OnGossip(_, kit)
	if not taken[TALK] then
		if once then once = "showing" end
		return self:Drop()
	end
	local special = IsSpecial(kit)
	self:Begin({kind = "gossip", special = special})
	if not special then return end
	once = "waiting"
	-- Not while the client still tells everybody about this one.
	C_Timer.After(0, function() self:Follow() end)
end

function Dialogs:OnGossipClosed(_, continues)
	if once == "showing" then once = nil end
	self:End("gossip", continues)
end

function Dialogs:OnQuest(event)
	if not taken[QUESTS] then return self:Drop() end
	self:Begin({kind = KINDS[event]})
end

function Dialogs:OnQuestFinished() self:End("quest") end

--- A new quest. One from an item or a place comes unasked. The game puts it into the list of the objectives until the player clicks it there. LUIm only
--- does so in a fight: the list draws it when it hears of a change in the log, and until then the quest would seem to be lost.
function Dialogs:OnDetail(_, item)
	if not taken[QUESTS] then return self:Drop() end
	if _G.QuestIsFromAdventureMap() then return end -- the map has a window for it
	local auto = _G.QuestGetAutoAccept() == true
	local unasked = item ~= nil and item ~= 0 or auto and _G.QuestIsFromAreaTrigger() == true
	if unasked and InCombatLockdown() and type(_G.AddAutoQuestPopUp) == "function" then
		if _G.AddAutoQuestPopUp(_G.GetQuestID(), "OFFER") and type(_G.PlayAutoAcceptQuestSound) == "function" then _G.PlayAutoAcceptQuestSound() end
		return _G.CloseQuest()
	end
	self:Begin({kind = "detail", auto = auto and _G.GetQuestID() or nil, unasked = unasked})
end
