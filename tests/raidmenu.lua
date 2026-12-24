-- Run from the repository root with Lua 5.1: the menu for groups. The group, the secure buttons and the raid manager of the game are stand-ins. The one of the
-- frames in ouf.lua fails when something protected is changed in combat.
local passed = 0
local function Check(value, why) assert(value, why) passed = passed + 1 end
local Load = dofile("tests/fixtures/addon.lua")

-- options.profile: settings; options.group: what the player is in from the start; options.bare: a client without anything the menu asks for
local function Start(options)
	options = options or {}
	local game = Load({files = false, forever = options.forever, width = options.width or 1365, height = options.height or 768, savedVariables = {profileKeys = {["Player - Realm"] = "Default"},
		profiles = {Default = {layout = "lui", modules = options.modules}}, namespaces = {RaidMenu = {profiles = {Default = options.profile}}}}})
	local env, ui = game.env, game.ui
	local group = options.group or {}
	local log = {}
	game.group, game.now = group, 100
	local function Log(name) return function(...) log[#log + 1] = table.concat({name, ...}, " ") end end
	function game.Took()
		local all = table.concat(log, ", ")
		for i = #log, 1, -1 do log[i] = nil end
		return all
	end
	env.GetTime = function() return game.now end
	env.SOUNDKIT, env.PlaySound = {}, function() end
	for i, name in ipairs({"Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull"}) do env["RAID_TARGET_" .. i] = name end
	if options.bare then return game end

	env.LE_PARTY_CATEGORY_HOME, env.LE_PARTY_CATEGORY_INSTANCE = 1, 2
	env.IsInGroup = function(category)
		if category == 2 then return group.instance == true end
		return group.size ~= nil
	end
	env.IsInRaid = function() return group.raid == true end
	env.UnitIsGroupLeader = function() if group.secret then return game.SECRET end return group.leader == true end
	env.UnitIsGroupAssistant = function() return group.assistant == true end
	env.HasLFGRestrictions = function() return group.restricted == true end
	env.UnitInBattleground = function() return group.battleground end
	env.IsEveryoneAssistant = function() return group.everyone == true end
	env.PlaceRaidMarker = function() error("only the game may do this") end
	env.SetRaidTarget = env.PlaceRaidMarker
	env.IsRaidMarkerSystemEnabled = function() return options.noGround ~= true end
	env.PartyUtil = {CanLeaveInstance = function() return group.instance == true and not group.battleground end}
	local function Calm(name) return function(...) assert(not ui.combat, name .. " in combat") Log(name)(...) end end
	env.C_PartyInfo = {
		AllowedToDoPartyConversion = function(toRaid) return toRaid or group.size <= 5 end,
		ConvertToRaid = Calm("raid"), ConvertToParty = Calm("party"), LeaveParty = Log("leave"),
	}

	-- ##### The raid manager
	local manager = env.CreateFrame("Frame", "CompactRaidFrameManager", env.UIParent)
	manager.displayFrame = {}
	for key, name in pairs({readyCheckButton = "ready", rolePollButton = "roles", countdownButton = "countdown", everyoneIsAssistButton = "everyone"}) do
		local button = env.CreateFrame("Button", nil, manager)
		button:SetScript("OnClick", Log(name) and function() Log(name)() end)
		manager.displayFrame[key] = button
	end
	local leave = env.CreateFrame("Button", "CompactRaidFrameManagerLeaveInstanceGroupButton", manager)
	leave:SetScript("OnClick", function() Log("leave instance")() end)
	leave:Disable() -- as the game leaves it while it cannot be seen
	manager:Hide()
	local hide = manager.Hide
	manager.Hide = function(self)
		assert(not ui.combat, "the raid manager was hidden in combat")
		hide(self)
	end
	-- The game can do this at any time.
	function game.Drive()
		local frame = env.LUImRaidMenu
		if not frame or not frame.driver then return end
		local fighting = ui.combat
		ui.combat = false
		frame:SetShown(frame.driver == "show" or group.size ~= nil)
		ui.combat = fighting
	end
	local Register = env.RegisterAttributeDriver
	env.RegisterAttributeDriver = function(frame, name, condition)
		assert(not ui.combat and name == "state-visibility", "a driver in combat")
		Register(frame, name, condition)
		game.Drive()
	end
	env.CompactRaidFrameManager_UpdateShown = function() manager:SetShown(group.size ~= nil) end
	game.manager = manager
	return game
end

local function Login(options)
	local game = Start(options)
	local env, ui = game.env, game.ui
	game.LoadAddon()
	game.Login()
	ui.Update(1)
	Check(#ui.errors == 0, "it starts: " .. tostring(ui.errors[1]))
	local module = game.LUIm:GetModule("RaidMenu")
	game.module, game.settings = module, module.db.profile

	--- Another group. The game's manager hears of it first or last, that is open.
	function game.Join(group)
		for key in pairs(game.group) do game.group[key] = nil end
		for key, value in pairs(group) do game.group[key] = value end
		env.CompactRaidFrameManager_UpdateShown()
		game.Drive()
		ui.Fire("GROUP_ROSTER_UPDATE")
	end
	function game.Fight()
		ui.Fire("PLAYER_REGEN_DISABLED")
		ui.combat = true
	end
	--- What can be seen in the menu: how many signs, how many marks on the ground, and the commands.
	function game.Seen()
		local menu, texts = module.menu, {}
		local function Count(cells)
			local count = 0
			for _, cell in ipairs(cells) do if cell:IsShown() then count = count + 1 end end
			return count
		end
		for _, cell in ipairs(menu.commands) do if cell:IsShown() then texts[#texts + 1] = cell.label:GetText() end end
		return Count(menu.targets) .. " " .. Count(menu.ground) .. " " .. table.concat(texts, ",")
	end
	function game.Command(id)
		for _, cell in ipairs(module.menu.commands) do if cell.command.id == id then return cell end end
	end
	return game
end

-- How the game finds what a secure button does: for the mouse button first, then for all.
local function Resolve(cell, name, button)
	local number = button == "RightButton" and "2" or "1"
	return cell.attributes["*" .. name .. number] or cell.attributes[name]
end
local function Does(cell, button)
	return table.concat({tostring(Resolve(cell, "type", button)), tostring(Resolve(cell, "action", button)), tostring(Resolve(cell, "marker", button)), tostring(Resolve(cell, "unit", button))}, " ")
end

local PARTY = "9 9 Leave"
local LEADER = "9 9 Ready Check,Roles,Countdown,To Raid,Leave"

for _, forever in ipairs({false, true}) do
	-- ##### Rights #################################################################################################
	local game = Login({forever = forever})
	local module, ui, LUIm = game.module, game.ui, game.LUIm
	Check(module.frame.driver == "[group] show; hide", "the game shows it in a group and hides it otherwise, also in a fight")
	Check(not module.menu:IsShown() and module.handle:IsShown(), "folded at first")
	Check(game.Seen() == PARTY, "alone it is ready for a party: " .. game.Seen())
	for _, case in ipairs({
		{PARTY, size = 3},
		{LEADER, size = 3, leader = true},
		{"0 0 Leave", size = 12, raid = true},
		{"9 9 Ready Check,Roles,Countdown,Leave", size = 12, raid = true, assistant = true},
		{"9 9 Ready Check,Roles,Countdown,All Assist,Leave", size = 12, raid = true, leader = true},
		{"9 9 Ready Check,Roles,Countdown,To Party,All Assist,Leave", size = 4, raid = true, leader = true},
		{"9 9 Ready Check,Countdown,To Raid,Leave", size = 4, leader = true, restricted = true},
		{"9 9 Ready Check,Countdown", size = 5, leader = true, restricted = true, instance = true},
		{"9 9 Ready Check,Countdown,All Assist", size = 12, raid = true, leader = true, instance = true, battleground = 1},
		{PARTY, size = 3, leader = true, secret = true},
	}) do
		game.Join(case)
		Check(game.Seen() == case[1], "what the player may do: " .. case[1] .. ", not " .. game.Seen())
	end

	-- ##### Marks ##################################################################################################
	local menu = module.menu
	Check(Does(menu.targets[1], "LeftButton") == "raidtarget toggle 8 target" and Does(menu.targets[1], "RightButton") == "raidtarget clear 8 target", "the skull is first: " .. Does(menu.targets[1]))
	Check(Does(menu.targets[8], "LeftButton") == "raidtarget toggle 1 target", "the star is last")
	Check(Does(menu.targets[9], "LeftButton") == "raidtarget clear nil target" and Does(menu.targets[9], "RightButton") == "raidtarget clear-all nil target", "no sign")
	Check(Does(menu.ground[1], "LeftButton") == "worldmarker toggle 8 nil" and Does(menu.ground[1], "RightButton") == "worldmarker clear 8 nil", "the white one on the ground")
	Check(Does(menu.ground[9], "LeftButton") == "worldmarker clear nil nil" and Does(menu.ground[9], "RightButton") == "worldmarker clear nil nil", "all of the ground")
	local signs, grounds = {}, {}
	for i = 1, 8 do signs[menu.targets[i].attributes.marker], grounds[menu.ground[i].attributes.marker] = true, true end
	Check(#signs == 8 and #grounds == 8, "every sign and every color is there once")
	for _, cells in ipairs({menu.targets, menu.ground, menu.commands}) do
		for _, cell in ipairs(cells) do Check(cell.attributes.useOnKeyDown == false, "it acts on the release, whatever the player's setting is") end
	end

	-- ##### Commands ###############################################################################################
	game.Join({size = 4, raid = true, leader = true})
	ui.Click(module.handle)
	Check(game.Took() == "", "nothing happens without a click")
	for _, case in ipairs({{"ready", "ready"}, {"roles", "roles"}, {"countdown", "countdown"}, {"assistants", "everyone"}, {"convert", "party"}}) do
		ui.Click(game.Command(case[1]))
		local took = game.Took()
		Check(took == case[2], case[1] .. ": " .. took)
	end
	game.Join({size = 4, leader = true})
	ui.Click(game.Command("convert"))
	Check(game.Took() == "raid", "a party becomes a raid")
	game.Join({size = 4, raid = true, leader = true, everyone = true})
	Check(game.Command("assistants").on:IsShown(), "everybody is an assistant")
	game.group.everyone = false
	ui.Fire("PARTY_LEADER_CHANGED")
	Check(not game.Command("assistants").on:IsShown(), "and not any more")

	-- ##### Leaving
	local leave = game.Command("leave")
	ui.Click(leave)
	Check(game.Took() == "" and leave.label:GetText() == "Click Again", "the first click asks")
	game.now = game.now + 0.2
	ui.Click(leave)
	Check(game.Took() == "", "a double click is not an answer")
	game.now = game.now + 1
	ui.Click(leave)
	Check(game.Took() == "leave 1" and leave.label:GetText() == "Leave", "the second click leaves the own group")
	ui.Click(leave)
	ui.Update(6)
	Check(leave.label:GetText() == "Leave", "the question goes away")
	game.now = game.now + 6
	ui.Click(leave)
	Check(game.Took() == "" and leave.label:GetText() == "Click Again", "and is asked again")
	game.now = game.now + 1
	for key in pairs(game.group) do game.group[key] = nil end
	ui.Click(leave)
	Check(game.Took() == "", "there is no group to leave any more")
	game.Join({size = 5, instance = true})
	Check(not leave:IsShown(), "the group of an instance is left in the way of the game")
	Check(not game.env.CompactRaidFrameManagerLeaveInstanceGroupButton:IsEnabled(), "and its button stays as the game has it")

	-- ##### In a fight #############################################################################################
	game.Join({size = 4, leader = true})
	game.Fight()
	ui.Click(module.handle)
	Check(game.settings.unfolded and menu:IsShown(), "it is not folded in a fight")
	ui.Enter(module.handle)
	ui.Leave(module.handle)
	game.Join({size = 12, raid = true})
	Check(#ui.errors == 0 and game.Seen() == LEADER, "a new rank in a fight: " .. tostring(ui.errors[1]))
	ui.Click(game.Command("convert"))
	Check(game.Took() == "", "no change between party and raid in a fight")
	module.info.preview.set(module, true)
	Check(module.info.preview.isShown(module), "it can be asked for")
	module.info.preview.set(module, false)
	Check(not module.info.preview.isShown(module), "and taken back")
	LUIm.callbacks:Fire("ColorsChanged")
	game.EndCombat()
	ui.Update(1)
	Check(#ui.errors == 0 and game.Seen() == "0 0 Leave", "it is there after the fight: " .. tostring(ui.errors[1]))

	-- ##### Handle and place #######################################################################################
	game.Join({size = 4, leader = true})
	ui.Click(module.handle)
	Check(not game.settings.unfolded and not menu:IsShown(), "a click folds it")
	game.Fight()
	ui.Click(module.handle)
	Check(not game.settings.unfolded and not menu:IsShown(), "nor is it unfolded in a fight")
	game.EndCombat()
	ui.Click(module.handle)
	Check(game.settings.unfolded and menu:IsShown(), "another one unfolds it")
	local handle = module.handle
	Check(menu:GetLeft() > handle:GetRight() and menu:GetTop() == handle:GetTop(), "beside the handle")
	for _, area in ipairs(LUIm:GetAreas(function() return true end, function(other) return LUIm:GetLayoutSettings(other, "lui") end)) do
		if area.title ~= "Group Menu" then
			Check(area.left >= menu:GetRight() or area.right <= handle:GetLeft() or area.bottom >= menu:GetTop() or area.top <= menu:GetBottom(), "the unfolded menu is free of " .. area.title)
		end
	end
	game.Join({size = 4, raid = true, leader = true})
	for _, cells in ipairs({menu.targets, menu.ground, menu.commands}) do
		for _, cell in ipairs(cells) do
			Check(cell:GetLeft() >= menu:GetLeft() + 8 and cell:GetRight() <= menu:GetRight() - 7.99 and cell:GetBottom() >= menu:GetBottom() + 7.99, "everything is inside")
			Check(ui.GetTarget(module.frame, cell:GetLeft() + 5, cell:GetBottom() + 5) == cell, "and gets its clicks")
		end
	end
	game.env.UIParent.shown = true
	ui.Drag(module.frame, handle:GetLeft() + 10, handle:GetBottom() + 10, 900, -500)
	Check(game.settings.x == 906 and game.settings.y == -506 and handle:GetLeft() == 906, "the handle is dragged: " .. game.settings.x)
	ui.Run(handle, "OnClick", "LeftButton") -- the client sends it when the button comes up over the handle
	Check(menu:IsShown(), "which is no click")
	Check(menu:GetRight() < handle:GetLeft() and menu:GetBottom() == handle:GetBottom(), "now the menu is on the other side")
	ui.Drag(module.frame, menu:GetLeft() + 3, menu:GetBottom() + 3, 10, 0)
	Check(game.settings.x == 916, "so is an empty place of the menu")
	game.settings.locked = true
	ui.Drag(module.frame, handle:GetLeft() + 10, handle:GetBottom() + 10, 50, 0)
	Check(game.settings.x == 916, "not while it is locked")
	game.Fight()
	game.settings.locked = false
	ui.Drag(module.frame, handle:GetLeft() + 10, handle:GetBottom() + 10, 50, 0)
	Check(game.settings.x == 916 and #ui.errors == 0, "nor in a fight")
	game.EndCombat()

	-- ##### Settings ###############################################################################################
	local function Set(key, value) game.settings[key] = value module:Update() end
	Set("targets", false)
	Check(game.Seen():find("^0 9 ") and menu.ground[1]:GetTop() == menu:GetTop() - 8, "without signs for the target")
	Set("ground", false)
	Set("commands", false)
	Check(not menu:IsShown(), "there is no empty menu")
	Set("commands", true)
	Check(menu:IsShown() and menu:GetWidth() < 260, "only commands")
	module:SetPreview(true)
	Check(module.frame.driver == "show" and not module:IsPreview(), "in a group the preview changes nothing")
	game.Join({})
	Check(module:IsPreview() and game.Seen() == "0 0 Ready Check,Roles,Countdown,To Party,All Assist,Leave", "without a group it shows everything")
	for _, cell in ipairs(menu.commands) do ui.Click(cell) game.now = game.now + 1 ui.Click(cell) end
	Check(game.Took() == "", "and does nothing")
	game.Fight()
	Check(module.frame.driver == "[group] show; hide" and not module.previewing and game.Command("ready").attributes.type == "click", "a fight ends the preview before it begins")
	game.Join({size = 12, raid = true, leader = true, everyone = true})
	Check(game.Command("assistants").on:IsShown(), "what is on is painted in a fight too")
	game.EndCombat()
	game.Join({})

	-- ##### Look ###################################################################################################
	game.Join({size = 4, leader = true})
	local function Fill(frame) return frame.backdrop.fill.color[4] end
	ui.Leave(module.handle)
	Check(menu:IsShown() and Fill(menu) == 1 and module.handle.neon.lines.top:IsShown() and not menu.neon.lines.bottom:IsShown() and module.handle:GetAlpha() == 1, "the look is as it was")
	Set("opacity", 0)
	Check(Fill(menu) == 0 and Fill(module.handle) == 0, "no background")
	Set("opacity", 0.5)
	Check(Fill(menu) == 0.5, "a half one")
	Set("opacity", 1)
	Set("neon", "both")
	Check(menu.neon.lines.bottom:IsShown() and module.handle.neon.lines.bottom:IsShown(), "lines at both sides")
	Set("neon", "none")
	Check(not menu.neon.lines.top:IsShown(), "and without them")
	Set("neon", "top")
	Set("handleAlpha", 0)
	Check(module.handle:GetAlpha() == 1, "beside the unfolded menu the handle is seen")
	Set("unfolded", false)
	Check(module.handle:GetAlpha() == 0, "folded it is not")
	game.Fight()
	ui.Enter(module.handle)
	Check(module.handle:GetAlpha() == 1, "until the mouse is over it, in a fight too")
	ui.Leave(module.handle)
	Check(module.handle:GetAlpha() == 0, "and not any more after that")
	game.EndCombat()
	Set("handleAlpha", 0.4)
	Check(module.handle:GetAlpha() == 0.4, "faint")
	Set("handleAlpha", 1)
	local tooltip = game.env.GameTooltip
	tooltip:Hide()
	Set("tooltips", false)
	ui.Enter(module.handle)
	Check(not tooltip:IsShown(), "without tooltips")
	ui.Leave(module.handle)
	Set("tooltips", true)
	ui.Enter(module.handle)
	Check(tooltip:IsShown(), "and with them")
	ui.Leave(module.handle)
	Set("unfolded", true)
	game.Join({})

	-- ##### The raid manager of the game ###########################################################################
	local manager = game.manager
	game.Join({size = 4})
	Check(manager:IsShown(), "it is left alone")
	Set("hideGameManager", true)
	Check(not manager:IsShown(), "hidden on request")
	game.Join({size = 5})
	Check(not manager:IsShown(), "it stays hidden when the group changes")
	game.Join({})
	game.Fight()
	game.Join({size = 5})
	Check(manager:IsShown() and #ui.errors == 0, "in a fight it is there")
	game.EndCombat()
	Check(not manager:IsShown(), "until the fight is over")
	module:SetEnabled(false)
	Check(manager:IsShown() and module.frame.driver == nil and not module.frame:IsShown(), "turned off, the game has its own back")
	game.Join({size = 4})
	Check(manager:IsShown(), "and keeps it")
	module:SetEnabled(true)
	Check(not manager:IsShown() and module.frame.driver ~= nil, "on again")
	game.Fight()
	module:SetEnabled(false)
	Check(module.frame.driver ~= nil, "turned off in a fight it waits")
	module:SetEnabled(true)
	game.EndCombat()
	Check(module.frame.driver ~= nil and not manager:IsShown(), "and is on after it, as it was wanted last")
	Set("hideGameManager", false)
	Check(manager:IsShown(), "back at once")
	game.Join({})
	Set("hideGameManager", true)
	game.Fight()
	Set("hideGameManager", false)
	game.Join({size = 5})
	game.EndCombat()
	Check(manager:IsShown(), "given back after a fight as the game wants it by then")
	Check(#ui.errors == 0 and game.Took() == "", "no errors, and nothing was done without a click: " .. tostring(ui.errors[1]))
end

-- ##### Other clients ##############################################################################################
do
	local game = Login({noGround = true, group = {size = 3}})
	Check(game.Seen() == "9 0 Leave", "a client without marks on the ground")
	game = Login({bare = true, profile = {unfolded = true, hideGameManager = true}})
	Check(game.module.menu:IsShown() and game.Seen() == "9 0 Leave", "a client that has nothing of it: " .. game.Seen())
	game = Login({modules = {RaidMenu = false}})
	Check(not game.module.frame, "a module that is off makes nothing")
end

-- ##### Values nobody planned for ####################################################################################
for _, screen in ipairs({{1365, 768}, {1024, 768}}) do
	local game = Login({width = screen[1], height = screen[2], group = {size = 12, raid = true, leader = true}, profile = {unfolded = true}})
	local module, settings, parent = game.module, game.settings, game.env.UIParent
	local function CheckMenu(why)
		for name, frame in pairs({handle = module.handle, menu = module.menu}) do
			if frame:IsShown() then
				local left, bottom, right, top = game.LUIm.GetArea(frame)
				Check(left >= -0.01 and bottom >= -0.01 and right <= parent:GetWidth() + 0.01 and top <= parent:GetHeight() + 0.01, why .. ": it is on the screen: " .. name)
			end
		end
		if not module.menu:IsShown() then return end
		local left, _, right = game.LUIm.GetArea(module.handle)
		local from, _, to = game.LUIm.GetArea(module.menu)
		Check(from >= right or to <= left, why .. ": the menu is beside the handle")
	end
	CheckMenu("by default")
	Check(module.menu:GetScale() == 1, "as large as the handle")
	dofile("tests/fixtures/sweep.lua")(game.ui, Check, module:CreateSections(), function() return {frame = module.frame} end, CheckMenu)
	for _, key in ipairs({"targets", "ground", "commands", "unfolded"}) do settings[key] = true end
	for _, scale in ipairs({0.5, 1, 2}) do
		for _, point in ipairs({"TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT"}) do
			for _, x in ipairs({-60, 0, 60}) do
				settings.scale, settings.point, settings.x, settings.y = scale, point, x, 0
				module:Update()
				CheckMenu(("scale %.1f, %s, %d"):format(scale, point, x))
			end
		end
	end
	local unfolded
	for _, section in ipairs(module:CreateSections()) do if section.title == "Use" then unfolded = section.rows[1] end end
	Check(not unfolded.disabled(), "there is something to unfold")
	settings.targets, settings.ground, settings.commands = false, false, false
	Check(unfolded.disabled(), "and now nothing")
	Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
end

print(("Group menu checks passed: %d"):format(passed))
