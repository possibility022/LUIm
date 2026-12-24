--- The head of the tooltip of a character or creature. Every piece of information has a place of its own that never changes: the level at the
--- left, the name and the race or kind beside it, the health on a bar below, then the target. What is not known stays empty. The lines of the
--- game that say the same are left out as far as the game marks them, all others follow below. Guild and class of a player are only there:
--- the game does not mark the line of the guild, so it cannot be told from the others and would show twice.
---
--- The race of a player is green or red by faction, and players of the other faction have a slightly red background.
---
--- In combat nearly everything about a unit can be secret. Such values go straight to the texts and the bar. Never compare them, calculate
--- with them or look something up with them; `Known` and `Read` tell what may be used.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Tooltip = LUIm:GetModule("Tooltip") ---@type LUImTooltip

local canaccesstable, format, InCombatLockdown, ipairs, issecretvalue, type =
	canaccesstable, string.format, InCombatLockdown, ipairs, issecretvalue, type
local AbbreviateNumbers, UnitClass, UnitClassification, UnitHealth = AbbreviateNumbers, UnitClass, UnitClassification, UnitHealth
local UnitCreatureType, UnitEffectiveLevel, UnitExists, UnitFactionGroup = UnitCreatureType, UnitEffectiveLevel, UnitExists, UnitFactionGroup
local UnitHealthPercent, UnitIsConnected, UnitIsDead, UnitIsGhost = UnitHealthPercent, UnitIsConnected, UnitIsDead, UnitIsGhost
local UnitIsPlayer, UnitName, UnitRace, UnitReaction = UnitIsPlayer, UnitName, UnitRace, UnitReaction

local PERCENT = CurveConstants.ScaleTo100

local INSET = 10 -- the game has this around its text; the head begins at the left where its lines do
local PAD, GAP = 7, 7 -- above the level, and between the parts
local SQUARE = 34 -- of the level
local BAR = 17
local ROW = 14 -- the target
local RANK = 58 -- wide enough for "Rare Elite"
local LARGE, MEDIUM, NUMBERS, SMALL = 17, 13, 12, 11 -- fonts
local BAR_TOP = PAD + SQUARE + GAP
local ROW_TOP = BAR_TOP + BAR + 5
local BOTTOM = ROW_TOP + ROW -- where the head ends
-- A tooltip without a line would not show. So there is an empty one, which lies behind the target.
local EMPTY_LINE = 18
-- The lines of the tooltip have to start this much further down.
local SPACE = BOTTOM + 4 - INSET - EMPTY_LINE

Tooltip.HEAD_HEIGHT, Tooltip.BAR_HEIGHT = BOTTOM + INSET, BAR

local WHITE, GRAY = {1, 1, 1}, {0.68, 0.725, 0.765}

local KINDS = {rare = L["Rare"], rareelite = L["Rare Elite"], elite = L["Elite"], worldboss = L["Boss"], minus = L["Minion"]}
local OTHER_FACTION = {Alliance = "Horde", Horde = "Alliance"}
local TINT = 0.28 -- how much of the red is in the background

-- ####################################################################################################################
-- ##### Secret Values ################################################################################################
-- ####################################################################################################################

-- The value, or nil when it is secret.
local function Known(value)
	if issecretvalue(value) then return end
	return value
end

-- A field of a table that comes from the game, or nil when one of them is secret.
local function Read(object, key)
	if issecretvalue(object) or type(object) ~= "table" or not canaccesstable(object) then return end
	return Known(object[key])
end

-- ####################################################################################################################
-- ##### Who It Is ####################################################################################################
-- ####################################################################################################################

local function IsUnit(unit) return type(unit) == "string" and Known(UnitExists(unit)) and true or false end

-- The unit in the data of the tooltip is meant for this, but may be secret. Then the frame under the mouse knows it, and for everything in
-- the world it is the one under the mouse. When it is not certain who it is, there is no head.
local function FindUnit(tooltip, data)
	local unit = Read(Read(Read(data, "lines"), 1), "unitToken")
	if IsUnit(unit) then return unit end
	local owner = Known(tooltip:GetOwner())
	if owner and not owner:IsForbidden() then
		unit = Known(SecureButton_GetUnit(owner)) -- also for a pet, whose frame has the unit of its owner and a suffix
		if IsUnit(unit) then return unit end
	end
	local guid = Read(data, "guid")
	unit = guid and Known(UnitTokenFromGUID(guid))
	if IsUnit(unit) then return unit end
	-- A GUID that can be read and has no unit is of somebody else than the one under the mouse.
	if not guid and owner == UIParent and IsUnit("mouseover") then return "mouseover" end
