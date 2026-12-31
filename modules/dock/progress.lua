--- The bars for experience, reputation and honor of the dock: a strip below it, or a thin line at its bottom. At most two things
--- are shown, split under the clock. The thin line grows into a strip while the mouse is on it. A strip has marks that divide each
--- bar into parts, as the experience bar of the game has them. With the arrow both styles are the thin line, in the upper edge of the screen
--- and as wide as it. The frames are ordinary children of the bar, so they follow it and change in combat.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Dock = LUIm:GetModule("Dock") ---@type LUImDock

local Pixel = LUIm.UI.Pixel

local CreateFrame, floor, format, ipairs, issecretvalue, max, min, type =
	CreateFrame, math.floor, string.format, ipairs, issecretvalue, math.max, math.min, type

local STRIP_GAP = 4 -- "below": the space to the dock
local BASE_HEIGHT, LINE_HEIGHT = 4, 3 -- "inside": the dark base and the line on it
local REACH = 4 -- "inside": how far below the line the mouse finds it; above it are the buttons of the dock
local ARROW_REACH, ARROW_HEIGHT = 2, 11 -- with the arrow: the same, up to the buttons, and the most of an open line, which lies on their upper edge
local ARROW_HEAD, ARROW_TEXT = 14, 160 -- half of what the head covers there; a text stands between it and this distance from the middle
local PARTS = 20 -- a bar is divided into, as in the game: each is 5 percent
local SPLIT = 1 -- half of the gap between two bars
local LEAST_TEXT = 6 -- a lower strip has no text
local TEXTURE = "Interface\\Buttons\\WHITE8X8"
local RESTED = 0.38 -- alpha of the rested part

local EVENTS = {
	"PLAYER_ENTERING_WORLD", "CVAR_UPDATE",
	-- experience
	"PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_UPDATE_RESTING", "PLAYER_LEVEL_CHANGED", "PLAYER_MAX_LEVEL_UPDATE",
	"ENABLE_XP_GAIN", "DISABLE_XP_GAIN",
	-- reputation
	"UPDATE_FACTION", "FACTION_STANDING_CHANGED", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "MAJOR_FACTION_UNLOCKED",
	-- honor, which comes and goes with battlegrounds and places of open PvP
	"HONOR_XP_UPDATE", "HONOR_LEVEL_UPDATE", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "UPDATE_BATTLEFIELD_STATUS",
}

-- ####################################################################################################################
-- ##### What Is There ################################################################################################
-- ####################################################################################################################

-- Each of these fills `info` and returns true, or returns nothing when there is nothing to show. Numbers may be secret: then they
-- are only passed on.
--   title, short: the name in the tooltip and on the strip; standing: level or rank
--   low, value, high: as for a status bar; color: a key of LUIm:GetColor
--   rested: experience only; full: the highest rank, where there are no numbers to show

local function CanGainExperience()
	local rules = _G.GameRulesUtil
	if rules and type(rules.CanShowExperienceBar) == "function" then return rules.CanShowExperienceBar() end
	if type(_G.IsXPUserDisabled) == "function" and _G.IsXPUserDisabled() then return false end
	local level, highest = UnitLevel("player"), GetMaxLevelForPlayerExpansion()
	return issecretvalue(level) or level < highest
end

local function GetExperience(info)
	if not CanGainExperience() then return end
	local value, high = UnitXP("player"), UnitXPMax("player")
	if not issecretvalue(high) and high <= 0 then return end
	local level, rested = UnitLevel("player"), GetXPExhaustion()
	if not issecretvalue(rested) and rested and rested <= 0 then rested = nil end
	info.title, info.short, info.color = L["Experience"], L["XP"], "Experience"
	info.standing = not issecretvalue(level) and format(L["Level %d"], level) or nil
	info.low, info.value, info.high, info.rested = 0, value, high, rested
	return true
end

