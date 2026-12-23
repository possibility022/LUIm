--- What is in the menu: signs for the target, marks on the ground and commands. Only what the player may do at the moment is there, by the same rules as in
--- the raid manager of the game. raidmenu.lua says why which button is a secure one.
---
--- Nothing here happens without a click of the player.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local RaidMenu = LUIm:GetModule("RaidMenu") ---@type LUImRaidMenu

local CreateFrame, GetTime, InCombatLockdown, ipairs, issecretvalue, max, min, type =
	CreateFrame, GetTime, InCombatLockdown, ipairs, issecretvalue, math.max, math.min, type

local PAD, GAP = 8, 4
local MARK = 22
local COLUMNS = 9 -- eight signs, and none
local COMMAND_COLUMNS, COMMAND_HEIGHT = 3, 20
local WIDTH = COLUMNS * MARK + (COLUMNS - 1) * GAP
local COMMAND_WIDTH = (WIDTH - (COMMAND_COLUMNS - 1) * GAP) / COMMAND_COLUMNS
local FONT = 11

-- Leaving takes two clicks. The second one counts for a short while, but not as part of a double click.
local ASK_AGAIN, TOO_SOON = 5, 0.4

local MEDIA = "Interface\\AddOns\\" .. LUIm.name .. "\\media\\icons\\"
local SIGN = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"

-- The signs in the order of the game, from the skull to the star, with their color. On the ground they have other numbers.
local SIGNS = {
	{sign = 8, ground = 8, 0.95, 0.95, 0.95}, {sign = 7, ground = 4, 0.95, 0.2, 0.15}, {sign = 6, ground = 1, 0.2, 0.5, 1}, {sign = 5, ground = 7, 0.6, 0.72, 0.85},
	{sign = 4, ground = 2, 0.2, 0.85, 0.2}, {sign = 3, ground = 3, 0.7, 0.3, 0.95}, {sign = 2, ground = 6, 1, 0.5, 0.1}, {sign = 1, ground = 5, 1, 0.9, 0.2},
}

-- ####################################################################################################################
-- ##### Rights #######################################################################################################
-- ####################################################################################################################

-- Ask the game. What it has no function for, or keeps secret, is not so.
local function Is(func, ...)
	if type(func) ~= "function" then return false end
	local value = func(...)
	return not issecretvalue(value) and value and true or false
end
RaidMenu.Is = Is

---@class LUImRaidMenuRights
---@field raid boolean
---@field lead boolean @ leader, or an assistant in a raid
---@field leader boolean
---@field mark boolean
---@field roles boolean
---@field convert boolean
---@field leave string? @ "group" or "instance"

--- What the player may do now. Without a group it is what a member of a party may, so that the menu is ready if one is joined in a fight.
---@return LUImRaidMenuRights
local function GetRights()
	if RaidMenu:IsPreview() then return {raid = true, lead = true, leader = true, mark = true, roles = true, convert = true, leave = "group"} end
	local rights = {raid = Is(_G.IsInRaid), leader = Is(_G.UnitIsGroupLeader, "player")}
	rights.lead = rights.leader or rights.raid and Is(_G.UnitIsGroupAssistant, "player")
	rights.mark = not rights.raid or rights.lead
	rights.roles = rights.lead and not Is(_G.HasLFGRestrictions) and not Is(_G.UnitInBattleground, "player")
	local instance = Is(_G.IsInGroup, _G.LE_PARTY_CATEGORY_INSTANCE)
	rights.convert = rights.leader and not instance and Is(_G.C_PartyInfo and _G.C_PartyInfo.AllowedToDoPartyConversion, not rights.raid)
	if not instance then
		rights.leave = "group"
	elseif _G.PartyUtil and Is(_G.PartyUtil.CanLeaveInstance) then
		rights.leave = "instance"
	end
	return rights
end

-- A button of the raid manager of the game, which works also while it is hidden.
local function GetGameButton(key)
	local manager = _G.CompactRaidFrameManager
	return manager and manager.displayFrame and manager.displayFrame[key] or nil
end

-- ####################################################################################################################
-- ##### Commands #####################################################################################################
-- ####################################################################################################################