end

-- In Forever the second name is a surname, and the game knows how to join them. In Retail it is the realm.
local function GetName(unit)
	local util = _G.NameUtil
	if util and util.FormatUnitNameForDisplay then return util.FormatUnitNameForDisplay(unit) end
	local name, realm = UnitName(unit)
	realm = Known(realm)
	if not realm or realm == "" then return name end
	return format("%s-%s", name, realm)
end

-- The class of a player, the reaction of all others. The numbers may be secret.
local function GetColor(unit)
	local player = UnitIsPlayer(unit)
	if issecretvalue(player) then return 1, 1, 1 end
	if player then
		local _, class = UnitClass(unit)
		-- A secret class cannot be looked up in our table. The game knows its own color for it.
		local color = issecretvalue(class) and C_ClassColor.GetClassColor(class)
		if color then return color:GetRGB() end
		return LUIm:GetColor(class)
	end
	local reaction = Known(UnitReaction(unit, "player"))
	return LUIm:GetColor(reaction and "Standing" .. reaction)
end

-- ####################################################################################################################
-- ##### Drawing ######################################################################################################
-- ####################################################################################################################

local function CreateText(parent, size, color, flags)
	local text = parent:CreateFontString(nil, "OVERLAY")
	LUIm.SetFont(text, size, flags)
	text:SetWordWrap(false) -- what is too long is cut
	text:SetShadowColor(0, 0, 0, 1)
	text:SetShadowOffset(1, -1)
	text:SetTextColor(color[1], color[2], color[3])
	text:SetJustifyH("LEFT")
	return text
end

-- Its places come from the constants and the settings alone, never from the tooltip or the length of a text.
local function CreateHead(tooltip)
	local head = CreateFrame("Frame", nil, tooltip)
	head:SetPoint("TOPLEFT", tooltip, "TOPLEFT", 0, 0)
	head:Hide()

	local square = head:CreateTexture(nil, "ARTWORK")
	square:SetSize(SQUARE, SQUARE)
	square:SetPoint("TOPLEFT", head, "TOPLEFT", INSET, -PAD)
	square:SetColorTexture(1, 1, 1, 0.07)
	head.levelText = CreateText(head, LARGE, WHITE)
	head.levelText:SetPoint("CENTER", square, "CENTER", 0, 0)
	head.levelText:SetWidth(SQUARE)
	head.levelText:SetJustifyH("CENTER")

	local left = INSET + SQUARE + GAP
	head.nameText = CreateText(head, MEDIUM, WHITE)
	head.nameText:SetPoint("TOPLEFT", head, "TOPLEFT", left, -PAD - 2)
	head.kind = CreateText(head, SMALL, GRAY) -- the race of a player, the kind of a creature
	head.kind:SetPoint("BOTTOMLEFT", head, "TOPLEFT", left, -PAD - SQUARE + 2)
	head.rank = CreateText(head, SMALL, GRAY)
	head.rank:SetPoint("BOTTOMRIGHT", head, "TOPRIGHT", -INSET, -PAD - SQUARE + 2)
	head.rank:SetWidth(RANK)
	head.rank:SetJustifyH("RIGHT")

	local bar = LUIm:CreateBar(head, "LUIm Flat")
	bar:SetPoint("TOPLEFT", head, "TOPLEFT", INSET, -BAR_TOP)
	bar:SetMinMaxValues(0, 100)
	head.bar = bar
	head.percent = CreateText(bar, NUMBERS, WHITE, "OUTLINE")
	head.percent:SetPoint("LEFT", bar, "LEFT", 5, 0)
	head.health = CreateText(bar, NUMBERS, WHITE, "OUTLINE")
	head.health:SetPoint("RIGHT", bar, "RIGHT", -5, 0)
	head.health:SetJustifyH("RIGHT")

	head.targetLabel = CreateText(head, SMALL, GRAY)
	head.targetLabel:SetPoint("TOPLEFT", head, "TOPLEFT", INSET, -ROW_TOP)
	head.targetLabel:SetText(L["Target"])
	head.target = CreateText(head, SMALL, WHITE)
	head.target:SetPoint("TOPLEFT", head, "TOPLEFT", left, -ROW_TOP)
	head.texts = {head.levelText, head.nameText, head.kind, head.rank, head.percent, head.health, head.target}
	return head
end

--- What the settings say about the head.
function Tooltip:ArrangeHead()
	local head, settings = self.head, self.db.profile
	if not head then return end
	local width = settings.width
	local space = width - 2 * INSET - SQUARE - GAP
	head:SetSize(width, BOTTOM)
	head.nameText:SetWidth(space)
	head.kind:SetWidth(space - RANK)
	head.target:SetWidth(space)
	head.bar:SetSize(width - 2 * INSET, BAR)
	head.bar:SetBarTexture(settings.texture)