-- On a battleground, in open PvP, or when the player chose to watch honor.
local function WantsHonor()
	if type(_G.IsWatchingHonorAsXP) == "function" and _G.IsWatchingHonorAsXP() then return true end
	local pvp = _G.C_PvP
	if pvp and type(pvp.IsActiveBattlefield) == "function" and pvp.IsActiveBattlefield() then return true end
	return type(_G.IsInActiveWorldPVP) == "function" and _G.IsInActiveWorldPVP() and true or false
end

local function GetHonor(info)
	if type(_G.UnitHonorMax) ~= "function" or not WantsHonor() then return end
	local high = UnitHonorMax("player")
	if not issecretvalue(high) and (not high or high <= 0) then return end
	local level = type(_G.UnitHonorLevel) == "function" and UnitHonorLevel("player") or nil
	info.title, info.short, info.color = L["Honor"], L["Honor"], "Honor"
	info.standing = not issecretvalue(level) and level and format(L["Honor level %d"], level) or nil
	info.low, info.value, info.high = 0, UnitHonor("player"), high
	return true
end

-- The bar of a rank that has no next one.
local function SetFull(info)
	info.low, info.value, info.high, info.full = 0, 1, 1, true
	return true
end

local function GetParagon(info, factionID)
	local reputation = _G.C_Reputation
	if type(reputation.IsFactionParagonForCurrentPlayer) ~= "function" or not reputation.IsFactionParagonForCurrentPlayer(factionID) then return end
	local value, threshold, _, pending = reputation.GetFactionParagonInfo(factionID)
	if issecretvalue(value) or issecretvalue(threshold) then
		info.low, info.value, info.high = 0, value, threshold
	elseif not value or not threshold or threshold <= 0 then
		return
	else
		-- The value counts on over all rewards. While one waits to be taken the bar stays full.
		info.low, info.value, info.high = 0, pending and threshold or value % threshold, threshold
	end
	info.standing = pending and L["Paragon, a reward is waiting"] or L["Paragon"]
	return true
end

local function GetRenown(info, factionID)
	local reputation, factions = _G.C_Reputation, _G.C_MajorFactions
	if not factions or type(reputation.IsMajorFaction) ~= "function" or not reputation.IsMajorFaction(factionID) then return end
	local data = factions.GetMajorFactionData(factionID)
	if not data then return end
	local level, highest = data.renownLevel, data.maxLevel
	if not issecretvalue(level) then
		info.standing = format(L["Renown %d"], level)
		if not issecretvalue(highest) and highest and level >= highest then return SetFull(info) end
	end
	info.low, info.value, info.high = 0, data.renownReputationEarned, data.renownLevelThreshold
	return true
end

local function GetFriendship(info, factionID)
	local gossip = _G.C_GossipInfo
	if not gossip or type(gossip.GetFriendshipReputation) ~= "function" then return end
	local data = gossip.GetFriendshipReputation(factionID)
	if not data then return end
	local id = data.friendshipFactionID
	if issecretvalue(id) or not id or id <= 0 then return end
	info.standing, info.color = data.reaction, "Standing5" -- as the game, which colors every friendship as friendly
	local low, value, high = data.reactionThreshold, data.standing, data.nextThreshold
	if not issecretvalue(high) and not high then return SetFull(info) end
	info.low, info.value, info.high = low, value, high
	return true
end

local function GetReputation(info)
	local reputation = _G.C_Reputation
	if not reputation or type(reputation.GetWatchedFactionData) ~= "function" then return end
	local data = reputation.GetWatchedFactionData()
	if not data then return end
	local factionID, name, reaction = data.factionID, data.name, data.reaction
	if not issecretvalue(factionID) and (not factionID or factionID == 0) then return end
	if not issecretvalue(name) and (not name or name == "") then return end
	info.title, info.short = name, name
	info.color = not issecretvalue(reaction) and "Standing" .. reaction or "Standing4"
	info.standing = not issecretvalue(reaction) and _G["FACTION_STANDING_LABEL" .. reaction] or nil

	-- These functions of the game do not take a secret from an addon.
	if not issecretvalue(factionID) then
		if GetParagon(info, factionID) or GetRenown(info, factionID) or GetFriendship(info, factionID) then return true end
	end

	local low, value, high = data.currentReactionThreshold, data.currentStanding, data.nextReactionThreshold
	-- At the highest standing both thresholds are the same.
	if not issecretvalue(low) and not issecretvalue(high) and high <= low then return SetFull(info) end
	info.low, info.value, info.high = low, value, high
	return true
