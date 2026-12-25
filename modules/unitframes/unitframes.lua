--- Unit frames, built with oUF. This file has the list of the units and turns the frames on and off; the others:
---   defaults.lua   the settings of every unit, in the look of LUI
---   tags.lua       the texts
---   elements.lua   what is on a frame: bars, texts, icons; castbar.lua and auras.lua the rest
---   extras.lua     portrait, totems, second bars, aggro, the mark of the target
---   lines.lua      lines between a frame and the one it belongs to
---   fading.lua     frames that are less visible outside of fights
---   groups.lua     party, raid and main tanks
---   preview.lua    shows all frames to set them up; movers.lua drags them around meanwhile
---   options.lua    the pages in the settings window

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local oUF = LUIm.oUF
local OneOf, Range = LUIm.Sharing.OneOf, LUIm.Sharing.Range

local CreateFrame, InCombatLockdown, ipairs, pairs = CreateFrame, InCombatLockdown, ipairs, pairs

---@class LUImUnitFrames : LUImModule
---@field unitInfo table<string, table> @ entries of UNITS by key
local UnitFrames = LUIm:NewModule("UnitFrames", {
	title = L["Unit Frames"], desc = L["Health, power, casts and auras of you, your target, your group and bosses."],
	defaults = {profile = {}},
	sharing = {
		extras = {"relativePoint"}, -- of a unit, once the player chose the frame it is tied to
		grow = OneOf("UP", "DOWN", "LEFT", "RIGHT"), growX = OneOf("LEFT", "RIGHT"), growY = OneOf("UP", "DOWN"), inRaid = OneOf("never", "small", "always"),
		order = OneOf("group", "role", "name"), sort = OneOf("time", "timelast", "newest", "oldest"), side = OneOf("LEFT", "RIGHT"),
		countSize = Range(6, 100), hold = Range(0, 10),
	},
	options = function(self) return self:CreateStyleSections() end,
	pages = function(self) return self:CreateUnitPages() end,
})

-- ####################################################################################################################
-- ##### Units ########################################################################################################
-- ####################################################################################################################

local function HasArena() return _G.CompactArenaFrame ~= nil end -- Forever has none

--- key: the name in the settings. title. count: there are several, one below the other. unit: format of their unit tokens.
--- usual: how many there mostly are. parent: the frames are tied to those of another unit and need them. group: made by a header, see groups.lua.
--- eventless: the game does not tell about changes, so there are no casts and no auras. available: function, if not everywhere.
UnitFrames.units = {
	{key = "player", title = L["Player"]},
	{key = "target", title = L["Target"]},
	{key = "targettarget", title = L["Target of Target"], eventless = true},
	{key = "targettargettarget", title = L["Third Target"], eventless = true},
	{key = "focus", title = L["Focus"]},
	{key = "focustarget", title = L["Focus Target"], eventless = true},
	{key = "pet", title = L["Pet"]},
	{key = "pettarget", title = L["Pet Target"], eventless = true},
	{key = "party", title = L["Party"], group = true},
	{key = "partypet", title = L["Party Pets"], parent = "party", suffix = "pet"},
	{key = "partytarget", title = L["Party Targets"], parent = "party", suffix = "target", eventless = true},
	{key = "raid", title = L["Raid"], group = true},
	{key = "maintank", title = L["Main Tanks"], group = true},
	{key = "maintanktarget", title = L["Main Tank Targets"], parent = "maintank", suffix = "target", eventless = true},
	{key = "maintanktargettarget", title = L["Tanks: Third Targets"], parent = "maintank", suffix = "targettarget", eventless = true},
	{key = "boss", title = L["Bosses"], count = 5, unit = "boss%d"},
	{key = "bosstarget", title = L["Boss Targets"], parent = "boss", count = 5, unit = "boss%dtarget", eventless = true},
	{key = "arena", title = L["Arena Enemies"], count = 5, usual = 3, unit = "arena%d", available = HasArena},
	{key = "arenapet", title = L["Arena Pets"], parent = "arena", count = 5, unit = "arenapet%d", available = HasArena},
	{key = "arenatarget", title = L["Arena Targets"], parent = "arena", count = 5, unit = "arena%dtarget", eventless = true, available = HasArena},
}

UnitFrames.unitInfo = {}
for _, info in ipairs(UnitFrames.units) do UnitFrames.unitInfo[info.key] = info end

--- All frames of a unit that were made so far, by key.
UnitFrames.frames = {}

function UnitFrames:IsAvailable(key)
	local available = self.unitInfo[key].available
	return not available or available()
end

--- Whether the frames of a unit should be there.
function UnitFrames:IsUnitWanted(key)
	local parent = self.unitInfo[key].parent
	return self.enabled and self.db.profile.units[key].enabled and self:IsAvailable(key) and (not parent or self:IsUnitWanted(parent))
end

-- ####################################################################################################################
-- ##### Colors #######################################################################################################
-- ####################################################################################################################