local function Convert()
	local rights = GetRights()
	if InCombatLockdown() or RaidMenu:IsPreview() or not rights.convert then return end
	if rights.raid then _G.C_PartyInfo.ConvertToParty() else _G.C_PartyInfo.ConvertToRaid() end
end

-- The first click only asks.
local function Leave(cell)
	if cell:GetAttribute("type") then return end -- the button of the game did it
	local now = GetTime()
	if cell.asked and now - cell.asked < TOO_SOON then return end
	if cell.asked and now - cell.asked <= ASK_AGAIN then
		cell.asked = nil
		RaidMenu:PaintMenu()
		if not RaidMenu:IsPreview() and GetRights().leave == "group" and Is(_G.IsInGroup) then _G.C_PartyInfo.LeaveParty(_G.LE_PARTY_CATEGORY_HOME) end
		return
	end
	cell.asked = now
	RaidMenu:PaintMenu()
	C_Timer.After(ASK_AGAIN + 0.1, function()
		if cell.asked ~= now then return end
		cell.asked = nil
		RaidMenu:PaintMenu()
	end)
end

-- id, title (text or function), desc, whether the player may do it, and either `button`, the key of a button of the game's raid manager that is clicked, or
-- `click`. `calm`: not in fights. `isOn`: there is something to be seen as on.
local COMMANDS = {
	{id = "ready", title = L["Ready Check"], desc = L["Asks everybody whether they are ready."], button = "readyCheckButton", may = function(rights) return rights.lead end},
	{id = "roles", title = L["Roles"], desc = L["Asks everybody for their role."], button = "rolePollButton", may = function(rights) return rights.roles end},
	{id = "countdown", title = L["Countdown"], desc = L["Counts down ten seconds for everybody."], button = "countdownButton", may = function(rights) return rights.lead end},
	{id = "convert", calm = true, click = Convert, may = function(rights) return rights.convert end,
		title = function(rights) return rights.raid and L["To Party"] or L["To Raid"] end,
		desc = L["Turns the party into a raid, or a raid with up to five players into a party. Not in fights."]},
	{id = "assistants", title = L["All Assist"], desc = L["Makes everybody in the raid an assistant, or takes it back."], button = "everyoneIsAssistButton",
		may = function(rights) return rights.raid and rights.leader end, isOn = function() return Is(_G.IsEveryoneAssistant) end},
	{id = "leave", click = Leave, may = function(rights) return rights.leave ~= nil end,
		title = function(rights) return rights.leave == "instance" and L["Leave Instance"] or L["Leave"] end,
		desc = L["Leaves the group, after a second click. The group of a dungeon or battleground is left as with the button of the game, which asks if it is not finished."]},
}

-- ####################################################################################################################
-- ##### Cells ########################################################################################################
-- ####################################################################################################################

local function Enter(cell)
	cell.hover:Show()
	RaidMenu.ShowTooltip(cell, cell:tooltip())
end

local function Hide(cell)
	cell.hover:Hide()
	RaidMenu.HideTooltip(cell)
end

local function CreateCell(tooltip)
	local cell = CreateFrame("Button", nil, RaidMenu.menu, "SecureActionButtonTemplate")
	cell:SetFrameLevel(RaidMenu.menu:GetFrameLevel() + 3) -- above the background, which is dragged
	cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	cell:SetAttribute("useOnKeyDown", false) -- otherwise a setting of the game makes it wait for the press, which it never gets
	cell.tooltip = tooltip
	cell.hover = cell:CreateTexture(nil, "OVERLAY")
	cell.hover:SetAllPoints(cell)
	cell.hover:SetColorTexture(1, 1, 1, 0.15)
	cell.hover:Hide()
	cell:SetScript("OnEnter", Enter)
	cell:SetScript("OnLeave", Hide)
	cell:SetScript("OnHide", Hide)
	return cell
end

-- The star in an attribute stands for any key that is held.
local function CreateMark(kind, picture, tooltip)
	local cell = CreateCell(tooltip)
	cell:SetSize(MARK, MARK)
	cell.icon = LUIm:CreateIcon(cell)
	cell.icon:SetTexture(picture)
	cell:SetAttribute("type", kind)
	cell:SetAttribute("*action2", "clear")
	return cell
