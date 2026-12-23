--- The page of the installer for other addons: Bartender4 and Masque, so that action buttons and buffs look like the icons of LUIm, and Prat,
--- so that it leaves the look of the chat to LUIm.
--- It works on copies of their profiles, see profiles.lua, and only when the player chooses it.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Installer = LUIm.Installer ---@type LUImInstaller

local InCombatLockdown, ipairs, next, pairs = InCombatLockdown, ipairs, next, pairs

-- ####################################################################################################################
-- ##### Bartender4 ###################################################################################################
-- ####################################################################################################################

local SPACE = 5 -- as between the auras of the unit frames

-- The bars whose buttons Masque can skin. The menu and the totems keep the look of the game, and their space.
local SINGLE_BARS = {"PetBar", "StanceBar", "BagBar"}

local function SpaceButtons(get)
	local settings = get("ActionBars")
	settings.actionbars = settings.actionbars or {}
	-- A bar can be missing in the settings, because everything in it has its default.
	for _, id in ipairs(_G.Bartender4:GetModule("ActionBars").LIST_ACTIONBARS) do
		settings.actionbars[id] = settings.actionbars[id] or {}
		settings.actionbars[id].padding = SPACE
	end
	for _, name in ipairs(SINGLE_BARS) do get(name).padding = SPACE end
end

-- ####################################################################################################################
-- ##### Masque #######################################################################################################
-- ####################################################################################################################

-- A group and the ones below it, whose names start with its own. BlizzBuffsFacade has the player's buffs.
local SKINNED = {"Bartender4", "Blizzard Buffs"}
local ROOT = "Masque" -- the group above all others

local function ChooseSkin(get)
	local settings = get()
	settings.Groups = settings.Groups or {}
	local groups = settings.Groups
	-- Masque turns off everything below a group that is off. The groups of others stay off then, each by itself.
	if groups[ROOT] and groups[ROOT].Disabled then
		for _, group in pairs(groups) do group.Disabled = true end
		groups[ROOT].Disabled = false
	end
	for _, parent in ipairs(SKINNED) do
		groups[parent] = groups[parent] or {} -- bars that are turned on later take over what is set here
		for id, group in pairs(groups) do
			if id == parent or id:sub(1, #parent + 1) == parent .. "_" then
				group.SkinID, group.Inherit, group.Disabled = LUIm.MASQUE_SKIN, false, false
				group.Colors = {} -- made for the skin that was there before
			end
		end
	end
end

-- ####################################################################################################################
-- ##### Prat #########################################################################################################
-- ####################################################################################################################

-- What the module "Chat" of LUIm does itself, see modules/chat/prat.lua. Everything else in Prat stays as the player had it.
local STYLING = {"Editbox", "Buttons", "OriginalButtons"}
local OFF = 2 -- as Prat writes it in its list of modules

local function LeaveLookToLUIm(get)
	local settings = get()
	settings.modules = settings.modules or {}
	for _, name in ipairs(STYLING) do
		get("Prat_" .. name).on = false
		settings.modules[name] = OFF
	end
end

-- ####################################################################################################################
-- ##### Setting Up ###################################################################################################
-- ####################################################################################################################

-- saved: the saved variable. change: see Installer.UseProfileCopy. refresh: shows changes in a profile that is in use already.
local ADDONS = {
	{
		name = "Bartender4", saved = "Bartender4DB",
		text = L["Action bars. The buttons get a space of 5, like the other icons of LUIm. That makes the bars wider or higher, twelve buttons by up to 55. The bars stay where they are, so you may have to move some of them."],
		change = SpaceButtons, refresh = function() _G.Bartender4:UpdateModuleConfigs() end,
	},
	{
		name = "Masque", saved = "MasqueDB",
		text = function()
			local text = L["The look of buttons. The action bars of Bartender4 and your own buffs and debuffs get the skin of LUIm, all others keep theirs."]
			if C_AddOns.IsAddOnLoaded("BlizzBuffsFacade") then return text end
			return text .. " " .. L["Your buffs need the addon \"Masque Skinner: Blizz Buffs\" for this, which is not there."]
		end,
		change = ChooseSkin, refresh = function() LUIm:RefreshMasque() end,
	},
	{
		name = "Prat", saved = "Prat3DB",
		text = L["More for the chat: times, short names of channels, names in the color of the class, links and text to copy. LUIm only changes the look of the chat, so the two go well together. Here Prat stops styling the box to type into and the buttons beside the chat, which LUIm does. It is called \"Prat 3.0\" at CurseForge, Wago and WoWInterface. If something looks wrong afterwards, type /reload."],
		change = LeaveLookToLUIm, refresh = function() _G.Prat.Addon:UpdateProfile() end,
	},
}

local chosen = {} -- by the name of the addon

local function SetUp(addon)
	local db = Installer.FindDatabase(addon.saved)
	if not db then return end
	local before = db:GetCurrentProfile()
	local name, switched = Installer.UseProfileCopy(addon.saved, addon.change)
	if switched then
		LUIm:Print(L["%s uses the profile \"%s\" now. Your profile \"%s\" is unchanged, choose it there to go back."]:format(addon.name, name, before))
	else
		addon.refresh()
		LUIm:Print(L["The profile \"%s\" of %s is set up."]:format(name, addon.name))
	end
end

-- Action buttons are protected, so none of this may happen in a fight.
local function SetUpChosen()
	for _, addon in ipairs(ADDONS) do
		if chosen[addon.name] then
			if InCombatLockdown() then LUIm:Print(L["%s is set up after the fight."]:format(addon.name)) end
			LUIm:RunOutOfCombat(SetUp, addon)
		end
	end
	chosen = {}
end

-- ####################################################################################################################
-- ##### Page #########################################################################################################
-- ####################################################################################################################

local function IsMissing(addon) return Installer.FindDatabase(addon.saved) == nil end

local function DescribeProfile(addon)
	local db = Installer.FindDatabase(addon.saved)
	if not db then return L["It is not installed or turned off. LUIm works without it, but goes well with it."] end
	local current, name, exists = db:GetCurrentProfile(), Installer.GetCopyName(addon.saved)
	if name == current then return L["The profile \"%s\" is in use."]:format(name) end
	if exists then return L["The copy \"%s\" is there already and is used again. Your profile \"%s\" does not change."]:format(name, current) end
	return L["This happens in a copy with the name \"%s\". Your profile \"%s\" does not change."]:format(name, current)
end

local function CreateSections()
	local sections = {}
	for i, addon in ipairs(ADDONS) do
		sections[i] = {title = addon.name, rows = {
			{kind = "text", text = addon.text},
			{kind = "text", text = function() return DescribeProfile(addon) end},
			{
				kind = "toggle", name = L["Set up %s"]:format(addon.name), wide = true, disabled = function() return IsMissing(addon) end,
				get = function() return chosen[addon.name] == true end,
				set = function(wanted) chosen[addon.name] = wanted or nil end,
			},
		}}
	end
	-- "Install" replaces the settings of LUIm too.
	sections[#sections + 1] = {rows = {{kind = "buttons", buttons = {{
		text = L["Set up only these addons"], tooltip = L["Leaves the layout and the modules of LUIm as they are."],
		disabled = function() return next(chosen) == nil end,
		onClick = function()
			SetUpChosen()
			Installer.window:RefreshPage()
		end,
	}}}}}
	return sections
end

Installer:AddPage({
	id = "addons", title = L["Other Addons"], desc = L["LUIm can set up addons that go with it. It works on copies of their profiles."],
	sections = CreateSections, install = SetUpChosen,
})