local function Recolor(target, key)
	if target then target:SetRGB(LUIm:GetColor(key)) end
end

-- oUF shares one table of colors among all frames. The colors in it stay and get new values, because the table has some of
-- them under two keys.
local function UpdateColors()
	for _, group in ipairs(LUIm.ColorGroups) do
		for _, color in ipairs(group.colors) do
			local key = color[1]
			if group.id == "classes" then
				Recolor(oUF.colors.class[key], key)
			elseif group.id == "resources" then
				Recolor(oUF.colors.power[key], key)
			end
		end
	end
	for i = 1, 8 do Recolor(oUF.colors.reaction[i], "Standing" .. i) end
end

-- ####################################################################################################################
-- ##### Frames #######################################################################################################
-- ####################################################################################################################

-- Called by oUF for every new frame, before and after it has turned on the elements.
local function Style(frame, unit)
	frame.key, frame.ownUnit = unit:gsub("%d", ""), unit
	frame.settings = UnitFrames.db.profile.units[frame.key]
	-- oUF looks after the targets of a group by itself, but not after their targets.
	if UnitFrames.unitInfo[frame.key].suffix == "targettarget" then oUF:HandleEventlessUnit(frame) end
	UnitFrames:CreateElements(frame)
	local list = UnitFrames.frames[frame.key] or {}
	UnitFrames.frames[frame.key] = list
	list[#list + 1] = frame
end

oUF:RegisterStyle("LUIm", Style)
-- oUF gives a frame its unit only after this. An error that got through would leave a frame that is visible but cannot be clicked.
oUF:RegisterInitCallback(function(frame) LUIm.Call(UnitFrames.ApplySettings, UnitFrames, frame) end)

local function SpawnUnit(info)
	oUF:SetActiveStyle("LUIm")
	if info.group then
		UnitFrames:SpawnGroup(info.key)
	elseif info.count then
		for i = 1, info.count do oUF:Spawn(info.unit:format(i), "LUIm_" .. info.key .. i) end
	elseif not info.suffix then
		oUF:Spawn(info.key, "LUIm_" .. info.key)
	end
end

-- How frames follow each other: the corner of the next one, the corner of the last one, and the direction.
UnitFrames.directions = {
	DOWN = {"TOP", "BOTTOM", 0, -1}, UP = {"BOTTOM", "TOP", 0, 1}, RIGHT = {"LEFT", "RIGHT", 1, 0}, LEFT = {"RIGHT", "LEFT", -1, 0},
}

-- The first frame of a stack is placed on the screen, the others follow it.
local function PlaceStack(frames, settings)
	local from, to, x, y = unpack(UnitFrames.directions[settings.grow])
	for i = 2, #frames do
		frames[i]:ClearAllPoints()
		frames[i]:SetPoint(from, frames[i - 1], to, x * settings.spacing, y * settings.spacing)
	end
end

--- Put something where the settings say, on the screen or at another frame.
---@param region Region
---@param settings table @ point, relativePoint, x, y
---@param relativeTo Region? @ the screen without it
---@param scale number? @ of the region; x and y are not scaled then
---@param up number? @ added to y
function UnitFrames.Place(region, settings, relativeTo, scale, up)
	scale = scale or 1
	region:ClearAllPoints()
	-- On the screen a corner belongs to the same corner, unless both can be chosen.
	local onScreen = not relativeTo and not settings.screen
	region:SetPoint(settings.point, relativeTo or UIParent, not onScreen and settings.relativePoint or settings.point,
		settings.x / scale, settings.y / scale + (up or 0))
end
local Place = UnitFrames.Place

-- What stands in the place of a frame that is turned off, for the ones that are tied to it. Without it they would go to the edge of the screen.
local standIns = {}
local function GetStandIn(key)
	local standIn, settings = standIns[key] or CreateFrame("Frame", nil, UIParent), UnitFrames.db.profile.units[key]
	standIns[key] = standIn
	standIn:SetScale(settings.scale)
	standIn:SetSize(UnitFrames:GetWidth(key), UnitFrames.GetHeight(settings))
	Place(standIn, settings, UnitFrames:GetAnchor(key), settings.scale)
	return standIn
end

--- The first frame of the unit this one is tied to, or nil for the screen. A circle of frames would be an error.
function UnitFrames:GetAnchor(key)
	local units = self.db.profile.units
	local anchor = units[key].anchor
	local seen, current = {[key] = true}, anchor
	while current and current ~= "" do
		if seen[current] or not units[current] then return end
		seen[current] = true
		current = units[current].anchor
	end
	if anchor == "" then return end
	return self:IsUnitWanted(anchor) and self.frames[anchor] and self.frames[anchor][1] or GetStandIn(anchor)
end

--- Put the frames of a unit where its settings say.
function UnitFrames:PlaceUnit(info)
	local frames, settings = self.frames[info.key], self.db.profile.units[info.key]
	if info.parent then
		for i, frame in ipairs(frames) do Place(frame, settings, UnitFrames.frames[info.parent][i]) end
	elseif info.group then
		UnitFrames:PlaceGroup(info.key)
	else
		-- With the middle of the screen as its place, it is the middle of a stack of the usual size that stands there.
		local vertical = settings.grow == "DOWN" and 1 or settings.grow == "UP" and -1 or 0
		local centered = info.usual and not settings.point:find("TOP") and not settings.point:find("BOTTOM")
		local up = centered and vertical * (info.usual - 1) / 2 * (self.GetHeight(settings) + settings.spacing) or 0
		Place(frames[1], settings, self:GetAnchor(info.key), settings.scale, up)
		if info.count then PlaceStack(frames, settings) end
	end
end

-- Frames show themselves while there is a unit for them. The ones of a group are shown by its header.
local function SetUnitShown(info, shown)
	if info.group then
		UnitFrames:SetGroupShown(info.key, shown)
		return
	end
	for _, frame in ipairs(UnitFrames.frames[info.key]) do
		if shown then frame:Enable() else frame:Disable() end
	end
end

-- Bring the frames of a unit in line with its settings, and make them when they are needed for the first time.
local function UpdateUnit(info)
	local key = info.key
	local wanted = UnitFrames:IsUnitWanted(key)
	if wanted and not UnitFrames.frames[key] then SpawnUnit(info) end
	if not UnitFrames.frames[key] then return end
	SetUnitShown(info, wanted)
	if not wanted then return end
	for _, frame in ipairs(UnitFrames.frames[key]) do UnitFrames:ApplySettings(frame) end
end

-- ####################################################################################################################
-- ##### Updates ######################################################################################################
-- ####################################################################################################################

local waiting, all = {}, false
local scheduled = false -- for the next picture, or for the end of the fight

local function UpdateWaiting()
	scheduled = false
	local units, everything = waiting, all
	waiting, all = {}, false
	-- A unit comes after its parent in the list. When that one is turned on or off, it has to follow.
	for _, info in ipairs(UnitFrames.units) do
		if everything or units[info.key] or units[info.parent] then
			units[info.key] = true
			LUIm.Call(UpdateUnit, info)
		end
	end
	-- Afterwards, because a frame can be tied to one that was only just made.
	for _, info in ipairs(UnitFrames.units) do
		if UnitFrames.frames[info.key] and UnitFrames:IsUnitWanted(info.key) then LUIm.Call(UnitFrames.PlaceUnit, UnitFrames, info) end
	end
	UnitFrames:UpdateLines()
	UnitFrames:RefreshPreview()
end

--- Apply the settings of a unit, or of all, before the next picture is drawn: a slider that is dragged changes them many times.
--- The frames are protected, so in combat this waits for its end.
---@param key string?
function UnitFrames:Update(key)
	if key then waiting[key] = true else all = true end
	if scheduled then return end
	scheduled = true
	C_Timer.After(0, function() LUIm:RunOutOfCombat(UpdateWaiting) end)
end

--- Apply all settings at once, for the last moments before protected frames are locked.
function UnitFrames:UpdateNow()
	all = true
	LUIm:RunOutOfCombat(UpdateWaiting)
end

-- Another profile has other tables, and the old ones lose their defaults. Frames of a module that is off can still be asked for something.
local function TakeSettings()
	for key, frames in pairs(UnitFrames.frames) do
		for _, frame in ipairs(frames) do frame.settings = UnitFrames.db.profile.units[key] end
	end
end

function UnitFrames:OnEnable()
	self:UpdateProfile()
	TakeSettings()
	LUIm.RegisterCallback(self, "ColorsChanged", function()
		UpdateColors()
		self:Update()
	end)
	self:RegisterEvent("PLAYER_REGEN_DISABLED", function()
		self:StopPreview() -- the last moment to change protected frames
		self:UpdateFading("fight")
	end)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", function() self:UpdateFading("peace") end)
	self:UpdateFading(InCombatLockdown() and "fight" or "peace") -- nobody has listened while the module was off
	self:RegisterEvent("PLAYER_TARGET_CHANGED", function() self:UpdateFading() end)
	self:RegisterEvent("GROUP_ROSTER_UPDATE", "OnRosterChanged")
	for _, event in ipairs(self.vehicleEvents) do self:RegisterEvent(event, "UpdateVehicleCastbar") end
	UpdateColors()
	self:UpdateNow() -- after a reload in the middle of a fight, protected frames can only be made now
end

function UnitFrames:OnDisable()
	self.groupsHidden = false
	TakeSettings()
	self:StopPreview()
	self:Update()
	LUIm:Print(L["The unit frames of the game come back after /reload."])
end

function UnitFrames:OnProfileChanged()
	self:UpdateProfile()
	TakeSettings()
	self:Update()
end
