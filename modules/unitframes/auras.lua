--- Buffs and debuffs. The game fills and sorts its own aura containers, because addons may not read auras in combat. LUIm only says
--- how many there are, where they are and how a button looks.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames

local CreateFrame, floor, ipairs, max, min = CreateFrame, math.floor, ipairs, math.max, math.min

-- Buttons are always made in this size and the container is scaled: the buttons themselves may not be touched later.
local SIZE = 26

-- By what the game sorts, and whether the other way round. Auras without an end are after the others with "time".
local SORTS = {time = {"ExpirationOnly"}, timelast = {"ExpirationOnly", true}, oldest = {"AuraInstanceIDOnly"}, newest = {"AuraInstanceIDOnly", true}}

local KINDS = {{key = "buffs", filter = "HELPFUL"}, {key = "debuffs", filter = "HARMFUL"}}

-- ####################################################################################################################
-- ##### Buttons ######################################################################################################
-- ####################################################################################################################

local function CreateButton(container, options, button)
	-- Asked for each button: with another profile the settings are another table.
	local look, style = container.owner.settings[container.kind], UnitFrames:GetStyle(container.owner.key)
	button:SetSize(SIZE, SIZE)
	button:SetTooltipAnchorPoint("ANCHOR_BOTTOMRIGHT", 0, 0)

	local icon = LUIm:CreateIcon(button, nil, true)
	if look.kind then
		-- The edge has the color of the kind of an aura: magic, curse and so on.
		button:AddDispelTypeTexture(LUIm:CreateIconEdge(button), {
			style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset, showWhenHarmful = true, showWhenHelpful = true,
			showWithoutDispelType = false, customDispelColorMap = LUIm.oUF.colors.dispel,
		})
	end
	if options.dimmed then
		icon:SetDesaturated(look.dimGray)
		icon:SetVertexColor(look.dimBrightness, look.dimBrightness, look.dimBrightness)
	end
	button:SetIcon(icon)

	local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
	cooldown:SetAllPoints(icon)
	cooldown:SetReverse(look.reverse)
	cooldown:SetDrawSwipe(look.spiral)
	cooldown:SetDrawEdge(false)
	cooldown:SetDrawBling(false)
	cooldown:SetHideCountdownNumbers(true)
	button:SetDurationCooldown(cooldown)

	local above = CreateFrame("Frame", nil, button)
	above:SetAllPoints(button)
	above:SetFrameLevel(cooldown:GetFrameLevel() + 1)
	local count = above:CreateFontString(nil, "OVERLAY")
	UnitFrames.SetFont(count, style, look.countSize, nil, "numberFont")
	count:SetShadowColor(0, 0, 0, 1)
	count:SetShadowOffset(1, -1)
	count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
	button:SetApplicationCount(count, {})

	-- Only decided here, like the look of dimmed icons: what a button shows can hardly be changed later. The options say that this
	-- needs a /reload.
	if look.time then
		local time = above:CreateFontString(nil, "OVERLAY")
		UnitFrames.SetFont(time, style, look.timeSize, nil, "numberFont")
		time:SetShadowColor(0, 0, 0, 1)
		time:SetShadowOffset(1, -1)
		time:SetPoint("TOP", button, "TOP", 0, -1)
		button:SetDurationText(time, {})
	end
end

-- ####################################################################################################################
-- ##### Containers ###################################################################################################
-- ####################################################################################################################

local function CreateContainer(frame, kind)
	local container = frame:CreateAurasElement({initialAnchor = "TOPLEFT"})
	container:SetFrameLevel(frame:GetFrameLevel() + 9)
	container.CreateButton, container.owner, container.kind = CreateButton, frame, kind.key
	container.group = container:AddGroup(kind.filter, {maxFrameCount = 0, layout = {elementWidth = SIZE, elementHeight = SIZE}})
	return container
end

local function Sort(container, group, settings)
	local sort = SORTS[settings.sort] or SORTS.time
	container:SetAuraGroupSortMethod(group, AuraContainerSortMethod[sort[1]], sort[2] and AuraContainerSortDirection.Reverse or AuraContainerSortDirection.Normal)
end

-- Addons cannot find out whose aura it is. The game can sort them, so the ones of others are a group with buttons of its own, which
-- follows after the ones of the player.
local function ApplyOthers(container, filter, settings, layout)
	local wanted = settings.dim and not settings.mine or false
	if wanted and not container.others then
		container.others = container:AddGroup(filter .. "|!PLAYER", {maxFrameCount = 0, layout = {elementWidth = SIZE, elementHeight = SIZE}, dimmed = true})
	end
	if not container.others then return false end
	Sort(container, container.others, settings)
	container:SetAuraGroupFilterString(container.others, filter .. "|!PLAYER")
	container:SetAuraGroupEnabled(container.others, wanted)
	container:SetAuraGroupLayout(container.others, layout)
	container:SetAuraGroupMaxFrameCount(container.others, settings.count)
	return wanted
end

-- How many are in a line. In a large raid the frames can be narrower than their settings say, and a line that reached beyond one would lie on the next.
local function GetLineLength(frame, settings)
	local count = min(settings.perRow, settings.count)
	if frame.key == "raid" and UnitFrames:GetWidth("raid") < frame.settings.width then
		count = min(count, floor((UnitFrames:GetWidth("raid") + settings.spacing) / (settings.size + settings.spacing)))
	end
	return max(1, count)
end

local function ApplyContainer(frame, container, filter, settings)
	container:SetAuraGroupEnabled(container.group, settings.enabled)
	container:SetShown(settings.enabled)
	if not settings.enabled then return end
	local scale = settings.size / SIZE
	local spacing = settings.spacing / scale
	local perRow = GetLineLength(frame, settings)
	container:SetScale(scale)
	container:ClearAllPoints()
	container:SetPoint(settings.point, frame, settings.relativePoint, settings.x / scale, settings.y / scale)
	local vertical, horizontal = settings.growY == "UP" and "BOTTOM" or "TOP", settings.growX == "LEFT" and "RIGHT" or "LEFT"
	container:SetFlowLayoutAnchorPoint(vertical .. horizontal)
	container:SetFlowLayoutGrowthDirection(settings.growX == "LEFT" and -1 or 1, settings.growY == "UP" and 1 or -1)
	-- Half a unit more, so that rounding does not break the line one button too early.
	container:SetFlowLayoutMaximumLineSize(perRow * SIZE + (perRow - 1) * spacing + 0.5)
	local layout = {
		elementWidth = SIZE, elementHeight = SIZE, elementSpacing = spacing, lineSpacing = spacing, groupSpacing = spacing, groupLineSpacing = spacing,
	}
	container:SetAuraGroupLayout(container.group, layout)
	container:SetAuraGroupMaxFrameCount(container.group, settings.count)
	Sort(container, container.group, settings)
	if settings.dispel then filter = filter .. "|RAID" end -- for debuffs the game means by it those that the player can dispel
	local apart = ApplyOthers(container, filter, settings, layout)
	container:SetAuraGroupFilterString(container.group, (settings.mine or apart) and filter .. "|PLAYER" or filter)
end

function UnitFrames:ApplyAuras(frame)
	for _, kind in ipairs(KINDS) do
		local settings = frame.settings[kind.key]
		local container = frame[kind.key]
		-- Containers are only made for those who want them: a raid would have dozens.
		if settings and settings.enabled and not container then
			container = CreateContainer(frame, kind)
			frame[kind.key] = container
			frame:EnableElement("Auras")
			container:SetEnabled(true)
		end
		if container then ApplyContainer(frame, container, kind.filter, settings) end
	end
end
