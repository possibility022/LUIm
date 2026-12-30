-- Run from the repository root with Lua 5.1: the menu on a bar of its own.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Load = dofile("tests/fixtures/addon.lua")

local function Near(a, b) return math.abs(a - b) < 0.001 end

local NAMES = {"Character", "Profession", "Spellbook", "QuestLog", "Guild"}

local function Start(options)
	options = options or {}
	options.forever = options.forever ~= false
	local game = Load(options)
	local env = game.env
	local container = env.CreateFrame("Frame", "MicroMenuContainer", env.UIParent)
	container:SetPoint("BOTTOMRIGHT", env.UIParent, "BOTTOMRIGHT", 0, 0)
	for i, name in ipairs(NAMES) do
		local button = env.CreateFrame("Button", name .. "MicroButton", container)
		button.layoutIndex, button.tooltipText = i, name
	end
	env.CreateFrame("Button", "MainMenuBarBackpackButton", env.UIParent)
	env.Enum.GameRule = {}
	env.MicroButtonTooltipText = function(text) return text end
	env.date = function() return 1 end
	env.GetGameTime = function() return 9, 5 end
	env.GetServerTime = function() return 600 end
	env.GetCVarBool = function() return false end
	game.ui.combat = options.combat == true
	game.Login()
	game.ui.Fire("PLAYER_ENTERING_WORLD")
	game.ui.Update(0)
	return game, game.LUIm:GetModule("Menu"), game.LUIm:GetModule("Dock")
end

