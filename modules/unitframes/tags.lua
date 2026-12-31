--- The texts on the unit frames, as tags of oUF. Numbers of units can be secret: they are formatted by the game, never read.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames
local Tags = LUIm.oUF.Tags

local format, ipairs, issecretvalue, pairs = string.format, ipairs, issecretvalue, pairs
local AbbreviateNumbers, UnitClass, UnitEffectiveLevel, UnitIsPlayer = AbbreviateNumbers, UnitClass, UnitEffectiveLevel, UnitIsPlayer
local UnitHealth, UnitHealthMax, UnitHealthPercent = UnitHealth, UnitHealthMax, UnitHealthPercent
local UnitIsConnected, UnitIsDead, UnitIsGhost = UnitIsConnected, UnitIsDead, UnitIsGhost
local UnitPower, UnitPowerMax, UnitPowerPercent, UnitPowerType = UnitPower, UnitPowerMax, UnitPowerPercent, UnitPowerType

local PERCENT = CurveConstants.ScaleTo100

local function Add(name, events, method)
	Tags.Methods["luim:" .. name] = method
	Tags.Events["luim:" .. name] = events
end

-- ####################################################################################################################
-- ##### Numbers ######################################################################################################
-- ####################################################################################################################

local HEALTH, POWER = "UNIT_HEALTH UNIT_MAXHEALTH", "UNIT_POWER_UPDATE UNIT_MAXPOWER UNIT_DISPLAYPOWER"

Add("hp", HEALTH, function(unit) return AbbreviateNumbers(UnitHealth(unit)) end)
Add("maxhp", HEALTH, function(unit) return AbbreviateNumbers(UnitHealthMax(unit)) end)
Add("perhp", HEALTH, function(unit) return format("%.1f%%", UnitHealthPercent(unit, true, PERCENT)) end)
Add("perhpwhole", HEALTH, function(unit) return format("%.0f%%", UnitHealthPercent(unit, true, PERCENT)) end)
Add("pp", POWER, function(unit) return AbbreviateNumbers(UnitPower(unit)) end)
Add("maxpp", POWER, function(unit) return AbbreviateNumbers(UnitPowerMax(unit)) end)
Add("perpp", POWER, function(unit) return format("%.0f%%", UnitPowerPercent(unit, nil, true, PERCENT)) end)

Add("mana", POWER, function(unit) return AbbreviateNumbers(UnitPower(unit, Enum.PowerType.Mana)) end)
Add("permana", POWER, function(unit) return format("%.0f%%", UnitPowerPercent(unit, Enum.PowerType.Mana, true, PERCENT)) end)
Add("altpower", "UNIT_POWER_UPDATE UNIT_POWER_BAR_SHOW", function(unit) return UnitPower(unit, Enum.PowerType.Alternate) end)
Add("absorb", "UNIT_ABSORB_AMOUNT_CHANGED", function(unit) return C_StringUtil.TruncateWhenZero(UnitGetTotalAbsorbs(unit)) end)

-- Time until PvP is over. There are two numbers that mean that no time is running.
Add("pvptimer", "", function(unit)
	local flagged = UnitIsPVP(unit)
	if issecretvalue(flagged) or not flagged then return end
	local time = GetPVPTimer()
	if issecretvalue(time) or time <= 0 or time > 300000 then return L["PvP"] end
	return format("%s %d:%02d", L["PvP"], time / 60000, time / 1000 % 60)
end)

-- The percentage, or why there is none.
for name, percent in pairs({status = "%.1f%%", statuswhole = "%.0f%%"}) do
	Add(name, HEALTH .. " UNIT_CONNECTION PLAYER_FLAGS_CHANGED", function(unit)
		if not UnitIsConnected(unit) then return L["Offline"] end
		if UnitIsGhost(unit) then return L["Ghost"] end
		if UnitIsDead(unit) then return L["Dead"] end
		local away = UnitIsAFK(unit)
		if not issecretvalue(away) and away then return L["Away"] end
		return format(percent, UnitHealthPercent(unit, true, PERCENT))
	end)
end

-- ####################################################################################################################
-- ##### Name and Level ###############################################################################################
-- ####################################################################################################################

local function Markup(r, g, b) return format("|cff%02x%02x%02x", r * 255, g * 255, b * 255) end

