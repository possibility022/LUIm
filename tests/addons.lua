-- Run from the repository root with Lua 5.1: what LUIm does with other addons, namely the skin for Masque and the page of the
-- installer. The other addons are small stand-ins, but their settings are kept by the real AceDB.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Addon = dofile("tests/fixtures/addon.lua")
local AddBartender = dofile("tests/fixtures/bartender.lua")

local function Copy(source)
	if type(source) ~= "table" then return source end
	local copy = {}
	for key, value in pairs(source) do copy[key] = Copy(value) end
	return copy
end
-- An empty table counts as nothing: AceDB sometimes leaves one behind where all settings were the defaults, whenever a profile is changed.
local function Same(a, b)
	if a == nil and type(b) == "table" then a = {} elseif b == nil and type(a) == "table" then b = {} end
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for key, value in pairs(a) do if not Same(value, b[key]) then return false end end
	for key, value in pairs(b) do if a[key] == nil and not Same(nil, value) then return false end end
	return true
end

-- ##### Stand-ins ####################################################################################################
local function LoadLibrary(env, path)
	local chunk = assert(loadfile(path))
	setfenv(chunk, env)
	chunk()
end

local function AddMasque(game, saved)
	local env = game.env
	local masque = env.LibStub:NewLibrary("Masque", 1)
	masque.skins, masque.groups, masque.reskinned = {["Blizzard Classic"] = {}}, {}, {}
	function masque:AddSkin(id, skin) self.skins[id] = skin end
	function masque:GetSkin(id) return self.skins[id] end
	function masque:GetGroupByID(id) return self.groups[id] or error("no such group") end
	for _, id in ipairs({"Bartender4", "Bartender4_1", "Blizzard Buffs_Buffs"}) do
		masque.groups[id] = {ReSkin = function() masque.reskinned[id] = (masque.reskinned[id] or 0) + 1 end}
	end
	env.MasqueDB = saved
	masque.db = env.LibStub("AceDB-3.0"):New("MasqueDB", {profile = {Groups = {["*"] = {SkinID = "Default", Inherit = true, Disabled = false, Colors = {}}}}}, true)
	return masque
end

local BARTENDER = {
	profileKeys = {["Player - Realm"] = "Mine", ["Other - Realm"] = "Theirs"},
	profiles = {Mine = {outofrange = "hotkey"}, Theirs = {outofrange = "none"}},
	namespaces = {
		ActionBars = {profiles = {
			Mine = {actionbars = {[1] = {padding = 0, position = {scale = 0.8, x = 5}, states = {stance = {MAGE = {a = 7}}}}}},
			Theirs = {actionbars = {[1] = {padding = 1}}},
		}},
		PetBar = {profiles = {Mine = {padding = 0}}},
		MicroMenu = {profiles = {Mine = {padding = 3}}},
		NotLoaded = {profiles = {Mine = {list = {1, 2}}}},
	},
}
local MASQUE = {
	profileKeys = {["Player - Realm"] = "Default"},
	profiles = {Default = {Groups = {
		Bartender4 = {SkinID = "Dream", Inherit = false},
		Bartender4_1 = {SkinID = "Darion", Inherit = false, Upgraded = true, Colors = {Normal = {1, 0, 0, 1}}},
		["Blizzard Buffs_Buffs"] = {SkinID = "Dream", Inherit = false, Disabled = true},
		BetterBags = {SkinID = "Dream", Inherit = false},
		Bartender4000 = {SkinID = "Dream", Inherit = false},
	}}},
}

