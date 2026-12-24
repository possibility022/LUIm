--- Talking to characters: one window for everything they say, from a talk with answers to the reward of a quest. This file has the settings and follows the
--- talk; the others:
---   game.lua     which window comes up, the one of LUIm or the one of the game (read its head first)
---   talk.lua     what is on the page of a talk, and of a character with several quests
---   quests.lua   what is on the pages of a quest: new, in progress, reward
---   window.lua   draws a page
---   keys.lua     1 to 9 and Space
---   options.lua  the page in the settings
---
--- - Nothing is accepted, completed or chosen by itself. Everything that does something begins with a click or a key of the player.
--- - A visit is one page that the game has sent. What a click on it does asks first whether that page is still the one that counts.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Sharing = LUIm.Sharing
local UI = LUIm.UI

local C_Timer, floor, format, issecretvalue, pairs, tonumber, type = C_Timer, math.floor, string.format, issecretvalue, pairs, tonumber, type

---@class LUImDialogVisit
---@field kind "gossip"|"greeting"|"detail"|"progress"|"reward"|"example"
---@field over boolean? @ the game has ended it; the window stays a moment for what comes next
---@field chosen number? @ the reward
---@field auto number? @ a quest that the game has accepted already
---@field unasked boolean? @ the player has not talked to anybody, so no key counts
---@field loaded table<number, boolean>? @ items that came later

---@class LUImDialogs : LUImModule
---@field visit LUImDialogVisit? @ what the window shows
---@field page LUImDialogPage?
---@field window table?
---@field builders table<string, fun(self: LUImDialogs, visit: LUImDialogVisit): LUImDialogPage>
local Dialogs = LUIm:NewModule("Dialogs", {
	title = L["Conversations"], desc = L["One window for talking to characters and for their quests."],
	defaults = {profile = {
		width = 480, height = 480, scale = 1, fontSize = 14, titleSize = 20, lineSpace = 0.3, opacity = 0.85, neon = "top", grow = true, portrait = true,
		keys = true, value = false, spoken = true,
		point = "TOPLEFT", x = 16, y = -116, locked = false,
	}},
	sharing = {
		width = Sharing.Range(360, 800), height = Sharing.Range(300, 900), fontSize = Sharing.Range(10, 24), titleSize = Sharing.Range(12, 36), lineSpace = Sharing.Range(0, 1),
	},
	options = function(self) return self:CreateSections() end,
	-- It stands where the game has its window, at the left. That fits both layouts, and it comes and goes, so it needs no room of its own.
})
Dialogs.builders = {}

-- How long the window waits for the next page when the game says that the talk goes on.
local PATIENCE = 0.5

-- ####################################################################################################################
-- ##### Texts ########################################################################################################
-- ####################################################################################################################

-- Characters color parts of what they say for light paper. On black the dark ones could not be read.
local DARK = 110

local function Lighten(red, green, blue)
	local r, g, b = tonumber(red, 16), tonumber(green, 16), tonumber(blue, 16)
	if 0.3 * r + 0.59 * g + 0.11 * b >= DARK then return end
	return format("|cff%02x%02x%02x", floor(r * 0.4 + 153), floor(g * 0.4 + 153), floor(b * 0.4 + 153))
end

--- A text of the game, to be read on black.
---@param text string?
---@return string
function Dialogs.Read(text)
	if issecretvalue(text) then return text end
	return ((text or ""):gsub("|c%x%x(%x%x)(%x%x)(%x%x)", Lighten))
end

-- ####################################################################################################################
-- ##### Visits #######################################################################################################
-- ####################################################################################################################

-- Only while the window is open. What a quest gives may be loaded after the page is there.
local EVENTS = {
	QUEST_LOG_UPDATE = "OnLogUpdate", QUEST_ITEM_UPDATE = "QueueRefresh", GET_ITEM_INFO_RECEIVED = "OnItemLoaded",
	UNIT_PORTRAIT_UPDATE = "UpdatePortrait", PORTRAITS_UPDATED = "UpdatePortrait", PLAYER_INTERACTION_MANAGER_FRAME_SHOW = "OnInteraction",
	UI_SCALE_CHANGED = "Update", DISPLAY_SIZE_CHANGED = "Update",
}

-- The settings window has a button for the example, which says whether it is there and is hidden during a real talk.
local function TellPreview() LUIm.callbacks:Fire("OptionsChanged") end

--- Show a page. The window stays as it is when there is one already.
---@param visit LUImDialogVisit
function Dialogs:Begin(visit)
	local before = self.visit
	self:StopAsking()
	self:Finish(before)
	self.visit = visit
	if not before then
		for event, handler in pairs(EVENTS) do self:RegisterEvent(event, handler) end
		LUIm.PlaySound("IG_QUEST_LIST_OPEN")
	end
	self.page = self.builders[visit.kind](self, visit)
	self:OpenWindow(before == nil)
	if not before or before.kind == "example" then TellPreview() end
