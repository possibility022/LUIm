-- Run from the repository root with Lua 5.1: the layout LUIm makes in the Edit Mode for the damage meter. The game is a stand-in that counts, copies
-- and saves layouts as its interface code does. No layout of the player may ever change, whatever goes wrong.
local passed = 0
local function Check(value, why) assert(value, why) passed = passed + 1 end
local Load = dofile("tests/fixtures/addon.lua")

local METER, BARS, FRAMES = 30, 0, 3
local PRESET, ACCOUNT, CHARACTER = 0, 1, 2
local WIDTH, NUMBERS, PADDING, HEIGHT = 3, 2, 5, 10

local function Copy(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, inner in pairs(value) do copy[key] = Copy(inner) end
	return copy
end
local function Same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for key, value in pairs(a) do if not Same(value, b[key]) then return false end end
	for key in pairs(b) do if a[key] == nil then return false end end
	return true
end
local function Anchor(x) return {point = "TOPLEFT", relativeTo = "UIParent", relativePoint = "TOPLEFT", offsetX = x, offsetY = -1.5} end
local function Layout(name, kind, height, x)
	return {layoutName = name, layoutType = kind, interfaceStyle = 0, systems = {
		{system = BARS, systemIndex = 1, anchorInfo = Anchor(x or 0), anchorInfo2 = Anchor(3), settings = {{setting = 0, value = 1}, {setting = PADDING, value = 9}}, isInDefaultPosition = false},
		{system = FRAMES, systemIndex = 2, anchorInfo = Anchor(7), settings = {}, isInDefaultPosition = true},
		{system = METER, anchorInfo = Anchor(5), settings = {{setting = WIDTH, value = 200}, {setting = HEIGHT, value = height or 1}, {setting = PADDING, value = 0}, {setting = NUMBERS, value = 0}},
			isInDefaultPosition = true},
	}}
end

-- {layouts, active, presets?, prepare?}
local function Start(options)
	local game = Load({forever = options.forever, savedVariables = options.saved})
	local env = game.env
	local presets = {}
	for i = 1, options.forever and 3 or 2 do
		presets[i] = Layout("Preset " .. i, PRESET)
		presets[i].layoutIndex = i - 1
	end
	local client = {presets = presets, saved = options.layouts or {}, active = options.active or 1, log = {}}
	local enum = env.Enum
	enum.EditModePresetLayoutsMeta = {NumValues = #presets}
	enum.EditModeLayoutType = {Preset = PRESET, Account = ACCOUNT, Character = CHARACTER}
	enum.EditModeSystem = {DamageMeter = METER}
	enum.EditModeDamageMeterSetting = {BarHeight = HEIGHT, Padding = PADDING, Numbers = NUMBERS, FrameWidth = WIDTH}
	enum.DamageMeterNumbers = {Minimal = 0, Compact = 1, Complete = 2}
	env.Constants = env.Constants or {}
	env.Constants.EditModeConsts = {EditModeMaxLayoutsPerType = 5}
	local function Info(least, most)
		return {ConvertValue = function(_, value, shown) return shown and value + least or value - least end,
			ConvertValueForDisplay = function(self, value) return math.max(least, math.min(most, self:ConvertValue(value, true))) end}
	end
	client.infos = {[HEIGHT] = Info(15, 40), [PADDING] = Info(2, 10), [NUMBERS] = Info(0, 2)}
	env.EditModeSettingDisplayInfoManager = {GetSystemSettingDisplayInfoMap = function(_, system) return system == METER and client.infos or nil end}
	env.EditModePresetLayoutManager = {GetCopyOfPresetLayouts = function() return Copy(client.presets) end}
	local manager = env.CreateFrame("Frame", "EditModeManagerFrame", env.UIParent)
	manager:Hide()
	function manager:CanEnterEditMode() return client.allowed ~= false end
	function client.Update()
		local all = Copy(client.presets)
		for _, layout in ipairs(client.saved) do all[#all + 1] = Copy(layout) end
		manager.layoutInfo = {layouts = all, activeLayout = client.active}
	end
	client.manager = manager
	env.C_EditMode = {
		GetLayouts = function() return {layouts = Copy(client.saved), activeLayout = client.active} end,
		SaveLayouts = function(info)
			client.log[#client.log + 1] = "save"
			assert(not game.ui.combat, "saved in a fight")
			if client.OnSave then return client.OnSave(info) end
			client.saved = {}
			for _, layout in ipairs(info.layouts) do if layout.layoutType ~= PRESET then client.saved[#client.saved + 1] = Copy(layout) end end
		end,
		SetActiveLayout = function(index)
			client.log[#client.log + 1] = "use " .. index
			if client.OnUse then return client.OnUse(index) end
			assert(client.presets[index] or client.saved[index - #client.presets], "there is no such layout")
			client.active = index
			client.Update()
		end,
		IsValidLayoutName = function(name) return not name:find(" ") end,
	}
	env.C_UI = {Reload = function()
		client.log[#client.log + 1] = "reload"
		if client.OnReload then client.OnReload() end
	end}
	client.Update()
	local meter = env.CreateFrame("Frame", "DamageMeter", env.UIParent)
	function meter:GetBarHeight() return 16 end
	function meter:GetBarSpacing() return 2 end
	function meter:GetSessionWindow() end
	if options.prepare then options.prepare(client, game) end
	game.Login()
	local module = game.LUIm:GetModule("DamageMeter")
	game.LUIm.Options:Toggle()
	game.LUIm.Options.window:OpenPage("module:DamageMeter")
	assert(#game.ui.errors == 0, game.ui.errors[1])
	function client.Log() return table.concat(client.log, ", ") end
	function client.Active() return client.presets[client.active] or client.saved[client.active - #client.presets] end
	return game, client, module
end

local function Dialog(game) local dialog = game.LUIm.UI.Dialog return dialog:IsShown() and dialog or nil end
local function Accept(game) game.ui.Click(Dialog(game).buttons[2].frame) end
local function Meter(layout) return layout.systems[3].settings end
local function Printed(game) return game.printed[#game.printed] or "" end
local function Button(game, text)
	for _, block in ipairs(game.LUIm.Options.window.pages.view.blocks) do
		for _, entry in ipairs(block.entries) do
			if entry.spec.kind == "buttons" and entry.spec.buttons[1].text == text and entry.row and not entry.hidden then return entry.row.buttons[1].frame end
		end
	end
end

-- What the layout of LUIm has to be: the source with another name, of the character, and other values for the meter.
local function CheckOwn(own, source, name)
	local wanted = Copy(source)
	wanted.layoutName, wanted.layoutType, wanted.layoutIndex = name, CHARACTER, nil
	for _, entry in ipairs(Meter(wanted)) do
		if entry.setting == HEIGHT then entry.value = 8 elseif entry.setting == PADDING then entry.value = 4 elseif entry.setting == NUMBERS then entry.value = 1 end
	end
	Check(Same(own, wanted), "a copy of the one in use, with 23 high, 6 apart and the value per second")
end

for _, forever in ipairs({true, false}) do
	local presets = forever and 3 or 2

	-- ##### From every layout, with every number of others ############################################################
	for accounts = 0, 5 do
		for characters = 0, 4, 2 do
			for active = 1, presets + accounts + characters do
				local layouts = {}
				for i = 1, accounts do layouts[i] = Layout("Mine " .. i, ACCOUNT, i, i * 10 + 0.3) end
				for i = 1, characters do layouts[#layouts + 1] = Layout("Own " .. i, CHARACTER, i, -i * 10) end
				local before = Copy(layouts)
				local game, client, module = Start({forever = forever, layouts = layouts, active = active})
				local source = Copy(client.Active())
				local total = #layouts
				module:AskForLayout()
				Check(#client.log == 0 and Dialog(game).text:GetText():find("reloaded right away", 1, true) and Dialog(game).text:GetText():find(source.layoutName, 1, true), "it asks first")
				Accept(game)
				Check(client.Log() == "save, use " .. presets + total + 1 .. ", reload", "in this order: " .. client.Log())
				Check(#client.saved == total + 1 and client.Active().layoutName == "LUIm", "one more, and it is in use")
				CheckOwn(client.saved[total + 1], source, "LUIm")
				client.saved[total + 1] = nil
				Check(Same(client.saved, before), "all others are the same, in the same places")
				Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
			end
		end
	end

	-- ##### Going back, and once more #################################################################################
	do
		local mine = Layout("Mine", ACCOUNT, 5, 44)
		local game, client, module = Start({forever = forever, layouts = {mine, Layout("Other", CHARACTER)}, active = presets + 1})
		Check(Button(game, "Set Up the Edit Mode") and not Button(game, "Back to Your Layout"), "there is nothing to go back to")
		game.ui.Click(Button(game, "Set Up the Edit Mode"))
		game.ui.Click(Dialog(game).buttons[1].frame)
		Check(#client.log == 0, "cancelled")
		game.ui.Click(Button(game, "Set Up the Edit Mode"))
		Accept(game)
		Check(client.active == presets + 3, "in use")
		module:AskForLayout()
		Check(Dialog(game).text:GetText():find("already", 1, true) and not Dialog(game).buttons[2].frame:IsShown(), "nothing left to do")
		game.LUIm.UI:HideDialog()
		client.log = {}

		-- After the reload it is a new session with what was saved.
		local char = Copy(module.db.char)
		local saved = Copy(game.env.LUImDB)
		game, client, module = Start({forever = forever, layouts = Copy(client.saved), active = client.active, saved = saved})
		Check(Same(module.db.char, char) and module.db.char.layout == "LUIm", "known after the reload")
		game.ui.Update(6)
		Check(Printed(game):find("uses the layout \"LUIm\" now", 1, true) and module.db.char.check == nil, "it says what has become of it: " .. Printed(game))
		Check(Button(game, "Back to Your Layout"), "now there is a way back")
		Check(module.DescribeLayout():find("\"LUIm\". Before that it was \"Mine\".", 1, true), "the settings name both layouts")
		game.ui.Click(Button(game, "Back to Your Layout"))
		Check(#client.log == 0 and Dialog(game).text:GetText():find("\"Mine\"", 1, true), "it asks and says where to")
		Accept(game)
		Check(client.Log() == "use " .. presets + 1 .. ", reload" and #client.saved == 3 and Same(client.saved[1], mine), "back, without saving anything: " .. client.Log())

		-- The player has changed his own layout meanwhile, and it is copied anew. No second one comes up.
		client.log = {}
		client.saved[1].systems[1].anchorInfo.offsetX = 99
		client.Update()
		module:AskForLayout()
		Check(Dialog(game).text:GetText():find("replaces its layout \"LUIm\"", 1, true), "it says that the old one is replaced")
		Accept(game)
		Check(#client.saved == 3 and client.saved[1].systems[1].anchorInfo.offsetX == 99 and client.Log() == "save, use " .. presets + 3 .. ", reload", "in its old place: " .. client.Log())
		CheckOwn(client.saved[3], client.saved[1], "LUIm")

		-- Another height, set in the Edit Mode by hand: only the values are written.
		client.log = {}
		Meter(client.saved[3])[2].value, client.saved[3].systems[1].anchorInfo.offsetX = 20, 7
		client.Update()
		module:AskForLayout()
		Accept(game)
		Check(client.Log() == "save, reload" and client.saved[3].systems[1].anchorInfo.offsetX == 7 and Meter(client.saved[3])[2].value == 8 and module.db.char.before.name == "Mine",
			"the rest of it stays, and so does the way back: " .. client.Log())

		-- The one from before has moved, there are two, or it is gone.
		client.log = {}
		table.insert(client.saved, 1, Layout("New", ACCOUNT))
		client.active = client.active + 1
		client.Update()
		module:LeaveOwnLayout()
		Check(client.Active().layoutName == "Mine", "found where it is now")
		client.active, client.log = presets + 4, {}
		client.saved[2].layoutName = "Renamed"
		client.Update()
		Check(module:LeaveOwnLayout():find("not found", 1, true) and #client.log == 0, "gone: nothing happens")
		client.saved[1].layoutName, client.saved[2].layoutName = "Mine", "Mine"
		module.db.char.before.index = 1
		client.Update()
		Check(module:LeaveOwnLayout() and #client.log == 0, "two with the name: nothing happens")
		Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
	end

	-- ##### Names #####################################################################################################
	do
		local theirs, theirs2 = Layout("LUIm", CHARACTER, 3), Layout("LUIm2", ACCOUNT)
		local _, client, module = Start({forever = forever, layouts = {theirs2, theirs}, active = 1})
		module:UseOwnLayout()
		Check(#client.saved == 3 and Same(client.saved[1], theirs2) and Same(client.saved[2], theirs) and client.Active().layoutName == "LUIm3", "a layout of the player with the name of LUIm is not touched")
	end

	-- ##### Nothing is done ###########################################################################################
	local function Refuses(why, options, wanted, change)
		options.forever = forever
		options.layouts = options.layouts or {Layout("Mine", ACCOUNT), Layout("Own", CHARACTER)}
		local game, client, module = Start(options)
		if change then change(client, game) end
		local before, active = Copy(client.saved), client.active
		module:AskForLayout()
		Check(Dialog(game).text:GetText():find(wanted, 1, true) and not (Dialog(game).buttons[2] and Dialog(game).buttons[2].frame:IsShown()), why .. ", it says so: " .. Dialog(game).text:GetText())
		Check(module:UseOwnLayout():find(wanted, 1, true), why)
		Check(#client.log == 0 and Same(client.saved, before) and client.active == active, why .. ", nothing was called")
		Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
	end
	local full = {}
	for i = 1, 5 do full[i] = Layout("Own " .. i, CHARACTER) end
	Refuses("no free place", {layouts = full}, "no free place")
	Refuses("in a fight", {}, "Not in a fight", function(_, game) game.ui.combat = true end)
	Refuses("in the Edit Mode", {}, "Close the Edit Mode", function(client) client.manager:Show() end)
	Refuses("with changes", {}, "Close the Edit Mode", function(client) client.manager.hasActiveChanges = true end)
	Refuses("not allowed", {}, "does not allow", function(client) client.allowed = false end)
	Refuses("without the functions", {}, "does not offer", function(_, game) game.env.C_EditMode.SaveLayouts = nil end)
	Refuses("an unknown number of presets", {}, "look different", function(_, game) game.env.Enum.EditModePresetLayoutsMeta.NumValues = presets + 1 end)
	Refuses("the Edit Mode counts differently", {}, "look different", function(client) table.remove(client.manager.layoutInfo.layouts, 1) end)
	Refuses("another order", {}, "look different", function(client) local list = client.manager.layoutInfo.layouts list[#list], list[#list - 1] = list[#list - 1], list[#list] end)
	Refuses("another one in use", {}, "look different", function(client) client.active = 2 end)
	Refuses("a place that is none", {}, "look different", function(client) client.active = 40 client.Update() end)
	Refuses("a preset among the saved ones", {}, "look different", function(client) client.saved[1].layoutType = PRESET client.Update() end)
	Refuses("a layout without a name", {}, "look different", function(client) client.saved[1].layoutName = nil end)
	Refuses("a system without settings", {}, "look different", function(client) client.saved[2].systems[1].settings = nil end)
	Refuses("a hole in the list", {}, "look different", function(client) client.saved[4] = Layout("Far", CHARACTER) end)
	Refuses("a meter without a height", {}, "look different", function(client) table.remove(client.presets[1].systems[3].settings, 2) end)
	Refuses("two meters", {}, "look different", function(client) client.presets[1].systems[4] = Copy(client.presets[1].systems[3]) end)
	Refuses("other limits", {}, "look different", function(client) client.infos[HEIGHT] = client.infos[PADDING] end)

	-- ##### Failing in between ########################################################################################
	local function Fails(options)
		options.forever, options.layouts, options.active = forever, {Layout("Mine", ACCOUNT, 4), Layout("Own", CHARACTER)}, presets + 1
		return Start(options)
	end
	-- The game refuses to save.
	local game, client, module = Fails({})
	local before = Copy(client.saved)
	client.OnSave = function() error("not saved") end
	module:UseOwnLayout()
	Check(Same(client.saved, before) and client.active == presets + 1 and client.log[#client.log] == "reload" and not client.Log():find("use"), "the old one stays in use: " .. client.Log())
	Check(module.db.char.layout == nil, "and nothing is noted as the one of LUIm")
	client.OnSave = nil
	client.Update()
	game.ui.Update(6)
	Check(module.db.char.check == "LUIm", "the check is for the next session")
	-- The game spoils another layout: what was there is put back.
	game, client, module = Fails({})
	local first = true
	client.OnSave = function(info)
		client.saved = Copy(info.layouts)
		if first then client.saved[1].systems[1].anchorInfo.offsetX = 1 end
		first = false
	end
	module:UseOwnLayout()
	Check(Same(client.saved, before) and client.active == presets + 1 and client.Log() == "save, save, reload", "everything is as before: " .. client.Log())
	-- It is saved, but not used: the next click finds it.
	game, client, module = Fails({})
	client.OnUse = function() error("not used") end
	module:UseOwnLayout()
	Check(client.active == presets + 1 and #client.saved == 3 and client.log[#client.log] == "reload", "the old one stays in use")
	client.OnUse = nil
	local calls = #client.log
	Check(module:UseOwnLayout():find("look different", 1, true) and #client.log == calls, "without a reload nothing more is done")
	client.Update()
	module:UseOwnLayout()
	Check(#client.saved == 3 and client.active == presets + 3, "the second time no other one is made")
	-- No reload: the player has to do it.
	Check(not Printed(game):find("/reload", 1, true), "no word as long as the game may be about to do it")
	game.ui.Update(1.1)
	Check(Printed(game):find("/reload", 1, true), "without a reload it asks for one")

	-- The game has forgotten it.
	game = Start({forever = forever, saved = {namespaces = {DamageMeter = {char = {[game.LUIm.db.keys.char] = {layout = "LUIm", check = "LUIm", before = {name = "Preset 1", type = PRESET, index = 1}}}}}}})
	game.ui.Update(6)
	Check(Printed(game):find("has not kept the layout \"LUIm\". It uses \"Preset 1\"", 1, true), "it says so: " .. Printed(game))
	Check(not Button(game, "Back to Your Layout"), "and there is nothing to go back from")

	-- Never by itself.
	game, client, module = Start({forever = forever, layouts = {Layout("Mine", ACCOUNT)}})
	module:SetEnabled(false)
	game.LUIm.callbacks:Fire("OptionsChanged")
	Check(not Button(game, "Set Up the Edit Mode"), "not while the module is off")
	module:SetEnabled(true)
	game.LUIm.db:SetProfile("Other")
	game.ui.Update(20)
	Check(#client.log == 0, "nothing happens without a click")
end

print("Edit Mode checks passed: " .. passed)