-- The buttons of the bar of its own lie exactly over its icons.
local function CheckButtons(menu, why)
	local count = 0
	for _, cell in ipairs(menu:GetCells()) do
		if cell.entry.native then
			local button = menu:GetButton(cell.entry.id)
			Check(button and button:IsVisible() and Near(button:GetLeft(), cell:GetLeft()) and Near(button:GetBottom(), cell:GetBottom())
				and Near(button:GetWidth(), cell:GetWidth()) and Near(button:GetHeight(), cell:GetHeight()), why .. ": a button over " .. cell.entry.id)
			Check(button:GetAttribute("clickbutton") == cell.entry.native, why .. ": which clicks the one of the game")
			count = count + 1
		end
	end
	Check(count >= #NAMES, why .. ": all of the game's buttons: " .. count)
end

for _, forever in ipairs({false, true}) do
	local game, menu, dock = Start({forever = forever})
	local env, ui = game.env, game.ui
	local screen, height = env.UIParent:GetWidth(), env.UIParent:GetHeight()

	-- ##### On the dock ##############################################################################################
	Check(menu.enabled and menu:IsOnDock() and not menu.frame, "on the dock at first, with no bar of its own")
	local onDock, wide = #dock.menu, dock.frame:GetWidth()
	Check(onDock > #NAMES, "the dock has the buttons")

	-- ##### On a bar of its own ######################################################################################
	menu.db.profile.detached = true
	menu:Apply()
	ui.Update(0)
	Check(#dock.menu == 0 and dock.frame:GetWidth() < wide, "the dock has none then and is narrower: " .. dock.frame:GetWidth() .. " " .. wide)
	Check(#dock.shown > 0 and dock.shown[1]:GetRight() <= dock.clock:GetLeft() + 0.001, "the switches take the side of the menu")
	Check(Near(dock.clock:GetLeft() + dock.clock:GetWidth() / 2, screen / 2), "the clock stays in the middle")
	for _, button in pairs(dock.menuButtons) do Check(not button:IsShown(), "no button left on the dock") end
	local cells = menu:GetCells()
	Check(#cells == onDock and menu.frame:IsVisible(), "the bar has them")
	Check(Near(menu.frame:GetLeft(), 6) and Near(menu.frame:GetTop(), height - 24), "at the top left")
	Check(Near(menu.frame:GetWidth(), 24 * #cells) and Near(menu.frame:GetHeight(), 26), "in a row")
	CheckButtons(menu, "a row")
	Check(not env.MicroMenuContainer:IsShown(), "the menu of the game stays hidden")

	menu.db.profile.direction = "column"
	menu:Apply()
	Check(Near(menu.frame:GetWidth(), 26) and Near(menu.frame:GetHeight(), 24 * #cells), "in a column")
	CheckButtons(menu, "a column")
	menu.db.profile.direction = "auto"
	menu:Apply()

	-- ##### Dragging #################################################################################################
	menu.db.profile.unlocked = true
	menu:Apply()
	Check(menu.overlay and menu.overlay:IsVisible(), "unlocked there is something to drag")
	ui.cursor = {500, 500}
	ui.Run(menu.overlay, "OnDragStart")
	ui.cursor = {9000, 500 - (menu.frame:GetBottom() + 13) + height / 2}
	ui.Update(0.01)
	Check(menu.db.profile.point == "RIGHT" and menu.db.profile.x == 0, "dragged to the right edge: " .. menu.db.profile.point .. " " .. menu.db.profile.x)
	Check(Near(menu.frame:GetRight(), screen) and Near(menu.frame:GetWidth(), 26), "where it is a column")
	CheckButtons(menu, "dragged")
	ui.Run(menu.overlay, "OnDragStop")
	menu.db.profile.unlocked = false
	menu:Apply()
	Check(not menu.overlay:IsShown(), "locked again")

	-- ##### In a fight ###############################################################################################
	ui.Fire("PLAYER_REGEN_DISABLED")
	ui.combat = true
	menu.db.profile.detached = false
	menu:Apply()
	Check(menu.frame:IsShown() and menu:GetButton("CharacterMicroButton"):IsVisible(), "nothing moves in a fight")
	game.EndCombat()
	ui.Update(0)
	Check(not menu.frame:IsShown() and not menu:GetButton("CharacterMicroButton"):IsVisible(), "afterwards it is back on the dock")
	Check(#dock.menu == onDock and Near(dock.frame:GetWidth(), wide), "as it was")

	-- ##### Without the dock #########################################################################################
	dock:SetEnabled(false)
	ui.Update(0)
	Check(env.MicroMenuContainer:IsShown(), "on a dock that is off there is no menu, so the one of the game is back")
	menu.db.profile.detached = true
	menu:Apply()
	ui.Update(0)
	Check(menu.frame:IsVisible() and not env.MicroMenuContainer:IsShown(), "a bar of its own works without the dock")
	CheckButtons(menu, "without the dock")
	Check(menu:GetCells()[#menu:GetCells() - 1].entry.id == "bags", "with the bags, which the dock shows no other way")

	-- ##### Off ######################################################################################################
	menu:SetEnabled(false)
	ui.Update(0)
	Check(not menu.frame:IsShown() and env.MicroMenuContainer:IsShown(), "turned off: no bar, and the menu of the game")
	dock:SetEnabled(true)
	ui.Update(0)
	Check(#dock.menu == 0 and env.MicroMenuContainer:IsShown(), "nor on the dock")
	menu.db.profile.detached = false
	menu:SetEnabled(true)
	ui.Update(0)
	Check(#dock.menu == onDock and not env.MicroMenuContainer:IsShown(), "and on again")
	Check(#ui.errors == 0, tostring(ui.errors[1]))
end

-- ##### A reload in a fight ##########################################################################################
do
	local saved = {profileKeys = {}, profiles = {Default = {}}, namespaces = {Menu = {profiles = {Default = {detached = true}}}}}
	local game, menu = Start({combat = true, savedVariables = saved})
	Check(menu.frame:IsVisible() and #menu:GetCells() > 0 and not menu.holder, "the bar is there, its buttons wait")
	Check(game.env.MicroMenuContainer:IsShown(), "so the menu of the game stays")
	game.EndCombat()
	game.ui.Update(0)
	CheckButtons(menu, "after the fight")
	Check(not game.env.MicroMenuContainer:IsShown() and #game.ui.errors == 0, "all is there: " .. tostring(game.ui.errors[1]))
end

-- ##### A setting from before ########################################################################################
do
	local saved = {profileKeys = {}, profiles = {Default = {}}, namespaces = {Dock = {profiles = {Default = {hideGameMenu = false}}}}}
	local game, menu, dock = Start({savedVariables = saved})
	Check(menu.db.profile.hideGameMenu == false and dock.db.profile.hideGameMenu == nil, "the choice about the menu of the game moved to the menu")
	Check(game.env.MicroMenuContainer:IsShown(), "and still counts")
end

print("Menu checks passed: " .. passed)