end

local function CreateTargetMark(entry)
	local cell = CreateMark("raidtarget", SIGN .. entry.sign, function()
		return _G["RAID_TARGET_" .. entry.sign], L["Click to mark your target, or to take this sign away again."], L["Right click: no sign for your target."]
	end)
	cell:SetAttribute("unit", "target")
	cell:SetAttribute("marker", entry.sign)
	cell:SetAttribute("*action1", "toggle")
	return cell
end

local function CreateNoTargetMark()
	local cell = CreateMark("raidtarget", MEDIA .. "none", function()
		return L["No Sign"], L["Click to take the sign of your target away."], L["Right click: take all signs away."]
	end)
	cell:SetAttribute("unit", "target")
	cell:SetAttribute("*action1", "clear")
	cell:SetAttribute("*action2", "clear-all")
	return cell
end

local function CreateGroundMark(entry)
	local cell = CreateMark("worldmarker", SIGN .. entry.sign, function()
		return L["%s on the Ground"]:format(_G["RAID_TARGET_" .. entry.sign]), L["Click, then click the place on the ground. If it is there already, the click takes it away."],
			L["Right click: take it away."]
	end)
	-- The color is what is seen on the ground, and tells this row from the other one.
	LUIm:CreateIconEdge(cell):SetVertexColor(entry[1], entry[2], entry[3])
	local fill = cell:CreateTexture(nil, "BORDER", nil, 2)
	fill:SetPoint("TOPLEFT", cell, "TOPLEFT", 2, -2)
	fill:SetPoint("BOTTOMRIGHT", cell, "BOTTOMRIGHT", -2, 2)
	fill:SetColorTexture(entry[1] * 0.3, entry[2] * 0.3, entry[3] * 0.3)
	cell.icon:SetPoint("TOPLEFT", cell, "TOPLEFT", 4, -4)
	cell.icon:SetPoint("BOTTOMRIGHT", cell, "BOTTOMRIGHT", -4, 4)
	cell:SetAttribute("marker", entry.ground)
	cell:SetAttribute("*action1", "toggle")
	return cell
end

local function CreateNoGroundMark()
	local cell = CreateMark("worldmarker", MEDIA .. "none", function() return L["Clear the Ground"], L["Takes all marks on the ground away."] end)
	cell:SetAttribute("*action1", "clear") -- without a number it is all of them
	return cell
end

local function CreateCommand(command)
	local cell = CreateCell(function(self)
		local fighting = command.calm and RaidMenu.fighting
		return self.label:GetText(), command.desc, fighting and L["In a fight the game does not let an addon do this."] or nil
	end)
	cell.command = command
	cell:RegisterForClicks("LeftButtonUp")
	cell:SetSize(COMMAND_WIDTH, COMMAND_HEIGHT)
	local fill = cell:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints(cell)
	fill:SetColorTexture(1, 1, 1, 0.07)
	cell.label = cell:CreateFontString(nil, "ARTWORK")
	cell.label:SetWordWrap(false)
	cell.label:SetPoint("LEFT", cell, "LEFT", 3, 0)
	cell.label:SetPoint("RIGHT", cell, "RIGHT", -3, 0)
	LUIm.SetFont(cell.label, FONT)
	if command.isOn then
		cell.on = cell:CreateTexture(nil, "ARTWORK")
		cell.on:SetPoint("BOTTOMLEFT", cell, "BOTTOMLEFT", 0, 0)
		cell.on:SetPoint("BOTTOMRIGHT", cell, "BOTTOMRIGHT", 0, 0)
		cell.on:SetHeight(2)
	end
	if command.click then
		cell:SetScript("PostClick", command.click)
	end
	return cell
end

-- ####################################################################################################################
-- ##### Menu #########################################################################################################
-- ####################################################################################################################