--- The color of the class. Everyone has one: most creatures are warriors.
---@return any color @ with GetRGB, or nil
function UnitFrames.GetUnitColor(unit)
	local _, class = UnitClass(unit)
	-- A secret class cannot be looked up in our table. The game knows its own color for it.
	if issecretvalue(class) then return C_ClassColor.GetClassColor(class) end
	return class and LUIm.oUF.colors.class[class]
end

local function GetMarkup(color) return color and color:GenerateHexColorMarkup() or "|cffffffff" end

Add("unitcolor", "UNIT_NAME_UPDATE", function(unit) return GetMarkup(UnitFrames.GetUnitColor(unit)) end)
-- As in LUI, the name of a creature has the color of its resource.
Add("namecolor", "UNIT_NAME_UPDATE UNIT_DISPLAYPOWER", function(unit)
	if not UnitIsPlayer(unit) then
		local _, resource = UnitPowerType(unit)
		local color = not issecretvalue(resource) and resource and LUIm.oUF.colors.power[resource]
		if color then return GetMarkup(color) end
	end
	return GetMarkup(UnitFrames.GetUnitColor(unit))
end)

-- In Forever the game gives a name and a surname apart, so there is no text to cut, which could not be done with a secret.
Add("firstname", "UNIT_NAME_UPDATE", function(unit, realUnit) return (UnitName(realUnit or unit)) end)

Add("class", "UNIT_NAME_UPDATE", function(unit) return (UnitClass(unit)) end)
Add("race", "UNIT_NAME_UPDATE", function(unit)
	if UnitIsPlayer(unit) then return (UnitRace(unit)) end
	return UnitCreatureType(unit)
end)
Add("missinghp", HEALTH, function(unit) return AbbreviateNumbers(UnitHealthMissing(unit)) end)
Add("missingpp", POWER, function(unit) return AbbreviateNumbers(UnitPowerMissing(unit)) end)

local CLASSIFICATIONS = {
	rare = {L["Rare"], "R"}, rareelite = {L["Rare Elite"], "R+"}, elite = {L["Elite"], "+"}, worldboss = {L["Boss"], "B"}, minus = {L["Minion"], "-"},
}
for i, name in ipairs({"longkind", "shortkind"}) do
	Add(name, "UNIT_CLASSIFICATION_CHANGED", function(unit)
		local classification = UnitClassification(unit)
		local kind = not issecretvalue(classification) and CLASSIFICATIONS[classification]
		return kind and kind[i] or nil
	end)
end

-- The level in the color of its difficulty.
Add("level", "UNIT_LEVEL PLAYER_LEVEL_UP", function(unit)
	local level = UnitEffectiveLevel(unit)
	if issecretvalue(level) then return level end
	return Markup(LUIm:GetLevelColor(level)) .. (level > 0 and level or "??") .. "|r"
end)

-- ####################################################################################################################
-- ##### Formats ######################################################################################################
-- ####################################################################################################################

local function Numbers(exact, exactMaximum, short, shortMaximum, percent)
	return {
		{value = "current", text = L["Exact"], tag = "{color}" .. exact},
		{value = "short", text = L["Short"], tag = "{color}" .. short},
		{value = "currentpercent", text = L["Exact and percent"], tag = "{color}" .. exact .. " | " .. percent},
		{value = "shortpercent", text = L["Short and percent"], tag = "{color}" .. short .. " | " .. percent},
		{value = "currentmax", text = L["Exact / maximum"], tag = "{color}" .. exact .. "/" .. exactMaximum},
		{value = "shortmax", text = L["Short / maximum"], tag = "{color}" .. short .. "/" .. shortMaximum},
		{value = "currentmaxpercent", text = L["Exact / maximum and percent"], tag = "{color}" .. exact .. "/" .. exactMaximum .. " | " .. percent},
		{value = "shortmaxpercent", text = L["Short / maximum and percent"], tag = "{color}" .. short .. "/" .. shortMaximum .. " | " .. percent},
	}
end

local function Missing(exact, short)
	return {{value = "exact", text = L["Exact"], tag = "{color}" .. exact}, {value = "short", text = L["Short"], tag = "{color}" .. short}}
end

