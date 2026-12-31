-- Run from the repository root with Lua 5.1: the action bars of LUIm. LibActionButton and the secure functions of the game are stand-ins.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Addon = dofile("tests/fixtures/addon.lua")

local function Start(options)
	options = options or {}
	local game = Addon({files = false, forever = options.forever, scale = 768 / 1080,
		savedVariables = {profileKeys = {}, profiles = {Default = {installed = true, modules = {ActionBars = true}}}}})
	local env, ui = game.env, game.ui
	game.bindings, game.clicks, game.drivers, game.forms = {}, {}, {}, 3
	local Create = env.CreateFrame
	env.CreateFrame = function(kind, name, parent, template)
		local frame = Create(kind, name, parent, template)
		local attributes, textures = {}, {}
		-- The secure frames of the stand-in for oUF keep their attributes themselves.
		if not frame.SetAttribute then
			frame.SetAttribute = function(_, key, value) attributes[key] = value end
			frame.GetAttribute = function(_, key) return attributes[key] end
		end
		frame.SetChecked = function(self, checked) self.checked = checked end
		local function Part(key)
			return function(self)
				textures[key] = textures[key] or self:CreateTexture()
				return textures[key]
			end
		end
		frame.GetNormalTexture, frame.GetPushedTexture = Part("normal"), Part("pushed")
		frame.GetHighlightTexture, frame.GetCheckedTexture = Part("highlight"), Part("checked")
		for _, key in ipairs({"Normal", "Pushed", "Highlight"}) do
			frame["Set" .. key .. "Texture"] = frame["Set" .. key .. "Texture"] or function(self, file) self["Get" .. key .. "Texture"](self):SetTexture(file) end
		end
		frame.LockHighlight, frame.UnlockHighlight = frame.LockHighlight or function() end, frame.UnlockHighlight or function() end
		frame.SetFrameRef = function(self, key, ref) self.refs = self.refs or {}; self.refs[key] = ref end
		frame.GetFrameRef = function(self, key) return self.refs[key] end
		if template == "PetActionButtonTemplate" or template == "StanceButtonTemplate" then
			frame.icon, frame.HotKey, frame.cooldown = frame:CreateTexture(), frame:CreateFontString(), Create("Cooldown", nil, frame)
			frame.HotKey:SetFont("font", 10)
		end
		return frame
	end
	env.RegisterStateDriver = function(frame, name, condition)
		assert(not ui.combat, "a state driver in combat")
		game.drivers[frame] = game.drivers[frame] or {}
		game.drivers[frame][name] = condition
		if name == "visibility" then frame:SetShown(condition ~= "hide") end
	end
	env.UnregisterStateDriver = function(frame, name) if game.drivers[frame] then game.drivers[frame][name] = nil end end
	env.ClearOverrideBindings = function(owner)
		assert(not ui.combat, "bindings in combat")
		game.clicks[owner] = {}
	end
	env.SetOverrideBindingClick = function(owner, _, key, name, click)
		assert(not ui.combat, "bindings in combat")
		game.clicks[owner][key] = name .. ":" .. click
	end
	env.GetBindingKey = function(binding) return game.bindings[binding] end
	env.GetNumShapeshiftForms = function() return game.forms end
	env.GetShapeshiftFormInfo = function() return "texture", false, true end
	env.GetShapeshiftFormCooldown = function() return 0, 0, 1 end
	env.GetPetActionInfo = function() end
	env.GetPetActionCooldown = function() return 0, 0, 1 end
	env.GetPetActionsUsable = function() return true end
	env.CooldownFrame_Set = function() end
	env.CanExitVehicle = function() return game.canExit == true end
	env.UnitOnTaxi = function() return game.taxi == true end
	env.TaxiRequestEarlyLanding = function() game.landing = (game.landing or 0) + 1 end
	env.VehicleExit = function() game.left = (game.left or 0) + 1 end
	env.C_AddOns.IsAddOnLoaded = function(name) return name == options.other end
	for _, name in ipairs({"MainActionBar", "MultiBarBottomLeft", "StanceBar", "PetActionBar", "BagsBar"}) do env.CreateFrame("Frame", name, env.UIParent) end
	env.CreateFrame("Frame", "OverrideActionBar", env.UIParent):Hide()
	env.C_SpellActivationOverlay = {IsSpellOverlayed = function(spell) return spell == game.proc end}

	game.LoadAddon()
	local library = env.LibStub:NewLibrary("LibActionButton-1.0", 1)
	game.buttons = {}
	function library:CreateButton(_, name, header)
		local button = env.CreateFrame("CheckButton", name, header)
		button.header, button.states = header, {}
		-- On the layer the template of the game has it.
		button.icon, button.HotKey = button:CreateTexture(nil, "BACKGROUND"), button:CreateFontString()
		button.Count, button.Name = button:CreateFontString(), button:CreateFontString()
		button.cooldown = env.CreateFrame("Cooldown", nil, button)
		button.GetSpellId = function(self) return self.spell end
		button.SetState = function(self, state, kind, action) self.states[state] = kind .. " " .. action end
		button.UpdateConfig = function(self, config) self.config = config end
		game.buttons[name] = button
		return button
	end
	library.RegisterCallback = function(_, event, func) game.callbacks = {[event] = func} end
	library.GetSpellFlyoutFrame = function()
		game.flyout = game.flyout or env.CreateFrame("Frame", "LABFlyoutHandlerFrame", env.UIParent)
		return game.flyout
	end
	game.Login()
	ui.Update(1)
	return game
