--- The list of the game. LUIm draws quests and achievements only; as soon as the game has something else to show there (a scenario, a bonus objective, a
--- recipe, ...), its list is shown in place of the one of LUIm, with fonts and colors of LUIm. So nothing is ever missing.
---
--- Hiding it is done without touching the list itself: Hide, SetScale and SetPoint of `ObjectiveTrackerFrame` are functions the Edit Mode wrote, which write
--- into it. What is taken are the sections LUIm draws, the title and the background; they get another parent, a hidden frame. The game goes on filling
--- them, which LUIm needs: a click on an entry goes to the button the game made for it. Their sizes and places are never changed, the list is measured by them.
---
--- Read only: `hasContents` of the sections, `usedBlocks` and `HeaderButton` of the entries. Nothing is written into any of them.

---@class LUIm
local LUIm = select(2, ...)
local Quests = LUIm:GetModule("Quests") ---@type LUImQuests

local C_Timer, CreateFrame, hooksecurefunc, InCombatLockdown, ipairs, pairs, type, wipe = C_Timer, CreateFrame, hooksecurefunc, InCombatLockdown, ipairs, pairs, type, wipe

-- The sections LUIm draws, and where their entries are found.
local SECTIONS = {
	QuestObjectiveTracker = "quest", CampaignQuestObjectiveTracker = "quest", AchievementObjectiveTracker = "achievement",
}
local PARTS = {"Header", "NineSlice"} -- the title of the whole list, and its background

local FONTS = {ObjectiveTrackerLineFont = 0, ObjectiveTrackerHeaderFont = 1} -- and how much larger than the setting

local attic -- the hidden frame
local taken = false
local waiting = false
Quests.gamePainted = false

local function GetTracker()
	local tracker = _G.ObjectiveTrackerFrame
	return tracker and type(tracker.modules) == "table" and tracker or nil
end

-- ####################################################################################################################
-- ##### Hiding #######################################################################################################
-- ####################################################################################################################

local function ForEachPart(tracker, call)
	for name in pairs(SECTIONS) do
		if _G[name] then call(_G[name]) end
	end
	for _, name in ipairs(PARTS) do
		if tracker[name] then call(tracker[name]) end
	end
end

-- Another addon can have tied something secure to the list, which protects it in fights.
local function IsLocked(tracker)
	local locked = false
	ForEachPart(tracker, function(part) locked = locked or part:IsProtected() end)
	return locked
end

local function Take(tracker)
	if not attic then
		attic = CreateFrame("Frame", nil, UIParent)
		attic:SetFrameStrata("LOW")
		attic:SetAllPoints(tracker) -- the game ties some of the parts to whatever their parent is
		attic:Hide()
	end
	ForEachPart(tracker, function(part) if part:GetParent() == tracker then part:SetParent(attic) end end)
end

local function GiveBack(tracker)
	ForEachPart(tracker, function(part) if part:GetParent() == attic then part:SetParent(tracker) end end)
	if tracker.NineSlice then tracker.NineSlice:SetFrameLevel(tracker:GetFrameLevel()) end -- behind everything, as the game made it
end

-- ####################################################################################################################
-- ##### What Is in It ################################################################################################
-- ####################################################################################################################

local function HasOthers(tracker)
	for _, section in ipairs(tracker.modules) do
		if not SECTIONS[section:GetName() or ""] and section.hasContents then return true end
	end
	-- A quest that is offered or can be handed in by a click on a sign in the list.
	return type(_G.GetNumAutoQuestPopUps) == "function" and _G.GetNumAutoQuestPopUps() > 0
end

local hooked, asked = {}, false

local function Ask()
	asked = false
	local tracker = GetTracker()
	if Quests.enabled and tracker and HasOthers(tracker) ~= Quests.showsGame then Quests:Refresh() end
end

local function OnUpdated()
	if asked or not Quests.enabled then return end
	asked = true
	C_Timer.After(0, Ask) -- not in the middle of the work of the game
end

-- The game tells nobody that a section got something, so each of them is listened to. A quest that is offered appears in the one with the quests.
local function Listen(tracker)
	for _, section in ipairs(tracker.modules) do
		if not hooked[section] and type(section.Update) == "function" then
			hooked[section] = true
			hooksecurefunc(section, "Update", OnUpdated)
		end
	end
