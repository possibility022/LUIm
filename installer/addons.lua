--- The page of the installer for other addons: Bartender4 (see bartender.lua) and Masque, so that action buttons and buffs look like the icons of
--- LUIm, and Prat, so that it leaves the look of the chat to LUIm.
--- It works on copies of their profiles, see profiles.lua, and only when the player chooses it.
--- Kui Nameplates is only named: LUIm has no nameplates and changes nothing of that addon.
--- Another addon for bags can make room for the bags of LUIm. That needs a reload, so it is the last thing "Install" does.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Installer = LUIm.Installer ---@type LUImInstaller

local InCombatLockdown, ipairs, pairs = InCombatLockdown, ipairs, pairs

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
-- Prat writes the speech bubbles in the font of the chat, which is the one of LUIm, and in a size of its own, 14. That is wider than the room the game has made
-- for the text, and the last letter of a short word goes to a second line.
local BUBBLE_SIZE = 11

local function LeaveLookToLUIm(get)
	local settings = get()
	settings.modules = settings.modules or {}
	for _, name in ipairs(STYLING) do
		get("Prat_" .. name).on = false
		settings.modules[name] = OFF
	end
	local bubbles = get("Prat_Bubbles")
	bubbles.fontsize = bubbles.fontsize or BUBBLE_SIZE -- what is there was chosen by the player: Prat does not save its default
end

-- ####################################################################################################################
-- ##### Nameplates ###################################################################################################
-- ####################################################################################################################

-- Two addons of different authors share the name, by their folders.
local UNOFFICIAL = {
	folder = "KuiNameplates",
	text = L["Nameplates in the style of Kui: \"KuiNameplates (Forever)\", an unofficial addon. LUIm has no nameplates and changes no settings of it. Its own are under /kui."],
}
local ORIGINAL = {
	folder = "Kui_Nameplates_Core",
	text = L["Kui Nameplates changes the look of nameplates. LUIm has no nameplates of its own and changes no settings of it."],
}

-- What the page says, or nil when there is nothing to say. What is installed counts before the client.
local function DescribeNameplates()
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

-- ####################################################################################################################
-- ##### Setting Up ###################################################################################################
-- ####################################################################################################################

-- saved: the saved variable. change: see Installer.UseProfileCopy. refresh: shows changes in a profile that is in use already.
-- More of its own: toggle, the name of the switch. onToggle: hears of it. rows: a function for more rows. isChosen: whether something in those is chosen. take: returns
-- that choice, for `change` and `finish`, and forgets it. finish: what is left to do when the profile is in use.
-- An addon with nothing to set up has only `name` and `describe`, which returns its two texts, or nothing to leave it off the page.
local ADDONS = {
	Installer.Bartender,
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
		text = L["More for the chat: times, short names of channels, names in the color of the class, links and text to copy. LUIm only changes the look of the chat, so the two go well together. Here Prat stops styling the box to type into and the buttons beside the chat, which LUIm does, and the text in speech bubbles gets smaller. It is called \"Prat 3.0\" at CurseForge, Wago and WoWInterface. If something looks wrong afterwards, type /reload."],
		change = LeaveLookToLUIm, refresh = function() _G.Prat.Addon:UpdateProfile() end,
	},
	{name = "Kui Nameplates", describe = DescribeNameplates},
}

local chosen = {} -- by the name of the addon

local function SetUp(addon, choice)
	local db = Installer.FindDatabase(addon.saved)
	if not db then return end
	local before = db:GetCurrentProfile()
	local name, switched = Installer.UseProfileCopy(addon.saved, function(get, exists) addon.change(get, exists, choice) end)
	if switched then
		LUIm:Print(L["%s uses the profile \"%s\" now. Your profile \"%s\" is unchanged, choose it there to go back."]:format(addon.name, name, before))
	else
		addon.refresh()
		LUIm:Print(L["The profile \"%s\" of %s is set up."]:format(name, addon.name))
	end
	if addon.finish then addon.finish(choice) end
end

local function IsChosen(addon) return chosen[addon.name] == true or addon.isChosen ~= nil and addon.isChosen() end

-- Action buttons are protected, so none of this may happen in a fight.
local function SetUpChosen()
	for _, addon in ipairs(ADDONS) do
		if IsChosen(addon) then
			if InCombatLockdown() then LUIm:Print(L["%s is set up after the fight."]:format(addon.name)) end
			LUIm:RunOutOfCombat(SetUp, addon, addon.take and addon.take())
		end
	end
	chosen = {}
end

-- ####################################################################################################################
-- ##### Bags #########################################################################################################
-- ####################################################################################################################

local replaceBags = false

local function CreateBagsSection()
	local bags = LUIm:GetModule("Bags") ---@type LUImBags
	if #bags:GetOthers() == 0 then return end
	local function IsOff() return not Installer.IsModuleChosen(bags) end
	return {title = L["Bags"], rows = {
		{kind = "text", text = function() return bags:DescribeReplacing() end},
		{
			kind = "toggle", name = L["Use the bags of LUIm"], wide = true, disabled = IsOff,
			desc = L["This is done last, by \"Install\" only. The module \"Bags\" has to be chosen."],
			get = function() return replaceBags and not IsOff() end, set = function(wanted) replaceBags = wanted end,
		},
	}}
end

local function ReplaceBags()
	local bags = LUIm:GetModule("Bags") ---@type LUImBags
	if replaceBags and bags:IsWanted() then bags:ReplaceOthers() end
	replaceBags = false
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

local function IsNothingChosen()
	for _, addon in ipairs(ADDONS) do
		if IsChosen(addon) then return false end
	end
	return true
end

local function CreateSetupRows(addon)
	local rows = {
		{kind = "text", text = addon.text},
		{kind = "text", text = function() return DescribeProfile(addon) end},
		{
			kind = "toggle", name = addon.toggle or L["Set up %s"]:format(addon.name), desc = addon.toggleDesc, wide = true,
			-- A choice further down can include this one.
			disabled = function() return IsMissing(addon) or not chosen[addon.name] and IsChosen(addon) end,
			get = function() return IsChosen(addon) end,
			set = function(wanted)
				chosen[addon.name] = wanted or nil
				if addon.onToggle then addon.onToggle(wanted) end
			end,
		},
	}
	for _, row in ipairs(addon.rows and addon.rows() or {}) do
		row.hidden = function() return IsMissing(addon) end
		rows[#rows + 1] = row
	end
	return rows
end

local function CreateSections()
	local sections = {}
	for _, addon in ipairs(ADDONS) do
		local rows
		if addon.describe then
			local text, state = addon.describe()
			if text then rows = {{kind = "text", text = text}, {kind = "text", text = state}} end
		else
			rows = CreateSetupRows(addon)
		end
		if rows then sections[#sections + 1] = {title = addon.name, rows = rows} end
	end
	sections[#sections + 1] = CreateBagsSection()
	-- "Install" replaces the settings of LUIm too.
	sections[#sections + 1] = {rows = {{kind = "buttons", buttons = {{
		text = L["Set up only these addons"], tooltip = L["Leaves the layout and the modules of LUIm as they are."],
		disabled = IsNothingChosen,
		onClick = function()
			SetUpChosen()
			Installer.window:RefreshPage()
		end,
	}}}}}
	return sections
end

Installer:AddPage({
	id = "addons", title = L["Other Addons"], desc = L["LUIm can set up addons that go with it. It works on copies of their profiles."],
	sections = CreateSections, install = SetUpChosen, finish = ReplaceBags,
})