--- What a text can show: items for a dropdown, with the tags behind them. {level} brings the level with its color and the kind of
--- the unit, as the settings say.
UnitFrames.textFormats = {
	name = {
		{value = "name", text = L["Name"], tag = "{color}[name]"},
		{value = "level", text = L["Level"], tag = "{color}{level}"},
		{value = "levelname", text = L["Level and name"], tag = "{level} {color}[name]"},
		{value = "namelevel", text = L["Name and level"], tag = "{color}[name]{end} {level}"},
		{value = "namelevelclass", text = L["Name, level, class"], tag = "{color}[name]{end} {level} {color}[luim:class]"},
		{value = "namelevelraceclass", text = L["Name, level, race, class"], tag = "{color}[name]{end} {level} [luim:race] {color}[luim:class]"},
		{value = "levelnameclass", text = L["Level, name, class"], tag = "{level} {color}[name] [luim:class]"},
		{value = "levelnameraceclass", text = L["Level, name, race, class"], tag = "{level} {color}[name]{end} [luim:race] {color}[luim:class]"},
		{value = "levelclassname", text = L["Level, class, name"], tag = "{level} {color}[luim:class] [name]"},
		{value = "levelraceclassname", text = L["Level, race, class, name"], tag = "{level} [luim:race] {color}[luim:class] [name]"},
	},
	health = Numbers("[curhp]", "[maxhp]", "[luim:hp]", "[luim:maxhp]", "[luim:perhp]"),
	percent = {
		{value = "status", text = L["Percent, dead or offline"], tag = "{color}[luim:status]"},
		{value = "percent", text = L["Percent"], tag = "{color}[luim:perhp]"},
		{value = "statuswhole", text = L["Whole percent, dead or offline"], tag = "{color}[luim:statuswhole]"},
		{value = "percentwhole", text = L["Whole percent"], tag = "{color}[luim:perhpwhole]"},
	},
	missing = Missing("[-$>missinghp]", "[-$>luim:missinghp]"),
	power = Numbers("[curpp]", "[maxpp]", "[luim:pp]", "[luim:maxpp]", "[luim:perpp]"),
	powerpercent = {{value = "percent", text = L["Percent"], tag = "{color}[luim:perpp]"}},
	powermissing = Missing("[-$>missingpp]", "[-$>luim:missingpp]"),
	absorb = {{value = "exact", text = L["Exact"], tag = "[luim:absorb]"}},
	mana = {
		{value = "current", text = L["Exact"], tag = "[curmana]"}, {value = "short", text = L["Short"], tag = "[luim:mana]"},
		{value = "currentmax", text = L["Exact / maximum"], tag = "[curmana]/[maxmana]"}, {value = "percent", text = L["Percent"], tag = "[luim:permana]"},
	},
	altpower = {{value = "current", text = L["Exact"], tag = "[luim:altpower]"}},
	pvp = {{value = "timer", text = L["Time left"], tag = "[luim:pvptimer]"}},
	group = {{value = "group", text = L["Group"], tag = "[" .. _G.GROUP .. " $>group]"}},
}

--- Whether a format of the name shows the level too.
function UnitFrames.HasLevel(value)
	for _, item in ipairs(UnitFrames.textFormats.name) do
		if item.value == value then return item.tag:find("{level}", 1, true) ~= nil end
	end
	return false
end

local COLOR_TAGS = {class = "[luim:unitcolor]", power = "[powercolor]", custom = ""}

--- The tags for the settings of a text; nil for one that is written by its bar.
function UnitFrames:GetTagString(id, settings)
	local formats = self.textFormats[id]
	if not formats then return end
	local tag = formats[1].tag
	for _, item in ipairs(formats) do
		if item.value == settings.format then tag = item.tag end
	end
	local color = id == "name" and settings.color == "class" and "[luim:namecolor]" or COLOR_TAGS[settings.color] or ""
	local kind = settings.classification == "long" and "[ $>luim:longkind]" or settings.classification == "short" and "[luim:shortkind]" or ""
	-- In Retail a name has no surname, so a profile shared with it changes nothing there.
	if settings.firstName and LUIm.IsForever then tag = tag:gsub("%[name%]", "[luim:firstname]") end
	return (tag:gsub("{(%a+)}", {
		color = color, ["end"] = color ~= "" and "|r" or "", level = (settings.levelColor and "[luim:level]" or "[level]") .. kind,
	}))
end
