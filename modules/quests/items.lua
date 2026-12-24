--- The items of quests: secure buttons in a strip beside the list. The list shows the same picture beside the quest. The strip has a place of its own on the
--- screen and is not tied to the list, or that would be protected in fights as well. Buttons come, go and change their item outside of fights only, so the
--- item of a quest that is taken in a fight gets its button afterwards. What they show follows at any time.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Quests = LUIm:GetModule("Quests") ---@type LUImQuests

local CreateFrame, floor, InCombatLockdown, ipairs, max, min, tonumber, wipe = CreateFrame, math.floor, InCombatLockdown, ipairs, math.max, math.min, tonumber, wipe

local GAP = 6
local MOST = 12

local strip
local buttons, wanted = {}, {}
local waiting = false

-- ####################################################################################################################
-- ##### Look #########################################################################################################
-- ####################################################################################################################

local function ShowTooltip(button)
	GameTooltip:SetOwner(button, "ANCHOR_LEFT")
	GameTooltip:SetItemByID(tonumber(button.item:match("%d+")))
	GameTooltip:AddLine(button.quest, nil, nil, nil, true)
	if InCombatLockdown() and waiting then GameTooltip:AddLine(L["The buttons are put in order again after the fight."], nil, nil, nil, true) end
	GameTooltip:Show()
end

local function CreateItem(index)
	local button = CreateFrame("Button", "LUImQuestItem" .. index, strip, "SecureActionButtonTemplate")
	button:RegisterForClicks("AnyUp")
	button:SetAttribute("useOnKeyDown", false) -- otherwise a setting of the game makes it wait for the press, which it never gets
	button:SetAttribute("type", "item")
	button.icon = LUIm:CreateIcon(button)
	local light = button:CreateTexture(nil, "HIGHLIGHT")
	light:SetAllPoints(button.icon)
	light:SetColorTexture(1, 1, 1, 0.2)
	button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
	button.cooldown:SetAllPoints(button.icon)
	button.cooldown:SetDrawEdge(false)
	local above = CreateFrame("Frame", nil, button)
	above:SetAllPoints(button)
	above:SetFrameLevel(button.cooldown:GetFrameLevel() + 1)
	button.count = above:CreateFontString(nil, "OVERLAY")
	button.count:SetPoint("BOTTOMRIGHT", above, "BOTTOMRIGHT", -2, 2)
	button.count:SetTextColor(1, 1, 1)
	button:SetScript("OnEnter", ShowTooltip)
	button:SetScript("OnLeave", function() if GameTooltip:IsOwned(button) then GameTooltip:Hide() end end)
	return button
end

-- How often it can be used, when that is more than once. A protected number is shown as it is.
local function PaintCount(button, charges)
	if charges == nil or not issecretvalue(charges) and charges <= 1 then charges = "" end
	button.count:SetText(charges)
end

local function PaintCooldown(button, index)
	local ask = _G.GetQuestLogSpecialItemCooldown
	if not ask then return end
	local start, duration, enabled = ask(index)
	-- The game takes secret times only from its own code. Then the last one stays.
	if issecretvalue(start) or issecretvalue(duration) or issecretvalue(enabled) then return end
	if start and duration and start > 0 and duration > 0 and enabled ~= 0 then
		button.cooldown:SetCooldown(start, duration)
	else
		button.cooldown:Clear()
	end
end

--- Bring numbers and cooldowns up to date.
function Quests:PaintItems()
	for _, button in ipairs(buttons) do
		if button:IsShown() and button.id then
			local index = _G.C_QuestLog.GetLogIndexForQuestID(button.id)
			local link, picture, charges
			if index then link, picture, charges = _G.GetQuestLogSpecialItemInfo(index) end
			button.icon:SetDesaturated(link == nil) -- handed in during the fight: there is nothing left to use
			if link then
				button.icon:SetTexture(picture)
				PaintCount(button, charges)
				PaintCooldown(button, index)
			end
		end
	end
end

-- ####################################################################################################################
-- ##### Buttons ######################################################################################################
-- ####################################################################################################################

-- What does not fit into one column on the screen begins another, away from the list.
---@param lines number @ how many fit on the screen above each other
---@param side number @ see Quests:GetStripPlace
local function PlaceButton(button, index, count, size, up, lines, side)
	local column, line, step = floor((index - 1) / lines), (index - 1) % lines, size + GAP
	button:SetSize(size, size)
	button:ClearAllPoints()
	if up then
		button:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", side * column * step, (min(lines, count - column * lines) - 1 - line) * step)
	else
		button:SetPoint("TOPLEFT", strip, "TOPLEFT", side * column * step, -line * step)
	end
end

-- Runs outside of combat only, where the module may be off again by now.
local function Arrange()
	waiting = false
	local shown = Quests.enabled and Quests.shown and Quests.db.profile.items
	if shown then Quests:GetQuestsWithItems(wanted) else wipe(wanted) end
	if not strip then
		if #wanted == 0 then return end
		strip = CreateFrame("Frame", "LUImQuestItems", UIParent)
		strip:SetFrameStrata("LOW")
		strip:SetFrameLevel(20)
	end
	local settings = Quests.db.profile
	local up, x, y, side = Quests:GrowsUp(), Quests:GetStripPlace()
	strip:SetShown(#wanted > 0)
	strip:SetSize(settings.itemSize, settings.itemSize)
	strip:ClearAllPoints()
	local count = 0
	for _, entry in ipairs(wanted) do
		local item = entry.item:match("item:%d+")
		if item and count < MOST then
			count = count + 1
			local button = buttons[count] or CreateItem(count)
			buttons[count] = button
			button.id, button.item, button.quest = entry.id, item, entry.title
			button:SetAttribute("item", item)
			LUIm.SetFont(button.count, 11, "OUTLINE")
			button:Show()
		end
	end
	-- It begins where the list does, unless it would leave the screen from there.
	local screen, step = UIParent:GetHeight(), settings.itemSize + GAP
	local lines = max(1, floor((screen + GAP) / step))
	local height = min(count, lines) * step - GAP
	strip:SetPoint(up and "BOTTOMLEFT" or "TOPLEFT", UIParent, "BOTTOMLEFT", x, up and min(y, screen - height) or max(y, height))
	for i, button in ipairs(buttons) do
		if i <= count then
			PlaceButton(button, i, count, settings.itemSize, up, lines, side)
		else
			button.id = nil
			button:Hide()
		end
	end
	Quests:PaintItems()
end

--- Give every quest with an item its button, after the fight if there is one.
function Quests:UpdateItems()
	if waiting then return self:PaintItems() end
	waiting = InCombatLockdown()
	LUIm:RunOutOfCombat(Arrange)
	if waiting then self:PaintItems() end
end
