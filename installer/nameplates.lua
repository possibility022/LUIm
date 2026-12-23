--- Nameplates for the page "Other Addons": LUIm has none of its own.
---
--- KuiNameplates (Forever) can be set up like the one of the owner. It has no profiles, so there is no copy to work on: its settings are overwritten.
--- The owner allowed this for this addon only, on a click of the player, who is told before. The settings are a table with a value for each key, which the
--- addon reads whenever it draws. Its own command makes it draw everything again.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Installer = LUIm.Installer ---@type LUImInstaller

local pairs, type = pairs, type

local SAVED = "KuiNameplatesForeverDB"
-- Its command to choose the font. It is chosen already, but the addon only draws anew when it is asked for something.
local COMMAND, REFRESH = "KUINAMEPLATESFOREVER", "fontface "

-- Left out are what the addon only remembers (`seenAuras`, `minimapAngle`), the list of auras the player has hidden, and how far plates are seen
-- (`maxDistance`), which is a setting of the game.
local SETTINGS = {
	-- Names
	font = "francois", nameParts = "full", nameSize = 11, nameOffset = 0, infoSize = 8, nameOnly = true, nameOnlyOffset = 0, friendNameSize = 11, healthName = true,
	showTitle = true, titleSize = 10, titleSpacing = 0, titleR = 0.93, titleG = 0.8, titleB = 0.52,
	friendLevel = false, friendLevelSize = 10, friendLevelX = 0, friendLevelY = 0, friendlyNoFade = false, targetName = false,
	-- Bars
	width = 132, height = 11, scale = 1, targetScale = 1, nonTargetAlpha = 0.5, classColors = true,
	casterColors = false, casterR = 0.14, casterG = 0.36, casterB = 0.8,
	tankMode = false, tankOkR = 0.16, tankOkG = 0.36, tankOkB = 0.66, tankBadR = 0.72, tankBadG = 0.32, tankBadB = 0.06,
	powerBar = "off", powerHeight = 3, powerX = 0, powerY = 0,
	-- What is written on them
	healthText = true, healthTextX = 0, healthTextY = 0, healthNumber = false, healthNumberStyle = "number", healthNumberX = 0, healthNumberY = 0, numberCommas = false,
	powerText = false, powerTextStyle = "number", powerTextX = 0, powerTextY = 0,
	showLevel = false, levelX = 0, levelY = 0, showElite = true, eliteSize = 12, eliteX = 0, eliteY = 0,
	-- Around them
	raidSpot = "top", raidSize = 22, comboPoints = true, comboX = 0, comboY = 0, comboBgAlpha = 0.9,
	targetArrows = true, arrowScale = 1, arrowX = 0, arrowY = 0, arrowR = 0.3, arrowG = 0.7, arrowB = 1,
	castBars = true, castStyle = "thin", castHeight = 4, castTextSize = 9, castTextOffset = 0,
	castR = 0.62, castG = 0.62, castB = 0.78, castLockR = 0.62, castLockG = 0.44, castLockB = 0.3,
	auras = true, auraWidth = 24, auraTextSize = 13, auraSpot = "top", auraOffset = 0, auraColors = true, buffs = true, buffSpot = "top", hideOnFriends = true, dotPrediction = false,
	minimapButton = false,
}

-- Two addons of different authors share the name, by their folders.
local UNOFFICIAL = {
	folder = "KuiNameplates",
	text = L["Nameplates in the style of Kui: \"KuiNameplates (Forever)\", an unofficial addon. LUIm has no nameplates. The settings of the addon are under /kui."],
}
local ORIGINAL = {
	folder = "Kui_Nameplates_Core",
	text = L["Kui Nameplates changes the look of nameplates. LUIm has no nameplates of its own and changes no settings of it."],
}

-- The settings of the addon, or nil. A value of another type means that it is not the version this was written for.
local function FindSettings()
	local settings = C_AddOns.IsAddOnLoaded(UNOFFICIAL.folder) and _G[SAVED]
	if type(settings) ~= "table" then return end
	for key, value in pairs(SETTINGS) do
		if settings[key] ~= nil and type(settings[key]) ~= type(value) then return end
	end
	return settings
end

local function IsSetUp(settings)
	for key, value in pairs(SETTINGS) do
		-- What an older version does not have is not missed.
		if settings[key] ~= nil and settings[key] ~= value then return false end
	end
	return true
end

-- What the page says, or nil when there is nothing to say. What is installed counts before the client.
local function Describe()
	if FindSettings() then
		return UNOFFICIAL.text, function()
			local settings = FindSettings()
			if not settings or IsSetUp(settings) then return L["It has the settings of LUIm already."] end
			return L["It has no profiles, so LUIm cannot work on a copy: |cffff9933your settings of KuiNameplates are overwritten and cannot be brought back.|r The list of hidden auras and the distance stay."]
		end
	end
	local found
	for _, kui in ipairs({UNOFFICIAL, ORIGINAL}) do
		if C_AddOns.IsAddOnLoaded(kui.folder) then return kui.text, L["It is there. There is nothing to set up."] end
		if not found and C_AddOns.DoesAddOnExist(kui.folder) then found = kui end
	end
	if found then return found.text, L["It is installed, but not loaded. It may be turned off in the list of addons."] end
	-- Only for Forever: the released versions of the original are not made for the patch of Retail, so it is not suggested there.
	if not LUIm.IsForever then return end
	return UNOFFICIAL.text, L["It is not installed. LUIm works without it. You can get it at CurseForge."]
end

local function SetUp()
	local settings = FindSettings()
	if not settings then return end
	for key, value in pairs(SETTINGS) do
		if settings[key] ~= nil then settings[key] = value end
	end
	LUIm:Print(L["The settings of KuiNameplates are set up. If a nameplate looks wrong, type /reload."])
	local command = _G.SlashCmdList[COMMAND]
	if command then command(REFRESH .. SETTINGS.font) end
end

--- For the list in addons.lua.
Installer.Nameplates = {
	name = "Kui Nameplates", describe = Describe, setUp = SetUp,
	isThere = function()
		local settings = FindSettings()
		return settings ~= nil and not IsSetUp(settings)
	end,
	toggle = L["Overwrite the settings of KuiNameplates"],
}
