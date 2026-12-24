--- The page of the installer for other addons: Bartender4 (see bartender.lua) and Masque, so that action buttons and buffs look like the icons of
--- LUIm, and Prat, so that it leaves the look of the chat to LUIm. XLoot is in xloot.lua.
--- It works on copies of their profiles, see profiles.lua, and only when the player chooses it. Those that are not installed are suggested at the end, with their address: an
--- addon cannot install another one.
--- KuiNameplates has no profiles. The owner allowed for this addon only that its settings are overwritten, see nameplates.lua.
--- Another addon for bags can make room for the bags of LUIm. That needs a reload, so it is the last thing "Install" does.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Installer = LUIm.Installer ---@type LUImInstaller

local C_AddOns, InCombatLockdown, ipairs, pairs, tconcat = C_AddOns, InCombatLockdown, ipairs, pairs, table.concat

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
-- ##### Setting Up ###################################################################################################
-- ####################################################################################################################

-- saved: the saved variable. folder: of the addon. adds: what a suggestion says about it. address: its page at CurseForge. suits: false when the addon is not made for this client. change: see Installer.UseProfileCopy. refresh: shows changes in a profile that is in use already.
-- More of its own: toggle, the name of the switch. onToggle: hears of it. rows: a function for more rows. isChosen: whether something in those is chosen. take: returns
-- that choice, for `change` and `finish`, and forgets it. finish: what is left to do when the profile is in use.
-- An addon without profiles has `describe`, which returns its texts or functions for them, or nothing when it is not installed. With `isThere`, which says whether it can be set up now, it also
-- has `setUp`, which does it, and `toggle`.
local ADDONS = {
	Installer.Bartender,
	{
		name = "Masque", saved = "MasqueDB", folder = "Masque", address = "masque",
		adds = L["The look of buttons: your action bars get the thick edge that the icons of LUIm have. With \"Masque Skinner: Blizz Buffs\" your own buffs get it too."],
		text = function()
			local text = L["The look of buttons. The action bars of Bartender4 and your own buffs and debuffs get the skin of LUIm, all others keep theirs."]
			if C_AddOns.IsAddOnLoaded("BlizzBuffsFacade") then return text end
			return text .. " " .. L["Your buffs need the addon \"Masque Skinner: Blizz Buffs\" for this, which is not there."]
		end,
		change = ChooseSkin, refresh = function() LUIm:RefreshMasque() end,
	},
	{
		name = "Prat", saved = "Prat3DB", folder = "Prat-3.0", address = "prat-3-0",
		adds = L["More for the chat: times, short names of channels, names in the color of the class, links and text to copy. At CurseForge it is called \"Prat 3.0\"."],
		text = L["More for the chat: times, short names of channels, names in the color of the class, links and text to copy. LUIm only changes the look of the chat, so the two go well together. Here Prat stops styling the box to type into and the buttons beside the chat, which LUIm does, and the text in speech bubbles gets smaller. If something looks wrong afterwards, type /reload."],
		change = LeaveLookToLUIm, refresh = function() _G.Prat.Addon:UpdateProfile() end,
	},
	Installer.XLoot,
	Installer.Nameplates,
}

local chosen = {} -- by the name of the addon

local function SetUp(addon, choice)
	if addon.setUp then return addon.setUp() end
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

local ADDRESS = "https://www.curseforge.com/wow/addons/"

local function DescribeProfile(addon)
	local db = Installer.FindDatabase(addon.saved)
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

local function CreateToggle(addon)
	return {
		kind = "toggle", name = addon.toggle or L["Set up %s"]:format(addon.name), desc = addon.toggleDesc, wide = true,
		-- A choice further down can include this one.
		disabled = function() return not chosen[addon.name] and IsChosen(addon) end,
		get = function() return IsChosen(addon) end,
		set = function(wanted)
			chosen[addon.name] = wanted or nil
			if addon.onToggle then addon.onToggle(wanted) end
		end,
	}
end

local function CreateSetupRows(addon)
	local rows = {
		{kind = "text", text = addon.text},
		{kind = "text", text = function() return DescribeProfile(addon) end},
		CreateToggle(addon),
	}
	for _, row in ipairs(addon.rows and addon.rows() or {}) do rows[#rows + 1] = row end
	return rows
end

local function ShowAddress(addon)
	LUIm.UI:ShowDialog(Installer.window, {
		title = addon.name, text = L["Copy this address with Ctrl+C and open it in your browser. After installing an addon the game has to be started again."],
		area = {value = ADDRESS .. addon.address}, buttons = {{text = L["Done"], style = "Primary"}},
	})
end

local function CreateSuggestions(addons)
	if #addons == 0 then return end
	local rows = {}
	for _, addon in ipairs(addons) do
		rows[#rows + 1] = {kind = "buttons", name = addon.name, wide = true, buttons = {{text = L["Show the Address"], onClick = function() ShowAddress(addon) end}}}
		rows[#rows + 1] = {kind = "text", text = addon.adds}
	end
	return {title = L["More addons that go well with LUIm"], note = L["None of them is needed. What is installed can be set up here."], rows = rows}
end

local function CreateSections()
	local sections, missing = {}, {}
	local canSetUp = false
	for _, addon in ipairs(ADDONS) do
		local rows
		if addon.describe then
			for i, text in ipairs({addon.describe()}) do
				rows = rows or {}
				rows[i] = {kind = "text", text = text}
			end
			if rows and addon.isThere then
				local toggle = CreateToggle(addon)
				toggle.hidden = function() return not addon.isThere() end
				rows[#rows + 1] = toggle
				canSetUp = canSetUp or addon.isThere()
			end
		elseif Installer.FindDatabase(addon.saved) then
			rows = CreateSetupRows(addon)
			canSetUp = true
		elseif C_AddOns.DoesAddOnExist(addon.folder) then
			rows = {{kind = "text", text = addon.adds}, {kind = "text", text = L["It is installed, but not loaded. It may be turned off in the list of addons."]}}
		end
		if rows then
			sections[#sections + 1] = {title = addon.name, rows = rows}
		elseif addon.suits ~= false then
			missing[#missing + 1] = addon
		end
	end
	sections[#sections + 1] = CreateBagsSection()
	-- "Install" replaces the settings of LUIm too.
	sections[#sections + 1] = canSetUp and {rows = {{kind = "buttons", buttons = {{
		text = L["Set Up Only These Addons"], tooltip = L["Leaves the layout and the modules of LUIm as they are."],
		disabled = IsNothingChosen,
		onClick = function()
			SetUpChosen()
			Installer.window:RefreshPage()
		end,
	}}}}} or nil
	sections[#sections + 1] = CreateSuggestions(missing)
	return sections
end

local function Describe()
	local names = {}
	for _, addon in ipairs(ADDONS) do
		if IsChosen(addon) then names[#names + 1] = addon.name end
	end
	local text = #names > 0 and L["Set up: %s."]:format(tconcat(names, ", "))
	if replaceBags and Installer.IsModuleChosen(LUIm:GetModule("Bags")) then
		text = (text and text .. " " or "") .. L["The bags of LUIm take the place of the other ones. The interface is loaded again for this."]
	end
	return text or L["Nothing is changed."]
end

Installer:AddPage({
	id = "addons", quick = true, title = L["Other Addons"], desc = L["LUIm can set up addons that go with it. It works on copies of their profiles, unless it says otherwise."],
	sections = CreateSections, summary = Describe, install = SetUpChosen, finish = ReplaceBags,
})
