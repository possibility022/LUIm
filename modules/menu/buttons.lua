--- What is in the menu: the buttons of the game's micro menu, the buttons of other addons (modules/dock/buttons.lua) and the settings of LUIm. The bags are only in it while the entry "Free bag slots" of the dock,
--- which opens them too, is on no bar, see modules/dock/info.lua. And hiding the menu of the game.
---
--- The windows belong to the game and are only opened by its own buttons, which the protected buttons of LUIm click with
--- `clickbutton`. Opened by a function call from here they would be tainted, and parts of them blocked. That is why the button of
--- the game's menu is missing: it reacts only while the mouse is really above it, see MainMenuMicroButtonMixin:OnClick.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Menu = LUIm:GetModule("Menu") ---@type LUImMenu
local Dock = LUIm:GetModule("Dock") ---@type LUImDock

local format, pairs, sort, type = string.format, pairs, table.sort, type

-- ####################################################################################################################
-- ##### Buttons ######################################################################################################
-- ####################################################################################################################

-- Buttons of the game and their icons in media/icons. Each client has only some of them.
local ICONS = {
	CharacterMicroButton = "character",
	ProfessionMicroButton = "professions",
	PlayerSpellsMicroButton = "talents", -- Retail, together with the spellbook
	SpellbookMicroButton = "spellbook",
	TalentMicroButton = "talents",
	AchievementMicroButton = "legacy",
	LegacyMicroButton = "legacy",
	QuestLogMicroButton = "quests",
	HousingMicroButton = "housing",
	GuildMicroButton = "guild",
	LFDMicroButton = "finder",
	CollectionsMicroButton = "collections",
	EJMicroButton = "guide",
	StoreMicroButton = "shop",
}

-- Why a button of the game cannot be used, as its own tooltip says it.
local function GetReason(native)
	if native.minLevel then return format(_G.FEATURE_BECOMES_AVAILABLE_AT_LEVEL, native.minLevel) end
	local reason = native.disabledTooltip
	if type(reason) == "function" then reason = reason() end
	return reason
end

-- The text of the game has the name and the key.
local function ShowGameTooltip(entry)
	GameTooltip:SetText(entry.native.tooltipText or "", 1, 1, 1)
	local reason = not entry.native:IsEnabled() and GetReason(entry.native)
	if reason then GameTooltip:AddLine(reason, 1, 0.13, 0.13, true) end
end

---@class LUImMenuEntry
---@field id string
---@field icon string
---@field tooltip function @ (self) writes into the GameTooltip
---@field native Button? @ the button of the game that is clicked
---@field onClick function? @ for what is not a window of the game
---@field panel LUImDockPanelEntry? @ for what opens a panel
local entries = {}
for name, icon in pairs(ICONS) do
	entries[name] = {id = name, icon = icon, tooltip = ShowGameTooltip}
end

local bags = {id = "bags", icon = "bags", tooltip = function()
	GameTooltip:SetText(_G.MicroButtonTooltipText(L["Bags"], "TOGGLEBACKPACK"), 1, 1, 1)
end}

local settings = {id = "settings", icon = "settings",
	tooltip = function()
		GameTooltip:SetText(L["LUIm settings"], 1, 1, 1)
		GameTooltip:AddLine(L["The menu of the game opens with Escape."], nil, nil, nil, true)
	end,
	onClick = function() LUIm.Options:Toggle() end,
}

-- The panel does the rest.
local addons = {id = "addons", icon = "addons", panel = Dock.addonButtons}

-- Whether "Free bag slots" is on a bar that is there: it shows more and does the same.
local function HasBagEntry() return Dock.enabled and not Dock:IsEntryOff("bags") and Dock:IsEntryAvailable(Dock.entriesById.bags) end

local function ByIndex(a, b) return a.native.layoutIndex < b.native.layoutIndex end

--- What the menu has now, wherever it is. The game numbers the buttons it put into its own menu and leaves out what its rules forbid, so both the
--- choice and the order are taken from there. It is only read.
---@return LUImMenuEntry[]
function Menu:GetButtons()
	local menu = {}
	for name, entry in pairs(entries) do
		local native = _G[name]
		if native and native.layoutIndex and native:IsShown() then
			entry.native = native
			menu[#menu + 1] = entry
		end
	end
	sort(menu, ByIndex)
	bags.native = Dock.GetBagButton()
	if bags.native and not HasBagEntry() then menu[#menu + 1] = bags end
	if _G.Minimap and Dock.db.profile.buttonsCollect then menu[#menu + 1] = addons end
	menu[#menu + 1] = settings
	return menu
end

-- ####################################################################################################################
-- ##### The Menu of the Game #########################################################################################
-- ####################################################################################################################

local hidden = false

-- Hidden buttons can still be clicked, and inside a vehicle the game moves its menu to the bar of the vehicle, where it is seen as
-- always. The eye of the group finder does not belong to this frame. The game's action bar may be tied to it, so it is protected.
local function Apply()
	local container = _G.MicroMenuContainer
	if not container then return end
	if Menu:IsShownSomewhere() and Menu.db.profile.hideGameMenu then
		if container:IsShown() then
			hidden = true
			container:Hide()
		end
	elseif hidden then
		hidden = false
		container:Show()
	end
	Dock:UpdateNotices()
end

local waiting = false

--- Hide the menu of the game or bring it back, as the settings say.
function Menu:UpdateGameMenu()
	if waiting then return end
	waiting = true
	-- Not during a login: hiding makes the game arrange its menu. The first time it has to do that by itself, untainted.
	C_Timer.After(0, function()
		LUIm:RunOutOfCombat(function()
			waiting = false
			Apply()
		end)
	end)
end
