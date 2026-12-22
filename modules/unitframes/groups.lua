--- Party, raid and main tanks: frames made by the game's group headers, which can hand out units in combat.
---
--- A header usually sets up a new frame with a piece of restricted code. That does not work in Forever, so all frames are made in
--- advance, outside of combat, and set up from here. This is the same in both clients.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames
local oUF = LUIm.oUF

local CreateFrame, ipairs, pairs, RegisterUnitWatch = CreateFrame, ipairs, pairs, RegisterUnitWatch

local GROUPS = {
	party = {visibility = "[group:raid] hide; [group:party] show; hide", capacity = 5, headers = {{showParty = true}}},
	raid = {visibility = "[group:raid] show; hide", capacity = 5, headers = {}},
	maintank = {visibility = "[group:raid] show; hide", capacity = 4, headers = {{showRaid = true, groupFilter = "MAINTANK"}}},
}
for i = 1, 8 do GROUPS.raid.headers[i] = {showRaid = true, groupFilter = tostring(i)} end

--- The headers of each group that was made, by key.
UnitFrames.headers = {}

-- ####################################################################################################################
-- ##### Creation #####################################################################################################
-- ####################################################################################################################

-- A header without parents is visible even while the interface is hidden, during an intro for example.
local stage = CreateFrame("Frame")

--- Show every frame of a header, with or without a unit: an index before the first unit makes places for the missing ones.
function UnitFrames:FillHeader(header, filled)
	header:SetAttribute("startingIndex", filled and 1 - header.capacity or 1)
end

local function PrepareButton(button, unit)
	button:SetAttribute("oUF-guessUnit", unit)
	button:SetAttribute("*type1", "target")
	button:SetAttribute("*type2", "togglemenu")
	button:SetAttribute("toggleForVehicle", true)
	RegisterUnitWatch(button)
end

-- The pet or the target of a member. Its unit follows the one of the member.
local function CreateChild(button, info)
	local child = CreateFrame("Button", button:GetName() .. info.suffix, button, "SecureUnitButtonTemplate")
	child:SetAttribute("unitsuffix", info.suffix)
	child:SetAttribute("useparent-unit", true)
	PrepareButton(child, info.key)
end

local function CreateHeader(key, index, capacity, attributes)
	local header = oUF:SpawnHeader("LUIm_" .. key .. index, nil, attributes)
	header.capacity = capacity
	header:SetAttribute("initialConfigFunction", nil)
	header:SetAttribute("_initialAttributeNames", nil)
	header:SetAttribute("unitsPerColumn", capacity)
	header:SetAttribute("maxColumns", 1)

	header:Hide()
	header:SetParent(stage)
	UnitFrames:FillHeader(header, true)
	header:Show() -- makes the frames
	header:Hide()
	for i = 1, capacity do
		local button = header:GetAttribute("child" .. i)
		PrepareButton(button, key)
		for _, info in ipairs(UnitFrames.units) do
			if info.parent == key then CreateChild(button, info) end
		end
		header:styleFunction(button:GetName())
	end
	UnitFrames:FillHeader(header, false)
	header:SetParent(UIParent)
	return header
end

function UnitFrames:SpawnGroup(key)
	local group, headers = GROUPS[key], {}
	for i, attributes in ipairs(group.headers) do headers[i] = CreateHeader(key, i, group.capacity, attributes) end
	self.headers[key] = headers
	-- oUF hides the party frames of the game, but not the ones of the raid.
	local blizzard = key == "raid" and _G.CompactRaidFrameContainer
	if blizzard then
		blizzard:UnregisterAllEvents()
		blizzard:SetRolesets("alwaysBlocked")
	end
end

-- ####################################################################################################################
-- ##### Settings #####################################################################################################
-- ####################################################################################################################

function UnitFrames:SetGroupShown(key, shown)
	for _, header in ipairs(self.headers[key]) do
		header:SetVisibility("custom " .. (shown and GROUPS[key].visibility or "hide"))
	end
end

-- Groups stand side by side, `groupsPerRow` of them. Further rows go towards the middle of the screen.
local function PlaceRaid(headers, settings)
	local holder = UnitFrames.raidHolder or CreateFrame("Frame", nil, UIParent)
	UnitFrames.raidHolder = holder
	local width, height = settings.width + settings.groupSpacing, 5 * (UnitFrames.GetHeight(settings) + settings.spacing) - settings.spacing
	holder:SetSize(settings.groupsPerRow * width - settings.groupSpacing, height)
	UnitFrames.Place(holder, settings)
	local direction = settings.point:find("BOTTOM") and 1 or -1
	for i, header in ipairs(headers) do
		local column, row = (i - 1) % settings.groupsPerRow, math.floor((i - 1) / settings.groupsPerRow)
		header:ClearAllPoints()
		header:SetPoint("TOPLEFT", holder, "TOPLEFT", column * width, direction * row * (height + settings.groupSpacing * 2))
	end
end

function UnitFrames:PlaceGroup(key)
	local headers, settings = self.headers[key], self.db.profile.units[key]
	local up = settings.grow == "UP"
	for _, header in ipairs(headers) do
		-- The header does not take back the anchors of another direction.
		for i = 1, header.capacity do header:GetAttribute("child" .. i):ClearAllPoints() end
		header:SetAttribute("showPlayer", settings.showPlayer)
		header:SetAttribute("yOffset", up and settings.spacing or -settings.spacing)
		header:SetAttribute("point", up and "BOTTOM" or "TOP")
	end
	if key == "raid" then PlaceRaid(headers, settings) else self.Place(headers[1], settings) end
end

--- Call a function with every header that was made and is wanted.
function UnitFrames:ForEachHeader(func)
	for key, headers in pairs(self.headers) do
		if self:IsUnitWanted(key) then
			for _, header in ipairs(headers) do func(header, key) end
		end
	end
end
