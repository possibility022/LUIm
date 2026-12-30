-- Run from the repository root with Lua 5.1: the dock.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Load = dofile("tests/fixtures/addon.lua")

local function Near(a, b) return math.abs(a - b) < 0.001 end
local function Is(region, left, bottom, width, height)
	return Near(region:GetLeft(), left) and Near(region:GetBottom(), bottom) and Near(region:GetWidth(), width) and Near(region:GetHeight(), height)
end

-- The menu of the game in both clients, in its order.
local MENUS = {
	retail = {"Character", "Profession", "PlayerSpells", "Achievement", "QuestLog", "Housing", "Guild", "LFD", "Collections", "EJ", "Store"},
	forever = {"Character", "Profession", "Spellbook", "Talent", "Legacy", "QuestLog", "Guild", "LFD", "Store"},
}
local function CreateGameMenu(game, client, forever)
	local env = game.env
	client.clicks = {}
	local container = env.CreateFrame("Frame", "MicroMenuContainer", env.UIParent)
	container:SetPoint("BOTTOMRIGHT", env.UIParent, "BOTTOMRIGHT", 0, 0)
	if forever then -- there the action bar is tied to the menu, which makes it protected
		local bar = env.CreateFrame("Frame", "MainActionBar", env.UIParent, "SecureActionButtonTemplate")
		bar:SetPoint("BOTTOMRIGHT", container, "BOTTOMLEFT", 0, 0)
	end
	local menu = env.CreateFrame("Frame", "MicroMenu", container)
	local function Add(name, index, parent)
		local button = env.CreateFrame("Button", name, parent)
		button.layoutIndex, button.tooltipText = index, name .. " (K)"
		button:SetScript("OnClick", function(_, mouse) client.clicks[#client.clicks + 1] = name .. " " .. mouse end)
		return button
	end
	local own = {}
	for i, name in ipairs(MENUS[forever and "forever" or "retail"]) do
		own[name] = true
		Add(name .. "MicroButton", i, menu)
	end
	Add("MainMenuMicroButton", 99, menu)
	Add("HelpMicroButton", 98, menu):Hide()
	-- The game makes the buttons of both clients and leaves some out of its menu.
	for _, list in pairs(MENUS) do
		for _, name in ipairs(list) do
			if not own[name] and not env[name .. "MicroButton"] then Add(name .. "MicroButton", nil, env.UIParent) end
		end
	end
	Add("MainMenuBarBackpackButton", nil, env.UIParent)
	env.Enum.GameRule = {BagsUIDisabled = 7}
	env.C_GameRules = {IsGameRuleActive = function(rule) return rule == client.rule end}
	env.MicroButtonTooltipText = function(text, action) return text .. " (" .. action .. ")" end
	env.FEATURE_BECOMES_AVAILABLE_AT_LEVEL = "Level %d"
end

-- The parts of the client the dock uses: its menu, chat windows, the damage meter and the clock.
local function Client(game, options)
	local env = game.env
	local client = {cvars = {damageMeterEnabled = "1"}, saved = {}, set = {}, time = {hour = 21, minute = 47, second = 20}, clock = {}}
	if not options.noMenu then CreateGameMenu(game, client, options.forever) end
	env.date = function(format)
		return ({["%H"] = client.time.hour, ["%M"] = client.time.minute, ["%S"] = client.time.second})[format]
	end
	env.GetGameTime = function() return 9, 5 end
	env.GetServerTime = function() return 600 + 50 end
	env.GetCVarBool = function(name) return client.clock[name] == true end
	if not options.noMeter then
		env.C_DamageMeter = {IsDamageMeterAvailable = function() return not client.locked, "" end}
		env.C_CVar = {
			GetCVar = function(name) return client.cvars[name] end,
			SetCVar = function(name, value)
				client.cvars[name] = value
				client.set[#client.set + 1] = name .. "=" .. value
			end,
		}
	end
	if options.noChat then return client end

	local function Frame(name, id, shown)
		local frame = env.CreateFrame("Frame", name, env.UIParent)
		frame.GetID = function() return id end
		if not shown then frame:Hide() end
		return frame
	end
	env.SetChatWindowShown = function(id, shown) client.saved[id] = shown end
	env.CHAT_FRAMES = {}
	local function Window(id, shown, docked)
		local name = "ChatFrame" .. id
		local window = Frame(name, id, shown)
		window.isDocked = docked
		-- As the game does: a window that is hidden is remembered as closed.
		window:SetScript("OnShow", function() client.saved[id] = true end)
		window:SetScript("OnHide", function() client.saved[id] = false end)
		Frame(name .. "Tab", id, shown or docked)
		env.CHAT_FRAMES[#env.CHAT_FRAMES + 1] = name
		client.saved[id] = shown
		return window
	end
	Window(1, true, true)
	Window(2, false, true)
	Window(3, true, false)
	Window(4, false, false)
	env.GENERAL_CHAT_DOCK = Frame("GeneralDockManager", 0, true)
	env.GENERAL_CHAT_DOCK.selected = env.ChatFrame1
	env.FCFDock_GetSelectedWindow = function(dock) return dock.selected end
	env.ChatFrame1EditBox = Frame("ChatFrame1EditBox", 0, true)
	env.FCF_OpenTemporaryWindow = function() end
	function client.Whisper()
		Window(5, true, false)
		env.FCF_OpenTemporaryWindow()
	end
	return client
end

local function Start(options)
	options = options or {}
	local game = Load(options)
	local client = Client(game, options)
	game.Login()
	game.ui.Update(0)
	local dock = game.LUIm:GetModule("Dock")
	return game, dock, client, game.LUIm:GetModule("UnitFrames")
end

local function Switch(dock, id) return dock.switches[id] end
local function Press(game, dock, id)
	game.ui.Click(Switch(dock, id))
	game.ui.Update(0)
end
local function StartCombat(game)
	game.ui.Fire("PLAYER_REGEN_DISABLED") -- comes before the lockdown
	game.ui.combat = true
end
local function EndCombat(game)
	game.EndCombat()
	game.ui.Update(0)
end

-- The clock in the exact middle, both sides equally wide, their cells without gaps and evenly spread, and the protected buttons
-- exactly above their icons.
local function CheckGeometry(dock, menu, switches, why)
	local side = math.max(24 * menu, 72 * switches)
	local frame, clock = dock.frame, dock.clock
	local left, bottom, scale = frame:GetLeft(), frame:GetBottom(), frame:GetScale()
	Check(#dock.menu == menu and #dock.shown == switches, why .. ": what there is: " .. #dock.menu .. " " .. #dock.shown)
	Check(Near(frame:GetWidth(), 2 * side + 66) and Near(frame:GetHeight(), 26), why .. ": the size: " .. frame:GetWidth())
	Check(Is(clock, left + side, bottom, 66, 26), why .. ": the clock is in the middle")
	local function CheckSide(cells, start)
		local x = start
		for _, cell in ipairs(cells) do
			Check(cell:IsShown() and Near(cell:GetLeft(), x) and Near(cell:GetBottom(), bottom) and Near(cell:GetHeight(), 26), why .. ": no gaps")
			Check(math.abs(cell:GetWidth() - side / #cells) <= 1, why .. ": evenly spread")
			x = cell:GetRight()
		end
		if #cells > 0 then Check(Near(x, start + side), why .. ": the whole side is used") end
	end
	CheckSide(dock.menu, left)
	CheckSide(dock.shown, left + side + 66)
	Check(dock.holder:GetScale() == scale, why .. ": menu and bar have one scale")
	local count = 0
	for _, button in pairs(dock.menuButtons) do
		if button:IsShown() then count = count + 1 end
	end
	for _, cell in ipairs(dock.menu) do
		if cell.entry.native then
			local button = dock.menuButtons[cell.entry.id]
			count = count - 1
			Check(button:IsVisible() and Is(button, cell:GetLeft(), bottom, cell:GetWidth(), 26), why .. ": a button above its icon")
		end
	end
	Check(count == 0, why .. ": and no other buttons")
end

for _, forever in ipairs({false, true}) do
	local game, dock, client, unitframes = Start({forever = forever})
	local LUIm, ui, env = game.LUIm, game.ui, game.env
	local screen, height = env.UIParent:GetWidth(), env.UIParent:GetHeight()
	local names = MENUS[forever and "forever" or "retail"]
	local entries = #names + 2 -- bags and settings

	-- ##### Geometry and place #######################################################################################
	Check(dock.enabled and env.LUImDock == dock.frame and dock.frame:IsVisible(), "the dock is there")
	local chat, damage, group, clock = Switch(dock, "chat"), Switch(dock, "damage"), Switch(dock, "group"), dock.clock
	CheckGeometry(dock, entries, 3, "all")
	Check(Near(dock.frame:GetLeft() + dock.frame:GetWidth() / 2, screen / 2) and Near(dock.frame:GetTop(), height - 6), "at the top middle")
	Check(Near(clock:GetLeft() + 33, screen / 2), "and the clock in the middle of the screen")
	Check(dock.shown[1] == chat and dock.shown[2] == damage and dock.shown[3] == group, "chat, damage, group")
	Check(group.label:GetText() == "Group", "the short name")
	for i, switch in ipairs(dock.shown) do
		Check(switch.label:GetFont():find("NotoSans", 1, true), "in the font of LUIm")
		Check(switch.label:GetRight() <= switch:GetRight() and switch.icon:GetLeft() >= switch:GetLeft(), "icon and label are on the switch")
		-- The text is rounded up by 1.5 at most and the place down by 1, to stay on whole units.
		Check(math.abs((switch.icon:GetLeft() - switch:GetLeft()) - (switch:GetRight() - switch.label:GetRight())) < 2.51, "in its middle")
		Check(switch.icon:GetTexture():find("\\media\\icons\\" .. switch.feature.icon, 1, true), "with its icon")
		Check(switch.separator:IsShown() == (i > 1), "separated from each other")
		Check(Near(switch.state:GetBottom(), switch:GetBottom()) and Near(switch.state:GetRight(), switch:GetRight()) and switch.state:GetWidth() >= switch:GetWidth() - 1.5
			and math.abs(switch.state:GetHeight() - 2) < 0.5, "the state line is at the bottom")
	end

	-- With fewer switches, down to none, both sides stay as they are.
	local available = {}
	for i, feature in ipairs(dock.features) do available[i] = feature.available end
	for count = 2, 0, -1 do
		dock.features[count + 1].available = function() return false end
		dock:Update()
		CheckGeometry(dock, entries, count, count .. " switches")
	end
	for i, feature in ipairs(dock.features) do feature.available = available[i] end
	-- With a short menu the switches are the wider side.
	for i = 3, #names do env[names[i] .. "MicroButton"]:Hide() end
	dock:Update()
	CheckGeometry(dock, 4, 3, "a short menu")
	Check(chat:GetWidth() == 72 and dock.menu[1]:GetWidth() == 54, "which spreads")
	for i = 3, #names do env[names[i] .. "MicroButton"]:Show() end
	ui.Fire("PLAYER_LEVEL_CHANGED")
	CheckGeometry(dock, entries, 3, "all again")

	-- A long label stays on its switch.
	chat.feature.title = "A very long translation of the word"
	dock:Update()
	Check(chat.label:GetLeft() >= chat:GetLeft() and chat.label:GetRight() <= chat:GetRight(), "a long label is cut off")
	chat.feature.title = "Chat"
	dock:Update()

	-- ##### Menu #####################################################################################################
	for i, name in ipairs(names) do
		local cell = dock.menu[i]
		local button = dock.menuButtons[cell.entry.id]
		Check(cell.entry.id == name .. "MicroButton", "the order of the game")
		Check(button:GetAttribute("type") == "click" and button:GetAttribute("clickbutton") == env[name .. "MicroButton"], "clicks the button of the game")
		Check(button:GetAttribute("useOnKeyDown") == false, "whatever the setting for keys is")
		Check(button:GetFrameLevel() > cell:GetFrameLevel(), "above the icon")
		client.clicks = {}
		ui.Click(button)
		Check(#client.clicks == 1 and client.clicks[1] == name .. "MicroButton LeftButton", "a click arrives")
	end
	for _, name in ipairs(forever and MENUS.retail or MENUS.forever) do
		if not env[name .. "MicroButton"].layoutIndex then Check(not dock.menuCells[name .. "MicroButton"], "what the game leaves out is not there") end
	end
	Check(not dock.menuCells.HelpMicroButton and not dock.menuCells.MainMenuMicroButton, "nor help and the game's menu")
	Check(dock.menuButtons.bags:GetAttribute("clickbutton") == env.MainMenuBarBackpackButton, "the bags")
	client.rule = 7
	dock:Update()
	CheckGeometry(dock, entries - 1, 3, "bags are forbidden")
	client.rule = nil
	dock:Update()

	local settings = dock.menu[#dock.menu]
	Check(settings.entry.id == "settings" and not dock.menuButtons.settings, "the settings are LUIm's own, nothing protected")
	Check(settings.icon:GetTexture():find("settings", 1, true), "with a gear")
	ui.Click(settings)
	Check(LUIm.Options.window and LUIm.Options.window:IsShown(), "and open")
	LUIm.Options:Toggle()

	local character = dock.menuCells.CharacterMicroButton
	ui.Enter(dock.menuButtons.CharacterMicroButton)
	Check(character.hover:IsShown() and character.icon.color[1] == 1 and env.GameTooltip.lines[1] == "CharacterMicroButton (K)", "lit, with name and key")
	Check(env.GameTooltip.owner == character, "beside the icon")
	ui.Leave(dock.menuButtons.CharacterMicroButton)
	Check(not character.hover:IsShown() and character.icon.color[1] < 1 and not env.GameTooltip.shown, "only under the mouse")
	local finder = dock.menuCells.LFDMicroButton
	env.LFDMicroButton:Disable()
	env.LFDMicroButton.disabledTooltip = function() return "Not yet" end
	ui.Enter(dock.menuButtons.LFDMicroButton)
	Check(finder.icon.color[1] < 0.5 and env.GameTooltip.lines[2] == "Not yet", "what cannot be used is dark and says why")
	env.LFDMicroButton.minLevel = 10
	ui.Enter(dock.menuButtons.LFDMicroButton)
	Check(env.GameTooltip.lines[2] == "Level 10", "or from which level")
	client.clicks = {}
	ui.Click(dock.menuButtons.LFDMicroButton)
	Check(#client.clicks == 0, "and does nothing")
	env.LFDMicroButton:Enable()
	ui.Leave(dock.menuButtons.LFDMicroButton)
	ui.Enter(dock.menuButtons.bags)
	Check(env.GameTooltip.lines[1] == "Bags (TOGGLEBACKPACK)", "the bags have a name too")
	ui.Leave(dock.menuButtons.bags)

	-- ##### The menu of the game #####################################################################################
	local container = env.MicroMenuContainer
	local menuModule = LUIm:GetModule("Menu")
	Check(not container:IsShown(), "the menu of the game is hidden")
	Check(env.CharacterMicroButton:IsShown() and env.MicroMenu:IsShown(), "only as a whole")
	menuModule.db.profile.hideGameMenu = false
	menuModule:Apply()
	ui.Update(0)
	Check(container:IsShown(), "the setting brings it back")
	StartCombat(game)
	menuModule.db.profile.hideGameMenu = true
	menuModule:Apply()
	ui.Update(0)
	Check(container:IsShown(), "not in combat")
	EndCombat(game)
	Check(not container:IsShown(), "but afterwards")
	container:Show() -- by the game or another addon
	ui.Fire("PLAYER_ENTERING_WORLD")
	ui.Update(0)
	Check(not container:IsShown(), "hidden again after a loading screen")
	dock:SetEnabled(false)
	ui.Update(0)
	Check(container:IsShown(), "back without the dock")
	container:Hide()
	dock:SetEnabled(true)
	ui.Update(0)
	dock:SetEnabled(false)
	ui.Update(0)
	Check(not container:IsShown(), "what somebody else hid stays hidden")
	container:Show()
	dock:SetEnabled(true)
	ui.Update(0)

	-- ##### Lock, dragging, clamping #################################################################################
	local width = dock.frame:GetWidth()
	Check(not dock.overlay and not dock.db.profile.unlocked, "locked at first")
	local position = dock:CreateSections()[4]
	local lock = position.rows[1]
	Check(position.title == "Position" and position.action.hidden(), "nothing to set back")
	Check(lock.get() == true, "and the settings say so")
	lock.set(false)
	local overlay = dock.overlay
	Check(lock.get() == false and overlay:IsVisible() and overlay.text:GetText() == "Drag to move", "unlocked there is something to drag")
	Check(Is(overlay, dock.frame:GetLeft(), dock.frame:GetBottom(), width, 26) and overlay:GetFrameStrata() == "HIGH", "above the whole bar")
	Check(not overlay:GetScript("OnUpdate"), "which costs nothing by itself")
	ui.cursor = {500, 500}
	ui.Run(overlay, "OnDragStart")
	ui.cursor = {520, 400}
	ui.Update(0.01)
	Check(dock.db.profile.x == 20 and dock.db.profile.y == -106, "dragged and saved: " .. dock.db.profile.x .. " " .. dock.db.profile.y)
	Check(Near(dock.frame:GetLeft(), (screen - width) / 2 + 20) and Near(dock.frame:GetTop(), height - 106), "the bar follows")
	CheckGeometry(dock, entries, 3, "dragged")
	ui.cursor = {9000, 9000}
	ui.Update(0.01)
	Check(Near(dock.frame:GetRight(), screen) and Near(dock.frame:GetTop(), height), "not out of the screen at the top right")
	ui.cursor = {-9000, -9000}
	ui.Update(0.01)
	Check(Near(dock.frame:GetLeft(), 0) and Near(dock.frame:GetBottom(), 13), "nor at the bottom left, with room for the progress bars below")
	ui.Enter(chat)
	Check(env.GameTooltip.shown, "a tooltip at the bottom of the screen")
	ui.Leave(chat)
	ui.Run(overlay, "OnDragStop")
	Check(not overlay:GetScript("OnUpdate"), "no longer watched")
	local saved = game.env.LUImDB.namespaces.Dock.profiles.Default
	Check(saved.x == dock.db.profile.x and saved.y == dock.db.profile.y, "the place is in the saved settings")

	-- A fight starts during a drag.
	ui.cursor = {500, 500}
	ui.Run(overlay, "OnDragStart")
	ui.cursor = {550, 550}
	ui.Update(0.01)
	local x, y = dock.db.profile.x, dock.db.profile.y
	StartCombat(game)
	Check(not overlay:IsShown() and not overlay:GetScript("OnUpdate"), "a fight ends the drag")
	ui.cursor = {600, 600}
	ui.Update(0.01)
	Check(dock.db.profile.x == x and dock.db.profile.y == y, "at the place reached so far")
	dock:Update()
	Check(not overlay:IsShown(), "nothing to drag in combat")
	EndCombat(game)
	Check(overlay:IsShown() and not overlay:GetScript("OnUpdate"), "afterwards there is")
	StartCombat(game)
	lock.set(true)
	EndCombat(game)
	Check(not overlay:IsShown(), "unless it was locked meanwhile")

	-- Places and scale.
	dock.db.profile.x, dock.db.profile.y = 5000, 100
	dock:Update()
	Check(Near(dock.frame:GetRight(), screen) and Near(dock.frame:GetTop(), height), "a saved place off the screen is brought back")
	dock.db.profile.x, dock.db.profile.y, dock.db.profile.scale = 0, -height, 1.5
	dock:Update()
	Check(Near(dock.frame:GetBottom(), 13) and dock.frame:GetScale() == 1.5, "also scaled") -- 13 units of the bar's scale
	CheckGeometry(dock, entries, 3, "scaled")
	position.action.onClick()
	Check(dock.db.profile.x == 0 and dock.db.profile.y == -6 and dock.db.profile.scale == 1.5 and position.action.hidden(), "the place can be reset")

	-- In combat the bar keeps its form.
	StartCombat(game)
	dock.db.profile.scale, dock.db.profile.x = 1, 50
	dock:Update()
	Check(dock.frame:GetScale() == 1.5, "it does not move in combat")
	dock.db.profile.x = 0
	dock:Update()
	EndCombat(game)
	Check(dock.frame:GetScale() == 1 and Near(clock:GetLeft() + 33, screen / 2), "but afterwards, as it is wanted then")
	CheckGeometry(dock, entries, 3, "after a fight")

	-- ##### States and accent ########################################################################################
	local r, g, b = LUIm:GetAccent()
	Check(chat.on and chat.glow:IsShown() and chat.line.color[1] == r and chat.line.color[2] == g and chat.line.color[3] == b, "on: a line in the accent, with a glow")
	Check(chat.label.textColor[1] == 1 and chat.icon.color[1] == 1, "white")
	StartCombat(game)
	LUIm:SetAccentCustom(true)
	LUIm:SetAccentColor(0.1, 0.9, 0.7)
	Check(chat.line.color[2] == 0.9 and chat.glow.pieces[1].color[2] == 0.9 and clock.tint.color[2] == 0.9 and clock.tint.color[4] == 0.16, "a new accent is used at once, also in combat")
	EndCombat(game)
	ui.Enter(chat)
	Check(chat.hover:IsShown() and env.GameTooltip.lines[1] == "Chat", "lit under the mouse, with a tooltip")
	ui.Leave(chat)
	Check(not chat.hover:IsShown(), "only then")
	ui.Enter(group)
	Check(env.GameTooltip.lines[2]:find("party and raid"), "the group says what it is")
	ui.Leave(group)
	ui.Enter(clock)
	Check(env.GameTooltip.lines[2]:find("Click"), "and the clock what a click does")
	ui.Leave(clock)

	-- ##### Chat #####################################################################################################
	Press(game, dock, "chat")
	Check(not env.ChatFrame1:IsShown() and not env.ChatFrame3:IsShown() and not env.ChatFrame1Tab:IsShown() and not env.ChatFrame2Tab:IsShown()
		and not env.GeneralDockManager:IsShown(), "the chat windows and tabs are hidden")
	Check(env.ChatFrame1EditBox:IsShown(), "the box to type into stays")
	Check(client.saved[1] == true and client.saved[3] == true, "the game still remembers the windows as shown")
	Check(not chat.on and not chat.glow:IsShown() and chat.line.color[4] == 0.1 and chat.label.textColor[1] < 0.6, "off: gray, without glow")
	env.ChatFrame2:Show() -- the game chooses another tab
	env.GENERAL_CHAT_DOCK.selected = env.ChatFrame2
	Check(not env.ChatFrame2:IsShown(), "what the game shows meanwhile is hidden too")
	client.Whisper()
	Check(not env.ChatFrame5:IsShown() and not env.ChatFrame5Tab:IsShown(), "a new window too")
	Press(game, dock, "chat")
	Check(env.ChatFrame2:IsShown() and not env.ChatFrame1:IsShown() and env.ChatFrame3:IsShown() and env.ChatFrame5:IsShown(), "back, with the chosen window")
	Check(env.ChatFrame1Tab:IsShown() and env.GeneralDockManager:IsShown() and not env.ChatFrame4:IsShown() and not env.ChatFrame4Tab:IsShown(), "and what was closed stays closed")
	env.ChatFrame1:Show()
	env.ChatFrame1:Hide()
	Check(client.saved[1] == false, "the game's own hiding is left alone while the chat is shown")

	-- ##### Damage meter #############################################################################################
	Press(game, dock, "damage")
	Check(client.cvars.damageMeterEnabled == "0" and not damage.on, "the switch of the game is set")
	Press(game, dock, "damage")
	Check(client.cvars.damageMeterEnabled == "1" and damage.on, "and back")
	client.cvars.damageMeterEnabled = "0"
	ui.Fire("CVAR_UPDATE", "damageMeterEnabled", "0")
	Check(not damage.on, "a change in the settings of the game is shown")
	client.cvars.damageMeterEnabled = "1"
	ui.Fire("CVAR_UPDATE", "damageMeterEnabled", "1")

	-- ##### Group ####################################################################################################
	local function Hidden(key)
		for _, header in ipairs(unitframes.headers[key]) do
			if header.visibility ~= "hide" then return false end
		end
		return true
	end
	Check(unitframes.headers.party and not Hidden("party"), "the party frames are there")
	Press(game, dock, "group")
	Check(Hidden("party") and Hidden("raid") and not group.on, "it hides the group frames")
	Check(unitframes.db.profile.units.party.enabled and unitframes.db.profile.units.raid.enabled, "their settings stay")
	unitframes:Update()
	ui.Update(0)
	Check(Hidden("party"), "also after another update")
	Press(game, dock, "group")
	Check(not Hidden("party") and not Hidden("raid") and group.on, "and shows them again")

	ui.combat = true
	Press(game, dock, "group")
	Check(not group.on and not Hidden("party"), "in combat the button answers, the frames wait")
	game.EndCombat()
	ui.Update(0)
	Check(Hidden("party") and Hidden("raid"), "and follow afterwards")
	Press(game, dock, "group")

	StartCombat(game)
	Press(game, dock, "group")
	unitframes:SetEnabled(false)
	Check(group:IsShown() and not group.on, "without the unit frames the switch goes after the fight")
	Press(game, dock, "group")
	Check(not group.on, "until then it does nothing")
	EndCombat(game)
	Check(not group:IsShown(), "it is gone")
	CheckGeometry(dock, entries, 2, "without the unit frames")
	unitframes:SetEnabled(true)
	ui.Update(0)
	Check(group:IsShown() and group.on and not Hidden("party"), "what waited is dropped")

	StartCombat(game)
	Press(game, dock, "group")
	dock:SetEnabled(false)
	Check(not dock.frame:IsVisible() and dock.holder:IsShown(), "turned off in combat the bar goes at once, the protected buttons cannot")
	ui.Enter(dock.menuButtons.bags)
	Check(not env.GameTooltip.shown, "but they say nothing")
	EndCombat(game)
	Check(not dock.holder:IsShown() and container:IsShown(), "they go afterwards")
	Check(not Hidden("party") and not unitframes.groupsHidden, "and the dock takes its wish back")

	StartCombat(game)
	dock:SetEnabled(true)
	ui.Update(0)
	Check(dock.frame:IsVisible() and not dock.holder:IsShown() and container:IsShown(), "turned on in combat the bar is there, its menu follows")
	dock:SetEnabled(false)
	EndCombat(game)
	Check(not dock.frame:IsShown() and not dock.holder:IsShown() and container:IsShown(), "turned on and off in one fight: off")
	dock:SetEnabled(true)
	ui.Update(0)
	CheckGeometry(dock, entries, 3, "turned on again")

	-- ##### Clock click ##############################################################################################
	Press(game, dock, "damage")
	ui.Click(clock)
	ui.Update(0)
	Check(not chat.on and not damage.on and not group.on, "the clock hides all that is on")
	Check(not env.ChatFrame1Tab:IsShown() and Hidden("party") and client.cvars.damageMeterEnabled == "0", "really")
	ui.Click(clock)
	ui.Update(0)
	Check(chat.on and damage.on and group.on, "and shows all of it when nothing is on")

	-- ##### Off and on, profiles #####################################################################################
	ui.Click(clock)
	ui.Update(0)
	local sets = #client.set
	dock:SetEnabled(false)
	ui.Update(0)
	Check(not dock.frame:IsShown() and env.ChatFrame3:IsShown() and not Hidden("party"), "turned off, chat and group frames come back")
	Check(#client.set == sets, "the damage meter is the player's setting")
	Check(not dock.eventFrame.events and not dock.timer, "and costs nothing")
	env.ChatFrame3:Hide()
	env.ChatFrame3:Show()
	Check(env.ChatFrame3:IsShown(), "the chat is not watched any more")
	local children = #dock.frame.children
	dock:SetEnabled(true)
	ui.Update(0)
	Check(dock.frame:IsShown() and #dock.frame.children == children and dock.timer, "turned on again with the same frames")
	Check(not dock.frame.protected and dock.holder.protected, "the bar itself is not protected")

	LUIm.db:SetProfile("Other")
	dock.db.profile.x, dock.db.profile.scale, dock.db.profile.unlocked = 30, 1.2, true
	dock:Update()
	Check(overlay:IsShown(), "another profile, unlocked")
	LUIm.db:SetProfile("Default")
	ui.Update(0)
	Check(dock.frame:GetScale() == 1 and Near(dock.frame:GetLeft(), (screen - width) / 2) and not overlay:IsShown(), "another profile, another place")
	LUIm.db:SetProfile("Other")
	ui.Update(0)
	Check(dock.frame:GetScale() == 1.2 and overlay:IsShown(), "and back")

	Check(#ui.errors == 0, ui.errors[1])
end

-- ##### Saved settings ###############################################################################################
do
	-- `orientation` and `locked` are from the first version, before the release.
	for _, old in ipairs({{orientation = "VERTICAL", locked = false}, {orientation = "VERTICAL", locked = true}}) do
		old.x, old.y = -200, -500
		local game, dock = Start({forever = true, savedVariables = {profileKeys = {}, profiles = {Default = {}}, namespaces = {Dock = {profiles = {Default = old}}}}})
		local screen, height = game.env.UIParent:GetWidth(), game.env.UIParent:GetHeight()
		Check(Near(dock.clock:GetLeft() + 33, screen / 2 - 200) and Near(dock.frame:GetTop(), height - 500), "the dock is where it was left")
		CheckGeometry(dock, 11, 3, "old settings")
		Check(not dock.overlay and #game.ui.errors == 0, "locked, as everybody's")
	end
end

-- ##### Login in combat ##############################################################################################
for _, forever in ipairs({false, true}) do
	local game = Load({forever = forever})
	Client(game, {forever = forever})
	game.ui.combat = true
	game.Login()
	game.ui.Fire("PLAYER_ENTERING_WORLD")
	game.ui.Update(0)
	local dock = game.LUIm:GetModule("Dock")
	Check(dock.frame:IsVisible() and dock.clock.time:GetText() and #dock.menu > 0 and not dock.holder, "a login in combat: the bar without its menu buttons")
	Check(game.env.MicroMenuContainer:IsShown(), "so the menu of the game stays")
	game.ui.Click(dock.switches.damage)
	Check(not dock.switches.damage.on, "the switches work")
	EndCombat(game)
	CheckGeometry(dock, #dock.menu, 3, "after the fight")
	Check(not game.env.MicroMenuContainer:IsShown() and #game.ui.errors == 0, "all is there: " .. tostring(game.ui.errors[1]))
end

-- ##### Clock ########################################################################################################
do
	local game, dock, client = Start()
	local ui = game.ui
	local function Text() return dock.clock.time:GetText() end
	Check(Text() == "9:05", "realm time, 12 hours: " .. tostring(Text()))
	Check(dock.timer.delay == 11, "waits for the next minute of the server: " .. dock.timer.delay)
	client.clock.timeMgrUseMilitaryTime = true
	ui.Fire("CVAR_UPDATE", "timeMgrUseMilitaryTime", "1")
	Check(Text() == "09:05", "24 hours")
	client.clock.timeMgrUseLocalTime = true
	ui.Fire("CVAR_UPDATE", "timeMgrUseLocalTime", "1")
	Check(Text() == "21:47" and dock.timer.delay == 41, "local time: " .. tostring(Text()))
	client.clock.timeMgrUseMilitaryTime = false
	client.time.hour = 0
	dock:UpdateClock()
	Check(Text() == "12:47", "midnight")
	local first = dock.timer
	client.time.minute, client.time.second = 48, 1
	ui.Update(30)
	Check(Text() == "12:47", "not before its time")
	ui.Update(11)
	Check(Text() == "12:48" and dock.timer ~= first and dock.timer.delay == 60, "the next minute, and the next timer")
	Check(not dock.clock:GetScript("OnUpdate") and not dock.frame:GetScript("OnUpdate"), "no OnUpdate")
	local last = dock.timer
	dock:SetEnabled(false)
	Check(last.cancelled and not dock.timer, "the timer stops with the module")
	Check(#ui.errors == 0, ui.errors[1])
end

-- ##### Settings of the Look #########################################################################################
-- The rows of all sections by their names; a name that comes twice has a number behind it.
local function Rows(dock)
	local rows = {}
	for _, section in ipairs(dock:CreateSections()) do
		for _, row in ipairs(section.rows) do
			if row.name then rows[rows[row.name] and row.name .. " 2" or row.name] = row end
		end
	end
	return rows
end
do
	local game, dock, client = Start()
	local ui, frame, LUIm = game.ui, dock.frame, game.LUIm
	local rows, width = Rows(dock), dock.frame:GetWidth()

	-- The background.
	Check(rows["Background"].get() == 0.92 and frame.backdrop.fill.color[4] == 0.92 and frame.outline[1].color[4] == 1, "as dark as before by default")
	rows["Background"].set(0)
	Check(frame.backdrop.fill.color[4] == 0 and frame.outline[1].color[4] == 0 and frame.light.color[4] == 0, "without a background there is no edge either")
	rows["Background"].set(1)
	Check(frame.backdrop.fill.color[4] == 1 and frame.outline[1].color[4] == 1 and Near(frame.light.color[4], 0.07), "and all of it at the most")
	Check(dock.clock:IsVisible() and dock.clock.time:GetText() == "9:05", "what is on it stays")

	-- The clock.
	rows["Format of the time"].set("24")
	Check(dock.clock.time:GetText() == "09:05", "24 hours, whatever the game says")
	rows["Which time"].set("local")
	Check(dock.clock.time:GetText() == "21:47", "the time of the computer")
	rows["Format of the time"].set("12")
	Check(dock.clock.time:GetText() == "9:47", "12 hours")
	client.clock.timeMgrUseLocalTime, client.clock.timeMgrUseMilitaryTime = true, true
	rows["Which time"].set("realm")
	Check(dock.clock.time:GetText() == "9:05", "the time of the realm, although the game shows the other one")
	rows["Which time"].set("game")
	rows["Format of the time"].set("game")
	Check(dock.clock.time:GetText() == "21:47", "and as in the game again")

	-- Names of the switches.
	rows["Names of the switches"].set(false)
	local side = math.max(24 * #dock.menu, 30 * 3)
	Check(Near(frame:GetWidth(), 2 * side + 66), "without names it is narrower: " .. frame:GetWidth())
	for _, switch in ipairs(dock.shown) do
		Check(not switch.label:IsShown() and math.abs(switch.icon:GetLeft() + switch.icon:GetWidth() / 2 - switch:GetLeft() - switch:GetWidth() / 2) <= 1, "the icon is in the middle")
	end
	rows["Names of the switches"].set(true)
	Check(Near(frame:GetWidth(), width) and dock.switches.chat.label:IsShown(), "and as before")

	-- Which switches there are.
	Press(game, dock, "chat")
	Press(game, dock, "group")
	Check(not game.env.ChatFrame1:IsShown() and game.LUIm:GetModule("UnitFrames").groupsHidden, "chat and groups are hidden")
	Check(#rows["Switches"].items() == 3 and rows["Switches"].get("chat"), "all of them by default")
	rows["Switches"].set("chat", false)
	rows["Switches"].set("group", false)
	Check(#dock.shown == 1 and not dock.switches.chat:IsShown() and not rows["Switches"].get("chat"), "only the one that is left")
	Check(game.env.ChatFrame1:IsShown() and not game.LUIm:GetModule("UnitFrames").groupsHidden, "nothing stays hidden without a switch")
	rows["Switches"].set("damage", false)
	Check(#dock.shown == 0 and dock.clock:IsVisible(), "none at all")
	ui.Click(dock.clock)
	ui.Update(0)
	Check(game.env.ChatFrame1:IsShown() and #ui.errors == 0, "the clock switches nothing then: " .. tostring(ui.errors[1]))
	rows["Switches"].set("chat", true)
	Check(#dock.shown == 1 and dock.db.profile.switchesOff.chat == nil and dock.switches.chat.on, "one comes back")
	local section = dock:CreateSections()[2]
	Check(not section.action.hidden(), "the section can be set back")
	section.action.onClick()
	Check(#dock.shown == 3 and section.action.hidden() and next(dock.info.defaults.profile.switchesOff) == nil, "with all switches")
	rows["Switches"].set("group", false)
	Check(next(dock.info.defaults.profile.switchesOff) == nil and next(LUIm.GetInstalledSettings(dock).switchesOff) == nil, "a later change does not reach the defaults")
	rows["Switches"].set("damage", false)

	-- In a fight the switches wait.
	StartCombat(game)
	rows["Switches"].set("damage", true)
	rows["Names of the switches"].set(false)
	EndCombat(game)
	Check(#dock.shown == 2 and not dock.switches.damage.label:IsShown() and #ui.errors == 0, "after the fight")

	-- Another profile, and the module off.
	rows["Background"].set(0.5)
	rows["Format of the time"].set("24")
	LUIm.db:SetProfile("Other")
	ui.Update(0)
	Check(frame.backdrop.fill.color[4] == 0.92 and #dock.shown == 3 and dock.switches.chat.label:IsShown() and Near(frame:GetWidth(), width), "another profile has its own")
	LUIm.db:SetProfile("Default")
	ui.Update(0)
	Check(frame.backdrop.fill.color[4] == 0.5 and #dock.shown == 2, "and the first one kept them")
	dock:SetEnabled(false)
	rows["Background"].set(0.7)
	rows["Switches"].set("chat", false)
	rows["Names of the switches"].set(true)
	Check(not frame:IsVisible(), "settings do not bring back a dock that is off")
	dock:SetEnabled(true)
	ui.Update(0)
	Check(frame.backdrop.fill.color[4] == 0.7 and #dock.shown == 1 and #ui.errors == 0, "it has them when it is on again: " .. tostring(ui.errors[1]))
end

-- ##### A font that cannot be loaded #################################################################################
do
	local game = Load()
	Client(game, {})
	game.ui.brokenFonts[game.LUIm:GetMedia("font", "LUIm Noto Sans")] = true
	game.Login()
	local dock = game.LUIm:GetModule("Dock")
	Check(dock.switches.chat.label:GetFont() == game.env.STANDARD_TEXT_FONT and dock.clock.time:GetText() and #game.ui.errors == 0, "the font of the game is used")
end

-- ##### Missing features #############################################################################################
do
	local game, dock = Start({noMeter = true, noChat = true, noMenu = true})
	Check(not Switch(dock, "damage") and not Switch(dock, "chat") and Switch(dock, "group"), "no switch without its feature")
	CheckGeometry(dock, 1, 1, "only what there is")
	game.ui.Click(dock.clock)
	Check(not Switch(dock, "group").on, "the clock works with what there is")
	Check(#game.ui.errors == 0, game.ui.errors[1])
end
do
	local game, dock, client = Start()
	client.locked = true
	game.ui.Fire("PLAYER_LEVEL_CHANGED")
	Check(not Switch(dock, "damage"):IsShown(), "no switch while the game does not offer the meter")
	client.locked = false
	game.ui.Fire("PLAYER_LEVEL_CHANGED")
	Check(Switch(dock, "damage"):IsShown(), "there when it does")
end

-- ##### Threat meter #################################################################################################
-- Stand-ins with what LUIm calls of the two addons.
local function AddOmen(env)
	local window = env.CreateFrame("Frame", "OmenAnchor", env.UIParent)
	local omen = {calls = 0}
	function omen:Toggle(shown)
		self.calls = self.calls + 1
		if shown then window:Show() else window:Hide() end
	end
	env.Omen, env.OmenAnchor = omen, window
	return window, omen
end
local function AddForeverMeter(env)
	local window = env.CreateFrame("Frame", "ForeverMeterFrame", env.UIParent)
	local meter = {calls = 0}
	env.ForeverMeterFrame = window
	env.ForeverMeter_Toggle = function()
		meter.calls = meter.calls + 1
		window:SetShown(not window:IsShown())
	end
	return window, meter
end
local function StartWith(add, change)
	local game = Load()
	Client(game, {})
	local window, addon = add(game.env)
	if change then change(game.env, window, addon) end
	game.Login()
	game.ui.Update(0)
	return game, game.LUIm:GetModule("Dock"), window, addon
end
for _, add in ipairs({AddOmen, AddForeverMeter}) do
	local game, dock, window, addon = StartWith(add)
	local threat = Switch(dock, "threat")
	Check(threat and threat:IsShown() and threat.on, "a switch for the threat meter that is there")
	Check(#dock.shown == 4, "the fourth one")
	CheckGeometry(dock, #dock.menu, 4, "four switches")
	Check(addon.calls == 0, "nothing is changed at the login")
	Check(dock:CreateThreatRow(dock:CreateRows()).hidden(), "nothing to choose with one meter")
	Press(game, dock, "threat")
	Check(not window:IsShown() and not threat.on, "it hides the window")
	Press(game, dock, "threat")
	Check(window:IsShown() and threat.on, "and shows it again")
	window:Hide()
	Check(not threat.on, "it follows the window when the addon hides it")
	window:Show()
	Check(threat.on, "and when the addon shows it")
	StartCombat(game)
	Press(game, dock, "threat")
	Check(not window:IsShown() and not threat.on, "also in combat")
	EndCombat(game)
	dock:SetEnabled(false)
	Check(window:IsShown(), "without the dock the window it hid comes back")
	window:Hide()
	window:Show() -- the hooks stay while the module is off
	Check(#game.ui.errors == 0, game.ui.errors[1])
end
do
	local other, meter
	local game, dock, window, omen = StartWith(AddOmen, function(env) other, meter = AddForeverMeter(env) end)
	Press(game, dock, "threat")
	Check(not window:IsShown() and other:IsShown() and meter.calls == 0, "with both the switch is for Omen")
	local row = dock:CreateThreatRow(dock:CreateRows())
	Check(not row.hidden() and #row.items() == 2 and row.get() == "omen", "and there is a choice")
	row.set("forevermeter")
	Check(Switch(dock, "threat").on, "the switch shows the chosen one")
	Press(game, dock, "threat")
	Check(not other:IsShown() and meter.calls == 1 and omen.calls == 1, "and switches it")
	dock:SetEnabled(false)
	Check(window:IsShown() and other:IsShown(), "both come back without the dock")
	local sharing = dock.info.sharing
	Check(sharing.threatMeter("forevermeter") == "forevermeter" and not sharing.threatMeter("x"), "a profile text can only name a known one")
end
do
	local _, dock = StartWith(AddForeverMeter)
	dock.db.profile.threatMeter = "omen"
	dock:Update()
	Check(Switch(dock, "threat").on, "the one that is there, whatever is chosen")
end
do
	local game, dock, window = StartWith(AddOmen)
	Press(game, dock, "threat")
	window:Show()
	window:Hide() -- by the player, in the addon
	dock:SetEnabled(false)
	Check(not window:IsShown(), "what the player closed after the dock had hidden it stays closed")
end
do
	local game, dock, window, omen = StartWith(AddOmen, function(_, window) window:Hide() end)
	dock:SetEnabled(false)
	Check(not window:IsShown() and omen.calls == 0 and #game.ui.errors == 0, "a window the player closed stays closed")
end
do
	local _, dock = StartWith(AddOmen, function(_, window) window.protected = true end)
	Check(not Switch(dock, "threat"), "no switch for a protected window")
end
do
	local _, dock = StartWith(AddOmen, function(_, _, omen) omen.Toggle = false end)
	Check(not Switch(dock, "threat"), "no switch for an addon without the function")
end

-- ##### Notices of the game ##########################################################################################
-- A notice belongs to the screen and hangs from a button of the menu. Its functions keep what they are told in the frame, so LUIm may not call them.
local function AddNotices(game)
	local env, active = game.env, {}
	local inside = false -- a function of the game runs
	local tip = env.CreateFrame("Frame", nil, env.UIParent)
	tip:SetSize(226, 60)
	tip.Arrow = env.CreateFrame("Frame", nil, tip)
	tip.AnchorAndRotate = function(self, alignment)
		assert(inside, "AnchorAndRotate writes into the frame, only the game may call it")
		alignment = alignment or "BOTTOM"
		if self.applied == alignment then return end
		self:ClearAllPoints()
		self:SetPoint(alignment, self.relativeRegion, "TOP", 0, 20)
		self.applied = alignment
	end
	tip:Hide()
	env.HelpTip = {framePool = {EnumerateActive = function() return pairs(active) end}}
	env.HelpTip.Show = function(_, parent, info, region)
		inside = true
		tip:SetParent(parent)
		tip.info, tip.relativeRegion, tip.applied = info, region, nil
		active[tip] = true
		tip:AnchorAndRotate()
		tip:Show()
		inside = false
	end
	function game.CloseTip() tip.info, active[tip] = nil, nil tip:ClearAllPoints() tip:Hide() end
	function game.UpdateTip(alignment) inside = true tip:AnchorAndRotate(alignment) inside = false end
	return tip
end
for _, forever in ipairs({false, true}) do
	local game = Load({forever = forever})
	Client(game, {forever = forever})
	local env, ui, tip = game.env, game.ui, AddNotices(game)
	game.Login()
	env.MainMenuBarBackpackButton:SetPoint("BOTTOM", env.UIParent, "BOTTOM", 0, 0)
	env.CharacterMicroButton:SetPoint("BOTTOM", env.UIParent, "BOTTOM", 0, 0)
	-- It can be there before the menu of the game is hidden.
	env.HelpTip:Show(env.UIParent, {text = "Talents"}, env.PlayerSpellsMicroButton)
	ui.Update(0)
	local dock = game.LUIm:GetModule("Dock")
	local cell = dock.menuCells[forever and "TalentMicroButton" or "PlayerSpellsMicroButton"]
	local function At(what, why)
		local _, region = tip:GetPoint(1)
		Check(region == what, why .. ": " .. tostring(region and region:GetName()))
	end
	Check(env.PlayerSpellsMicroButton:IsVisible() == forever, "in Forever that button is not in the menu, but it has no place either")
	At(cell, "a notice about talents is at the icon of the dock")
	Check(tip:GetTop() < cell:GetBottom() and tip:GetBottom() > 0 and tip:GetLeft() >= 0, "below it, as the dock is at the top")
	local arrow
	for _, frame in ipairs(ui.frames) do
		for _, region in ipairs(frame.parent == tip and frame.regions or {}) do if region:GetTexture() == "Interface\\TalentFrame\\TalentFrame-Parts" then arrow = region end end
	end
	local middle = (cell:GetLeft() + cell:GetRight()) / 2
	Check(arrow:IsVisible() and Near((arrow:GetLeft() + arrow:GetRight()) / 2, middle) and arrow:GetTop() <= cell:GetBottom() and tip.Arrow:GetAlpha() == 0, "with an arrow of LUIm that points at it")
	game.UpdateTip("BOTTOMRIGHT")
	At(cell, "it stays there when the game places it anew")
	game.CloseTip()

	env.HelpTip:Show(env.UIParent, {text = "Bank"}, env.MainMenuBarBackpackButton)
	At(env.MainMenuBarBackpackButton, "a notice at something that can be seen is left alone")
	Check(tip.Arrow:GetAlpha() == 1 and not arrow:IsShown(), "with its own arrow")
	game.CloseTip()

	env.HelpTip:Show(env.UIParent, {text = "Guild"}, env.GuildMicroButton)
	At(dock.menuCells.GuildMicroButton, "the other notices of the menu too")
	Check(tip:GetLeft() >= 0 and tip:GetRight() <= env.UIParent:GetWidth(), "on the screen")
	dock.db.profile.x, dock.db.profile.y = -5000, -5000
	dock:Update()
	ui.Update(0)
	game.CloseTip()
	env.HelpTip:Show(env.UIParent, {text = "Guild"}, env.CharacterMicroButton)
	Check(tip:GetBottom() > dock.menuCells.CharacterMicroButton:GetTop() and tip:GetLeft() >= 0, "above the icon when the dock is at the bottom, and never beyond the side")
	Check(Near((arrow:GetLeft() + arrow:GetRight()) / 2, dock.menuCells.CharacterMicroButton:GetLeft() + 12), "the arrow points at the icon all the same")
	env.MicroMenuContainer:Show() -- in a vehicle the menu can be seen
	game.UpdateTip()
	At(env.CharacterMicroButton, "it goes back when the button of the game can be seen")
	Check(tip.Arrow:GetAlpha() == 1 and not arrow:IsShown(), "with the arrow of the game")
	env.MicroMenuContainer:Hide()
	game.UpdateTip()
	At(dock.menuCells.CharacterMicroButton, "and to the dock again")
	dock:SetEnabled(false)
	ui.Update(0)
	At(env.CharacterMicroButton, "without the dock it is where the game puts it")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

-- ##### Pointers of the tutorials ####################################################################################
-- They say the same about talents when tutorials are on. The game places one once, shows a second arrow later, and hides it with its button.
for _, forever in ipairs({false, true}) do
	local game = Load({forever = forever})
	Client(game, {forever = forever})
	local env, ui = game.env, game.ui
	local places = {UP = {"BOTTOM", 0, -23}, DOWN = {"TOP", 0, 23}, LEFT = {"RIGHT", 23, 0}, RIGHT = {"LEFT", -23, 0}}
	local pointer = env.CreateFrame("Frame", "TutorialPointerFrame_1", env.UIParent)
	pointer:SetSize(75, 75)
	pointer.Content = env.CreateFrame("Frame", nil, pointer)
	pointer.Content:SetSize(240, 60)
	for direction, place in pairs(places) do
		for i = 1, 2 do
			local arrow = env.CreateFrame("Frame", nil, pointer)
			arrow:SetSize(64, 64)
			arrow:SetPoint(place[1], pointer, place[1], place[2], place[3])
			arrow:Hide()
			arrow.Anim = arrow:CreateAnimationGroup()
			pointer["Arrow_" .. direction .. i] = arrow
		end
	end
	local tutorials = {InUseFrames = {}}
	function tutorials:Show(_, direction, target)
		pointer.currentTarget = target
		pointer:ClearAllPoints()
		pointer:SetPoint("BOTTOM", target, "TOP", 0, 10)
		pointer.Content:ClearAllPoints()
		pointer.Content:SetPoint("BOTTOM", pointer, "TOP", 0, -5)
		pointer["Arrow_" .. direction .. 1]:Show()
		pointer:Show()
		self.InUseFrames[1] = pointer
	end
	local function Retire()
		tutorials.InUseFrames[1] = nil
		pointer:Hide()
		pointer.currentTarget = nil
		for direction in pairs(places) do for i = 1, 2 do pointer["Arrow_" .. direction .. i]:Hide() end end
		ui.Update(0)
	end
	env.TutorialPointerFrame = tutorials
	local button = env[forever and "TalentMicroButton" or "PlayerSpellsMicroButton"]
	button:SetPoint("BOTTOM", env.UIParent, "BOTTOM", 0, 0)
	env.MainMenuBarBackpackButton:SetPoint("BOTTOM", env.UIParent, "BOTTOM", 0, 0)
	game.Login()
	tutorials:Show("Talents", "DOWN", env.PlayerSpellsMicroButton) -- before the menu of the game is hidden
	pointer:Hide() -- with its button
	ui.Update(0)
	local dock = game.LUIm:GetModule("Dock")
	local cell = dock.menuCells[button:GetName()]
	local function At(what, why)
		local _, region = pointer:GetPoint(1)
		Check(region == what, why .. ": " .. tostring(region and region:GetName()))
	end
	At(cell, "a pointer at the talents is at the icon of the dock")
	Check(pointer:IsVisible() and pointer:GetTop() <= cell:GetBottom() and pointer.Content:GetTop() <= pointer:GetBottom() + 5, "seen, below the icon, the text below the arrow")
	Check(pointer.Arrow_UP1:IsShown() and pointer.Arrow_UP1:GetNumPoints() == 1, "its arrow points up at the icon")
	Check(pointer.Arrow_DOWN1:GetNumPoints() == 0 and pointer.Arrow_DOWN2:GetNumPoints() == 0, "the arrows of the game have no place, also the one that comes later")
	Retire()
	Check(not pointer:IsShown(), "what the game puts away stays away")
	Check(pointer.Arrow_DOWN1:GetNumPoints() == 1 and select(2, pointer:GetPoint(1)) ~= cell, "and is as the game made it")

	tutorials:Show("Bags", "DOWN", env.MainMenuBarBackpackButton)
	At(env.MainMenuBarBackpackButton, "a pointer at something that can be seen is left alone")
	Check(pointer.Arrow_DOWN1:IsShown() and pointer.Arrow_DOWN1:GetNumPoints() == 1 and not pointer.Arrow_UP1:IsShown(), "with its own arrow")
	Retire()

	tutorials:Show("Talents", "DOWN", button)
	At(cell, "again at the dock")
	env.MicroMenuContainer:Show() -- in a vehicle: the game shows the pointer with its button
	pointer:Hide()
	pointer:Show()
	At(button, "it goes back when the button of the game can be seen")
	Check(pointer.Arrow_DOWN1:GetNumPoints() == 1 and not pointer.Arrow_UP1:IsShown(), "with the arrow of the game")
	env.MicroMenuContainer:Hide()
	pointer:Hide()
	ui.Update(0)
	At(cell, "and to the dock again")
	Check(pointer:IsVisible(), "where it can be seen")
	dock.db.profile.x, dock.db.profile.y = -5000, -5000
	dock:Update()
	ui.Update(0)
	Retire()
	tutorials:Show("Talents", "DOWN", button)
	Check(pointer:GetBottom() >= cell:GetTop() and pointer.Arrow_DOWN1:IsShown() and pointer.Arrow_DOWN1:GetNumPoints() == 1 and not pointer.Arrow_UP1:IsShown(),
		"above the icon with the arrow of the game when the dock is at the bottom")
	dock:SetEnabled(false)
	ui.Update(0)
	At(button, "without the dock it is where the game puts it")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

-- ##### Textures #####################################################################################################
do
	local LUIm = Start().LUIm
	local function CheckTexture(path, width, height)
		local file = io.open(((path or ""):gsub("^Interface\\AddOns\\LUIm\\", ""):gsub("\\", "/")), "rb")
		Check(file, "leads to a file: " .. tostring(path))
		local data = file:read("*a")
		file:close()
		Check(data:byte(3) == 2 and data:byte(17) == 32, path .. " is an uncompressed TGA with alpha")
		Check(data:byte(13) + data:byte(14) * 256 == width and data:byte(15) + data:byte(16) * 256 == height, path .. " has its size")
		Check(#data == 18 + width * height * 4, path .. " is complete")
	end
	CheckTexture(LUIm:GetMedia("border", "LUIm Neon"), 128, 16)
	local count = 0
	for _, forever in ipairs({false, true}) do
		local _, dock = Start({forever = forever})
		for _, cells in ipairs({dock.menu, dock.shown}) do
			for _, cell in ipairs(cells) do
				CheckTexture(cell.icon:GetTexture() .. ".tga", 32, 32)
				count = count + 1
			end
		end
	end
	Check(count == 13 + 11 + 6, "every icon was looked at")
end

print("Dock checks passed: " .. passed)