-- What XLoot has by itself, with its anchors in sight, and how it takes over the settings of a profile.
local function AddXLoot(game, saved)
	local env = game.env
	local xloot = {applied = 0}
	env.XLootADB, env.XLoot = saved, xloot
	xloot.db = env.LibStub("AceDB-3.0"):New("XLootADB", {profile = {skin = "smooth", skin_anchors = false}}, true)
	local width, height = env.UIParent:GetWidth(), env.UIParent:GetHeight()
	local function Anchor(y) return {direction = "up", visible = true, scale = 1, spacing = 2, x = width * 0.75, y = height * y} end
	xloot.parts = {
		Frame = xloot.db:RegisterNamespace("Frame", {profile = {frame_scale = 1, frame_snap = true, frame_position_x = width / 2, frame_position_y = height / 2,
			autoloots = {currency = "never", quest = "never", list = "solo"}, autoloot_item_list = ""}}),
		Group = xloot.db:RegisterNamespace("Group", {profile = {roll_width = 325, roll_anchor = Anchor(0.4)}}),
		Monitor = xloot.db:RegisterNamespace("Monitor", {profile = {anchor = Anchor(0.15), threshold_own = 2, threshold_other = 3, show_coin = false, show_xp = false, show_totals = false}}),
	}
	function xloot:ApplyOptions(all)
		assert(self == xloot and all == true)
		xloot.applied, xloot.skin, xloot.rolls = xloot.applied + 1, xloot.db.profile.skin, xloot.parts.Group.profile.roll_anchor
	end
	xloot.db.RegisterCallback(xloot, "OnProfileChanged", function() xloot:ApplyOptions(true) end)
	return xloot
end

