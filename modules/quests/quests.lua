--- The list of watched quests and achievements. LUIm draws it from the data of the game, data.lua reads that and list.lua draws. items.lua has the
--- buttons for the items of quests, spoken.lua the play button of the addon Spoken, game.lua the list of the game, options.lua the page.
---
--- Why the list of the game is not used (read in its code in 12.1 and Forever, and tried in the simulator): it sets its height and its place again at
--- every update, so it can be neither longer than what is seen nor tied to its lower edge. And every change of its size writes a mark into it, in the
--- name of LUIm if that made the change; the buttons of the items are blocked after that.
---
--- What can be used in a fight: the list has nothing protected in it, so it draws, scrolls and changes its tab at any time. The buttons for items are
--- secure ones in a strip of their own, which is not tied to the list, or the list would be protected too; they are arranged outside of fights only.
--- Opening a quest is not open to addons. Outside of fights a secure button lies over the entry under the mouse and clicks the one the game has for it,
--- so everything happens that a click in the list of the game does.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local C_Timer, CreateFrame, floor, InCombatLockdown, ipairs, issecretvalue, KeepOnScreen, min, type =
	C_Timer, CreateFrame, math.floor, InCombatLockdown, ipairs, issecretvalue, LUIm.KeepOnScreen, math.min, type

local STRIP_GAP = 6 -- between the list and the strip with the items

local Sharing = LUIm.Sharing

---@class LUImQuests : LUImModule
---@field frame Frame @ the place of the list, as high as it can become
---@field list Frame @ what is seen of it
---@field fighting boolean
---@field boss boolean @ a boss is being fought
---@field showsGame boolean? @ the list of the game is shown, not the one of LUIm
---@field gamePainted boolean @ it has the fonts and colors of LUIm
---@field needed number? @ how high the list would be if all of it was seen; nil while it is not there
local Quests = LUIm:NewModule("Quests", {
	title = L["Quests"], desc = L["The list of watched quests and achievements, with tabs, scrolling and buttons for the items of quests."],
	defaults = {profile = {
		-- To the left of the columns of action bars, about in line with the frames of the bosses when those moved aside.
		point = "TOPRIGHT", x = -221, y = -406, width = 250, height = 360, unlocked = false,
		direction = "auto", tabs = true, scrolling = true, opacity = 0.3, neon = "none", fontSize = 13, levels = true, hideDone = false, fights = "show",
		items = true, itemSize = 28, spoken = true,
	}},
	sharing = {
		direction = Sharing.OneOf("auto", "down", "up"), fights = Sharing.OneOf("show", "boss", "hide"),
		width = Sharing.Range(160, 500), height = Sharing.Range(80, 1200), itemSize = Sharing.Range(16, 60), fontSize = Sharing.Range(8, 24),
	},
	options = function(self) return self:CreateSections() end,
	-- Above the bar of the target's casts, and tied to its lower edge like the minimap there.
	layouts = {compact = {point = "BOTTOMRIGHT", x = -221, y = 446, height = 230, direction = "up"}},
	getAreas = function(add, settings)
		local left, bottom, right, top = LUIm:GetModule("Quests"):GetPlaceOf(settings)
		if settings.items then
			local strip = settings.itemSize + STRIP_GAP
			if (left + right) / 2 > UIParent:GetWidth() / 2 then left = left - strip else right = right + strip end
		end
		add(L["Quests"], left, bottom, right, top)
	end,
	drawLayout = function(canvas, settings)
		local scale = canvas.scale
		local left, bottom, right, top = LUIm:GetModule("Quests"):GetPlaceOf(settings)
		local panel = canvas:Box(1, 0, 0, 0, settings.opacity)
		panel:SetSize((right - left) * scale, (top - bottom) * scale)
		panel:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", left * scale, bottom * scale)
		-- Three quests, a title and two objectives each.
		for i = 0, 8 do
			local line, title = canvas:Box(2, 1, 1, 1, i % 3 == 0 and 0.8 or 0.35), i % 3 == 0
			line:SetSize((right - left) * scale * (title and 0.7 or 0.5), 1)
			line:SetPoint("TOPLEFT", panel, "TOPLEFT", title and 2 or 4, -3 - i * 3 - floor(i / 3) * 2)
		end
	end,
})