end

-- By priority: experience always comes first, and honor, while it is wanted, before reputation. With the setting that turns one off.
local SOURCES = {{GetExperience, "progressExperience"}, {GetHonor, "progressHonor"}, {GetReputation, "progressReputation"}}

-- The color of a key. The one for experience can be the accent instead.
local function GetColor(key, settings)
	if key == "Experience" and settings.experienceColor == "accent" then return LUIm:GetAccent() end
	return LUIm:GetColor(key)
end

--- The color of the bar for experience.
---@param settings table @ of the dock
function Dock.GetExperienceColor(settings) return GetColor("Experience", settings) end

-- How far the bar is, in numbers: what there is of the rank, what it takes and the percent. Nothing when a number is secret.
local function Measure(info)
	local low, value, high = info.low, info.value, info.high
	if issecretvalue(low) or issecretvalue(value) or issecretvalue(high) then return end
	local current, whole = value - low, high - low
	if whole <= 0 then return end
	return current, whole, floor(max(0, min(1, current / whole)) * 100)
end

-- ####################################################################################################################
-- ##### Tooltip ######################################################################################################
-- ####################################################################################################################

local Number = LUIm.WriteNumber

local function WriteTooltip(segment)
	local info = segment.info
	GameTooltip:SetText(info.title, 1, 1, 1)
	if info.standing then GameTooltip:AddLine(info.standing) end
	local current, whole, percent = Measure(info)
	if current then
		GameTooltip:AddLine(info.full and "100%" or format("%s / %s (%d%%)", Number(current), Number(whole), percent), 1, 1, 1)
		local rested = info.rested
		if not issecretvalue(rested) and rested then
			local r, g, b = GetColor("Experience", Dock.db.profile)
			GameTooltip:AddLine(format(L["Rested: %s (%d%%)"], Number(rested), floor(rested / whole * 100)), r, g, b)
		end
	end
	GameTooltip:Show()
end

-- ####################################################################################################################
-- ##### Mouse ########################################################################################################
-- ####################################################################################################################

-- Bring the strip in line with the mouse: "inside" the line is open, which means as high as a strip, while the mouse is on it.
local function UpdateOpen()
	local strip = Dock.progress
	if strip.on and strip.inside and strip.open ~= (strip.over ~= nil) then
		Dock:ArrangeProgress()
		Dock:RefreshProgress()
	end
end

-- `region`: one of the bars, or the strip itself, which is what the mouse finds between two of them.
local function Hover(strip, region)
	strip.over = region
	UpdateOpen()
end

-- On the way from one bar to the other the mouse leaves before it enters, so the line closes only a moment later.
local function Unhover(strip, region)
	if strip.over ~= region then return end
	strip.over = nil
	if strip.open then C_Timer.After(0, UpdateOpen) end
end

-- With the arrow the tooltip is below the head, which has its own one there too.
local function GetTooltipOwner(segment) return Dock:IsArrow() and Dock.head or segment end
local function HasTooltip(segment) return segment:GetParent().over == segment and GameTooltip:IsOwned(GetTooltipOwner(segment)) end

local function Enter(segment)
	Hover(segment:GetParent(), segment)
	GameTooltip:SetOwner(GetTooltipOwner(segment), Dock.GetTooltipAnchor(Dock.frame))
	WriteTooltip(segment)
end

local function Leave(segment)
	local owned = HasTooltip(segment)
	Unhover(segment:GetParent(), segment)
	if owned then GameTooltip:Hide() end
end

-- ####################################################################################################################
-- ##### Drawing ######################################################################################################
-- ####################################################################################################################

local function CreateFill(segment, level)
	local bar = CreateFrame("StatusBar", nil, segment)
	bar:SetStatusBarTexture(TEXTURE)
	bar:SetFrameLevel(segment:GetFrameLevel() + level)
	return bar
end

