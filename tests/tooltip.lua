-- Run from the repository root with Lua 5.1: the tooltips.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Load = dofile("tests/fixtures/addon.lua")

local function Near(a, b) return math.abs(a - b) < 0.001 end

-- A secret value. Like in the client it can be stored, written and joined to a text, and everything else is an error at once. A comparison
-- with a value of another type cannot be noticed here.
local function NewSecret(name)
	local secret = newproxy(true)
	local meta = getmetatable(secret)
	for _, event in ipairs({"__index", "__newindex", "__call", "__add", "__sub", "__mul", "__div", "__mod", "__pow", "__unm", "__len", "__eq", "__lt", "__le"}) do
		meta[event] = function() error("a secret value was used: " .. name .. " " .. event, 2) end
	end
	meta.__tostring = function() return "<" .. name .. ">" end
	meta.__concat = function() return secret end
	return secret
end
local function IsSecret(value) return type(value) == "userdata" end

local function Start(options)
	options = options or {}
	local game = Load({files = false, forever = options.forever, savedVariables = options.savedVariables})
	local env = game.env
	env.issecretvalue = IsSecret
	local function HasSecret(...)
		for i = 1, select("#", ...) do if IsSecret((select(i, ...))) then return true end end
		return false
	end
	-- What the game formats from a secret is secret too.
	env.string = setmetatable({format = function(...)
		if HasSecret(...) then return (NewSecret("formatted")) end
		return string.format(...)
	end}, {__index = string})
	env.AbbreviateNumbers = function(value) return IsSecret(value) and NewSecret("abbreviated") or string.format("%dK", value / 1000) end
	game.units.wolf = {name = "Timber Wolf", reaction = 2, level = 62, percent = 12.4, health = 31000, creature = "Beast", classification = "elite"}
	game.units.friend = {name = "Friend", player = true, class = "PRIEST", level = 60, race = "Dwarf", guild = "Guild", myGuild = true, percent = 100, health = 4000}
	local connected = env.UnitIsConnected
	env.UnitIsConnected = function(unit) return game.units[unit].connected or connected(unit) end
	if options.before then options.before(game) end
	game.LoadAddon()
	game.Login()
	game.ui.Update(0)
	return game, game.LUIm:GetModule("Tooltip"), env.GameTooltip
end

local function Rows(module)
	local rows = {}
	for _, section in ipairs(module:CreateSections()) do
		for _, row in ipairs(section.rows) do if row.name then rows[row.name] = row end end
		if section.title == "Position" then rows.reset = section.action end
	end
	return rows
end