end

-- ####################################################################################################################
-- ##### Content ######################################################################################################
-- ####################################################################################################################

local function WriteName(head, unit)
	head.nameText:SetText(GetName(unit) or "")
	head.nameText:SetTextColor(GetColor(unit))
	head.bar:SetBarColor(GetColor(unit))
end

local function WriteLevel(head, unit)
	local level = UnitEffectiveLevel(unit)
	if issecretvalue(level) then
		head.levelText:SetText(level)
		head.levelText:SetTextColor(1, 1, 1)
	else
		head.levelText:SetText(level > 0 and level or "??")
		head.levelText:SetTextColor(LUIm:GetLevelColor(level))
	end
end

local function WriteKind(head, unit)
	if Known(UnitIsPlayer(unit)) then
		head.kind:SetText(UnitRace(unit) or "")
		head.rank:SetText("")
	else
		head.kind:SetText(UnitCreatureType(unit) or "")
		local rank = Known(UnitClassification(unit))
		head.rank:SetText(rank and KINDS[rank] or "")
	end
end

-- Own faction or the other one, for players only. Whoever has none, or keeps it secret, looks like a creature.
local function WriteFaction(head, unit)
	head.kind:SetTextColor(GRAY[1], GRAY[2], GRAY[3])
	Tooltip:SetBackground(0, 0, 0)
	if not Known(UnitIsPlayer(unit)) then return end
	local own, faction = Known(UnitFactionGroup("player")), Known(UnitFactionGroup(unit))
	local other = own and OTHER_FACTION[own]
	if not other or not faction then return end
	if faction == own then
		head.kind:SetTextColor(LUIm:GetColor("Good"))
	elseif faction == other then
		local r, g, b = LUIm:GetColor("Bad")
		head.kind:SetTextColor(r, g, b)
		if Tooltip.db.profile.markFaction then Tooltip:SetBackground(r * TINT, g * TINT, b * TINT) end
	end
end

local function WriteHealth(head, unit)
	local percent = UnitHealthPercent(unit, true, PERCENT)
	head.bar:SetValue(percent or 0)
	local state = Known(UnitIsConnected(unit)) == false and L["Offline"] or Known(UnitIsGhost(unit)) and L["Ghost"] or Known(UnitIsDead(unit)) and L["Dead"]
	if state then
		head.percent:SetText(state)
		head.health:SetText("")
		return
	end
	local health = UnitHealth(unit)
	head.percent:SetText(percent and format("%.0f%%", percent) or "")
	head.health:SetText(health and AbbreviateNumbers(health) or "")
end

local function WriteTarget(head, unit)
	local target = unit .. "target"
	local exists = IsUnit(target)
	head.targetLabel:SetShown(exists)
	head.target:SetShown(exists)
	if not exists then return end
	head.target:SetText(GetName(target) or "")
	head.target:SetTextColor(GetColor(target))
end

-- One after another, so that an error in one of them leaves the others.
local WRITERS = {WriteName, WriteLevel, WriteKind, WriteFaction, WriteHealth, WriteTarget}

--- Somebody has another target. The event names units in other ways than the tooltip, so it is not asked for whom it is.
function Tooltip:OnTargetChanged(event)
	local unit = self.unit
	-- The one under the mouse may be gone while the tooltip fades out.
	if not unit or not IsUnit(unit) then return end
	if event == "UNIT_TARGET" and not unit:find(".target$") then
		LUIm.Call(WriteTarget, self.head, unit)
	elseif unit ~= "mouseover" then
		_G.GameTooltip:SetUnit(unit) -- "target" and "focus" may be somebody else now, so everything is written again
	end
end

local function OnHealthChanged()
	if Tooltip.unit and IsUnit(Tooltip.unit) then LUIm.Call(WriteHealth, Tooltip.head, Tooltip.unit) end
end

-- ####################################################################################################################
-- ##### In the Tooltip ###############################################################################################
-- ####################################################################################################################

local function MakeSpace() _G.GameTooltip:SetPadding(0, 0, 0, SPACE) end

