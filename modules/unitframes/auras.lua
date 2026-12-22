--- Buffs and debuffs. The game fills and sorts its own aura containers, because addons may not read auras in combat. LUIm only says
--- how many there are, where they are and how a button looks.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames

local CreateFrame, ipairs, max, min = CreateFrame, ipairs, math.max, math.min

-- Buttons are always made in this size and the container is scaled: the buttons themselves may not be touched later.
local SIZE = 26

local KINDS = {{key = "buffs", filter = "HELPFUL"}, {key = "debuffs", filter = "HARMFUL"}}

-- ####################################################################################################################
-- ##### Buttons ######################################################################################################
-- ####################################################################################################################

local function CreateButton(container, options, button)
	local look, style = container.look, container.style
	button:SetSize(SIZE, SIZE)
	button:SetTooltipAnchorPoint("ANCHOR_BOTTOMRIGHT", 0, 0)

	local edge = button:CreateTexture(nil, "BACKGROUND")
	edge:SetAllPoints(button)
	edge:SetColorTexture(0, 0, 0, 1)
	if look.kind then
		-- The edge has the color of the kind of an aura: magic, curse and so on.
		local kind = button:CreateTexture(nil, "BORDER")
		kind:SetAllPoints(button)
		kind:SetColorTexture(1, 1, 1, 1)
		button:AddDispelTypeTexture(kind, {
			style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset, showWhenHarmful = true, showWhenHelpful = true,
			showWithoutDispelType = false, customDispelColorMap = LUIm.oUF.colors.dispel,
		})
	end
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
	icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 1)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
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
	UnitFrames.SetFont(count, style, 12, nil, "numberFont")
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

local function CreateContainer(frame, filter, settings)
	local container = frame:CreateAurasElement({initialAnchor = "TOPLEFT"})
	container:SetFrameLevel(frame:GetFrameLevel() + 9)
	container.CreateButton, container.look, container.style = CreateButton, settings, UnitFrames:GetStyle(frame.key)
	container.group = container:AddGroup(filter, {maxFrameCount = 0, layout = {elementWidth = SIZE, elementHeight = SIZE}})
	return container
end

-- Addons cannot find out whose aura it is. The game can sort them, so the ones of others are a group with buttons of its own, which
-- follows after the ones of the player.
local function ApplyOthers(container, filter, settings, layout)
	local wanted = settings.dim and not settings.mine or false
	if wanted and not container.others then
		container.others = container:AddGroup(filter .. "|!PLAYER", {maxFrameCount = 0, layout = {elementWidth = SIZE, elementHeight = SIZE}, dimmed = true})
	end
	if not container.others then return false end
	container:SetAuraGroupEnabled(container.others, wanted)
	container:SetAuraGroupLayout(container.others, layout)
	container:SetAuraGroupMaxFrameCount(container.others, settings.count)
	return wanted
end

local function ApplyContainer(frame, container, filter, settings)
	container:SetAuraGroupEnabled(container.group, settings.enabled)
	container:SetShown(settings.enabled)
	if not settings.enabled then return end
	local scale = settings.size / SIZE
	local spacing = settings.spacing / scale
	local perRow = max(1, min(settings.perRow, settings.count))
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
	local apart = ApplyOthers(container, filter, settings, layout)
	container:SetAuraGroupFilterString(container.group, (settings.mine or apart) and filter .. "|PLAYER" or filter)
end

function UnitFrames:ApplyAuras(frame)
	for _, kind in ipairs(KINDS) do
		local settings = frame.settings[kind.key]
		local container = frame[kind.key]
		-- Containers are only made for those who want them: a raid would have dozens.
		if settings and settings.enabled and not container then
			container = CreateContainer(frame, kind.filter, settings)
			frame[kind.key] = container
			frame:EnableElement("Auras")
			container:SetEnabled(true)
		end
		if container then ApplyContainer(frame, container, kind.filter, settings) end
	end
end