local function Start(options)
	options = options or {}
	local game = Addon({files = false, forever = options.forever, savedVariables = {profileKeys = {}, profiles = {Default = {installed = true}}}})
	for _, path in ipairs({"libs/LibStub/LibStub.lua", "libs/CallbackHandler-1.0/CallbackHandler-1.0.lua", "libs/AceDB-3.0/AceDB-3.0.lua"}) do LoadLibrary(game.env, path) end
	local loaded = {}
	game.env.C_AddOns.IsAddOnLoaded = function(name) return loaded[name] == true end
	-- options.kui: folders of addons that are installed, true for those that are loaded as well.
	local kui = options.kui or {}
	for folder, on in pairs(kui) do loaded[folder] = on end
	game.env.C_AddOns.DoesAddOnExist = function(name) return kui[name] ~= nil end
	if options.masque ~= false then game.masque = AddMasque(game, Copy(options.masque or MASQUE)) end
	game.env.LUImDB.global = options.global
	if options.bartender ~= false then game.bartender = AddBartender(game, Copy(options.bartender or BARTENDER)) end
	loaded.BlizzBuffsFacade = options.buffs ~= false
	if options.xloot then game.xloot = AddXLoot(game, Copy(options.xloot)) end
	if options.prepare then options.prepare(game.env) end
	game.LoadAddon()
	game.Login()
	Check(#game.ui.errors == 0, "LUIm starts beside them: " .. tostring(game.ui.errors[1]))
	local installer = game.LUIm.Installer
	installer:Show()
	installer.window:OpenPage("addons")
	game.ui.Update(1)
	function game.Blocks() return installer.window.pages.view.blocks end
	-- The part of the page for an addon, by its name. "button" is the one with the button that sets up only the addons.
	function game.Block(name)
		for _, block in ipairs(game.Blocks()) do
			if block.section.title == name or name == "button" and not block.section.title then return block end
		end
	end
	-- The names of what is suggested, in order, and the dialog with the address of one of them.
	function game.Suggested()
		local names, block = {}, game.Block("More addons that go well with LUIm")
		for i = 1, block and #block.entries or 0, 2 do names[#names + 1] = block.entries[i].row.spec.name end
		return table.concat(names, ", ")
	end
	function game.GetAddress(name)
		for _, entry in ipairs(game.Block("More addons that go well with LUIm").entries) do
			if entry.row.spec.name == name then entry.row.spec.buttons[1].onClick() end
		end
		local options = game.LUIm.UI.Dialog.options
		game.LUIm.UI:HideDialog()
		return options.area.value
	end
	function game.Row(name, k)
		local entry = game.Block(name).entries[k]
		return entry and entry.row
	end
	function game.Choose(name, wanted) game.Row(name, 3).spec.set(wanted ~= false) end
	function game.SetUp()
		game.Row("button", 1).spec.buttons[1].onClick()
		game.ui.Update(1)
		Check(#game.ui.errors == 0, "without errors: " .. tostring(game.ui.errors[1]))
	end
	return game, game.LUIm, installer
end

-- What the addons would save when the player logs out, which is without the defaults.
local function Save(game)
	game.ui.Fire("PLAYER_LOGOUT")
	return game.env.Bartender4DB, game.env.MasqueDB
end

-- ##### Skin #########################################################################################################
local game, LUIm, installer = Start()
local skin = game.masque.skins.LUIm
Check(skin and skin.Template == "Blizzard Classic", "Masque gets a skin")
for _, name in ipairs({"Icon", "Normal", "Checked", "Border", "DebuffBorder", "EnchantBorder", "IconBorder", "Cooldown", "Highlight", "Pushed", "Flash"}) do
	for _, layer in ipairs({skin[name], skin[name].Aura}) do
		Check(layer.Width > 25 and layer.Width == layer.Height, name .. " has a size, also for auras")
		if layer.Texture then
			local file = io.open(((layer.Texture:gsub("^Interface\\AddOns\\LUIm\\", "")):gsub("\\", "/")) .. ".tga", "rb")
			Check(file, name .. " leads to a file: " .. layer.Texture)
			local width = layer == skin[name] and 128 or 64
			Check(#file:read("*a") == 18 + width * width * 4, name .. " is complete")
			file:close()
		end
	end
end
Check(math.abs(skin.Icon.Width * 45 / 36 - 42) < 0.001 and math.abs(skin.Icon.Aura.Width * 30 / 36 - 27) < 0.001, "the picture reaches 0.5 below the edge of 2, on both sizes of buttons")
local r, g, b = LUIm:GetAccent()
Check(skin.Checked.Color[1] == r and skin.Checked.Color[2] == g and skin.Checked.Aura.Color[3] == b, "the active button has the accent")
Check(not next(game.masque.reskinned), "nothing is drawn again that has another skin")
Check(skin.Icon.TexCoords[1] == 0.08 and skin.Icon.Aura.TexCoords[4] == 0.92, "the picture is cut like all icons")
LUIm:GetIconLook().crop = 0.2
LUIm:UpdateIcons()
Check(skin.Icon.TexCoords[1] == 0.2 and skin.Icon.TexCoords[2] == 0.8 and skin.Icon.Aura.TexCoords[4] == 0.8, "also after a change")

-- ##### Nothing without a choice #####################################################################################
game, LUIm, installer = Start()
Check(game.Row("button", 1).spec.buttons[1].disabled(), "there is nothing to set up at first")
installer:Install()
Check(game.bartender.db:GetCurrentProfile() == "Mine" and game.masque.db:GetCurrentProfile() == "Default", "to install LUIm changes no other addon")
local bars, skins = Save(game)
Check(Same(bars.profiles, BARTENDER.profiles) and Same(skins, MASQUE), "nor its settings")

-- ##### Copies #######################################################################################################
game, LUIm, installer = Start()
Check(game.Row("Bartender4", 2).label:GetText():find("LUIm Mine", 1, true), "the page says how the copy is called")
game.Choose("Bartender4")
Check(not game.Row("button", 1).spec.buttons[1].disabled(), "but after a choice")
game.Choose("Masque")
game.SetUp()
Check(LUIm.db.profile.layout == false, "the layout stays as it is with the button of the page")
Check(game.bartender.db:GetCurrentProfile() == "LUIm Mine" and game.masque.db:GetCurrentProfile() == "LUIm Default", "both use a copy now")
Check(game.bartender.updates == 1 and game.bartender.seen == 5 and game.bartender.news == 0, "which is complete when the addon sees it, once")
local actionbars = game.bartender.db:GetNamespace("ActionBars").profile.actionbars
Check(actionbars[1].padding == 5 and actionbars[2].padding == 5 and actionbars[3].padding == 5, "all bars have the space")
Check(actionbars[1].position.scale == 0.8 and actionbars[1].position.x == 5 and actionbars[1].states.stance.MAGE.a == 7, "and keep everything else")
Check(actionbars[13].enabled == false and actionbars[3].position.scale == 1, "also what is a default")
Check(game.bartender.db:GetNamespace("PetBar").profile.padding == 5 and game.bartender.db:GetNamespace("StanceBar").profile.padding == 5, "the bars for pets and stances too")
Check(game.bartender.db:GetNamespace("MicroMenu").profile.padding == 3 and game.bartender.db.profile.outofrange == "hotkey", "but not the menu")
local groups = game.masque.db.profile.Groups
for _, id in ipairs({"Bartender4", "Bartender4_1", "Blizzard Buffs", "Blizzard Buffs_Buffs"}) do
	Check(groups[id].SkinID == "LUIm" and groups[id].Inherit == false and groups[id].Disabled == false and not next(groups[id].Colors), id .. " has the skin")
end
Check(groups.Bartender4_1.Upgraded and groups.BetterBags.SkinID == "Dream" and groups.Bartender4000.SkinID == "Dream", "the groups of others keep theirs")
Check(game.printed[#game.printed]:find("\"Default\" is unchanged", 1, true), "the player hears of it: " .. game.printed[#game.printed])
Check(not game.Row("Bartender4", 3).spec.get(), "what is done is not chosen any more")

-- In the copy a nested table must not be the one of the original.
actionbars[1].position.x, actionbars[1].states.stance.MAGE.a = 99, 99
LUIm:SetAccentCustom(true)
LUIm:SetAccentColor(0.25, 0.5, 0.75)
LUIm:SetAccentColor(0.5, 0.5, 0.75)
game.ui.Update(1)
Check(game.masque.skins.LUIm.Checked.Color[1] == 0.5 and game.masque.reskinned.Bartender4_1 == 1, "another accent is drawn, once")
Check(#game.ui.errors == 0, "settings without a group do no harm: " .. tostring(game.ui.errors[1]))
bars, skins = Save(game)
Check(Same(bars.profiles.Mine, BARTENDER.profiles.Mine) and Same(bars.profiles.Theirs, BARTENDER.profiles.Theirs), "the profiles of the player are unchanged")
for name, namespace in pairs(BARTENDER.namespaces) do
	for profile, settings in pairs(namespace.profiles) do Check(Same(bars.namespaces[name].profiles[profile], settings), "in all parts: " .. name .. " " .. profile) end
end
Check(Same(skins.profiles.Default, MASQUE.profiles.Default), "in Masque too")
Check(bars.profileKeys["Player - Realm"] == "LUIm Mine" and bars.profileKeys["Other - Realm"] == "Theirs", "other characters keep their profile")
Check(Same(bars.namespaces.NotLoaded.profiles["LUIm Mine"], {list = {1, 2}}), "parts that are not loaded are copied too")

-- ##### Again ########################################################################################################
-- The player went back to the old profile and changed it.
bars.namespaces.ActionBars.profiles["LUIm Mine"].actionbars[1].padding = nil
bars.profileKeys["Player - Realm"], skins.profileKeys["Player - Realm"] = "Mine", "Default"
bars.profiles.Mine.outofrange = "changed"
local before = Copy(bars)
game, LUIm, installer = Start({bartender = bars, masque = skins, global = game.env.LUImDB.global})
Check(game.Row("Bartender4", 2).label:GetText():find("there already", 1, true), "the page says that there is a copy")
game.Choose("Bartender4")
game.SetUp()
actionbars = game.bartender.db:GetNamespace("ActionBars").profile.actionbars
Check(game.bartender.db:GetCurrentProfile() == "LUIm Mine" and game.bartender.db.profile.outofrange == "hotkey", "the copy is used again")
Check(actionbars[1].position.x == 99 and actionbars[1].padding == 5, "with what was changed in it, and the space")
Check(game.masque.db:GetCurrentProfile() == "Default", "what was not chosen stays")
local updates = game.bartender.updates
actionbars[2].padding = 0
Check(game.Row("Bartender4", 2).label:GetText():find("in use", 1, true), "the page says that it is in use")
game.Choose("Bartender4")
game.SetUp()
Check(game.bartender.db:GetCurrentProfile() == "LUIm Mine" and actionbars[2].padding == 5 and game.bartender.updates == updates + 1, "a copy is not copied again")
Check(not bars.profiles["LUIm LUIm Mine"], "under no other name either")
bars = Save(game)
Check(Same(bars.profiles.Mine, before.profiles.Mine) and Same(bars.namespaces.ActionBars.profiles.Mine, before.namespaces.ActionBars.profiles.Mine), "the profile of the player is still unchanged")

-- ##### Names ########################################################################################################
local long = ("\195\179"):rep(50)
game, LUIm, installer = Start({masque = {profileKeys = {["Player - Realm"] = long}, profiles = {[long] = {}}}})
local name = installer.GetCopyName("MasqueDB")
Check(name == "LUIm " .. ("\195\179"):rep(41), "a long name is cut between two letters")
game.Choose("Masque")
game.SetUp()
Check(game.masque.db:GetCurrentProfile() == name and game.masque.db.profile.Groups.Bartender4_3.SkinID == "Default", "and works")
Check(game.masque.db.profile.Groups.Bartender4.SkinID == "LUIm", "without any settings from before too")

-- Another long name with the same beginning does not get the settings of the first one.
game.masque.db:SetProfile(long:sub(1, -3) .. "x")
Check(installer.GetCopyName("MasqueDB") == name .. " 2" and not select(2, installer.GetCopyName("MasqueDB")), "names that are the same after the cut get a number")

-- The player can have profiles with such names too. They are not LUIm's.
game, LUIm, installer = Start({
	bartender = {profileKeys = {["Player - Realm"] = "LUIm"}, profiles = {LUIm = {outofrange = "none"}}, namespaces = {PetBar = {profiles = {LUIm = {padding = 1}}}}},
	masque = {profileKeys = {["Player - Realm"] = "Default"}, profiles = {Default = {}, ["LUIm Default"] = {Groups = {Bartender4 = {SkinID = "Dream", Inherit = false}}}}},
})
game.Choose("Bartender4")
game.Choose("Masque")
game.SetUp()
Check(game.bartender.db:GetCurrentProfile() == "LUIm 2" and game.masque.db:GetCurrentProfile() == "LUIm Default 2", "a profile of the player is not taken for a copy")
bars, skins = Save(game)
Check(Same(bars.namespaces.PetBar.profiles.LUIm, {padding = 1}) and Same(bars.profiles.LUIm, {outofrange = "none"}), "when it is in use")
Check(Same(skins.profiles["LUIm Default"], {Groups = {Bartender4 = {SkinID = "Dream", Inherit = false}}}), "or only has the name of one")

-- ##### Masque Turned Off ############################################################################################
game = Start({masque = {profileKeys = {["Player - Realm"] = "Default"}, profiles = {Default = {Groups = {
	Masque = {Disabled = true, SkinID = "Dream"}, Bartender4 = {Disabled = true}, BetterBags = {SkinID = "Dream", Inherit = false},
}}}}})
game.Choose("Masque")
game.SetUp()
groups = game.masque.db.profile.Groups
Check(not groups.Masque.Disabled and not groups.Bartender4.Disabled and groups.Masque.SkinID == "Dream", "the skin shows although all of Masque was off")
Check(groups.BetterBags.Disabled, "and the other groups stay off")

-- ##### Specializations ##############################################################################################
game, LUIm, installer = Start()
local db, wanted = game.bartender.db, nil
function db:IsDualSpecEnabled() return true end
function db:SetDualSpecProfile(profile) wanted = profile self:SetProfile(profile) end
game.Choose("Bartender4")
game.SetUp()
Check(wanted == "LUIm Mine", "a profile that belongs to a specialization is changed there")

-- ##### Missing ######################################################################################################
game, LUIm, installer = Start({masque = false, buffs = false})
Check(not game.Block("Masque") and not game.Row("Bartender4", 3).spec.disabled(), "a missing addon cannot be chosen")
Check(game.Suggested() == "Masque, Prat, XLoot", "but is suggested, unlike what is there: " .. game.Suggested())
Check(game.GetAddress("Masque") == "https://www.curseforge.com/wow/addons/masque" and game.GetAddress("Prat") == "https://www.curseforge.com/wow/addons/prat-3-0", "with an address to copy")
game.Choose("Bartender4")
game.SetUp()
Check(game.bartender.db:GetCurrentProfile() == "LUIm Mine" and game.env.MasqueDB == nil, "the other one is set up without it")
game = Start({masque = false, bartender = false})
installer = game.LUIm.Installer
Check(game.Suggested() == "Bartender4, Masque, Prat, XLoot" and not game.Block("button"), "without any addon there are only suggestions")
Check(game.Block("More addons that go well with LUIm") == game.Blocks()[#game.Blocks()], "at the end of the page")
installer:Install()
Check(#game.ui.errors == 0 and game.env.Bartender4DB == nil, "nothing happens when both are missing")
game.env.MasqueDB = {}
Check(installer.FindDatabase("MasqueDB") == nil, "settings of an addon that is off are not touched")

-- ##### Bags #########################################################################################################
do
	local Bags = dofile("tests/fixtures/bags.lua")
	local function Open(others)
		local another = Addon({files = false, savedVariables = {profileKeys = {}, profiles = {Default = {installed = true}}}})
		local client = Bags.Client(another, {combined = true})
		client.addons = others
		another.LoadAddon()
		another.Login()
		another.ui.Update(0)
		another.LUIm.Installer:Show()
		local window = another.LUIm.Installer.window
		window:OpenPage("addons") another.ui.Update(1)
		local toggle
		for _, block in ipairs(window.pages.view.blocks) do
			for _, entry in ipairs(block.entries) do
				if entry.row and entry.row.spec.name == "Use the bags of LUIm" then toggle = entry.row.spec end
			end
		end
		return another, client, toggle, another.LUIm.Installer
	end
	local _, _, none = Open({})
	Check(not none, "without another addon for bags there is nothing to choose")
	local another, client, toggle, setup = Open({BetterBags = true})
	Check(toggle and toggle.get() == false, "the choice is there, and nobody made it")
	setup:Install()
	Check(client.reloads == 0 and not next(client.disabled), "without it nothing happens")
	another, client, toggle, setup = Open({BetterBags = true})
	toggle.set(true)
	Check(toggle.get() and client.reloads == 0 and not next(client.disabled), "chosen, it waits for the end")
	local saved
	another.env.C_UI.Reload = function() client.reloads, saved = client.reloads + 1, another.LUIm.db.profile.installed end
	setup:Install()
	Check(client.reloads == 1 and saved == true and client.disabled.BetterBags == "Player-1-000", "the reload is the last thing")
	Check(#another.ui.errors == 0, "no errors: " .. tostring(another.ui.errors[1]))
end

-- ##### Combat #######################################################################################################
game, LUIm, installer = Start()
game.Choose("Bartender4")
game.Choose("Masque")
game.ui.combat = true
installer:Install()
Check(game.bartender.db:GetCurrentProfile() == "Mine" and game.masque.db:GetCurrentProfile() == "Default" and not game.env.Bartender4DB.profiles["LUIm Mine"], "nothing happens in combat")
Check(#game.ui.errors == 0 and table.concat(game.printed):find("after the fight", 1, true), "which is said: " .. tostring(game.ui.errors[1]))
game.EndCombat()
Check(game.bartender.db:GetCurrentProfile() == "LUIm Mine" and game.masque.db:GetCurrentProfile() == "LUIm Default" and #game.ui.errors == 0, "but after it")

-- An error while the copy is changed leaves the addon with the profile of the player.
game, LUIm, installer = Start()
Check(not pcall(installer.UseProfileCopy, "MasqueDB", function() error("broken") end) and game.masque.db:GetCurrentProfile() == "Default", "an error does not switch the profile")

-- ##### XLoot ########################################################################################################
do
	local XLOOT = {
		profileKeys = {["Player - Realm"] = "Default"},
		profiles = {Default = {skin_anchors = true}},
		namespaces = {
			Frame = {profiles = {Default = {autoloots = {quest = "always"}, autoloot_item_list = "Linen Cloth", frame_scale = 2}}},
			Group = {profiles = {Default = {roll_anchor = {scale = 1.25, direction = "down"}}}},
		},
	}
	game, LUIm, installer = Start({xloot = XLOOT})
	local xloot, env = game.xloot, game.env
	-- The owner's screen, on which the places have to be the ones of the owner.
	env.UIParent.rect = {0, 0, 3440 / 1.2, 1200}
	Check(game.Block("XLoot") and not game.Row("XLoot", 3).spec.get(), "XLoot is on the page, and not chosen by itself")
	installer:Install()
	Check(xloot.db:GetCurrentProfile() == "Default" and xloot.applied == 0, "nothing happens without a choice")
	installer:Show() installer.window:OpenPage("addons")
	game.Choose("XLoot")
	game.SetUp()
	local function Near(a, b) return math.abs(a - b) < 0.5 end
	local rolls, monitor, frame = xloot.parts.Group.profile.roll_anchor, xloot.parts.Monitor.profile, xloot.parts.Frame.profile
	Check(xloot.db:GetCurrentProfile() == "LUIm Default" and xloot.applied == 1 and xloot.skin == "modern" and xloot.rolls == rolls, "it uses a copy, which is complete when XLoot sees it")
	Check(Near(rolls.x * 1.25, 2054.3) and Near(rolls.y * 1.25, 744.7) and rolls.visible == false, "the rolls are where the owner has them, also with another scale")
	Check(rolls.scale == 1.25 and rolls.direction == "down" and rolls.spacing == 2, "which stays")
	Check(Near(monitor.anchor.x, 1896.8) and Near(monitor.anchor.y, 749.4) and monitor.anchor.visible == false, "so is the list")
	Check(Near(frame.frame_position_x * 2, 1420) and Near(frame.frame_position_y * 2, 1075.8) and frame.frame_snap == true, "and the window, which still opens at the mouse")
	Check(monitor.show_coin and monitor.show_xp and monitor.show_skill and monitor.threshold_own == 0 and monitor.threshold_other == 3 and monitor.show_totals == false, "the list shows more")
	Check(frame.autoloots.quest == "always" and frame.autoloots.currency == "never" and frame.autoloots.list == "solo" and frame.autoloot_item_list == "Linen Cloth", "what is looted by itself is a choice of the player")
	Check(xloot.db.profile.skin_anchors == true, "everything else is copied")
	env.UIParent.rect = {0, 0, 1024, 768}
	rolls.visible = true
	game.Choose("XLoot")
	game.SetUp()
	Check(xloot.applied == 2 and rolls.visible == false and rolls.x * 1.25 == 1024 - 360 and monitor.anchor.x == 1024 - 360 - 157.5, "again it hears of the changes, and on a narrow screen the rolls fit")
	game.ui.Fire("PLAYER_LOGOUT")
	Check(Same(env.XLootADB.profiles.Default, XLOOT.profiles.Default) and Same(env.XLootADB.namespaces.Frame.profiles.Default, XLOOT.namespaces.Frame.profiles.Default)
		and Same(env.XLootADB.namespaces.Group.profiles.Default, XLOOT.namespaces.Group.profiles.Default), "the profile of the player is unchanged")
	Check(#game.ui.errors == 0, "without errors: " .. tostring(game.ui.errors[1]))
end

-- ##### Nameplates ###################################################################################################
-- Only on the page when there is something to say.
local function Nameplates(forever, kui)
	game, LUIm, installer = Start({forever = forever, kui = kui})
	if not game.Block("Kui Nameplates") then return end
	Check(game.Row("Kui Nameplates", 3) == nil, "the nameplates have two texts and nothing to choose")
	return game.Row("Kui Nameplates", 1).label:GetText() .. " | " .. game.Row("Kui Nameplates", 2).label:GetText()
end
for _, forever in ipairs({true, false}) do
	local on = forever and "Forever: " or "Retail: "
	for folder, part in pairs({KuiNameplates = "unofficial", Kui_Nameplates_Core = "Kui Nameplates changes"}) do
		local text = Nameplates(forever, {[folder] = true})
		Check(text and text:find(part, 1, true) and text:find("It is there", 1, true), on .. folder .. " is there")
		text = Nameplates(forever, {[folder] = false})
		Check(text and text:find(part, 1, true) and text:find("not loaded", 1, true), on .. folder .. " is turned off")
	end
	local text = Nameplates(forever, {KuiNameplates = false, Kui_Nameplates_Core = true})
	Check(text:find("changes the look", 1, true) and text:find("It is there", 1, true), on .. "the one that runs counts")
end
Check(not Nameplates(true) and game.Suggested() == "Prat, XLoot, Kui Nameplates", "Forever: a missing one is suggested")
Check(game.GetAddress("Kui Nameplates"):find("addons/kuinameplates-2-0", 1, true), "which is the one for Forever")
Check(game.Row("button", 1).spec.buttons[1].disabled(), "it is nothing to set up")
game.Choose("Bartender4")
game.SetUp()
Check(not table.concat(game.printed):find("Kui", 1, true), "and is not set up with the others")
Check(not Nameplates(false) and game.Suggested() == "Prat, XLoot", "Retail: a missing one is not suggested")
Nameplates(true, {["Prat-3.0"] = false, XLoot = false})
Check(game.Suggested() == "Kui Nameplates" and #game.Block("Prat").entries == 2 and game.Row("XLoot", 2).label:GetText():find("not loaded", 1, true), "what is installed but turned off is not suggested")

-- With its settings there it can be set up: they are overwritten, on a click and after a warning.
local function Kui(settings)
	game, LUIm, installer = Start({forever = true, kui = {KuiNameplates = true}, prepare = function(env) env.KuiNameplatesForeverDB = settings end})
	game.commands = {}
	game.env.SlashCmdList.KUINAMEPLATESFOREVER = function(text) game.commands[#game.commands + 1] = text end
	return settings
end
local function Mine()
	return {font = "arial", nameSize = 18, nameOnly = false, auraWidth = 20, minimapButton = true, width = 200, minimapAngle = 77, maxDistance = 60, thinCast = true,
		hiddenAuras = {renew = {name = "Renew"}}, seenAuras = {wrack = {id = 5}}, unknown = "x"}
end
local mine = Kui(Mine())
Check(#game.Block("Kui Nameplates").entries == 3 and game.Row("Kui Nameplates", 2).label:GetText():find("overwritten and cannot be brought back", 1, true), "what happens is said before")
Check(game.Row("Kui Nameplates", 3).spec.get() == false and game.Row("button", 1).spec.buttons[1].disabled() and Same(mine, Mine()), "it is not chosen by itself, and nothing is touched")
game.Choose("Bartender4")
game.SetUp()
installer:Install()
Check(Same(mine, Mine()) and #game.commands == 0, "nor when others are set up, or LUIm is installed")
mine = Kui(Mine())
game.Choose("Kui Nameplates")
Check(Same(mine, Mine()), "nor by choosing it alone")
game.SetUp()
Check(mine.font == "francois" and mine.nameSize == 11 and mine.nameOnly == true and mine.auraWidth == 24 and mine.minimapButton == false and mine.width == 132, "it has the settings then")
Check(mine.minimapAngle == 77 and mine.maxDistance == 60 and mine.hiddenAuras.renew and mine.seenAuras.wrack and mine.unknown == "x" and mine.titleSize == nil, "the rest stays, and nothing is added")
Check(table.concat(game.commands, ",") == "fontface francois" and game.env.KuiNameplatesForeverDB == mine, "and the addon draws anew")
Check(game.Row("Kui Nameplates", 3) == nil and game.Row("Kui Nameplates", 2).label:GetText():find("already", 1, true), "there is nothing more to do")
mine = Kui(Mine())
game.Choose("Kui Nameplates")
game.ui.combat = true
game.SetUp()
Check(Same(mine, Mine()), "not in a fight")
game.EndCombat()
Check(mine.font == "francois" and #game.ui.errors == 0, "but after it")
mine = Mine()
mine.nameSize = "large"
Kui(mine)
Check(game.Row("Kui Nameplates", 3) == nil and game.Row("Kui Nameplates", 2).label:GetText():find("It is there", 1, true), "an unknown version is left alone")

print("Addon checks passed: " .. passed)
