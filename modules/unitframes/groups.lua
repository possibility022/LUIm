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

local CreateFrame, GetNumGroupMembers, ipairs, pairs, RegisterUnitWatch = CreateFrame, GetNumGroupMembers, ipairs, pairs, RegisterUnitWatch

local GROUPS = {
	party = {capacity = 5, headers = {{showParty = true}}},
	raid = {visibility = "[group:raid] show; hide", capacity = 5, headers = {}},
	maintank = {visibility = "[group:raid] show; hide", capacity = 4, headers = {{showRaid = true, groupFilter = "MAINTANK"}}},
}
for i = 1, 8 do GROUPS.raid.headers[i] = {showRaid = true, groupFilter = tostring(i)} end

-- When the party is shown. The game counts a party that became a raid as both.
local PARTY_VISIBILITY = {
	never = "[group:raid] hide; [group:party] show; hide", small = "[@raid6,exists] hide; [group] show; hide", always = "[group] show; hide",
}

--- The headers of each group that was made, by key.
UnitFrames.headers = {}
--- Set with SetGroupsHidden.
UnitFrames.groupsHidden = false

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
	local visibility = GROUPS[key].visibility or PARTY_VISIBILITY[self.db.profile.units.party.inRaid]
	for _, header in ipairs(self.headers[key]) do
		header:SetVisibility("custom " .. (shown and not (self.groupsHidden and key ~= "maintank") and visibility or "hide"))
	end
end

--- Hide the party and raid frames until the next call, without touching the settings: a switch for elsewhere, for the session.
--- The frames are protected, so in combat they follow when it ends.
---@param hidden boolean
function UnitFrames:SetGroupsHidden(hidden)
	self.groupsHidden = hidden
	if not self.enabled then return end
	self:Update("party")
	self:Update("raid")
end

local GROUPS_IN_RAID = 8
local NARROWEST = 20 -- a frame

--- The width with which more groups of a raid share the space of one row, and how many: all of them, or as many as leave enough of the frames. Nil when no
--- more than usual fit.
---@param settings table @ of the raid
---@return number? width, number? groupsPerRow
function UnitFrames.GetNarrowLayout(settings)
	local spacing = settings.groupSpacing
	local space = settings.groupsPerRow * (settings.width + spacing)
	for count = GROUPS_IN_RAID, settings.groupsPerRow + 1, -1 do
		local width = space / count - spacing
		if width >= NARROWEST then return width, count end
	end
end

--- The width of a raid frame and the number of groups in a row. With `compact`, all groups of a raid that needs more than one row
--- share the space of that row.
---@return number width, number groupsPerRow
function UnitFrames:GetRaidLayout()
	local settings = self.db.profile.units.raid
	local perRow = settings.groupsPerRow
	local full = self.previewing or GetNumGroupMembers() > perRow * 5
	if settings.compact and full then
		local width, count = self.GetNarrowLayout(settings)
		if width then return width, count end
	end
	return settings.width, perRow
end

local raidLayout -- the width the frames have now

--- Frames cannot get another size in combat. Until then further groups stand in a second row.
function UnitFrames:OnRosterChanged()
	self:StopPreview()
	if self.frames.raid and self:GetRaidLayout() ~= raidLayout then self:Update("raid") end
end

-- The number of a group belongs to its first frame, so it is there while somebody is in the group.
local function UpdateLabel(header, index, settings)
	local label = header.label
	if not label then
		local button = header:GetAttribute("child1")
		label = button.overlay:CreateFontString(nil, "OVERLAY")
		label:SetWordWrap(false)
		label:SetShadowColor(0, 0, 0, 1)
		label:SetShadowOffset(1, -1)
		header.label = label
	end
	label:SetPoint("BOTTOM", header:GetAttribute("child1"), "TOP", 0, settings.spacing)
	UnitFrames.SetFont(label, UnitFrames:GetStyle("raid"), settings.size)
	label:SetTextColor(settings.custom.r, settings.custom.g, settings.custom.b)
	-- The whole word where there is room for it.
	label:SetText(_G.GROUP .. " " .. index)
	if label:GetStringWidth() > UnitFrames:GetWidth("raid") then label:SetText(index) end
	label:SetShown(settings.enabled)
end

-- Further rows go towards the middle of the screen.
local function PlaceRaid(headers, settings)
	local holder = UnitFrames.raidHolder or CreateFrame("Frame", nil, UIParent)
	UnitFrames.raidHolder = holder
	local width, perRow = UnitFrames:GetRaidLayout()
	raidLayout = width
	local height = 5 * (UnitFrames.GetHeight(settings) + settings.spacing) - settings.spacing
	local step = width + settings.groupSpacing
	holder:SetSize(perRow * step - settings.groupSpacing, height)
	UnitFrames.Place(holder, settings, UnitFrames:GetAnchor("raid"))
	local direction = settings.point:find("BOTTOM") and 1 or -1
	local gap = settings.groupSpacing * 2 + (settings.labels.enabled and settings.labels.size + settings.labels.spacing or 0)
	for i, header in ipairs(headers) do
		local column, row = (i - 1) % perRow, math.floor((i - 1) / perRow)
		header:ClearAllPoints()
		header:SetPoint("TOPLEFT", holder, "TOPLEFT", column * step, direction * row * (height + gap))
		UpdateLabel(header, i, settings.labels)
	end
end

-- The header sorts by itself, also in a fight. It needs the order of the roles before it is told to go by them.
local function Order(header, order)
	header:SetAttribute("groupingOrder", "TANK,HEALER,DAMAGER,NONE")
	header:SetAttribute("sortMethod", order == "name" and "NAME" or nil)
	header:SetAttribute("groupBy", order == "role" and "ASSIGNEDROLE" or nil)
end

function UnitFrames:PlaceGroup(key)
	local headers, settings = self.headers[key], self.db.profile.units[key]
	local from, _, x, y = unpack(self.directions[settings.grow or "DOWN"])
	for _, header in ipairs(headers) do
		-- The header does not take back the anchors of another direction.
		for i = 1, header.capacity do header:GetAttribute("child" .. i):ClearAllPoints() end
		header:SetAttribute("showPlayer", settings.showPlayer)
		header:SetAttribute("xOffset", x * settings.spacing)
		header:SetAttribute("yOffset", y * settings.spacing)
		header:SetAttribute("point", from)
		if settings.order then Order(header, settings.order) end
		if key ~= "raid" then header:SetScale(settings.scale) end
	end
	if key == "raid" then PlaceRaid(headers, settings) else self.Place(headers[1], settings, self:GetAnchor(key), settings.scale) end
end

--- Call a function with every header that was made and is wanted.
function UnitFrames:ForEachHeader(func)
	for key, headers in pairs(self.headers) do
		if self:IsUnitWanted(key) then
			for _, header in ipairs(headers) do func(header, key) end
		end
	end
end