-- ####################################################################################################################
-- ##### Place ########################################################################################################
-- ####################################################################################################################

--- How high the list may become while it scrolls: as the settings say, but not higher than the screen, or its end could never be seen.
---@param settings table
---@return number
function Quests.GetMostHeight(settings) return min(settings.height, UIParent:GetHeight()) end

local function GetPlace(settings)
	return KeepOnScreen(settings.point, settings.x, settings.y, settings.width, Quests.GetMostHeight(settings))
end

--- Where the list can be with some settings, in units of UIParent from the bottom left.
---@return number left, number bottom, number right, number top
function Quests:GetPlaceOf(settings)
	local x, y = GetPlace(settings)
	local height = self.GetMostHeight(settings)
	local fromLeft, fromBottom = LUIm.GetFractions(settings.point)
	local left = fromLeft * (UIParent:GetWidth() - settings.width) + x
	local bottom = fromBottom * (UIParent:GetHeight() - height) + y
	return left, bottom, left + settings.width, bottom + height
end

--- Whether the lower edge stays where it is and the list becomes higher. By itself it does so near the lower edge of the screen. Its middle would not tell:
--- the usual place, below the minimap and the bosses, has it a little below the one of the screen.
---@return boolean
function Quests:GrowsUp()
	local settings = self.db.profile
	if settings.direction ~= "auto" then return settings.direction == "up" end
	local _, bottom = self:GetPlaceOf(settings)
	return bottom < UIParent:GetHeight() / 4
end

--- How high the list may become. Without scrolling it goes on to the edge of the screen.
---@return number
function Quests:GetRoom()
	local settings = self.db.profile
	if settings.scrolling then return self.GetMostHeight(settings) end
	local _, bottom, _, top = self:GetPlaceOf(settings)
	return self:GrowsUp() and UIParent:GetHeight() - bottom or top
end

--- Where the strip with the items begins: beside the list, on the side towards the middle of the screen.
---@return number x @ the left edge
---@return number y @ the upper edge of the first item, or the lower one of the last when the list grows up
---@return number side @ -1 when it is at the left of the list, or 1
function Quests:GetStripPlace()
	local settings = self.db.profile
	local left, bottom, right, top = self:GetPlaceOf(settings)
	local y, toLeft = self:GrowsUp() and bottom or top, (left + right) / 2 > UIParent:GetWidth() / 2
	return toLeft and left - STRIP_GAP - settings.itemSize or right + STRIP_GAP, y, toLeft and -1 or 1
end

local function Place()
	local settings = Quests.db.profile
	Quests.frame:SetSize(settings.width, Quests.GetMostHeight(settings))
	Quests.frame:ClearAllPoints()
	Quests.frame:SetPoint(settings.point, UIParent, settings.point, GetPlace(settings))
end

local function Move(x, y)
	local settings = Quests.db.profile
	x, y = KeepOnScreen(settings.point, x, y, settings.width, Quests.GetMostHeight(settings))
	x, y = floor(x + 0.5), floor(y + 0.5)
	if x == settings.x and y == settings.y then return end
	settings.x, settings.y = x, y
	Quests:Update()
end

function Quests:UpdateMover(event)
	local unlocked = self.enabled and self.db.profile.unlocked
	if unlocked and not self.mover then self.mover = LUIm:CreateMover(self.frame, function() return GetPlace(self.db.profile) end, Move) end
	if self.mover then self.mover:Update(unlocked, event) end
end

-- ####################################################################################################################
-- ##### Module #######################################################################################################
-- ####################################################################################################################

