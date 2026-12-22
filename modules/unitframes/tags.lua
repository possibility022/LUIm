--- The texts on the unit frames, as tags of oUF. Numbers of units can be secret: they are formatted by the game, never read.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames
local Tags = LUIm.oUF.Tags

local format, issecretvalue = string.format, issecretvalue
local AbbreviateNumbers, UnitClass, UnitEffectiveLevel, UnitIsPlayer = AbbreviateNumbers, UnitClass, UnitEffectiveLevel, UnitIsPlayer
local UnitHealth, UnitHealthMax, UnitHealthPercent, UnitReaction = UnitHealth, UnitHealthMax, UnitHealthPercent, UnitReaction
local UnitIsConnected, UnitIsDead, UnitIsGhost = UnitIsConnected, UnitIsDead, UnitIsGhost
local UnitPower, UnitPowerMax, UnitPowerPercent = UnitPower, UnitPowerMax, UnitPowerPercent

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
Add("pp", POWER, function(unit) return AbbreviateNumbers(UnitPower(unit)) end)
Add("maxpp", POWER, function(unit) return AbbreviateNumbers(UnitPowerMax(unit)) end)
Add("perpp", POWER, function(unit) return format("%.0f%%", UnitPowerPercent(unit, nil, true, PERCENT)) end)

Add("mana", POWER, function(unit) return AbbreviateNumbers(UnitPower(unit, Enum.PowerType.Mana)) end)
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
Add("status", HEALTH .. " UNIT_CONNECTION", function(unit)
	if not UnitIsConnected(unit) then return L["Offline"] end
	if UnitIsGhost(unit) then return L["Ghost"] end
	if UnitIsDead(unit) then return L["Dead"] end
	return format("%.1f%%", UnitHealthPercent(unit, true, PERCENT))
end)

-- ####################################################################################################################
-- ##### Name and Level ###############################################################################################
-- ####################################################################################################################

local function Markup(r, g, b) return format("|cff%02x%02x%02x", r * 255, g * 255, b * 255) end

--- The color of a player's class, or of the reaction of anyone else.
---@return any color @ with GetRGB, or nil
function UnitFrames.GetUnitColor(unit)
	if UnitIsPlayer(unit) then
		local _, class = UnitClass(unit)
		-- A secret class cannot be looked up in our table. The game knows its own color for it.
		if issecretvalue(class) then return C_ClassColor.GetClassColor(class) end
		return LUIm.oUF.colors.class[class]
	end
	local reaction = UnitReaction(unit, "player")
	return reaction and LUIm.oUF.colors.reaction[reaction]
end

Add("unitcolor", "UNIT_NAME_UPDATE UNIT_FACTION", function(unit)
	local color = UnitFrames.GetUnitColor(unit)
	return color and color:GenerateHexColorMarkup() or "|cffffffff"
end)

-- The level in the color of its difficulty.
Add("level", "UNIT_LEVEL PLAYER_LEVEL_UP", function(unit)
	local level, own = UnitEffectiveLevel(unit), UnitEffectiveLevel("player")
	if issecretvalue(level) or issecretvalue(own) then return level end
	local difference = level - own
	local key = (level <= 0 or difference >= 5) and "DiffSkull" or difference >= 3 and "DiffHard" or difference >= -2 and "DiffEqual"
		or difference >= -8 and "DiffEasy" or "DiffLow"
	return Markup(LUIm:GetColor(key)) .. (level > 0 and level or "??") .. "|r"
end)

-- ####################################################################################################################
-- ##### Formats ######################################################################################################
-- ####################################################################################################################

local function Numbers(exact, short, maximum, percent)
	return {
		{value = "current", text = L["Exact"], tag = exact},
		{value = "short", text = L["Short"], tag = short},
		{value = "shortmax", text = L["Short / Maximum"], tag = short .. " / " .. maximum},
		{value = "shortpercent", text = L["Short and Percent"], tag = short .. " | " .. percent},
		{value = "percent", text = L["Percent"], tag = percent},
	}
end

--- What a text can show: items for a dropdown, with the tags behind them.
UnitFrames.textFormats = {
	name = {
		{value = "name", text = L["Name"], tag = "{color}[name]"},
		{value = "levelname", text = L["Level and Name"], tag = "[luim:level] {color}[name]"},
		{value = "namelevel", text = L["Name and Level"], tag = "{color}[name]|r [luim:level]"},
	},
	health = Numbers("{color}[curhp]", "{color}[luim:hp]", "[luim:maxhp]", "[luim:perhp]"),
	percent = {
		{value = "percent", text = L["Percent, Dead or Offline"], tag = "{color}[luim:status]"},
		{value = "missing", text = L["Missing Health"], tag = "{color}[-$>missinghp]"},
	},
	power = Numbers("{color}[curpp]", "{color}[luim:pp]", "[luim:maxpp]", "[luim:perpp]"),
	absorb = {{value = "exact", text = L["Exact"], tag = "[luim:absorb]"}},
	mana = {{value = "short", text = L["Short"], tag = "[luim:mana]"}, {value = "exact", text = L["Exact"], tag = "[curmana]"}},
	altpower = {{value = "current", text = L["Exact"], tag = "[luim:altpower]"}},
	pvp = {{value = "timer", text = L["Time Left"], tag = "[luim:pvptimer]"}},
}
-- "Percent" by itself has no number before it that brings the color.
UnitFrames.textFormats.health[5].tag = "{color}[luim:perhp]"
UnitFrames.textFormats.power[5].tag = "{color}[luim:perpp]"

local COLOR_TAGS = {class = "[luim:unitcolor]", power = "[powercolor]", custom = ""}

--- The tags for the settings of a text; nil for one that is written by its bar.
function UnitFrames:GetTagString(id, settings)
	local formats = self.textFormats[id]
	if not formats then return end
	local tag = formats[1].tag
	for _, item in ipairs(formats) do
		if item.value == settings.format then tag = item.tag end
	end
	return (tag:gsub("{color}", COLOR_TAGS[settings.color] or ""))
end