-- The marks between the parts of a bar: a dark line, seen on the fill, and a faint light one beside it, seen where the bar is empty.
local function CreateMarks(segment)
	local marks = CreateFrame("Frame", nil, segment)
	marks:SetAllPoints(segment.track)
	marks:SetFrameLevel(segment:GetFrameLevel() + 3)
	marks.list = {} -- not in the frame itself: under a number the simulator finds the textures of a frame there
	for i = 1, PARTS - 1 do
		local dark, light = marks:CreateTexture(nil, "ARTWORK"), marks:CreateTexture(nil, "ARTWORK")
		dark:SetColorTexture(0, 0, 0, 0.85)
		light:SetColorTexture(1, 1, 1, 0.16)
		light:SetPoint("TOPLEFT", dark, "TOPRIGHT", 0, 0)
		light:SetPoint("BOTTOMLEFT", dark, "BOTTOMRIGHT", 0, 0)
		marks.list[i] = {dark = dark, light = light}
	end
	return marks
end

-- Runs with every change of the experience, so it does nothing while the size is the same.
local function ArrangeMarks(segment)
	local marks, width, unit = segment.marks, segment:GetWidth(), Pixel:Unit(segment)
	if marks.width == width and marks.unit == unit then return end
	marks.width, marks.unit = width, unit
	for i, mark in ipairs(marks.list) do
		local x = Pixel:Snap(segment, width * i / PARTS)
		mark.dark:ClearAllPoints()
		mark.dark:SetPoint("TOPLEFT", marks, "TOPLEFT", x, 0)
		mark.dark:SetPoint("BOTTOMLEFT", marks, "BOTTOMLEFT", x, 0)
		mark.dark:SetWidth(unit)
		mark.light:SetWidth(unit)
	end
end

-- One bar. The frame itself is where the mouse finds it.
local function CreateSegment(strip)
	local segment = CreateFrame("Frame", nil, strip)
	segment.info = {}
	segment.track = segment:CreateTexture(nil, "BACKGROUND")
	segment.track:SetColorTexture(0, 0, 0, 0.62)
	segment.rested = CreateFill(segment, 1) -- behind the fill, so only what reaches beyond it is seen
	segment.fill = CreateFill(segment, 2)
	segment.marks = CreateMarks(segment)
	local over = CreateFrame("Frame", nil, segment)
	over:SetAllPoints(segment)
	over:SetFrameLevel(segment:GetFrameLevel() + 4)
	segment.text = over:CreateFontString(nil, "OVERLAY")
	segment.text:SetWordWrap(false)
	segment.text:SetJustifyH("CENTER")
	segment.text:SetTextColor(1, 1, 1)
	segment:SetScript("OnEnter", Enter)
	segment:SetScript("OnLeave", Leave)
	segment:SetScript("OnSizeChanged", ArrangeMarks) -- the dock may get another width after a fight
	return segment
end

local function CreateStrip()
	local strip = CreateFrame("Frame", "LUImDockProgress", Dock.frame)
	strip:SetFrameLevel(Dock.frame:GetFrameLevel() + 5) -- above the glow of the switches, which reaches down
	Dock.CreateSurface(strip)
	strip.backdrop:SetFrameLevel(Dock.frame:GetFrameLevel()) -- its shadow reaches up and must not darken the switches
	strip.light:Hide()
	strip.segments = {CreateSegment(strip), CreateSegment(strip)}
	strip:SetScript("OnEnter", function(self) Hover(self, self) end)
	strip:SetScript("OnLeave", function(self) Unhover(self, self) end)
	strip:SetScript("OnEvent", function(_, event, name)
		-- Watching honor is a setting of the game.
		if event == "CVAR_UPDATE" and name ~= "showHonorAsExperience" then return end
		LUIm.Call(Dock.RefreshProgress, Dock)
	end)
	return strip
end

-- The height of the bars themselves. An open line is at least as high as what the mouse finds of a closed one: otherwise it would close
-- under the mouse.
local function GetBarHeight(strip)
	local height = Dock.db.profile.progressHeight
	if Dock:IsArrow() then height = min(height, ARROW_HEIGHT) end
	if not strip.inside then return height end
	return strip.open and max(height, LINE_HEIGHT + REACH) or LINE_HEIGHT