end

-- ##### Bars, pages and keys #########################################################################################
for _, forever in ipairs({false, true}) do
	local game = Start({forever = forever})
	local env, ui, LUIm = game.env, game.ui, game.LUIm
	local Bars = LUIm:GetModule("ActionBars")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	local first, sixth = Bars.bars.bar1, Bars.bars.bar6
	Check(first and first:IsShown() and #first.buttons == 12 and not Bars.bars.bar2, "the bars that are on are made, others not")
	Check(game.buttons.LUImActionButton1.states[0] == "action 1" and game.buttons.LUImActionButton1.states[7] == "action 73", "the first bar pages")
	Check(game.buttons.LUImActionButton61.states[0] == "action 61", "the others have the slots of their number")
	Check(game.drivers[first].page == Bars.PAGES and not game.drivers[sixth].page, "only the first bar has a driver for pages")
	Check(first:GetWidth() == 595 and first:GetHeight() == 45 and first:GetBottom() == 5 and sixth:GetBottom() == 55, "three rows with a space of 5")
	Check(math.abs(first:GetLeft() + first:GetWidth() / 2 - env.UIParent:GetWidth() / 2) < 0.01, "in the middle")
	Check(env.MainActionBar:GetParent() ~= env.UIParent and not env.MainActionBar:IsVisible() and not env.StanceBar:IsVisible(), "the bars of the game are away")
	Check(not env.BagsBar:IsVisible(), "and its bar of bags")

	game.bindings = {ACTIONBUTTON1 = "1", ["CLICK BT4Button2:Keybind"] = "SHIFT-F", MULTIACTIONBAR1BUTTON3 = "CTRL-3", ["CLICK BT4StanceButton1:LeftButton"] = "F1"}
	ui.Fire("UPDATE_BINDINGS")
	Check(game.clicks[first]["1"] == "LUImActionButton1:Keybind", "keys of the game")
	Check(game.clicks[first]["SHIFT-F"] == "LUImActionButton2:Keybind", "keys set in Bartender4")
	Check(game.clicks[sixth]["CTRL-3"] == "LUImActionButton63:Keybind", "keys of another bar of the game")
	Check(game.clicks[Bars.bars.stance].F1 == "LUImStanceButton1:LeftButton", "keys of stances")
	Check(game.buttons.LUImActionButton2:GetHotkey() == "sF", "the key is written short")
	ui.Fire("PET_BATTLE_OPENING_START")
	Check(next(game.clicks[first]) == nil, "a pet battle has the keys")
	ui.Fire("PET_BATTLE_CLOSE")
	Check(game.clicks[first]["1"], "and gives them back")

	-- The look of the skin of Masque.
	local button = game.buttons.LUImActionButton1
	Check(button:GetWidth() == 45 and button:GetNormalTexture():GetTexture():find("iconframeaction", 1, true) and button.MasqueSkinned, "drawn like the icons of LUIm")
	local backLayer, backSub = button.luimBack:GetDrawLayer()
	local iconLayer, iconSub = button.icon:GetDrawLayer()
	Check(backLayer == "BACKGROUND" and iconLayer == "BACKGROUND" and backSub < iconSub, "the dark back lies below the icon, not over it")

	Check(select(2, button.HotKey:GetFont()) == 13 and button.config.text == nil, "the fonts are set by LUIm, which has a fallback")

	-- Stances come and go.
	Check(#Bars.bars.stance.buttons == 3, "a button for each stance")
	game.forms = 5
	ui.Fire("UPDATE_SHAPESHIFT_FORMS")
	Check(Bars.bars.stance.count == 5, "another number of stances")

	-- Procs.
	local proc = game.buttons.LUImActionButton3
	proc.spell, game.proc = 100, 100
	ui.Fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 100)
	Check(proc.luimGlow and proc.luimGlow:IsShown() and proc.luimPulse:IsPlaying() and not button.luimGlow, "a proc lights up its button only")
	game.proc = nil
	ui.Fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 100)
	Check(not proc.luimGlow:IsShown() and not proc.luimPulse:IsPlaying(), "and goes out")
	game.proc = 100
	game.callbacks.OnButtonUpdate("OnButtonUpdate", proc)
	Check(proc.luimGlow:IsShown(), "a button that changes is asked about again")
	game.proc = nil
	game.callbacks.OnButtonUpdate("OnButtonUpdate", proc)

	-- A flyout of a bar that is only seen under the mouse.
	local flyout = game.flyout
	Bars.db.profile.bars.bar1.mouseOnly = true
	flyout:Hide()
	Bars.Fade(first)
	Check(first:GetAlpha() == 0, "the bar is away")
	flyout:SetParent(button)
	flyout:Show()
	Check(first:GetAlpha() == 1 and Bars.bars.bar6:GetAlpha() == 1, "it stays while its flyout is open")
	flyout:Hide()
	Check(first:GetAlpha() == 0, "and goes when that closes")
	Bars.db.profile.bars.bar1.mouseOnly = false
	Bars.Fade(first)

	-- The bar of the game for vehicles.
	local watcher, holder = env.LUImActionBarWatcher, env.LUImActionBarHolder
	Check(watcher:GetParent() == env.OverrideActionBar and first:GetParent() == holder and sixth:GetParent() == holder, "the bars hang on one frame")
	local function Run(snippet) assert(loadstring("local self = ... " .. watcher:GetAttribute(snippet)))(watcher) end
	Run("_onshow")
	Check(not first:IsVisible() and not sixth:IsVisible() and not Bars.bars.stance:IsVisible(), "gone while the game shows its bar")
	Run("_onhide")
	Check(first:IsVisible() and sixth:IsVisible(), "and back after it")

	-- On a flight path: the button of the game went away with the main bar.
	local leave = env.LUImLeaveVehicleButton
	Check(leave and not leave:IsShown(), "no button while there is nothing to leave")
	game.canExit, game.taxi, ui.combat = true, true, true
	ui.Fire("UPDATE_BONUS_ACTIONBAR")
	Check(leave:IsShown(), "it comes, also in a fight")
	leave:GetScript("OnClick")(leave)
	Check(game.landing == 1 and not leave:IsEnabled() and not game.left, "a click asks to land early, once")
	game.canExit, game.taxi = false, false
	ui.Fire("VEHICLE_UPDATE")
	Check(not leave:IsShown(), "and it goes with the flight")
	game.canExit = true
	ui.Fire("UNIT_ENTERED_VEHICLE", "player")
	Check(leave:IsShown() and leave:IsEnabled(), "it is fresh in a vehicle")
	leave:GetScript("OnClick")(leave)
	Check(game.left == 1, "which a click leaves")
	game.canExit, ui.combat = false, false
	ui.Fire("UNIT_EXITED_VEHICLE", "player")

	-- In a fight nothing protected is touched.
	ui.combat = true
	Bars.db.profile.spacing = 10
	Bars:Update()
	ui.Fire("UPDATE_BINDINGS")
	Check(first:GetWidth() == 595 and #ui.errors == 0, "it waits for the end of the fight: " .. tostring(ui.errors[1]))
	game.EndCombat()
	Check(first:GetWidth() == 12 * 55 - 10, "and follows then")

	-- Another shape, and dragging.
	Bars.db.profile.bars.bar1.perRow, Bars.db.profile.locked = 4, false
	Bars:Update()
	Check(first:GetHeight() == 3 * 55 - 10 and first.mover:IsShown(), "three rows of four, unlocked")

	Bars:SetEnabled(false)
	Check(not first:IsShown() and next(game.clicks[first]) == nil and #ui.errors == 0, "turned off: no bars and no keys")
	Check(game.printed[#game.printed]:find("/reload", 1, true), "the player hears how to get the bars of the game back")
end

-- ##### With Bartender4 ##############################################################################################
do
	local game = Start({other = "Bartender4"})
	local Bars = game.LUIm:GetModule("ActionBars")
	Check(next(Bars.bars) == nil and game.env.MainActionBar:GetParent() == game.env.UIParent, "Bartender4 keeps the bars")
	Check(table.concat(game.printed, " "):find("Bartender4", 1, true), "and the player is told why")
	Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
end

print("Action bar checks passed: " .. passed)