local function ShowHead(tooltip, unit)
	if not Tooltip.head then
		Tooltip.head = CreateHead(tooltip)
		Tooltip:ArrangeHead()
	end
	local head = Tooltip.head
	Tooltip.unit, Tooltip.isCreature = unit, Known(UnitIsPlayer(unit)) == false
	for i = 1, #WRITERS do LUIm.Call(WRITERS[i], head, unit) end
	head:Show()
	tooltip:SetMinimumWidth(Tooltip.db.profile.width - 2 * INSET)
	MakeSpace()
	tooltip:AddLine(" ")
	-- The bar of the game below the tooltip. It has to stay: it tells when the health changes.
	if tooltip.StatusBar then tooltip.StatusBar:SetAlpha(0) end
end

--- The tooltip is about something else now, or gone.
function Tooltip:HideHead()
	if not self.unit then return end
	self.unit = nil
	self.head:Hide()
	for i = 1, #self.head.texts do self.head.texts[i]:SetText("") end -- so that nothing of this one can appear for another
	self:SetBackground(0, 0, 0)
	local tooltip = _G.GameTooltip
	tooltip:SetMinimumWidth(0)
	tooltip:SetPadding(0, 0, 0, 0)
	if tooltip.StatusBar then tooltip.StatusBar:SetAlpha(1) end
end

-- Close the tooltip. Not one with widgets: the game calculates with their size when it goes, which only its own code may do.
local function Close(tooltip)
	local container = tooltip.widgetContainer
	if container and (issecretvalue(container.widgetSetID) or container.widgetSetID) then return false end
	if tooltip:IsShown() then tooltip:Hide() end
	return true
end

-- Whether it is the tooltip of the game, and about to be written anew: not something that is added to another one.
local function IsOwn(tooltip)
	return Tooltip.enabled and tooltip == _G.GameTooltip and not tooltip:IsForbidden() and not Read(tooltip:GetProcessingTooltipInfo(), "append")
end

-- Whether the tooltip belongs to the frame of a unit, of LUIm, the game or another addon.
local function IsAtFrame(tooltip)
	local owner = Known(tooltip:GetOwner())
	if not owner or owner == UIParent or owner:IsForbidden() then return false end
	return type(Known(SecureButton_GetUnit(owner))) == "string"
end

-- Before the game writes the lines. `true` leaves the whole tooltip out.
local function OnUnit(tooltip, data)
	if not IsOwn(tooltip) then return end
	local settings = Tooltip.db.profile
	if (settings.hideInCombat and InCombatLockdown() or settings.hideFrames and IsAtFrame(tooltip)) and Close(tooltip) then return true end
	local unit = FindUnit(tooltip, data)
	if unit then ShowHead(tooltip, unit) end -- otherwise the lines of the game stay
end

-- The same for a spell. Nothing about it is read.
local function OnSpell(tooltip)
	if not IsOwn(tooltip) then return end
	if Tooltip.db.profile.hideSpells and InCombatLockdown() and Close(tooltip) then return true end
	Tooltip.hasSpell = true
end

-- The lines that say what the head shows. `true` leaves a line out.
local function OnLine(tooltip) return Tooltip.unit ~= nil and tooltip == _G.GameTooltip end
-- The kind of a creature is in the head. For a player this may be the line with the class, which is nowhere else.
local function OnTypeLine(tooltip) return OnLine(tooltip) and Tooltip.isCreature end
local LINES = {UnitName = OnLine, UnitLevel = OnLine, UnitDead = OnLine, UnitType = OnTypeLine}

--- Called once. The game cannot forget such functions, so they ask whether the module is on.
function Tooltip:HookGameTooltip()
	local tooltip = _G.GameTooltip
	local function Forget()
		self.hasSpell = nil
		self:HideHead()
	end
	tooltip:HookScript("OnTooltipCleared", Forget)
	tooltip:HookScript("OnHide", Forget)
	-- When the tooltip appears the game takes the space away.
	tooltip:HookScript("OnShow", function()
		if self.unit then MakeSpace() end
	end)
	if tooltip.StatusBar then tooltip.StatusBar:HookScript("OnValueChanged", OnHealthChanged) end
	TooltipDataProcessor.AddTooltipPreCall(Enum.TooltipDataType.Unit, OnUnit)
	for _, name in ipairs({"Spell", "PetAction", "Macro"}) do
		local kind = Enum.TooltipDataType[name]
		if kind then TooltipDataProcessor.AddTooltipPreCall(kind, OnSpell) end
	end
	for name, func in pairs(LINES) do
		local kind = Enum.TooltipDataLineType[name]
		if kind then TooltipDataProcessor.AddLinePreCall(kind, func) end
	end
end

--- A fight begins: the tooltip that is open goes too.
function Tooltip:HideForFight()
	local settings = self.db.profile
	if self.unit and settings.hideInCombat or self.hasSpell and settings.hideSpells then Close(_G.GameTooltip) end
end