end

-- What the mouse finds below a closed line.
local function GetReach() return Dock:IsArrow() and ARROW_REACH or REACH end

-- How far an open line has to reach over the dock, because there is no room below it: the dock only keeps room for the closed one.
local function GetRise(height)
	local _, y = Dock:GetPlace()
	local frame = Dock.frame
	local room = (UIParent:GetHeight() + y) / frame:GetScale() - frame:GetHeight()
	return max(0, height - room)
end

--- Put the strip where the style and the mouse say. The bars on it follow with Dock:RefreshProgress.
function Dock:ArrangeProgress()
	local strip = self.progress
	local arrow = self:IsArrow()
	local inside = arrow or self.db.profile.progressStyle == "inside"
	strip.inside, strip.open = inside, inside and strip.over ~= nil
	local height = GetBarHeight(strip) + (inside and BASE_HEIGHT - LINE_HEIGHT or 0)
	strip:ClearAllPoints()
	if arrow then
		strip:SetPoint("TOPLEFT", self.arrow, "TOPLEFT", 0, 0)
		strip:SetPoint("TOPRIGHT", self.arrow, "TOPRIGHT", 0, 0)
	else
		local offset = not inside and -STRIP_GAP or strip.open and GetRise(height) or 0
		strip:SetPoint("TOPLEFT", self.frame, "BOTTOMLEFT", 0, offset)
		strip:SetPoint("TOPRIGHT", self.frame, "BOTTOMRIGHT", 0, offset)
	end
	strip:SetHeight(height)
	strip.backdrop:SetFillColor(0.051, 0.067, 0.086, inside and 1 or 0)
	self.ArrangeSurface(strip)
	strip.outline[1]:SetShown(not inside) -- attached to the dock, it would cover the state lines of the switches
end

local function PlaceTop(region, to, height)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", to, "TOPLEFT", 0, 0)
	region:SetPoint("TOPRIGHT", to, "TOPRIGHT", 0, 0)
	region:SetHeight(height)
end

-- `side`: -1 the left half, 1 the right one, 0 the whole width.
local function ArrangeSegment(strip, segment, side)
	local inside, settings = strip.inside, Dock.db.profile
	local height, thin = GetBarHeight(strip), inside and not strip.open
	local arrow = Dock:IsArrow()
	local top = inside and not arrow and LINE_HEIGHT - BASE_HEIGHT or 0 -- on the arrow the dark base is seen below the line
	segment:ClearAllPoints()
	segment:SetPoint("TOPLEFT", strip, side > 0 and "TOP" or "TOPLEFT", side > 0 and SPLIT or 0, top)
	segment:SetPoint("TOPRIGHT", strip, side < 0 and "TOP" or "TOPRIGHT", side < 0 and -SPLIT or 0, top)
	segment:SetHeight(thin and LINE_HEIGHT + GetReach() or height)
	PlaceTop(segment.track, segment, height)
	PlaceTop(segment.rested, segment, height)
	PlaceTop(segment.fill, segment, height)
	ArrangeMarks(segment)
	segment.marks:SetShown(not thin)
	-- The left one of two grows from the middle to the left.
	segment.rested:SetReverseFill(side < 0)
	segment.fill:SetReverseFill(side < 0)
	segment.text:ClearAllPoints()
	if side == 0 and arrow then
		segment.text:SetPoint("LEFT", segment, "CENTER", -ARROW_TEXT, 0)
		segment.text:SetPoint("RIGHT", segment, "CENTER", -ARROW_HEAD, 0)
	else
		segment.text:SetPoint("LEFT", segment, "LEFT", 3, 0)
		segment.text:SetPoint("RIGHT", segment, "RIGHT", -3, 0)
	end
	LUIm.SetFont(segment.text, max(LEAST_TEXT, min(settings.progressFontSize, height)), "OUTLINE") -- readable on every color
	segment.text:SetShown(not thin and settings.progressText ~= "none" and height >= LEAST_TEXT)
