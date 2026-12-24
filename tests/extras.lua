-- Run from the repository root with Lua 5.1: the small extras, each turned on and off. The game around them is made of small stand-ins.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Addon = dofile("tests/fixtures/addon.lua")

local function Copy(list)
	local copy = {}
	for key, value in pairs(list or {}) do copy[key] = value end
	return copy
end

-- `prepare(env, game)` runs before LUIm is loaded.
local function Start(options, prepare)
	options = options or {}
	options.files = false
	local game = Addon(options)
	local env = game.env
	game.cvars = {WorldTextScale_v2 = "1.0", WorldTextGravity_v2 = "0.5", WorldTextRampDuration_v2 = "1.0"}
	game.setCVars = 0
	env.C_CVar = {
		GetCVar = function(name) return game.cvars[name] end,
		SetCVar = function(name, value)
			assert(game.cvars[name] ~= nil, "a setting that is not there: " .. name)
			assert(type(value) == "string", "settings are texts")
			game.cvars[name], game.setCVars = value, game.setCVars + 1
		end,
	}
	env.DAMAGE_TEXT_FONT = "Fonts\\Game.TTF"
	env.CombatTextFont = {file = "Fonts\\Game.TTF", size = 64, flags = "FIXED"}
	function env.CombatTextFont:GetFont() return self.file, self.size, self.flags end
	function env.CombatTextFont:SetFont(file, size, flags) self.file, self.size, self.flags = file, size, flags end

	local errors = {registered = {UI_ERROR_MESSAGE = true, UI_INFO_MESSAGE = true}}
	function errors:IsEventRegistered(event) return self.registered[event] == true end
	function errors:RegisterEvent(event) self.registered[event] = true end
	function errors:UnregisterEvent(event) self.registered[event] = nil end
	env.UIErrorsFrame = errors

	game.filters = {}
	env.ChatFrameUtil = {
		AddMessageEventFilter = function(event, filter) game.filters[#game.filters + 1] = {event = event, filter = filter} end,
		RemoveMessageEventFilter = function(event, filter)
			for i, entry in ipairs(game.filters) do
				if entry.event == event and entry.filter == filter then return table.remove(game.filters, i) end
			end
			error("this filter was never added")
		end,
	}
	env.ERR_LEARN_ABILITY_S = "You have learned a new ability: %s."
	env.ERR_LEARN_SPELL_S = "Neuer Zauber (gelernt): %1$s."
	env.ERR_SPELL_UNLEARNED_S = "You have unlearned %s."

	game.invited, game.group, game.leader, game.assistant = {}, false, false, false
	env.IsInGroup = function() return game.group end
	env.UnitIsGroupLeader = function() return game.leader end
	env.UnitIsGroupAssistant = function() return game.assistant end
	env.IsGuildMember = function(guid) return guid == "guild" end
	env.C_FriendList = {IsFriend = function(guid) return guid == "friend" end}
	env.C_PartyInfo = {
		InviteUnit = function(name) game.invited[#game.invited + 1] = name end,
		IsGUIDInGroup = function(guid) return guid == game.member end,
	}
	env.BNET_CLIENT_WOW = "WoW"
	game.account = {isFriend = true, gameAccountInfo = {isOnline = true, clientProgram = "WoW", wowProjectID = env.WOW_PROJECT_ID, gameAccountID = 77, playerGuid = "net"}}
	env.C_BattleNet = {
		GetAccountInfoByGUID = function(guid) return guid == "net" and game.account or nil end,
		GetAccountInfoByID = function(id) return id == 5 and game.account or nil end,
		InviteFriend = function(id) game.invited[#game.invited + 1] = id end,
	}
	if prepare then prepare(env, game) end
	game.LoadAddon()
	return game
end
local function Login(options, prepare)
	local game = Start(options, prepare)
	game.Login()
	local extras = game.LUIm:GetModule("Extras")
	function game.Set(key, value)
		extras.db.profile[key] = value
		extras:Update()
	end
	return game, extras
end
local function NoErrors(game) Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1])) end