end

-- A quest that the game accepts by itself stays in the list of the objectives until somebody has seen it.
function Dialogs:Finish(visit)
	if not visit or not visit.auto then return end
	if type(_G.RemoveAutoQuestPopUp) == "function" then _G.RemoveAutoQuestPopUp(visit.auto) end
	visit.auto = nil
end

--- Take the window away without ending the talk.
function Dialogs:Drop()
	local visit = self.visit
	if not visit then return end
	self.visit, self.page = nil, nil
	for event in pairs(EVENTS) do self:UnregisterEvent(event) end
	self:Finish(visit)
	self:CloseWindow()
	LUIm.PlaySound("IG_QUEST_LIST_CLOSE")
	TellPreview()
end

--- The player closes the window, and with it the talk.
function Dialogs:Leave()
	local visit = self.visit
	self:Drop()
	if not visit or visit.over or visit.kind == "example" then return end
	if visit.kind == "gossip" then _G.C_GossipInfo.CloseGossip() else _G.CloseQuest() end
end

--- Whether a click on a page still counts.
---@param visit LUImDialogVisit
function Dialogs:IsCurrent(visit) return self.visit == visit and not visit.over end

--- Ask before something is done that costs more than it seems. The question belongs to the page.
---@param visit LUImDialogVisit
---@param title string
---@param text string
---@param button string
---@param func function
function Dialogs:Ask(visit, title, text, button, func)
	UI:ShowDialog(self.window.frame, {title = title, text = text, buttons = {
		{text = _G.CANCEL or L["Cancel"]},
		{text = button, style = "Primary", onClick = function() if self:IsCurrent(visit) then func() end end},
	}})
end

--- Whether a question is open over the window.
function Dialogs:IsAsking() return UI.Dialog.open == true and self.window ~= nil and UI.Dialog.owner == self.window.frame end

function Dialogs:StopAsking()
	if self:IsAsking() then UI:HideDialog() end
end

--- The game has ended a talk or a quest. The next page often comes in the same moment.
function Dialogs:End(kind, continues)
	local visit = self.visit
	if visit and visit.kind ~= "example" and (visit.kind == "gossip") == (kind == "gossip") then
		visit.over = true
		C_Timer.After(continues == true and PATIENCE or 0, function()
			if self.visit == visit then self:Drop() end
		end)
	end
	-- The window of the game closes with the same event, so what depends on that has to wait.
	C_Timer.After(0, function() self:Follow() end)
end

-- ####################################################################################################################
-- ##### Changes ######################################################################################################
-- ####################################################################################################################

--- Read the page again and draw it in the same place.
function Dialogs:Refresh()
	local visit = self.visit
	if not visit or visit.over then return end
	self.page = self.builders[visit.kind](self, visit)
	self:DrawPage()
end

local queued = false

local function RunRefresh()
	queued = false
	Dialogs:Refresh()
end

function Dialogs:QueueRefresh()
	if queued or not self.visit then return end
	queued = true
	C_Timer.After(0, RunRefresh)
end

-- A quest in the list may be done now.
function Dialogs:OnLogUpdate()
	if self.visit.kind == "gossip" or self.visit.kind == "greeting" then self:QueueRefresh() end
end

-- Once for each item: reading it again asks for it again.
function Dialogs:OnItemLoaded(_, id, success)
	local visit = self.visit
	if not success or not self.page.missing[id] or visit.loaded and visit.loaded[id] then return end
	visit.loaded = visit.loaded or {}
	visit.loaded[id] = true
	self:QueueRefresh()
end

-- The talk has led to a vendor, a flight master or the like, whose window needs the room at once.
function Dialogs:OnInteraction(_, kind)
	local kinds = _G.Enum.PlayerInteractionType
	if self.visit.over and kinds and kind ~= kinds.Gossip and kind ~= kinds.QuestGiver then self:Drop() end
end

-- ####################################################################################################################
-- ##### Module #######################################################################################################
-- ####################################################################################################################

--- Bring everything up to date after a change of the settings.
function Dialogs:Update()
	self:Follow()
	if self.window then
		self:PaintWindow()
		self:UpdateKeys()
	end
	self:Refresh()
end

function Dialogs:OnEnable()
	if not self:HasTalks() then return end
	LUIm.RegisterCallback(self, "ColorsChanged", "Update")
	self:RegisterGame()
	self:RegisterEvent("PLAYER_REGEN_DISABLED", "UpdateKeys")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", "UpdateKeys")
	self:Follow()
end

function Dialogs:OnDisable()
	if not self:HasTalks() then return end
	self:Leave()
	self:Follow()
end

function Dialogs:OnProfileChanged() self:Update() end