end

local function PaintSegment(segment)
	local info, settings = segment.info, Dock.db.profile
	local r, g, b = GetColor(info.color, settings)
	segment.fill:SetStatusBarColor(r, g, b)
	segment.fill:SetMinMaxValues(info.low, info.high)
	segment.fill:SetValue(info.value)

	local current, whole, percent = Measure(info)
	local rested = info.rested
	local showRested = percent ~= nil and not issecretvalue(rested) and rested ~= nil
	if showRested then
		segment.rested:SetStatusBarColor(r, g, b, RESTED)
		segment.rested:SetMinMaxValues(info.low, info.high)
		segment.rested:SetValue(min(info.value + rested, info.high))
	end
	segment.rested:SetShown(showRested)

	if percent and not issecretvalue(info.short) then
		if settings.progressText == "numbers" and not info.full then
			segment.text:SetText(format("%s %s / %s", info.short, Number(current), Number(whole)))
		else
			segment.text:SetText(format("%s %d%%", info.short, percent))
		end
	else
		segment.text:SetText(info.short)
	end
	if HasTooltip(segment) then WriteTooltip(segment) end
end

--- Show what there is now. Changes nothing that is protected.
function Dock:RefreshProgress()
	local strip = self.progress
	if not strip or not self.enabled or not strip.on then return end
	local count, settings = 0, self.db.profile
	for _, source in ipairs(SOURCES) do
		local segment = strip.segments[count + 1]
		if not segment then break end
		local info = segment.info
		info.title, info.short, info.standing, info.color = nil, nil, nil, nil
		info.low, info.value, info.high, info.rested, info.full = nil, nil, nil, nil, nil
		if settings[source[2]] and source[1](info) then count = count + 1 end
	end
	for i, segment in ipairs(strip.segments) do
		if i <= count then
			ArrangeSegment(strip, segment, count == 1 and 0 or i == 1 and -1 or 1)
			PaintSegment(segment)
			segment:Show()
		else
			Leave(segment)
			segment:Hide()
		end
	end
	local shown = strip:IsShown()
	strip:SetShown(count > 0)
	if strip:IsShown() ~= shown then
		self:UpdateArrowTime()
		self:PlaceBars()
	end
end

--- The height the bars take below the dock, shown or not: the dock is kept that far above the bottom of the screen.
function Dock:GetProgressDepth()
	local style = self.db.profile.progressStyle
	if self:IsArrow() then return 0 end
	if style == "below" then return STRIP_GAP + self.db.profile.progressHeight end
	if style == "inside" then return BASE_HEIGHT end
	return 0
end

--- The dock has got its shape, which says where the bars are.
function Dock:FollowShape()
	if not self.progress or not self.progress.on then return end
	self:ArrangeProgress()
	self:RefreshProgress()
end

-- An event the client does not know would be an error to register.
local function Register(strip)
	local utils = _G.C_EventUtils
	for _, event in ipairs(EVENTS) do
		if not utils or utils.IsEventValid(event) then strip:RegisterEvent(event) end
	end
end

--- Bring the bars in line with the settings. With the style "off" or without the module nothing is listened to.
function Dock:UpdateProgress()
	self:UpdateGameBars()
	local style = self.db.profile.progressStyle
	local on = self.enabled and (style == "below" or style == "inside")
	local strip = self.progress
	if not on then
		if strip then
			strip.on, strip.over = false, nil
			strip:UnregisterAllEvents()
			strip:Hide()
		end
		if self.enabled then
			self:UpdateArrowTime()
			self:PlaceBars()
		end
		return
	end
	if not strip then
		strip = CreateStrip()
		self.progress = strip
	end
	strip.on = true
	Register(strip)
	self:ArrangeProgress()
	self:RefreshProgress()
	self:UpdateArrowTime()
	self:PlaceBars() -- the one that follows the dock is below the strip
end

-- ####################################################################################################################
-- ##### The Bars of the Game #########################################################################################
-- ####################################################################################################################

local hidden = false