-- ##### Off ##########################################################################################################
for _, forever in ipairs({false, true}) do
	local game, extras = Login({forever = forever})
	Check(extras.enabled and extras.eventFrame == nil, "with everything off no event is registered")
	Check(#game.filters == 0 and game.setCVars == 0 and game.env.DAMAGE_TEXT_FONT == "Fonts\\Game.TTF" and game.env.UIErrorsFrame.registered.UI_ERROR_MESSAGE, "and nothing of the game is touched")
	NoErrors(game)
end

-- ##### Invite by a word #############################################################################################
do
	local game, extras = Login()
	local function Whisper(text, guid, name, flags)
		game.invited = {}
		game.ui.Fire("CHAT_MSG_WHISPER", text, name or "Somebody-Realm", "", "", "Somebody", flags or "", 0, 0, "", 0, 1, guid or "friend", 0)
		return game.invited[1]
	end
	local function NetWhisper(text, id)
		game.invited = {}
		game.ui.Fire("CHAT_MSG_BN_WHISPER", text, "|Kq1|k", "", "", "", "", 0, 0, "", 0, 1, "", id or 5)
		return game.invited[1]
	end
	Check(not Whisper("inv") and not NetWhisper("inv"), "nobody is invited before the player turned it on")
	game.Set("invite", true)
	Check(Whisper("inv") == "Somebody-Realm" and Whisper("INV please!", "guild") and Whisper("(inv)", "net"), "friends, members of the guild and friends on Battle.net are")
	Check(not Whisper("inv", "stranger") and not Whisper("inv", "") and #game.printed == 0, "others are not, and nobody is told")
	Check(not Whisper("invisible") and not Whisper("no") and not Whisper(""), "the word has to stand by itself")
	Check(not Whisper("inv", "friend", nil, "GM"), "not the one from a game master")
	game.member = "friend"
	Check(not Whisper("inv"), "nobody who is in the group already")
	game.member = nil

	game.group = true
	Check(not Whisper("inv") and not NetWhisper("inv"), "who may not invite does not")
	game.assistant = true
	Check(Whisper("inv"), "an assistant may")
	game.assistant, game.leader = false, game.SECRET
	Check(not Whisper("inv"), "and nothing happens while that is secret")
	game.leader = true
	Check(Whisper("inv"), "the leader may")
	game.group, game.leader = false, false

	Check(not Whisper(game.SECRET) and not Whisper("inv", game.SECRET) and not Whisper("inv", "friend", game.SECRET) and not NetWhisper(game.SECRET) and not NetWhisper("inv", game.SECRET),
		"nothing happens with secret whispers")
	Check(NetWhisper("inv") == 77 and not NetWhisper("inv", 6), "a friend can whisper through Battle.net")
	local info = game.account.gameAccountInfo
	for key, value in pairs({isOnline = false, clientProgram = "App", wowProjectID = 99, gameAccountID = game.SECRET}) do
		local before = info[key]
		info[key] = value
		Check(not NetWhisper("inv"), "but has to be in this game: " .. key)
		info[key] = before
	end

	game.Set("inviteKnown", false)
	Check(Whisper("inv", "stranger") and Whisper("inv", game.SECRET) and not Whisper(game.SECRET, "stranger"), "with everybody allowed it is only about the word")
	game.Set("inviteWord", "Łączę się")
	Check(Whisper("hej, łączę się!") and not Whisper("inv"), "another word, also with other letters and several")
	game.Set("inviteWord", "  ")
	Check(not Whisper("") and not Whisper("  ") and not extras.eventFrame.events.CHAT_MSG_WHISPER, "without a word nobody is invited")
	game.Set("inviteWord", "inv")
	extras:SetEnabled(false)
	Check(not Whisper("inv"), "nor while the module is off")
	NoErrors(game)
end

-- ##### Messages #####################################################################################################
do
	local game, extras = Login()
	local registered = game.env.UIErrorsFrame.registered
	game.Set("hideErrors", true)
	Check(not registered.UI_ERROR_MESSAGE and registered.UI_INFO_MESSAGE, "only the errors are gone")
	game.env.UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE")
	Check(not registered.UI_ERROR_MESSAGE, "also after a macro or another addon turned them on again")
	extras:SetEnabled(false)
	Check(registered.UI_ERROR_MESSAGE, "they are back with the module off")
	extras:SetEnabled(true)
	game.Set("hideErrors", false)
	Check(registered.UI_ERROR_MESSAGE, "and with the setting")
	registered.UI_ERROR_MESSAGE = nil
	game.Set("hideErrors", true)
	game.Set("hideErrors", false)
	Check(not registered.UI_ERROR_MESSAGE, "what the player turned off with a macro stays off")
	game.env.UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE")
	Check(registered.UI_ERROR_MESSAGE, "and the macro works again once the extra is off")

	-- Only in fights. The size of the windows waits for the end of a fight too, and there is one handler for both.
	local function Fight(on)
		game.ui.combat = on
		game.ui.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
	end
	game.Set("errorsInFight", true)
	Check(not (extras.eventFrame and extras.eventFrame.events.PLAYER_REGEN_DISABLED), "nothing to follow while the errors are not hidden at all")
	game.Set("hideErrors", true)
	Check(registered.UI_ERROR_MESSAGE, "outside of fights they are seen")
	Fight(true)
	Check(not registered.UI_ERROR_MESSAGE, "in a fight they are hidden")
	game.env.UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE")
	Check(not registered.UI_ERROR_MESSAGE, "whatever a macro does")
	game.Set("windowScale", 0.8)
	game.Set("windowScale", 1)
	Fight(false)
	Check(registered.UI_ERROR_MESSAGE, "after it they are back")
	Fight(true)
	extras:SetEnabled(false)
	Check(registered.UI_ERROR_MESSAGE, "the module turned off in a fight gives them back")
	extras:SetEnabled(true)
	Check(not registered.UI_ERROR_MESSAGE, "turned on in a fight it hides them")
	game.LUIm.db:SetProfile("Other")
	Check(registered.UI_ERROR_MESSAGE, "another profile does not hide them")
	game.LUIm.db:SetProfile("Default")
	Check(not registered.UI_ERROR_MESSAGE, "this one does")
	game.Set("errorsInFight", false)
	Fight(false)
	Check(not registered.UI_ERROR_MESSAGE and not extras.eventFrame.events.PLAYER_REGEN_DISABLED, "without the setting they are always hidden, and nothing is followed")
	game.Set("hideErrors", false)

	game.Set("hideTalents", true)
	game.Set("hideTalents", true)
	Check(#game.filters == 1 and game.filters[1].event == "CHAT_MSG_SYSTEM", "one filter, only for system messages")
	local function Answer(text) return select("#", game.filters[1].filter({}, "CHAT_MSG_SYSTEM", text)), (game.filters[1].filter({}, "CHAT_MSG_SYSTEM", text)) end
	for _, text in ipairs({"You have learned a new ability: |Hspell:1|h[Fire (Rank 2)]|h.", "Neuer Zauber (gelernt): Feuer.", "You have unlearned Fire."}) do
		local count, hidden = Answer(text)
		Check(count == 1 and hidden == true, "hidden: " .. text)
	end
	for _, text in ipairs({"Somebody has come online.", "You have unlearned .", "He said: You have unlearned Fire.", game.SECRET}) do
		Check(Answer(text) == 0, "everything else is left to the game")
	end
	extras:SetEnabled(false)
	Check(#game.filters == 0, "the filter is gone with the module")
	NoErrors(game)
end

-- ##### Windows ######################################################################################################
do
	local game, extras
	local function CreateWindow(name, width, height)
		local window = game.env.CreateFrame("Frame", name)
		window:SetSize(width, height)
		game.env[name] = window
		return window
	end
	-- What the game does with a window that has to fit, each time it opens.
	local function Fit(window)
		window:SetScale(1)
		local ratio = math.min(game.env.UIParent:GetWidth() / (window:GetWidth() + 20), game.env.UIParent:GetHeight() / (window:GetHeight() + 20))
		if ratio < 1 then window:SetScale(ratio) end
	end
	local function Is(window, scale) return math.abs(window:GetScale() - scale) < 0.001 end
	game, extras = Login()
	local mail, map = CreateWindow("MailFrame", 338, 424), CreateWindow("WorldMapFrame", 600, 400)
	local setScale, placed = mail.SetScale, 0
	game.env.UpdateUIPanelPositions = function() placed = placed + 1 end
	mail:Hide()
	map:Hide()
	extras:Update()
	Check(mail.SetScale == setScale, "no window is hooked while the size is the one of the game")
	game.Set("windowScale", 0.8)
	Check(Is(mail, 0.8) and Is(map, 1), "windows get the size, but not the map")
	mail:Show()
	game.Set("windowScale", 0.9)
	Check(Is(mail, 0.9), "an open window gets the new size too")
	Check(placed == 0, "the game is not asked to place windows: called by an addon that taints them")
	game.Set("windowScale", 0.8)
	local spells = CreateWindow("PlayerSpellsFrame", 600, 400)
	game.ui.Fire("ADDON_LOADED", "SomethingElse")
	Check(Is(spells, 1), "other addons are not looked at")
	game.ui.Fire("ADDON_LOADED", "Blizzard_PlayerSpells")
	Check(Is(spells, 0.8), "one that is loaded later gets it at once")
	Fit(spells)
	Check(Is(spells, 0.8), "also after the game has made it fit")
	local height = game.env.UIParent:GetHeight()
	spells:SetSize(600, height * 2 - 20)
	Fit(spells)
	Check(Is(spells, 0.5), "a window that is too large stays as small as the game made it")
	game.Set("windowScale", 1.5)
	Check(Is(mail, 1.5) and Is(spells, 0.5), "none gets larger than the screen")

	game.ui.combat = true
	game.Set("windowScale", 0.7)
	local trade = CreateWindow("TradeFrame", 300, 300)
	game.ui.Fire("ADDON_LOADED", "Blizzard_Trade")
	spells:SetSize(600, 400)
	Fit(spells)
	Check(Is(mail, 1.5) and Is(trade, 1) and Is(spells, 1), "nothing changes in a fight")
	game.EndCombat()
	Check(Is(mail, 0.7) and Is(trade, 0.7) and Is(spells, 0.7), "but after it")
	game.ui.combat = true
	extras:SetEnabled(false)
	Check(Is(mail, 0.7), "turned off in a fight they wait too")
	game.EndCombat()
	Check(Is(mail, 1) and Is(trade, 1) and Is(spells, 1), "and are as they were")
	Fit(spells)
	Check(Is(spells, 1), "from then on LUIm leaves them alone")
	NoErrors(game)
end

-- ##### Numbers ######################################################################################################
local FONTS = {numbers = true, numbersFont = "Later", numbersScale = 0.5, numbersGravity = 1}
local function Saved(profile, cvars)
	return {profileKeys = {["Player - Realm"] = "Default"}, profiles = {Default = {installed = true}, Other = {installed = true}},
		namespaces = {Extras = {profiles = {Default = Copy(profile)}, global = cvars and {cvars = cvars} or nil}}}
end
local function Register(game, name)
	game.env.LibStub("LibSharedMedia-3.0"):Register("font", name, "Interface\\AddOns\\Pack\\" .. name .. ".ttf", 255)
end
do
	local game = Start({savedVariables = Saved(FONTS)})
	local env, cvars = game.env, game.cvars
	game.ui.Fire("ADDON_LOADED", "LUIm")
	Check(env.DAMAGE_TEXT_FONT == "Fonts\\Game.TTF", "a font that is not there leaves the one of the game")
	Register(game, "Later")
	Check(env.DAMAGE_TEXT_FONT == "Interface\\AddOns\\Pack\\Later.ttf", "one that another addon brings is used before the login")
	game.Login()
	local LUIm, extras = game.LUIm, game.LUIm:GetModule("Extras")
	Check(cvars.WorldTextScale_v2 == "0.5" and cvars.WorldTextGravity_v2 == "1" and cvars.WorldTextRampDuration_v2 == "1.0" and cvars.WorldTextScale == nil, "the settings of the game that are there")
	Check(env.CombatTextFont.file == "Fonts\\Game.TTF", "the scrolling text is another setting")
	local before = game.setCVars
	extras:Update()
	Check(game.setCVars == before, "nothing is set twice")

	extras.db.profile.scrolling, extras.db.profile.scrollingFont = true, "Later"
	extras:Update()
	Check(env.CombatTextFont.file:find("Later") and env.CombatTextFont.size == 64 and env.CombatTextFont.flags == "FIXED", "only the font of the scrolling text changes")

	LUIm.db:SetProfile("Other")
	Check(cvars.WorldTextScale_v2 == "1.0" and cvars.WorldTextGravity_v2 == "0.5" and next(extras.db.global.cvars) == nil, "another profile without it brings back what was there")
	Check(env.DAMAGE_TEXT_FONT == "Fonts\\Game.TTF" and env.CombatTextFont.file == "Fonts\\Game.TTF", "and the fonts")
	LUIm.db:SetProfile("Default")
	Check(cvars.WorldTextScale_v2 == "0.5" and extras.db.global.cvars.WorldTextScale_v2 == "1.0", "and back")
	extras:SetEnabled(false)
	Check(cvars.WorldTextScale_v2 == "1.0" and env.DAMAGE_TEXT_FONT == "Fonts\\Game.TTF" and env.CombatTextFont.file == "Fonts\\Game.TTF", "so does turning the module off")
	NoErrors(game)
end
do
	-- Another character changed the settings, and this one does not want them.
	local saved = Saved(FONTS, {WorldTextScale_v2 = "1.3"})
	saved.profiles.Default.modules = {Extras = false}
	local game = Login({savedVariables = saved}, function(_, game) game.cvars.WorldTextScale_v2 = "0.5" end)
	Check(game.cvars.WorldTextScale_v2 == "1.3" and game.cvars.WorldTextGravity_v2 == "0.5" and game.env.DAMAGE_TEXT_FONT == "Fonts\\Game.TTF", "they come back also while the module is off")
	NoErrors(game)
end
-- NiceDamage: on, installed but not loaded (turned off or out of date), and that without its font.
for _, state in ipairs({"on", "off", "gone"}) do
	local loaded = false
	local game = Start({savedVariables = Saved({numbers = true, numbersScale = 0.5, numbersFont = "Pepsi Modern", scrolling = true, scrollingFont = "Pepsi Modern"})}, function(env)
		env.C_AddOns.DoesAddOnExist = function(name) return name == "NiceDamage" end
		env.C_AddOns.IsAddOnLoadable = function(name, character)
			assert(name == "NiceDamage" and character == "Player-1-me")
			return state == "on", state ~= "on" and "INTERFACE_VERSION" or nil
		end
		env.C_AddOns.IsAddOnLoaded = function(name) return name == "NiceDamage" and loaded end
		if state == "gone" then env.C_UIFileAsset = {IsKnownFile = function(file) return not file:find("NiceDamage") end} end
	end)
	local LUIm = game.LUIm
	game.ui.Fire("ADDON_LOADED", "LUIm")
	loaded = state == "on"
	game.Login()
	local extras = LUIm:GetModule("Extras")
	local touched = game.setCVars > 0 and game.cvars.WorldTextScale_v2 == "0.5"
	if state == "on" then
		Check(extras:HasNiceDamage() and not touched and game.env.DAMAGE_TEXT_FONT == "Fonts\\Game.TTF" and game.env.CombatTextFont.file == "Fonts\\Game.TTF", "NiceDamage does it, so LUIm does nothing")
		extras:SetEnabled(false)
		Check(game.setCVars == 0, "also when it is turned off")
	elseif state == "off" then
		Check(touched and game.env.DAMAGE_TEXT_FONT:find("pepsi.otf", 1, true) and game.env.CombatTextFont.file:find("pepsi.otf", 1, true), "its font can be used while it is off")
	else
		Check(touched and game.env.DAMAGE_TEXT_FONT == "Fonts\\Game.TTF", "without the font the one of the game stays")
	end
	NoErrors(game)
end

do
	-- NiceDamage was turned on after LUIm had changed the numbers.
	local loaded = false
	local game = Start({savedVariables = Saved(FONTS, {WorldTextScale_v2 = "1.3"})}, function(env, game)
		game.cvars.WorldTextScale_v2 = "0.5"
		env.C_AddOns.IsAddOnLoadable = function() return true end
		env.C_AddOns.IsAddOnLoaded = function(name) return name == "NiceDamage" and loaded end
	end)
	game.ui.Fire("ADDON_LOADED", "LUIm")
	local extras = game.LUIm:GetModule("Extras")
	Check(game.cvars.WorldTextScale_v2 == "1.3" and next(extras.db.global.cvars) == nil, "what LUIm had changed goes back before NiceDamage is loaded")
	loaded, game.cvars.WorldTextScale_v2 = true, "2"
	game.Login()
	extras:SetEnabled(false)
	Check(game.cvars.WorldTextScale_v2 == "2", "and what NiceDamage sets is left alone")
	NoErrors(game)
end

-- ##### Things to Use ################################################################################################
local MARKS = {graphicsOutlineMode = "1", raidGraphicsOutlineMode = "1", outlineModeShowLootEffectWhenDisabled = "0",
	SoftTargetInteract = "1", SoftTargetInteractArc = "0", SoftTargetInteractRange = "10.000000", SoftTargetIconInteract = "1", SoftTargetIconGameObject = "0", SoftTargetLowPriorityIcons = "0"}
local function AddMarks(_, game) for name, value in pairs(MARKS) do game.cvars[name] = value end end
local function SameMarks(game) for name, value in pairs(MARKS) do if game.cvars[name] ~= value then return false end end return true end
do
	local game, extras = Login(nil, AddMarks)
	local cvars, saved = game.cvars, extras.db.global.marks
	Check(extras:HasMarks("glow") and extras:HasMarks("icon") and extras:GetMark("glow") == "outline" and extras:GetMark("icon") == "usual", "how the game is set")
	Check(game.setCVars == 0 and not extras:HasOldMarks(), "nothing changes by itself")
	extras:SetMark("glow", "outline")
	Check(game.setCVars == 0 and cvars.graphicsOutlineMode == "1", "what is there already is not chosen again")
	extras:SetMark("glow", "sparkles")
	Check(cvars.graphicsOutlineMode == "0" and cvars.raidGraphicsOutlineMode == "0" and cvars.outlineModeShowLootEffectWhenDisabled == "1" and extras:GetMark("glow") == "sparkles", "sparkles")
	Check(saved.graphicsOutlineMode == "1" and saved.SoftTargetInteract == nil and cvars.SoftTargetInteract == "1", "only what was chosen")
	extras:SetMark("glow", "none")
	Check(extras:GetMark("glow") == "none" and saved.graphicsOutlineMode == "1" and saved.outlineModeShowLootEffectWhenDisabled == nil, "what was there first is remembered")
	extras:SetMark("glow", "outline")
	Check(cvars.graphicsOutlineMode == "2" and extras:GetMark("glow") == "outline", "an outline")
	extras:SetMark("icon", "far")
	Check(cvars.SoftTargetInteract == "3" and cvars.SoftTargetInteractRange == "60" and cvars.SoftTargetIconGameObject == "1" and extras:GetMark("icon") == "far", "the icon")
	extras:SetMark("icon", "none")
	Check(extras:GetMark("icon") == "none" and #extras:GetMarkItems("icon") == 3, "none")
	cvars.SoftTargetIconGameObject = "1"
	Check(extras:GetMark("icon") == "other" and #extras:GetMarkItems("icon") == 4, "something else")

	-- What another choice had widened does not stay behind an icon that is gone.
	cvars.SoftTargetIconGameObject = "0"
	Check(tonumber(cvars.SoftTargetInteractRange) == 10 and cvars.SoftTargetInteract == "1" and cvars.SoftTargetInteractArc == "0", "None: the search is as before")
	-- All of the values count.
	extras:SetMark("glow", "sparkles")
	cvars.raidGraphicsOutlineMode = "2"
	Check(extras:GetMark("glow") == "other", "outlines in raids are not only sparkles")
	extras:SetMark("glow", "sparkles")
	Check(cvars.raidGraphicsOutlineMode == "0" and extras:GetMark("glow") == "sparkles", "and can be corrected")
	-- In a fight the last choice counts, also when it is the one that is set.
	game.ui.combat = true
	extras:SetMark("glow", "none")
	extras:SetMark("glow", "sparkles")
	extras:SetMark("icon", "far")
	extras:SetMark("icon", "usual")
	local before = game.setCVars
	game.EndCombat()
	Check(extras:GetMark("glow") == "sparkles" and extras:GetMark("icon") == "usual" and game.setCVars <= before + 3, "the last choice counts")

	-- Neither a profile nor the module touches them.
	local count = game.setCVars
	game.LUIm.db:SetProfile("Second")
	extras:SetEnabled(false)
	Check(game.setCVars == count and extras:HasOldMarks(), "they belong to no profile")
	game.ui.combat = true
	extras:RestoreMarks()
	Check(game.setCVars == count and table.concat(game.printed):find("after the fight", 1, true), "not in a fight")
	game.EndCombat()
	Check(SameMarks(game) and not extras:HasOldMarks(), "everything is back")
	NoErrors(game)
end
do
	-- A client that keeps its value, and one that does not have all of them.
	local game, extras = Login(nil, function(env, game)
		AddMarks(env, game)
		env.C_CVar.SetCVar = function() return false end
	end)
	extras:SetMark("glow", "sparkles")
	Check(table.concat(game.printed):find("did not take over", 1, true), "a refusal is said")
	Check(not extras:HasOldMarks(), "and nothing is there to bring back")
	-- What cannot be brought back is not forgotten.
	extras.db.global.marks.graphicsOutlineMode = "2"
	extras:RestoreMarks()
	Check(extras.db.global.marks.graphicsOutlineMode == "2" and #game.printed >= 2, "a refused way back is said and stays possible")
	game.cvars.SoftTargetInteractArc = nil
	Check(extras:HasMarks("glow") and not extras:HasMarks("icon"), "what is not there is not offered")
	extras:SetMark("icon", "far")
	NoErrors(game)
end
do
	-- The installer.
	local game, extras = Login(nil, AddMarks)
	local installer = game.LUIm.Installer
	installer:Show()
	installer:SetWay("steps")
	installer.window:OpenPage("game")
	game.ui.Update(1)
	local function Row(i) return installer.window.pages.view.blocks[1].entries[i].row end
	Check(Row(3).spec.name == "Sparkles in place of outlines" and Row(3).spec.get() == false and Row(4).spec.get() == false, "nothing is chosen at first")
	installer:Install()
	Check(game.setCVars == 0 and SameMarks(game), "so nothing changes")
	installer:Show() installer.window:OpenPage("game")
	Row(3).spec.set(true)
	Check(game.setCVars == 0, "nor before the click on Install")
	installer:Install()
	Check(extras:GetMark("glow") == "sparkles" and extras:GetMark("icon") == "usual" and extras:HasOldMarks(), "what was chosen is set")
	Check(Row(3).spec.disabled() and Row(3).spec.get(), "and is on")
	installer:Install()
	NoErrors(game)
end

-- ##### Settings #####################################################################################################
do
	local game, extras = Login()
	local LUIm = game.LUIm
	LUIm.Options:Toggle()
	LUIm.Options.window:OpenPage("module:Extras")
	game.ui.Update(1)
	NoErrors(game)
	local rows = {}
	for _, section in ipairs(extras:CreateSections()) do
		for _, row in ipairs(section.rows) do if row.name then rows[section.title .. "/" .. row.name] = row end end
	end
	Check(rows["Invite by a word/Word"].disabled() and rows["Numbers above enemies/Font"].disabled(), "what belongs to an extra waits for it")
	rows["Numbers above enemies/Enabled"].set(true)
	rows["Numbers above enemies/Scale"].set(2)
	Check(not rows["Numbers above enemies/Font"].disabled() and game.cvars.WorldTextScale_v2 == "2", "settings work at once")

	-- A profile of somebody else.
	extras.db.profile.invite, extras.db.profile.inviteKnown, extras.db.profile.hideErrors = true, false, true
	local content = LUIm.Sharing.Read(LUIm.Sharing.Export())
	Check(content.trades and content.modules.Extras.inviteKnown == false, "inviting is one of the settings to be asked about")
	LUIm.Sharing.Create(content, "Plain", false)
	LUIm.Sharing.Create(content, "Trusted", true)
	LUIm.db:SetProfile("Plain")
	local plain = extras.db.profile
	Check(not plain.invite and plain.inviteKnown and plain.hideErrors and plain.numbersScale == 2, "without a yes nobody is invited by it")
	LUIm.db:SetProfile("Trusted")
	Check(extras.db.profile.invite and not extras.db.profile.inviteKnown, "with one it is taken over")
	NoErrors(game)
end

-- ##### Values nobody planned for ####################################################################################
for _, others in ipairs({false, true}) do
	local game, extras = Login(nil, function(env, addons)
		AddMarks(env, addons)
		if others then env.C_AddOns.IsAddOnLoaded = function(name) return name == "NiceDamage" end end
	end)
	local window = game.env.CreateFrame("Frame", "CharacterFrame", game.env.UIParent)
	window:SetSize(600, 500)
	window:SetPoint("CENTER", game.env.UIParent, "CENTER", 0, 0)
	dofile("tests/fixtures/sweep.lua")(game.ui, Check, extras:CreateSections(), function() return {window = window} end, function(why)
		Check(window:GetWidth() * window:GetScale() <= game.env.UIParent:GetWidth() and window:GetHeight() * window:GetScale() <= game.env.UIParent:GetHeight(), why .. ": a window fits on the screen")
		Check(others or not extras.db.profile.numbers or tonumber(game.cvars.WorldTextScale_v2) == extras.db.profile.numbersScale, why .. ": the numbers are as large as it was set")
	end)
	extras:SetEnabled(false)
	Check(window:GetScale() == 1 and tonumber(game.cvars.WorldTextScale_v2) == 1 and game.env.UIErrorsFrame.registered.UI_ERROR_MESSAGE and #game.filters == 0, "turned off, everything is as it was")
	NoErrors(game)
end

print("Extras checks passed: " .. passed)