end

local function Apply()
	waiting = false
	local tracker = GetTracker()
	if not tracker then return end
	local wanted = Quests.enabled and not Quests.showsGame
	if wanted == taken then return end
	taken = wanted
	if wanted then Take(tracker) else GiveBack(tracker) end
end

--- Decide whose list is shown. `showsGame` says so afterwards.
function Quests:UpdateGame()
	local tracker = GetTracker()
	if not tracker then
		self.showsGame = false
		return
	end
	if self.enabled then
		Listen(tracker)
		self.showsGame = HasOthers(tracker)
	end
	if self.enabled ~= self.gamePainted then self:PaintGame() end
	if waiting then return end
	if InCombatLockdown() and IsLocked(tracker) then
		waiting = true
		LUIm:RunOutOfCombat(Apply)
	else
		Apply()
	end
end

-- ####################################################################################################################
-- ##### Clicks #######################################################################################################
-- ####################################################################################################################

--- The button the game has for an entry. There is none while its list is folded, or for what did not fit into it.
---@param entry LUImQuestEntry
---@return Button?
function Quests.GetGameButton(entry)
	for name, kind in pairs(SECTIONS) do
		local blocks = kind == entry.kind and _G[name] and _G[name].usedBlocks
		if type(blocks) == "table" then
			for _, byId in pairs(blocks) do
				local block = byId[entry.id]
				if block and block.HeaderButton then return block.HeaderButton end
			end
		end
	end
end

-- ####################################################################################################################
-- ##### Look #########################################################################################################
-- ####################################################################################################################

local fonts, headers = {}, {} -- what they were before
local following = false

-- fresh: the game has just set them.
local function PaintFonts(fresh)
	for name, more in pairs(FONTS) do
		local font = _G[name]
		if font then
			if fresh or not fonts[name] then fonts[name] = font:GetFontObject() end
			LUIm.SetFont(font, Quests.db.profile.fontSize + more, "", LUIm.GetFontName()) -- it belongs to the game
		end
	end
	local manager = _G.ObjectiveTrackerManager
	if following or not manager or type(manager.SetTextSize) ~= "function" then return end
	following = true
	-- The size of the texts is a setting of the Edit Mode.
	hooksecurefunc(manager, "SetTextSize", function()
		if Quests.gamePainted then PaintFonts(true) end
	end)
end

local function PaintHeader(header)
	local look = headers[header]
	if not header.Text or not header.Background then return end
	if not look then
		look = {color = {header.Text:GetTextColor()}, line = CreateFrame("Frame", nil, header)}
		look.line:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, 0)
		look.line:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0)
		look.line:SetHeight(2)
		look.texture = look.line:CreateTexture(nil, "ARTWORK")
		look.texture:SetAllPoints(look.line)
		headers[header] = look
	end
	local r, g, b = LUIm:GetAccent()
	header.Background:SetVertexColor(1, 1, 1, 0) -- not its alpha: the game animates that
	header.Text:SetTextColor(r, g, b)
	look.texture:SetColorTexture(r, g, b)
	look.line:Show()
end

local function RestoreHeader(header, look)
	header.Background:SetVertexColor(1, 1, 1, 1)
	header.Text:SetTextColor(look.color[1], look.color[2], look.color[3])
	look.line:Hide()
end

--- Give the list of the game the fonts and colors of LUIm while the module is on, or take them away again.
function Quests:PaintGame()
	local tracker = GetTracker()
	if not tracker then return end
	if self.enabled then
		self.gamePainted = true
		PaintFonts()
		if tracker.Header then PaintHeader(tracker.Header) end
		for _, section in ipairs(tracker.modules) do
			if section.Header then PaintHeader(section.Header) end
		end
	elseif self.gamePainted then
		self.gamePainted = false
		for name, font in pairs(fonts) do _G[name]:SetFontObject(font) end
		wipe(fonts) -- the Edit Mode can give them another size until the next time
		for header, look in pairs(headers) do RestoreHeader(header, look) end
	end
end