-- The game shows and hides the two containers inside this frame, never the frame itself, so it stays hidden.
local function Apply()
	local manager = _G.StatusTrackingBarManager
	if not manager then return end
	local settings, wanted = Dock.db.profile, false
	for _, source in ipairs(SOURCES) do wanted = wanted or settings[source[2]] end
	if Dock.enabled and wanted and settings.hideGameBars and (settings.progressStyle == "below" or settings.progressStyle == "inside") then
		if manager:IsShown() then
			hidden = true
			manager:Hide()
		end
	elseif hidden then
		hidden = false
		manager:Show()
	end
end

local waiting = false

--- Hide the experience and reputation bars of the game or bring them back, as the settings say. Like the menu of the game, outside
--- of combat and not during the login, see Dock:UpdateGameMenu.
function Dock:UpdateGameBars()
	if waiting then return end
	waiting = true
	C_Timer.After(0, function()
		LUIm:RunOutOfCombat(function()
			waiting = false
			Apply()
		end)
	end)
end

-- ####################################################################################################################
-- ##### Settings #####################################################################################################
-- ####################################################################################################################

--- What the dock and the installer let the player choose.
Dock.PROGRESS_STYLES = {{value = "below", text = L["Below the dock"]}, {value = "inside", text = L["In the dock"]}, {value = "off", text = L["Off"]}}

---@param rows LUImRows
function Dock:CreateProgressSection(rows)
	local function IsOff() return self.db.profile.progressStyle == "off" end
	-- None of the three is wanted.
	local function HasNothing()
		for _, source in ipairs(SOURCES) do
			if self.db.profile[source[2]] then return false end
		end
		return true
	end
	local function HasNoStrip() return IsOff() or HasNothing() end
	local function HasNoText() return HasNoStrip() or self.db.profile.progressText == "none" or self.db.profile.progressStyle == "below" and self.db.profile.progressHeight < LEAST_TEXT end
	return LUIm.CreateSection(L["Progress bars"], {
		rows.Dropdown(L["Place"], "progressStyle", self.PROGRESS_STYLES, {desc = L["Bars for experience, reputation and honor: a strip with text below the dock, or a thin line at its bottom, which grows into a strip under the mouse. With the arrow both are a thin line in the upper edge of the screen, as wide as it, which grows under the mouse."]}),
		rows.Toggle(L["Experience"], "progressExperience", {disabled = IsOff}),
		rows.Dropdown(L["Color of experience"], "experienceColor", {{value = "own", text = L["Its own"]}, {value = "accent", text = L["Accent"]}}, {
			desc = L["A color of its own, which can be changed under Colors, tab \"Other\", or the accent of the whole interface."],
			disabled = function() return IsOff() or not self.db.profile.progressExperience end,
		}),
		rows.Toggle(L["Reputation"], "progressReputation", {desc = L["Of the faction you watch in the reputation window of the game."], disabled = IsOff}),
		rows.Toggle(L["Honor"], "progressHonor", {
			desc = L["On battlegrounds, in open PvP, or while you watch it in the game. There is room for two bars, and honor goes before reputation."], disabled = IsOff,
		}),
		rows.Slider(L["Height"], "progressHeight", 4, 24, {desc = L["Of the strip below the dock, or of the line in the dock while the mouse is on it; that one is never lower than 7. Below 6 there is no room for a text. On the arrow there is only room for 11."], disabled = HasNoStrip}),
		rows.Dropdown(L["Text"], "progressText", {{value = "percent", text = L["Percent"]}, {value = "numbers", text = L["Numbers"]}, {value = "none", text = L["None"]}}, {disabled = HasNoStrip}),
		rows.FontSize("progressFontSize", 6, 16, {desc = L["Never larger than the height of the strip."], disabled = HasNoText}),
		rows.Toggle(L["Hide the game's bars"], "hideGameBars", {
			desc = L["Hides the game's experience and reputation bars while the dock shows its own. Other bars the game shows there are hidden with them."],
			disabled = function() return IsOff() or HasNothing() end,
		}),
	}, {fold = IsOff, note = function() return IsOff() and L["off"] or nil end})
end
