-- Run from the repository root with Lua 5.1: the pages of the settings window, used the way a player does.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Addon = dofile("tests/fixtures/addon.lua")

local function Open(options, prepare)
	local game = Addon(options)
	if prepare then prepare(game.LUIm) end
	game.Login()
	game.LUIm.Options:Toggle()
	game.ui.Update(1)
	return game, game.LUIm, game.LUIm.Options.window
end
-- The row with a name on the open page.
local function Row(window, name)
	for _, block in ipairs(window.pages.view.blocks) do
		for _, entry in ipairs(block.entries) do
			if entry.row and entry.row.nameText == name then return entry.row end
		end
	end
	error("there is no row " .. name, 2)
end
-- A button of a dialog or a row by its text.
local function Button(buttons, text)
	for _, button in ipairs(buttons) do
		if button.frame:IsShown() and button.label:GetText() == text then return button.frame end
	end
	error("there is no button " .. text, 2)
end
local function Navigation(window)
	local names = {}
	for _, row in ipairs(window.navRows) do if row.frame:IsShown() then names[#names + 1] = row.label:GetText() end end
	return table.concat(names, ",")
end

-- ##### Pages ########################################################################################################
local game, LUIm, window = Open()
local ui, Dialog, Menu = game.ui, LUIm.UI.Dialog, LUIm.UI.Menu
local function Press(text)
	ui.Click(Button(Dialog.buttons, text))
	ui.Update(1)
end
-- Open a dropdown and choose an entry.
local function Choose(name, value)
	ui.Click(Row(window, name).control.frame)
	for _, row in ipairs(Menu.rows) do
		if row.frame:IsVisible() and row.item and row.item.value == value then
			ui.Click(row.frame)
			ui.Update(1)
			return
		end
	end
	error("the menu has no entry " .. tostring(value), 2)
end
Check(Navigation(window) == "General,Colors,Modules,Profiles,Unit Frames,Dock,Menu,Minimap,Tooltip,Chat,Damage Meter,Bags,Bank,Vendor,All Items,Conversations,Game Frames,Group Menu,Action Bars,Quests,Extras", "the pages: " .. Navigation(window))
for _, id in ipairs({"general", "colors", "modules", "profiles"}) do
	Check(window:OpenPage(id) and window:GetPage() == id, "the page " .. id .. " opens")
	Check(#ui.errors == 0, "without errors: " .. tostring(ui.errors[1]))
end

-- ##### Accent #######################################################################################################
window:OpenPage("general")
local custom = Row(window, "Custom color")
Check(Row(window, "Color").control:GetValue() == false and not custom.enabled, "the accent is the class color")
Choose("Color", true)
Check(LUIm.db.profile.accent.custom and custom.enabled, "a custom one can be chosen")
ui.Click(custom.control.frame)
ui.PickColor(1, 0.5, 0)
ui.AcceptColor()
ui.Update(1)
Check(select(2, LUIm:GetAccent()) == 0.5 and LUIm.UI:Color("Accent") == 1, "and is used at once")
local before = LUIm.Copy(LUIm.db.profile.accent)
Check(not window.pages.view.blocks[1].section.action.hidden() and window.pages.view.blocks[2].section.action.hidden(), "only this section can be set back")
window.pages.view.blocks[1].section.action.onClick()
Check(not LUIm.db.profile.accent.custom and LUIm.db.profile.accent.g == LUIm.defaults.profile.accent.g and window.pages.view.blocks[1].section.action.hidden(), "to the color of the class")
LUIm.db.profile.accent.g, LUIm.db.profile.accent.r, LUIm.db.profile.accent.b = before.g, before.r, before.b
LUIm:SetAccentCustom(true)

-- ##### Font #########################################################################################################
Check(Row(window, "Font").control:GetValue() == "LUIm Noto Sans", "the usual font")
Choose("Font", "LUIm Prototype")
Check(LUIm.db.profile.font == "LUIm Prototype" and LUIm.GetFontName() == "LUIm Prototype" and #ui.errors == 0, "another one is used at once: " .. tostring(ui.errors[1]))
window.pages.view.blocks[2].section.action.onClick()
Check(LUIm.db.profile.font == "LUIm Noto Sans" and LUIm.GetFontName() == "LUIm Noto Sans", "and the usual one comes back")

-- ##### Resetting a module ###########################################################################################
do
	local map, bags = LUIm:GetModule("Minimap"), LUIm:GetModule("Bags")
	window:OpenPage("module:Minimap")
	local blocks = window.pages.view.blocks
	local button = blocks[#blocks].entries[1].row.buttons[1].frame
	map.db.profile.size, bags.db.profile.scale = 300, 1.3
	local heard, OnProfileChanged = 0, map.OnProfileChanged
	map.OnProfileChanged = function(...) heard = heard + 1 return OnProfileChanged(...) end
	ui.Click(button)
	ui.Update(1)
	Press("Cancel")
	Check(map.db.profile.size == 300, "resetting a module asks first")
	ui.Click(button)
	Press("OK")
	Check(map.db.profile.size == map.info.defaults.profile.size and bags.db.profile.scale == 1.3, "then only this module has its defaults")
	Check(heard == 1, "which hears of it")
	bags.db.profile.scale = 1
	LUIm.db.profile.layout = "compact"
	map.db.profile.size = 300
	LUIm:ResetModule(map)
	local expected = LUIm:GetLayoutSettings(map, "compact")
	Check(map.db.profile.size == expected.size and map.db.profile.point == expected.point, "with a layout they are the ones of the layout")
	LUIm.db.profile.layout = nil
	map:SetEnabled(false)
	map.db.profile.size = 300
	heard = 0
	LUIm:ResetModule(map)
	Check(heard == 0 and not map.enabled and map.db.profile.size == map.info.defaults.profile.size, "a module that is off stays off")
	map:SetEnabled(true)
	for _, module in ipairs(LUIm.modules) do LUIm:ResetModule(module) end
	Check(#ui.errors == 0, "every module can be reset: " .. tostring(ui.errors[1]))
end

-- ##### Colors #######################################################################################################
window:OpenPage("colors")
Check(#window.pages.view.blocks[1].entries == 13 and Row(window, "Magier"), "all classes, with the names of the client")
ui.Click(Row(window, "Magier").control.frame)
ui.PickColor(0, 0, 1)
ui.AcceptColor()
ui.Update(1)
Check(select(3, LUIm:GetColor("MAGE")) == 1, "a color is changed")
window:OpenPage("colors", "resources")
Check(Row(window, "Mana").control:GetValue()[1] == 0.31, "other groups are on other tabs")
window:OpenPage("colors", "classes")
local reset
for _, one in ipairs(window.pages.view.actions) do if one.block == window.pages.view.blocks[1] then reset = one.frame end end
Check(#window.pages.view.blocks == 1 and reset:IsVisible(), "a changed group has a link in its heading")
ui.Click(reset)
ui.Update(1)
Check(select(3, LUIm:GetColor("MAGE")) == 1, "resetting asks first")
Press("Cancel")
Check(select(3, LUIm:GetColor("MAGE")) == 1, "and can be cancelled")
ui.Click(reset)
Press("OK")
Check(select(3, LUIm:GetColor("MAGE")) == 0.89 and Row(window, "Magier").control:GetValue()[3] == 0.89, "then the colors are the defaults, on the page too")
Check(window.pages.view.blocks[1].section.action.hidden(), "and there is nothing left to set back")
window.pages.view.blocks[1].entries[1].row.spec.set(1, 0, 0)
Check(LUIm.db.profile.colors.DEATHKNIGHT.a == nil and LUIm.db.profile.colors.DEATHKNIGHT.g == 0, "no color gets an opacity it does not have")
window.pages.view.blocks[1].section.action.onClick()
do
	local _, _, small = Open({forever = true})
	small:OpenPage("colors")
	Check(#small.pages.view.blocks[1].entries == 2, "classes the client does not have are left out")
end

-- ##### Profiles #####################################################################################################
window:OpenPage("profiles")
Check(Row(window, "Profile").control:GetValue() == "Default" and not Row(window, "Delete").enabled, "one profile at first, and none to delete")
-- The buttons under the current profile.
local function Manage(text) ui.Click(Button(window.pages.view.blocks[1].entries[2].row.buttons, text)) end
local function Create(name)
	Manage("New Profile")
	ui.Update(1)
	ui.Type(name)
	Press("Create")
end
Create("   ")
Check(Dialog:IsShown() and LUIm.db:GetCurrentProfile() == "Default", "a profile needs a name")
Press("Cancel")
Create(" Raid ")
Check(LUIm.db:GetCurrentProfile() == "Raid" and not Dialog:IsShown(), "a new profile is used at once")
Check(Row(window, "Profile").control:GetValue() == "Raid" and Row(window, "Delete").enabled, "and the page shows it")
Check(not LUIm.db.profile.accent.custom, "with the defaults")
Choose("Copy from", "Default")
Check(not LUIm.db.profile.accent.custom and Dialog:IsShown(), "copying asks first")
Press("OK")
Check(LUIm.db.profile.accent.custom, "then the settings are copied")
Check(Row(window, "Copy from").control:GetValue() == nil, "the field is empty again")
Manage("Reset Profile")
Check(Dialog.title:GetText() == "Reset Profile", "the question has the name of the button")
Press("OK")
Check(not LUIm.db.profile.accent.custom, "a profile can be reset")
Choose("Profile", "Default")
Check(LUIm.db:GetCurrentProfile() == "Default" and LUIm.db.profile.accent.custom, "another profile can be chosen")
Choose("Delete", "Raid")
Press("OK")
Check(#LUIm.db:GetProfiles() == 1 and not Row(window, "Delete").enabled, "and one can be deleted")

-- A name that is taken would switch to that profile, with all its settings.
do
	local profile = LUIm.db:GetCurrentProfile()
	LUIm.db:SetProfile("Taken")
	LUIm.db.profile.accent.custom = true
	LUIm.db:SetProfile(profile)
	window:OpenPage("profiles")
	ui.Update(1)
	local function Type(name)
		for _, block in ipairs(window.pages.view.blocks) do
			for _, entry in ipairs(block.entries) do
				for _, button in ipairs(entry.spec.buttons or {}) do if button.text == "New Profile" then button.onClick() end end
			end
		end
		Dialog.input:SetValue(name, true)
		Press("Create")
	end
	Type(" Taken ")
	Check(LUIm.db:GetCurrentProfile() == profile and Dialog:IsShown() and Dialog.text:GetText():find("already", 1, true), "a name that is taken is refused, and it says why")
	Press("OK")
	Type("Fresh")
	Check(LUIm.db:GetCurrentProfile() == "Fresh" and not LUIm.db.profile.accent.custom, "another one is made")
	LUIm.db:SetProfile(profile)
	LUIm.db:DeleteProfile("Fresh")
	LUIm.db:DeleteProfile("Taken")
	ui.Update(1)
end

-- ##### Changes from elsewhere #######################################################################################
window:OpenPage("general")
LUIm.db:SetProfile("Elsewhere")
Check(Row(window, "Color").control:GetValue() == false, "the open page follows a change of the profile")
window:Hide()
ui.Update(1)
LUIm.db:SetProfile("Default")
window:Show()
ui.Update(1)
Check(Row(window, "Color").control:GetValue() == true, "and a closed window when it opens")
Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))

-- ##### Modules ######################################################################################################
game, LUIm, window = Open(nil, function(addon)
	addon:NewModule("Plain", {title = "Plain Module", desc = "Has no options."})
	local rich = addon:NewModule("Rich", {title = "Rich Module", defaults = {profile = {size = 5}}, options = function(module)
		return {{title = "Size", rows = {{
			kind = "slider", name = "Size", min = 1, max = 10, step = 1,
			get = function() return module.db.profile.size end, set = function(value) module.db.profile.size = value end,
		}}}}
	end})
	addon:NewModule("Fixed", {title = "Fixed Module", options = {{rows = {{kind = "text", text = "Nothing to set."}}}}})
	addon:NewModule("Wrong", {title = "Wrong Module", options = function() error("broken options") end})
	Check(rich, "modules are made")
end)
ui = game.ui
Check(Navigation(window) == "General,Colors,Modules,Profiles,Unit Frames,Dock,Menu,Minimap,Tooltip,Chat,Damage Meter,Bags,Bank,Vendor,All Items,Conversations,Game Frames,Group Menu,Action Bars,Quests,Extras,Rich Module,Fixed Module,Wrong Module", "modules with options have a page: " .. Navigation(window))
window:OpenPage("modules")
ui.Click(Row(window, "Plain Module").control.frame)
Check(not LUIm:GetModule("Plain").enabled and LUIm:GetModule("Rich").enabled, "a module is turned off")
window:OpenPage("module:Rich")
Check(Row(window, "Size").control:GetValue() == 5 and Row(window, "Enabled").control:GetValue(), "a page shows the settings of its module")
LUIm:GetModule("Rich").db.profile.size = 7
LUIm:GetModule("Rich"):SetEnabled(false)
window:RefreshPage()
Check(Row(window, "Size").control:GetValue() == 7 and not Row(window, "Enabled").control:GetValue(), "as they are now")
LUIm.db:SetProfile("New")
Check(Row(window, "Size").control:GetValue() == 5 and Row(window, "Enabled").control:GetValue(), "also after a change of the profile")
window:OpenPage("module:Fixed")
Check(Row(window, "Nothing to set."), "options can be a plain list")
Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
window:OpenPage("module:Wrong")
Check(#ui.errors == 1 and ui.errors[1]:find("broken options") and window:OpenPage("general"), "broken options are reported and harm no other page")

-- ##### Values nobody planned for ####################################################################################
-- What all modules share, with everything on that a client without a group and a target can show.
for _, screen in ipairs({{1920, 1080}, {1024, 768}}) do
	local game, LUIm, window = Open({width = screen[1], height = screen[2]})
	local function Root() return {screen = game.env.UIParent} end
	local Sweep = dofile("tests/fixtures/sweep.lua")
	Sweep(game.ui, Check, LUIm.Options.CreateGeneralPage().sections, Root)
	for _, color in ipairs({{0, 0, 0}, {1, 1, 1}}) do
		LUIm:SetAccentCustom(true)
		LUIm:SetAccentColor(unpack(color))
		for _, group in ipairs(LUIm.ColorGroups) do
			for _, entry in ipairs(group.colors) do LUIm:SetColor(entry[1], unpack(color)) end
		end
		for _, id in ipairs({"general", "colors", "modules", "profiles"}) do
			window:OpenPage(id)
			game.ui.Update(1)
			Check(#game.ui.errors == 0, "with one color for everything: " .. tostring(game.ui.errors[1]))
		end
	end
	for _, module in ipairs(LUIm.modules) do
		window:OpenPage("module:" .. module.name)
		game.ui.Update(1)
		Check(#game.ui.errors == 0, module.name .. ": " .. tostring(game.ui.errors[1]))
	end
	local left, bottom, right, top = LUIm.GetArea(window.frame)
	Check(left >= 0 and bottom >= 0 and right <= game.env.UIParent:GetWidth() and top <= game.env.UIParent:GetHeight(), "the window is on the screen")
end

print("Options checks passed: " .. passed)