-- Not every client has all of them.
local EVENTS = {
	"QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "SUPER_TRACKING_CHANGED", "SUPER_TRACKING_PATH_UPDATED", "QUEST_AUTOCOMPLETE", "PLAYER_MONEY",
	"CONTENT_TRACKING_UPDATE", "TRACKED_ACHIEVEMENT_LIST_CHANGED", "ACHIEVEMENT_EARNED", "CRITERIA_COMPLETE",
}
-- What can turn a number into another quest, or change what is known of one.
local QUEST_EVENTS = {"QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_ENTERING_WORLD"}

local queued = false

local function Draw()
	queued = false
	if not Quests.enabled then return end
	LUIm.Call(Quests.UpdateGame, Quests)
	Quests:Draw()
end

--- Read and draw everything anew, once in the next frame: the events come in groups.
function Quests:Refresh()
	if queued then return end
	queued = true
	C_Timer.After(0, Draw)
end

--- After a change of the settings, the colors or the screen.
function Quests:Update()
	if not self.enabled then return end
	Place()
	self:UpdateMover()
	self:PaintGame()
	self:Draw()
end

function Quests:OnMoney()
	if self.needsMoney then self:Refresh() end
end

function Quests:OnQuest(event)
	if event == "PLAYER_ENTERING_WORLD" then self:OnBoss(event) end
	self:ForgetQuests()
	self:Refresh()
end

--- Whether the player does not want to see the list in the fight of now. The buttons of the items stay: they cannot be hidden in fights, and are of use there.
---@return boolean
function Quests:IsQuiet()
	local fights = self.db.profile.fights
	return fights == "hide" and self.fighting or fights == "boss" and self.boss
end

-- The first of the two events comes shortly before the lockdown.
function Quests:OnFight(event)
	self.fighting = event == "PLAYER_REGEN_DISABLED"
	self:HideCover()
	self:UpdateMover(event)
	if self.db.profile.fights ~= "show" then self:Refresh() end
end

-- Whoever leaves the place during the fight does not hear of its end.
function Quests:OnBoss(event)
	if event == "ENCOUNTER_START" or event == "ENCOUNTER_END" then
		self.boss = event == "ENCOUNTER_START"
	else
		local fighting = type(_G.IsEncounterInProgress) == "function" and _G.IsEncounterInProgress()
		self.boss = not issecretvalue(fighting) and fighting == true
	end
	if self.db.profile.fights == "boss" then self:Refresh() end
end

local function Create(self)
	local frame = CreateFrame("Frame", "LUImQuests", UIParent)
	frame:SetFrameStrata("LOW")
	frame:SetFrameLevel(10)
	self.frame = frame
	self:CreateList(frame)
end

function Quests:OnEnable()
	if not self.HasQuests() then return end
	if not self.frame then Create(self) end
	self.frame:Show()
	self.fighting = InCombatLockdown()
	self:OnBoss()
	local utils = _G.C_EventUtils
	local function Register(event, handler)
		if not utils or utils.IsEventValid(event) then self:RegisterEvent(event, handler) end
	end
	for _, event in ipairs(EVENTS) do Register(event, event == "PLAYER_MONEY" and "OnMoney" or "Refresh") end
	for _, event in ipairs(QUEST_EVENTS) do Register(event, "OnQuest") end
	for _, event in ipairs({"ENCOUNTER_START", "ENCOUNTER_END"}) do Register(event, "OnBoss") end
	Register("TRACKED_ACHIEVEMENT_UPDATE", "OnAchievementTimer")
	Register("BAG_UPDATE_COOLDOWN", "PaintItems")
	for _, event in ipairs({"UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED"}) do self:RegisterEvent(event, "Update") end
	for _, event in ipairs({"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED"}) do self:RegisterEvent(event, "OnFight") end
	LUIm.RegisterCallback(self, "ColorsChanged", "Update")
	self:ListenToSpoken(true)
	Place()
	self:UpdateMover()
	self:Refresh()
end

function Quests:OnDisable()
	if not self.frame then return end
	self:ListenToSpoken(false)
	self:HideCover()
	self:UpdateMover()
	self.frame:Hide()
	self:UpdateGame()
	self:UpdateItems()
end

function Quests:OnProfileChanged()
	if self.frame then self:Update() end
end