for _, forever in ipairs({false, true}) do
	local game, module, tooltip = Start({forever = forever, before = function(game)
		game.CreateTooltip("GameNoHeaderTooltip", true)
		game.env.ShoppingTooltip1.CompareHeader = game.env.CreateFrame("Frame", nil, game.env.ShoppingTooltip1)
		local label = game.env.ShoppingTooltip1.CompareHeader
		label.picture = label:CreateTexture()
		label.picture.IsObjectType = function(_, kind) return kind == "Texture" end
		label.GetRegions = function() return label.picture end
		game.env.FriendsTooltip = {} -- not a frame
	end})
	local ui, env, LUIm = game.ui, game.env, game.LUIm
	local width, height = env.UIParent:GetWidth(), env.UIParent:GetHeight()
	local function Skin(frame)
		for _, child in ipairs(frame.children) do if child.neon then return child end end
	end

	-- ##### Look #####################################################################################################
	local skin = Skin(tooltip)
	Check(skin and skin:IsShown() and tooltip.NineSlice:GetAlpha() == 0 and Skin(env.ItemRefTooltip) and Skin(env.ShoppingTooltip2), "tooltips have the look of LUIm")
	Check(skin.fill.color[4] == 0.8 and skin.fill.color[1] == 0 and skin.fill.parent == tooltip and skin.fill.layer == "BACKGROUND", "black, below the text")
	Check(not Skin(env.GameNoHeaderTooltip) and env.GameNoHeaderTooltip.NineSlice:GetAlpha() == 1, "one that is forbidden is left alone")
	local label = env.ShoppingTooltip1.CompareHeader
	Check(label.picture:GetAlpha() == 0 and #label.regions == 2 and label.regions[2]:IsShown(), "the label of a comparison fits")
	LUIm:SetAccentCustom(true)
	LUIm:SetAccentColor(1, 0.5, 0)
	Check(skin.neon.pieces[1].color[2] == 0.5 and skin.neon.pieces[3].color[3] == 0, "the line follows the accent")
	local late = game.CreateTooltip("EncounterJournalTooltip")
	ui.Fire("ADDON_LOADED", "Blizzard_EncounterJournal")
	ui.Update(0)
	Check(Skin(late) and late.NineSlice:GetAlpha() == 0, "tooltips that are loaded later get it too")

	-- ##### Place ####################################################################################################
	env.GameTooltip_SetDefaultAnchor(tooltip, env.UIParent)
	tooltip:SetText("Short")
	tooltip:Show()
	local boxWidth, boxHeight = module.db.profile.width, module.HEAD_HEIGHT
	local left, top = tooltip:GetLeft(), tooltip:GetTop()
	Check(Near(left, width - 280 - boxWidth) and Near(top, height / 2 + 40 + boxHeight / 2), "the default place is LUIm's")
	tooltip:AddLine("A much longer line that makes it wider and also higher")
	Check(Near(tooltip:GetLeft(), left) and Near(tooltip:GetTop(), top) and tooltip:GetWidth() > 300, "from there it grows to the right and down")
	tooltip:SetOwner(env.UIParent)
	tooltip:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 5, -5)
	tooltip:SetText("At a button")
	Check(Near(tooltip:GetLeft(), 5), "a tooltip beside something stays there")

	-- ##### Head #####################################################################################################
	local function Texts()
		local head = module.head
		local list = {}
		for i, key in ipairs({"levelText", "nameText", "kind", "rank", "percent", "health", "target"}) do
			list[i] = head[key]:IsShown() and head[key]:GetText() or ""
		end
		return table.concat(list, "|")
	end
	-- Where every part of the head is, from the corner of the tooltip.
	local function Places()
		local head, list = module.head, {}
		for _, key in ipairs({"levelText", "nameText", "kind", "rank", "bar", "targetLabel", "target"}) do
			local part = head[key]
			local point = part.points[1]
			assert(point[2] == head or key == "levelText", key .. " depends on something that changes")
			list[#list + 1] = key .. " " .. point[1] .. " " .. point[3] .. " " .. point[4] .. " " .. point[5] .. " " .. tostring(part.width)
		end
		list[#list + 1] = head:GetLeft() - tooltip:GetLeft() .. " " .. tooltip:GetTop() - head:GetTop() .. " " .. head:GetWidth()
		return table.concat(list, "\n")
	end
	game.units.wolf.lines = {"Elwynn Forest"}
	game.units.wolftarget = {name = "Friend", player = true, class = "PRIEST"}
	Check(game.ShowUnit("wolf"), "the tooltip of a creature")
	local head = module.head
	Check(head:IsVisible() and Texts() == "62|Timber Wolf|Beast|Elite|12%|31K|Friend", "has everything in the head: " .. Texts())
	Check(#tooltip.lines == 2 and tooltip.lines[1] == " " and tooltip.lines[2] == "Elwynn Forest", "and only the rest below: " .. table.concat(tooltip.lines, ", "))
	Check(tooltip:GetWidth() == 220 and head:GetWidth() == 220, "220 wide")
	-- The first line lies behind the last row, the second one is free.
	Check(tooltip.padding[4] + 10 + 16 >= -head.target.points[1][5] and tooltip.padding[4] + 10 + 18 >= head:GetHeight() and tooltip:GetHeight() > head:GetHeight(),
		"with room for the head: " .. tooltip.padding[4])
	Check(head.bar.value == 12.4 and head.bar.high == 100 and tooltip.StatusBar:GetAlpha() == 0, "one bar for the health")
	local r, g, b = LUIm:GetColor("Standing2")
	Check(head.nameText.textColor[1] == r and head.nameText.textColor[2] == g and head.bar.barColor[1] == r and head.bar.barColor[3] == b, "in the color of the reaction")
	Check(head.levelText.textColor[1] == LUIm:GetColor("DiffEqual"), "the level in the one of its difficulty")
	local places = Places()

	game.units.friend.lines = {guild = "Guild"}
	game.ShowUnit("friend")
	Check(Texts() == "60|Friend|Dwarf||100%|4K|", "a player without a target: " .. Texts())
	Check(Places() == places, "everything is where it was:\n" .. Places() .. "\n\n" .. places)
	r, g, b = LUIm:GetColor("PRIEST")
	Check(head.nameText.textColor[1] == r and head.nameText.textColor[2] == g and head.nameText.textColor[3] == b, "in the color of the class")
	Check(table.concat(tooltip.lines, "|") == " |Guild|Class", "guild and class are only in the lines of the game, also where the class has a type: " .. table.concat(tooltip.lines, "|"))
	tooltip:AddLine("Another addon has a very long line, longer than the tooltip of a unit is wide")
	Check(Places() == places and tooltip:GetWidth() > 220, "long lines of others move nothing")
	Check(head.nameText.wrap == false and head.nameText.width and head.kind.width + head.rank.width <= head.nameText.width, "long names are cut")

	-- ##### Faction ##################################################################################################
	local function IsColor(color, key)
		local r, g, b = LUIm:GetColor(key)
		return color[1] == r and color[2] == g and color[3] == b
	end
	local function IsBlack() return skin.fill.color[1] == 0 and skin.fill.color[2] == 0 and skin.fill.color[3] == 0 and skin.fill.color[4] == 0.8 end
	Check(IsColor(head.kind.textColor, "Good") and IsBlack(), "the race of the own faction is green, on black")
	game.units.enemy = {name = "Enemy", player = true, class = "ROGUE", level = 60, race = "Undead", faction = "Horde", percent = 100, health = 4000}
	game.ShowUnit("enemy")
	Check(Texts() == "60|Enemy|Undead||100%|4K|" and Places() == places, "everything of a player of the other faction is in its place: " .. Texts())
	Check(IsColor(head.kind.textColor, "Bad"), "the race is red")
	local back = skin.fill.color
	Check(back[1] > 0.1 and back[1] < 0.35 and back[1] > 2 * back[2] and back[1] > 2 * back[3] and back[4] == 0.8, "and the background too, but dark")
	tooltip:SetText("An item")
	Check(IsBlack(), "the next tooltip is black again: an item")
	for _, unit in ipairs({"wolf", "friend"}) do
		game.ShowUnit("enemy")
		Check(not IsBlack(), "red")
		tooltip:SetUnit(unit)
		Check(IsBlack() and IsColor(head.kind.textColor, "Good") == (unit == "friend"), "black for " .. unit)
	end
	Check(IsColor(module.head.kind.textColor, "Good"), "green again")
	game.ShowUnit("enemy")
	tooltip:Hide()
	Check(IsBlack(), "black when it is closed")
	game.units.wolf.faction = "Horde"
	game.ShowUnit("wolf")
	Check(IsBlack() and head.kind.textColor[1] == 0.68, "a creature has no faction here")
	-- Nobody can be told from others without knowing both factions.
	for _, faction in ipairs({"Neutral", false}) do
		game.units.enemy.faction = faction
		game.ShowUnit("enemy")
		Check(IsBlack() and head.kind.textColor[1] == 0.68, "a player without a faction: " .. tostring(faction))
		game.units.player.faction, game.units.enemy.faction = faction, "Horde"
		game.ShowUnit("enemy")
		Check(IsBlack() and head.kind.textColor[1] == 0.68, "or if it is the own one that is missing: " .. tostring(faction))
		game.units.player.faction = nil
	end
	game.units.player.faction = "Horde"
	game.ShowUnit("enemy")
	Check(IsBlack() and IsColor(head.kind.textColor, "Good"), "for the Horde it is the other way round")
	game.ShowUnit("friend")
	Check(not IsBlack() and IsColor(head.kind.textColor, "Bad"), "with the Alliance in red")
	game.units.player.faction = nil
	Rows(module)["Mark the other faction"].set(false)
	game.ShowUnit("enemy")
	Check(IsBlack() and IsColor(head.kind.textColor, "Bad"), "without the background the race still tells it")
	Rows(module)["Mark the other faction"].set(true)
	game.ShowUnit("enemy")
	module:SetEnabled(false)
	Check(IsBlack(), "turned off with a red one open")
	module:SetEnabled(true)
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))

	-- What changes while it is open.
	game.units.wolf.percent, game.units.wolf.health = 5, 12000
	game.ShowUnit("wolf")
	game.units.wolf.percent, game.units.wolf.health, game.units.wolf.dead = 0, 0, true
	tooltip.StatusBar.scripts.OnValueChanged(tooltip.StatusBar, 0)
	Check(Texts() == "62|Timber Wolf|Beast|Elite|Dead||Friend" and head.bar.value == 0, "the health follows the bar of the game: " .. Texts())
	game.units.wolf.dead = nil
	game.units.wolftarget = nil
	ui.Fire("UNIT_TARGET", "nameplate3")
	Check(not head.target:IsShown() and not head.targetLabel:IsShown() and Places() == places, "the target its event")
	game.units.wolf, game.wolf = nil, game.units.wolf
	ui.Fire("UNIT_TARGET", "nameplate3")
	tooltip.StatusBar.scripts.OnValueChanged(tooltip.StatusBar, 0)
	Check(#ui.errors == 0 and Texts():find("Timber Wolf"), "a unit that is gone while the tooltip fades")
	game.units.wolf = game.wolf
	game.units.wolf.level = -1
	game.ShowUnit("wolf")
	Check(head.levelText:GetText() == "??", "a level that is too high")
	game.units.wolf.level = 62

	-- A unit that becomes somebody else.
	game.units.target, game.units.targettarget = game.units.wolf, game.units.friend
	game.ShowUnit("target")
	game.units.target = game.units.friend
	ui.Fire("PLAYER_TARGET_CHANGED")
	Check(Texts():find("^60|Friend|Dwarf|") and module.unit == "target" and tooltip.lines[2] == "Guild", "another target: " .. Texts())
	game.ShowUnit("targettarget")
	game.units.targettarget = game.units.wolf
	ui.Fire("UNIT_TARGET", "target")
	Check(Texts():find("^62|Timber Wolf"), "another target of the target: " .. Texts())
	game.units.target, game.units.targettarget = nil, nil
	ui.Fire("PLAYER_TARGET_CHANGED")
	Check(Texts():find("^62|Timber Wolf") and #ui.errors == 0, "no target leaves it as it was")

	-- Something else in the same tooltip.
	tooltip:SetText("An item")
	Check(not head:IsShown() and not module.unit and tooltip.padding[4] == 0 and tooltip.minimum == 0 and tooltip.StatusBar:GetAlpha() == 1, "the head goes with the unit")
	Check(tooltip:GetWidth() < 100, "an item has its own width")
	game.ShowUnit("wolf")
	tooltip:Hide()
	Check(not head:IsShown() and not module.unit and tooltip.padding[4] == 0, "also when the tooltip closes")
	tooltip:SetOwner(env.UIParent)
	tooltip:SetPoint("TOPLEFT", module.box, "TOPLEFT", 0, 0)
	tooltip:AddLine("Title")
	tooltip:ProcessInfo({append = true, tooltipData = game.GetUnitData("wolf")})
	Check(not module.unit and tooltip.lines[2] == "name of wolf", "a unit that is added to another tooltip has no head")
	env.ItemRefTooltip:SetOwner(env.UIParent)
	env.ItemRefTooltip:SetUnit("wolf")
	Check(not module.unit and env.ItemRefTooltip.lines[1] == "name of wolf", "nor one in another tooltip")

	-- ##### Secret Values ############################################################################################
	local function Secret(name) return NewSecret(name) end
	local fields = {"name", "class", "race", "creature", "faction", "level", "percent", "health", "guild", "myGuild", "reaction", "classification", "dead", "ghost"}
	for _, player in ipairs({true, false, Secret("player")}) do
		game.units.mouseover, game.units.mouseovertarget = {player = player, lines = {"Zone"}}, {player = player}
		for _, field in ipairs(fields) do game.units.mouseover[field], game.units.mouseovertarget[field] = Secret(field), Secret(field) end
		game.units.mouseover.connected = Secret("connected")
		local data = game.GetUnitData("mouseover")
		data.guid, data.lines[1].unitToken, data.lines[1].leftText = Secret("guid"), Secret("unit"), Secret("text")
		-- The size of a tooltip with secret texts is secret as well.
		local own = {}
		for _, method in ipairs({"GetWidth", "GetHeight", "GetSize", "GetLeft", "GetRight", "GetTop", "GetBottom", "GetPoint", "GetPadding", "GetMinimumWidth", "NumLines"}) do
			own[method] = rawget(tooltip, method) or false
			tooltip[method] = function() error("the tooltip was measured: " .. method, 2) end
			module.head[method], skin[method] = tooltip[method], tooltip[method]
		end
		Check(game.ShowUnit("mouseover", data) and module.unit == "mouseover", "the unit is found although the game keeps it secret")
		tooltip.StatusBar.scripts.OnValueChanged(tooltip.StatusBar, Secret("value"))
		ui.Fire("UNIT_TARGET", Secret("unit"))
		LUIm:SetAccentColor(1, 0.5, 0)
		module:Update()
		Check(#ui.errors == 0, "nothing secret is touched: " .. tostring(ui.errors[1]))
		Check(IsSecret(head.bar.value) and head.nameText:GetText():find("^<") and head.levelText:GetText() == "<level>" and head.percent:GetText() == "<formatted>"
			and head.health:GetText() == "<abbreviated>" and head.kind:GetText():find("^<") and head.target:GetText():find("^<"), "all of it is passed on: " .. Texts())
		-- When it is not known whether it is a player, the line with the type may be a class.
		Check(table.concat(tooltip.lines, "|") == (player == false and " |Zone" or " |Class|Zone"),
			"and the lines of the game are still left out: " .. table.concat(tooltip.lines, "|"))
		Check(IsBlack() and head.kind.textColor[1] == 0.68, "a faction that is secret is none")
		for method, func in pairs(own) do
			tooltip[method] = func or nil
			module.head[method], skin[method] = nil, nil
		end
		Check(Places() == places, "and in the same places")
	end
	-- On a frame of a unit the frame knows whom it is about.
	local owner = env.CreateFrame("Button", nil, env.UIParent)
	owner.attributes = {unit = "friend"}
	local data = game.GetUnitData("friend")
	data.guid, data.lines[1].unitToken = Secret("guid"), Secret("unit")
	env.GameTooltip_SetDefaultAnchor(tooltip, owner)
	tooltip:ProcessInfo({tooltipData = data})
	Check(module.unit == "friend", "the owner of the tooltip is asked first")
	env.GameTooltip_SetDefaultAnchor(tooltip, owner)
	owner.IsForbidden = function() return true end
	tooltip:ProcessInfo({tooltipData = data})
	Check(not module.unit, "but not one that is forbidden")
	tooltip:SetOwner(env.CreateFrame("Frame", nil, env.UIParent))
	tooltip:ProcessInfo({tooltipData = data})
	Check(not module.unit, "the one under the mouse is only meant by tooltips of the world")
	data.guid = "guid-far away"
	game.ShowUnit("friend", data)
	Check(not module.unit and tooltip.lines[2] == "Guild", "and not when it is known to be somebody else")
	data.guid = Secret("guid")
	game.units.mouseover, game.units.mouseovertarget = nil, nil
	game.ShowUnit("friend", data)
	Check(not module.unit and not head:IsShown() and #tooltip.lines == 4, "for a unit that cannot be found the lines of the game stay: " .. #tooltip.lines)

	-- ##### Combat ###################################################################################################
	local rows = Rows(module)
	game.ShowUnit("wolf")
	ui.Fire("PLAYER_REGEN_DISABLED")
	ui.combat = true
	Check(tooltip:IsShown() and game.ShowUnit("wolf") and tooltip:IsShown(), "units have tooltips in combat")
	game.EndCombat()
	rows["Hide units in fights"].set(true)
	game.ShowUnit("wolf")
	tooltip.widgetContainer = {widgetSetID = Secret("widgets")}
	ui.Fire("PLAYER_REGEN_DISABLED")
	Check(tooltip:IsShown(), "one with widgets is left to the game")
	ui.combat = true
	tooltip:ProcessInfo({tooltipData = game.GetUnitData("wolf")})
	Check(tooltip:IsShown() and head:IsShown(), "and does not become empty when the game writes it again")
	game.EndCombat()
	tooltip.widgetContainer.widgetSetID = nil
	ui.Fire("PLAYER_REGEN_DISABLED")
	Check(not tooltip:IsShown(), "a fight closes the one that is open")
	ui.combat = true
	Check(not game.ShowUnit("wolf") and not tooltip:IsShown(), "and there are no others")
	tooltip:SetOwner(env.UIParent)
	tooltip:SetPoint("TOPLEFT", module.box, "TOPLEFT", 0, 0)
	tooltip:SetText("An item")
	tooltip:Show()
	Check(tooltip:IsShown(), "of items there are")
	tooltip:ProcessInfo({append = true, tooltipData = game.GetUnitData("wolf")})
	Check(tooltip:IsShown() and tooltip.lines[2] == "name of wolf", "also with a unit in them")
	game.EndCombat()
	Check(game.ShowUnit("wolf") and tooltip:IsShown(), "after the fight they are back")
	rows["Hide units in fights"].set(false)

	-- ##### Settings #################################################################################################
	rows["Scale"].set(1.5)
	Check(tooltip:GetScale() == 1.5 and env.ShoppingTooltip1:GetScale() == 1.5, "another size, for the ones to compare too")
	game.ShowUnit("wolf")
	Check(Near(tooltip:GetLeft() * 1.5, module.box:GetLeft()) and Near(tooltip:GetTop() * 1.5, module.box:GetTop()) and Near(module.box:GetWidth(), 330), "the corner stays")
	rows["Scale"].set(1)
	Check(tooltip:GetScale() == 1, "and back")
	rows["Horizontal"].set(500)
	Check(Near(module.box:GetRight(), width) and module.db.profile.x == 500, "the place stays on the screen")
	rows.reset.onClick()
	Check(module.db.profile.x == -280 and Near(module.box:GetRight(), width - 280), "back to its place")
	Check(not module.mover, "nothing to drag while it is locked")
	rows["Lock position"].set(false)
	Check(module.mover:IsVisible(), "unlocked it can be dragged")
	ui.cursor = {100, 100}
	ui.Run(module.mover, "OnDragStart")
	ui.cursor = {100 - 50 * env.UIParent:GetEffectiveScale(), 100}
	ui.Update(0)
	Check(module.db.profile.x == -330 and Near(module.box:GetRight(), width - 330), "it follows the mouse")
	ui.Fire("PLAYER_REGEN_DISABLED")
	Check(not module.mover:IsShown(), "a fight ends that")
	ui.Fire("PLAYER_REGEN_ENABLED")
	Check(module.mover:IsShown(), "until it is over")

	-- ##### Off and On ###############################################################################################
	rows["Scale"].set(1.2)
	game.ShowUnit("wolf")
	module:SetEnabled(false)
	Check(tooltip.NineSlice:GetAlpha() == 1 and not skin:IsShown() and not skin.fill:IsShown() and tooltip:GetScale() == 1 and label.picture:GetAlpha() == 1 and not label.regions[2]:IsShown(),
		"turned off, the look of the game is back")
	Check(not head:IsShown() and tooltip.StatusBar:GetAlpha() == 1 and tooltip.padding[4] == 0 and not module.mover:IsShown(), "without the head")
	game.ShowUnit("wolf")
	Check(not module.unit and #tooltip.lines == 4 and tooltip.points[1][2] == env.GameTooltipDefaultContainer, "and so are its lines and its place")
	rows["Scale"].set(1)
	rows["Horizontal"].set(-100)
	Check(tooltip:GetScale() == 1 and not module.mover:IsShown(), "settings wait for the module")
	module:SetEnabled(true)
	Check(skin:IsShown() and tooltip.NineSlice:GetAlpha() == 0 and Near(module.box:GetRight(), width - 100), "and on again")
	game.ShowUnit("wolf")
	Check(module.unit == "wolf" and head:IsShown() and #tooltip.lines == 2, "with the head")

	-- An error in one part leaves the others.
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	game.units.wolf.level = {}
	game.ShowUnit("wolf")
	Check(#ui.errors == 1 and Texts() == "|Timber Wolf|Beast|Elite|0%|0K|" and head:IsShown(), "an error in one part leaves the others: " .. Texts())
end

-- ##### Settings of the Look and of What Is Hidden ###################################################################
do
	local game, module, tooltip = Start()
	local env, ui, LUIm = game.env, game.ui, game.LUIm
	local rows = Rows(module)
	local function Skin(frame)
		for _, child in ipairs(frame.children) do if child.neon then return child end end
	end
	local skin, other = Skin(tooltip), Skin(env.ItemRefTooltip)

	-- The background and the line.
	rows["Background"].set(0.3)
	Check(skin.fill.color[4] == 0.3 and other.fill.color[4] == 0.3, "all of them are fainter")
	game.units.enemy = {name = "Enemy", player = true, class = "ROGUE", level = 60, race = "Undead", faction = "Horde", percent = 100, health = 4000}
	game.ShowUnit("enemy")
	Check(skin.fill.color[1] > 0.1 and skin.fill.color[4] == 0.3, "also in red")
	rows["Background"].set(1)
	Check(skin.fill.color[1] > 0.1 and skin.fill.color[4] == 1 and other.fill.color[1] == 0, "the open one stays red, the others black")
	rows["Background"].set(0)
	Check(skin.fill.color[4] == 0, "none")
	tooltip:Hide()
	Check(skin.neon:IsShown(), "with a line by default")
	rows["Neon line"].set(false)
	Check(not skin.neon:IsShown() and not other.neon:IsShown() and skin:IsShown(), "without it")
	rows["Neon line"].set(true)
	Check(skin.neon:IsShown(), "and with it")

	-- The width and the bar.
	game.ShowUnit("wolf")
	local head = module.head
	Check(head:GetWidth() == 220 and tooltip:GetWidth() == 220 and head.bar:GetWidth() == 200, "220 by default")
	for _, width in ipairs({400, 180}) do
		rows["Width"].set(width)
		game.ShowUnit("wolf")
		Check(head:GetWidth() == width and tooltip:GetWidth() == width and head.bar:GetWidth() == width - 20 and Near(module.box:GetWidth(), width), "a width of " .. width)
		Check(head.kind.width + head.rank.width == head.nameText.width and head.target.width == head.nameText.width and head.nameText.width == width - 61, "for the texts too")
	end
	local flat = head.bar.barTexture
	rows["Texture"].set("LUIm Gradient")
	Check(head.bar.barTexture == LUIm:GetMedia("statusbar", "LUIm Gradient") and flat ~= LUIm:GetMedia("statusbar", "LUIm Gradient"), "another texture")
	rows["Texture"].set("Gone")
	game.ShowUnit("wolf")
	Check(#ui.errors == 0 and head:IsVisible(), "one that is not installed any more")

	-- At the mouse.
	rows["At the mouse"].set(true)
	game.ShowUnit("wolf")
	Check(tooltip.anchor == "ANCHOR_CURSOR" and tooltip.owner == env.UIParent and #tooltip.points == 0 and module.unit == "wolf", "at the mouse, for the same owner")
	Check(rows["Horizontal"].disabled() and rows["Vertical"].disabled() and rows["Lock position"].disabled() and not (rows["At the mouse"].disabled and rows["At the mouse"].disabled()), "the place does not matter then")
	module.db.profile.unlocked = true
	module:Update()
	Check(not module.mover or not module.mover:IsShown(), "and there is nothing to drag")
	rows["At the mouse"].set(false)
	Check(module.mover:IsShown(), "until it has a place again")
	module.db.profile.unlocked = false
	module:Update()
	game.ShowUnit("wolf")
	Check(tooltip.points[1][2] == module.box, "at its place")

	-- None on the frames of units.
	local owner = env.CreateFrame("Button", nil, env.UIParent)
	owner.attributes = {unit = "friend"}
	local function ShowAt(frame, unit)
		env.GameTooltip_SetDefaultAnchor(tooltip, frame)
		return tooltip:ProcessInfo({tooltipData = game.GetUnitData(unit)})
	end
	Check(ShowAt(owner, "friend"), "frames of units have tooltips by default")
	rows["Hide on unit frames"].set(true)
	Check(not ShowAt(owner, "friend") and not tooltip:IsShown(), "or none")
	Check(game.ShowUnit("friend") and tooltip:IsShown(), "in the world they stay")
	Check(ShowAt(env.CreateFrame("Frame", nil, env.UIParent), "friend"), "and at other frames")
	owner.IsForbidden = function() return true end
	Check(ShowAt(owner, "friend") and #ui.errors == 0, "a forbidden one is not asked")

	-- Spells in a fight.
	local kinds = env.Enum.TooltipDataType
	local function ShowKind(kind, append)
		if not append then
			tooltip:SetOwner(owner)
			tooltip:SetText("Before")
			tooltip:Show()
		end
		return tooltip:ProcessInfo({append = append, tooltipData = {type = kind, lines = {{type = 0, leftText = "Text"}}}})
	end
	ui.combat = true
	Check(ShowKind(kinds.Spell), "they are shown by default")
	ui.combat = false
	ui.combat = false
	Check(ShowKind(kinds.Spell), "one is open")
	ui.Fire("PLAYER_REGEN_DISABLED")
	Check(tooltip:IsShown(), "and stays when a fight begins")
	rows["Hide spells in fights"].set(true)
	Check(ShowKind(kinds.Spell), "and outside of a fight")
	ui.Fire("PLAYER_REGEN_DISABLED")
	Check(not tooltip:IsShown(), "a fight closes the one that is open")
	ShowKind(kinds.Spell)
	ShowKind(kinds.Item)
	ui.Fire("PLAYER_REGEN_DISABLED")
	Check(tooltip:IsShown(), "but not one of an item after it")
	ui.combat = true
	for _, kind in ipairs({"Spell", "PetAction", "Macro"}) do Check(not ShowKind(kinds[kind]) and not tooltip:IsShown(), "hidden in a fight: " .. kind) end
	Check(ShowKind(kinds.Item) and tooltip:IsShown() and ShowKind(kinds.Spell, true), "items stay, also with a spell in them")
	env.ItemRefTooltip:SetOwner(env.UIParent)
	Check(env.ItemRefTooltip:ProcessInfo({tooltipData = {type = kinds.Spell, lines = {{type = 0, leftText = "Text"}}}}), "and what was opened by a click")
	Check(game.ShowUnit("wolf"), "units have a setting of their own")

	-- Another profile, and the module off.
	rows["Width"].set(300)
	rows["Background"].set(0.5)
	LUIm.db:SetProfile("Other")
	Check(ShowKind(kinds.Spell) and skin.fill.color[4] == 0.8 and head:GetWidth() == 220 and Near(module.box:GetWidth(), 220), "another profile")
	LUIm.db:SetProfile("Default")
	Check(not ShowKind(kinds.Spell) and skin.fill.color[4] == 0.5 and head:GetWidth() == 300, "the first one again")
	module:SetEnabled(false)
	Check(ShowKind(kinds.Spell), "turned off nothing is hidden")
	rows["At the mouse"].set(true)
	game.ShowUnit("wolf")
	Check(tooltip.points[1][2] == env.GameTooltipDefaultContainer, "nor placed")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

-- ##### Values Nobody Planned For ####################################################################################
do
	local game, module, tooltip = Start()
	local ui, env, db = game.ui, game.env, module.db.profile
	local head, skin
	for _, child in ipairs(tooltip.children) do skin = child.neon and child or skin end
	Check(skin.edge.top.color[4] == 1, "a black edge")
	dofile("tests/fixtures/sweep.lua")(ui, Check, module:CreateSections(), function()
		if not env.InCombatLockdown() then game.ShowUnit("wolf") end
		head = module.head
		return {tooltip = tooltip, box = module.box}
	end, function(why)
		local box, screen = module.box, env.UIParent
		Check(box:GetLeft() >= -0.01 and box:GetRight() <= screen:GetWidth() + 0.01 and box:GetTop() <= screen:GetHeight() + 0.01 and box:GetBottom() >= -0.01, why .. ": on the screen")
		Check(not head or head.kind:GetWidth() >= 40, why .. ": there is room for the kind")
	end)
	Check(head ~= nil, "there was a head")
	db.opacity = 0
	module:Update()
	Check(skin.fill.color[4] == 0 and skin.edge.top.color[4] == 0 and skin.edge.left.color[4] == 0, "without a background there is no empty frame around the text")
	db.opacity = 0.4
	module:Update()
	Check(Near(skin.edge.top.color[4], 0.5), "it fades with it")
	db.opacity = 1
	module:Update()
	Check(skin.edge.top.color[4] == 1 and #ui.errors == 0, "never darker than black: " .. tostring(ui.errors[1]))
end

-- A client without a kind for macros.
do
	local game = Start({before = function(client) client.env.Enum.TooltipDataType.Macro = nil end})
	Check(#game.ui.errors == 0 and game.ShowUnit("wolf"), "a kind that is missing is left out")
end

-- ##### Names ########################################################################################################
local game, module = Start({before = function(client) client.env.UnitName = function() return "Friend", "Realm" end end})
game.ShowUnit("friend")
Check(module.head.nameText:GetText() == "Friend-Realm", "in Retail with the realm")
game.env.NameUtil = {FormatUnitNameForDisplay = function() return "Friend Surname" end}
game.ShowUnit("friend")
Check(module.head.nameText:GetText() == "Friend Surname", "in Forever with the surname")

-- ##### Special Cases ################################################################################################
-- A client that has no kind for one of the lines.
game, module = Start({before = function(client) client.env.Enum.TooltipDataLineType.UnitType = nil end})
Check(#game.ui.errors == 0 and game.ShowUnit("wolf") and #game.env.GameTooltip.lines == 2, "a line without a kind stays")

-- Turned off from the start.
game, module = Start({savedVariables = {profileKeys = {["Player - Realm"] = "Default"}, profiles = {Default = {modules = {Tooltip = false}}}}})
Check(not module.enabled and not module.box and game.env.GameTooltip.NineSlice:GetAlpha() == 1, "a module that is off makes nothing")
module:SetEnabled(true)
Check(game.env.GameTooltip.NineSlice:GetAlpha() == 0 and #game.ui.errors == 0, "it can be turned on later")

-- Beside LUI.
for _, on in ipairs({true, false}) do
	local printed = 0
	game = Start({before = function(client)
		client.env.LUI = {GetModule = function() return {IsEnabled = function() return on end} end}
		client.env.DEFAULT_CHAT_FRAME = {AddMessage = function(_, text) if text:find("LUI are on too") then printed = printed + 1 end end}
		client.env.print = function(...) if table.concat({...}, " "):find("LUI are on too") then printed = printed + 1 end end
	end})
	Check(printed == (on and 1 or 0) and #game.ui.errors == 0, "two modules for the tooltips are one too many")
end

-- The layouts, and what they look like in the installer.
local canvas, boxes = game.env.CreateFrame("Frame", nil, game.env.UIParent), {}
canvas:SetSize(300, 200)
canvas:SetPoint("CENTER", game.env.UIParent, "CENTER", 0, 0)
canvas.scale = 0.2
function canvas:Box()
	boxes[#boxes + 1] = game.env.CreateFrame("Frame", nil, self)
	return boxes[#boxes]
end
module = game.LUIm:GetModule("Tooltip")
for _, layout in ipairs({"lui", "compact"}) do module.info.drawLayout(canvas, game.LUIm:GetLayoutSettings(module, layout)) end
Check(#boxes == 6 and boxes[1]:GetWidth() == 44 and Near(boxes[1]:GetHeight(), module.HEAD_HEIGHT * 0.2) and game.LUIm:GetLayoutSettings(module, "compact").x == -550, "the picture of a layout")
Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
print("Tooltip checks passed: " .. passed)