---@param parent Frame
---@return Frame
function RaidMenu:CreateMenu(parent)
	local menu = CreateFrame("Frame", nil, parent)
	self.menu = menu
	menu:Hide()
	LUIm:CreateBackdrop(menu)
	menu.neon = LUIm:CreateNeonLine(menu)
	menu.neon:SetPoint("TOPLEFT", menu, "TOPLEFT", 0, 0)
	menu.neon:SetPoint("TOPRIGHT", menu, "TOPRIGHT", 0, 0)
	menu.targets, menu.ground, menu.commands = {}, {}, {}
	for i, entry in ipairs(SIGNS) do menu.targets[i], menu.ground[i] = CreateTargetMark(entry), CreateGroundMark(entry) end
	menu.targets[COLUMNS], menu.ground[COLUMNS] = CreateNoTargetMark(), CreateNoGroundMark()
	for i, command in ipairs(COMMANDS) do menu.commands[i] = CreateCommand(command) end
	return menu
end

--- Whether the client has marks on the ground.
function RaidMenu.HasGroundMarks()
	if type(_G.PlaceRaidMarker) ~= "function" then return false end
	return type(_G.IsRaidMarkerSystemEnabled) ~= "function" or Is(_G.IsRaidMarkerSystemEnabled)
end

local function PlaceCell(cell, column, y, width)
	cell:ClearAllPoints()
	cell:SetPoint("TOPLEFT", RaidMenu.menu, "TOPLEFT", PAD + column * (width + GAP), -y)
	cell:Show()
end

-- Returns where the next row begins.
local function ArrangeMarks(cells, shown, y)
	for i, cell in ipairs(cells) do
		if shown then PlaceCell(cell, i - 1, y, MARK) else cell:Hide() end
	end
	return shown and y + MARK + GAP or y
end

--- Put what the player may do into the menu. Only outside of combat.
---@return boolean filled @ there is something in it
function RaidMenu:ArrangeMenu()
	local menu, settings, rights = self.menu, self.db.profile, GetRights()
	menu.rights = rights
	local targets, ground = settings.targets and rights.mark, settings.ground and rights.mark and self.HasGroundMarks()
	local y = ArrangeMarks(menu.ground, ground, ArrangeMarks(menu.targets, targets, PAD))
	local count = 0
	for _, cell in ipairs(menu.commands) do
		local command = cell.command
		local native = command.button and GetGameButton(command.button)
		if command.id == "leave" and rights.leave == "instance" then
			native = _G.CompactRaidFrameManagerLeaveInstanceGroupButton
			-- The game does this only while the button can be seen, by the same rule. Until then it would ignore the click.
			if native then native:Enable() end
		end
		cell:SetAttribute("type", native and not self:IsPreview() and "click" or nil)
		cell:SetAttribute("clickbutton", native)
		if settings.commands and command.may(rights) and (native or not command.button) then
			local column = count % COMMAND_COLUMNS
			if column == 0 and count > 0 then y = y + COMMAND_HEIGHT + GAP end
			PlaceCell(cell, column, y, COMMAND_WIDTH)
			count = count + 1
		else
			cell:Hide()
		end
	end
	if count > 0 then y = y + COMMAND_HEIGHT + GAP end
	local columns = min(count, COMMAND_COLUMNS)
	local width = (targets or ground) and WIDTH or max(COMMAND_WIDTH, columns * (COMMAND_WIDTH + GAP) - GAP)
	menu:SetSize(width + 2 * PAD, max(y - GAP, PAD + MARK) + PAD)
	self:PaintMenu()
	return targets or ground or count > 0
end

--- Colors and texts. Nothing here is protected.
function RaidMenu:PaintMenu()
	local menu = self.menu
	if not menu.rights then return end
	local r, g, b = LUIm:GetAccent()
	menu.neon:SetColor(r, g, b)
	for _, cell in ipairs(menu.commands) do
		local command, label = cell.command, cell.label
		if cell.asked then
			label:SetText(L["Click Again"])
			label:SetTextColor(LUIm:GetColor("Warning"))
		else
			label:SetText(type(command.title) == "function" and command.title(menu.rights) or command.title)
			local bright = command.calm and self.fighting and 0.4 or 0.9
			label:SetTextColor(bright, bright, bright)
		end
		if cell.on then
			cell.on:SetColorTexture(r, g, b, 1)
			cell.on:SetShown(command.isOn())
		end
	end
end
