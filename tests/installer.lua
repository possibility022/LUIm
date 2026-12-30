-- Run from the repository root with Lua 5.1: the installer and its layouts.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Addon = dofile("tests/fixtures/addon.lua")

local function Start(options, prepare)
	local game = Addon(options)
	if prepare then prepare(game.LUIm) end
	game.Login()
	game.ui.Fire("PLAYER_ENTERING_WORLD")
	game.ui.Update(1)
	game.ui.Update(1)
	return game, game.LUIm, game.LUIm.Installer, game.LUIm:GetModule("UnitFrames")
end
local function Button(buttons, text)
	for _, button in ipairs(buttons) do
		if button.frame:IsShown() and button.label:GetText() == text then return button.frame end
	end
	error("there is no button " .. text, 2)
end
local function Cards(installer)
	if installer.window:GetPage() ~= "layout" then installer.window:OpenPage("layout") end
	return installer.window.pages.view.customs[installer.window.pages.view.blocks[1].entries[1].spec].cards
end
-- "Install" is on the last page.
local function Press(game, side, text)
	if text == "Install" then game.LUIm.Installer.window:OpenPage("done") end
	game.ui.Click(Button(game.LUIm.Installer.window["footer" .. side], text))
	game.ui.Update(1)
end

-- ##### The first time ###############################################################################################
local game, LUIm, installer, unitframes = Start()
Check(#game.ui.errors == 0, "it opens without errors: " .. tostring(game.ui.errors[1]))
Check(installer.window:IsShown(), "it comes at the first login")
Check(#Cards(installer) == 2 and Cards(installer)[1].item.id == "lui", "with two layouts, LUI first")
Check(Cards(installer)[1].canvas.used > 10 and Cards(installer)[2].canvas.used > 10, "and a picture of each")
Check(unitframes.db.profile.units.player.x == -200, "nothing changes before something is installed")

game.ui.Click(Cards(installer)[2].frame)
Check(unitframes.db.profile.units.player.x == -200, "also not by a choice")
Press(game, "Right", "Install")
local units = unitframes.db.profile.units
Check(not installer.window:IsShown() and LUIm.db.profile.layout == "compact", "without settings nothing is asked")
Check(units.player.x == -235 and units.player.foot == 0 and not units.raid.enabled, "the module has its part of the layout")
Check(units.player.width == 250 and units.target.debuffs.enabled, "the rest are the defaults")
Check(not LUIm.db.profile.accent.custom, "also of the shared settings")
for key, unit in pairs(unitframes.info.defaults.profile.units) do
	for _, bar in ipairs({"health", "power"}) do
		Check(units[key][bar].color == unit[bar].color, "the layout keeps the colors of LUI: " .. key .. " " .. bar)
	end
end
local player = unitframes.frames.player[1]
Check(player.settings == units.player and player:GetHeight() == 40, "the frames follow at once")
for _, key in ipairs({"player", "target"}) do
	local frame = unitframes.frames[key][1]
	Check(frame:GetHeight() == 40 and frame.Health:GetBottom() - frame.Power:GetTop() == 2 and frame.Power:GetBottom() == frame:GetBottom(), "a line between health and power, in a frame as high as before: " .. key)
	Check(frame.Power.barTexture == frame.Health.barTexture and frame.backdrop.fill:GetTexture() ~= frame.Health.barTexture, "with the same texture: " .. key)
end
Check(player.Castbar:GetBottom() >= player:GetTop(), "the cast bar stays clear of the frame")
local target = unitframes.frames.target[1]
Check(units.player.x == -units.target.x and units.player.y == units.target.y and units.player.width == units.target.width, "player and target mirror each other")
Check(units.player.castbar.x == -units.target.castbar.x and units.player.castbar.point == "CENTER" and units.target.castbar.point == "CENTER", "their cast bars do too")
for key, value in pairs(units.target.castbar) do
	if key ~= "x" and type(value) ~= "table" then Check(units.player.castbar[key] == value, "everything else at the cast bars is equal: " .. key) end
end
Check(player.Castbar:GetTop() == target.Castbar:GetTop() and player.Castbar:GetWidth() == 360 and target.Castbar:GetWidth() == 360 and player.Castbar:GetHeight() == target.Castbar:GetHeight(),
	"on the screen as well")
local middle = game.env.UIParent:GetWidth() / 2
Check(math.abs(middle - player.Castbar:GetRight() - (target.Castbar:GetLeft() - middle)) < 0.01, "with the same distance from the middle")
Check(player.Castbar.iconHolder:IsShown() and player.Castbar.iconHolder:GetWidth() == target.Castbar.iconHolder:GetWidth()
	and math.abs(player.Castbar:GetLeft() - player.Castbar.iconHolder:GetRight() - (target.Castbar:GetLeft() - target.Castbar.iconHolder:GetRight())) < 0.01, "and the icon at the left of both")
Check(LUIm:GetModule("Bags").db.profile.x == -615 and LUIm:GetModule("Bags").db.profile.y == 217 and LUIm:GetModule("DamageMeter").db.profile.neon == "none", "other modules have their part")
Check(player.Health:GetHeight() == 28 and player.Power:GetHeight() == 10, "the bars of the player are as high as the ones of the target")
Check(player.Health.barTexture:find("flat") and player.Castbar.barTexture:find("gradient"), "with their texture")
for _, layout in ipairs(LUIm.layouts) do
	local settings = LUIm:GetLayoutSettings(unitframes, layout.id).units
	Check(settings.target.texts.name.outline == "OUTLINE", "so does the name of the target: " .. layout.id)
	for _, key in ipairs({"player", "target"}) do
		Check(settings[key].texts.health.outline == "OUTLINE" and settings[key].texts.power.outline == "OUTLINE", "the numbers have an outline: " .. layout.id .. " " .. key)
	end
end

Check(units.target.texts.name.y >= 8 and units.target.icons.leader.y <= 10, "the name of the target leaves room for the crown of a leader")
Check(units.focus.y == units.targettarget.y and units.focus.x == -units.targettarget.x, "the focus is opposite of the target's target")
Check(units.target.texts.name.format == "levelname", "the name of the target comes with its level")
for _, id in ipairs({"health", "power", "percent"}) do
	for _, key in ipairs({"format", "size", "outline", "color", "y", "whenEmpty", "whenFull"}) do
		Check(units.player.texts[id][key] == units.target.texts[id][key], "player and target show their numbers alike: " .. id .. " " .. key)
	end
end

-- ##### Again ########################################################################################################
game.env.SlashCmdList.LUIM("install")
game.ui.Update(1)
units.player.width = 300
game.ui.Click(Cards(installer)[1].frame)
Press(game, "Right", "Install")
Check(units.player.width == 300 and LUIm.UI.Dialog:IsShown(), "settings are not replaced without a question")
game.ui.Click(Button(LUIm.UI.Dialog.buttons, "Install"))
game.ui.Update(1)
units = unitframes.db.profile.units
Check(units.player.width == 250 and units.player.x == -200 and units.raid.enabled and LUIm.db.profile.layout == "lui", "then the other layout leaves nothing behind")
Check(units.player.foot == 1, "in any module")
LUIm.layouts[2].profile = {accent = {custom = true, b = 0.5}}
LUIm:SetLayout("compact")
Check(LUIm.db.profile.accent.custom and LUIm.db.profile.accent.b == 0.5, "a layout can also change the shared settings")

-- ##### Profiles from before the cast bars mirrored each other #######################################################
local OLD = {x = -230, y = -371, castbar = {width = 250, height = 20, icon = false, point = "CENTER", relativePoint = "CENTER", x = -230, y = -340}}
local function Old(layout, change)
	local player = LUIm.Copy(OLD)
	if change then change(player) end
	return layout, player
end
local function StartOld(profiles)
	local saved = {profileKeys = {}, profiles = {}, namespaces = {UnitFrames = {profiles = {}}}}
	for name, make in pairs(profiles) do
		local layout, player = make()
		saved.profiles[name] = {installed = true, layout = layout}
		saved.namespaces.UnitFrames.profiles[name] = {units = {player = player}}
	end
	game, LUIm, installer, unitframes = Start({savedVariables = saved})
	Check(#game.ui.errors == 0, "it starts with old settings: " .. tostring(game.ui.errors[1]))
end
local function IsNew(bar)
	return bar.width == 360 and bar.height == 33 and bar.icon and bar.x == -390 and bar.y == -120 and bar.point == "CENTER" and bar.relativePoint == "CENTER"
end
StartOld({
	Default = function() return Old("compact") end,
	Later = function() return Old("compact", function(player) player.castbar.alpha = 0.5 end) end,
	MovedBar = function() return Old("compact", function(player) player.castbar.y = -300 end) end,
	MovedFrame = function() return Old("compact", function(player) player.y = -350 end) end,
	Lui = function() return Old("lui") end,
})
units = unitframes.db.profile.units
Check(units.player.x == -235 and IsNew(units.player.castbar) and unitframes.frames.player[1].Castbar:GetWidth() == 360, "a saved profile of Compact with the old values gets the new ones")
Check(unitframes.db.sv.profiles.Later.units.player.x == -230, "one that is not in use is left alone")
LUIm.db:SetProfile("Later")
game.ui.Update(1)
units = unitframes.db.profile.units
Check(units.player.x == -235 and IsNew(units.player.castbar) and units.player.castbar.alpha == 0.5 and unitframes.frames.player[1].Castbar:GetWidth() == 360, "until it is used")
units.player.x, units.player.castbar.x, units.player.castbar.y, units.player.castbar.width, units.player.castbar.height, units.player.castbar.icon = -230, -230, -340, 250, 20, false
LUIm.db:SetProfile("MovedBar")
units = unitframes.db.profile.units
Check(units.player.x == -235 and units.player.castbar.y == -300 and units.player.castbar.width == 250, "a cast bar that was changed stays")
LUIm.db:SetProfile("MovedFrame")
units = unitframes.db.profile.units
Check(units.player.x == -230 and IsNew(units.player.castbar), "and so does a frame that was moved")
LUIm.db:SetProfile("Lui")
units = unitframes.db.profile.units
Check(units.player.x == -230 and units.player.castbar.width == 250, "another layout is not touched")
LUIm.db:SetProfile("Later")
Check(unitframes.db.profile.units.player.x == -230 and unitframes.db.profile.units.player.castbar.width == 250, "it happens once: who wants the old values can have them")

-- ##### Profiles from before the flat bars ###########################################################################
do
	-- As "Compact" was saved, by a version that had already mirrored the cast bars or by an older one.
	local function Unit(change)
		local unit = {foot = -2, power = {y = 2}}
		if change then change(unit) end
		return unit
	end
	local function Saved(mirrored, player, style)
		return {mirrored = mirrored, style = style or {healthTexture = "LUIm Flat", powerTexture = "LUIm Flat Lower", castbarTexture = "LUIm Flat"},
			units = {player = player or Unit(), target = Unit(), focus = {style = {own = true, healthTexture = "LUIm Flat", powerTexture = "LUIm Smooth"}}}}
	end
	local profiles = {
		Default = Saved(true), Older = Saved(nil),
		Texture = Saved(true, nil, {healthTexture = "LUIm Neon Bar", powerTexture = "LUIm Flat Lower", castbarTexture = "Blizzard", borderSize = 9}),
		Taller = Saved(true, Unit(function(unit) unit.health = {height = 50} end)),
		Moved = Saved(true, Unit(function(unit) unit.power.y = 5 end)),
		Lui = {mirrored = true, style = {healthTexture = "LUIm Flat"}, units = {player = Unit()}},
	}
	local saved = {profileKeys = {}, profiles = {}, namespaces = {UnitFrames = {profiles = profiles}}}
	for name in pairs(profiles) do saved.profiles[name] = {installed = true, layout = name == "Lui" and "lui" or "compact"} end
	local game, LUIm, _, unitframes = Start({savedVariables = saved})
	local function Use(name)
		LUIm.db:SetProfile(name)
		game.ui.Update(1)
		Check(#game.ui.errors == 0, "no errors with the profile " .. name .. ": " .. tostring(game.ui.errors[1]))
		local profile = unitframes.db.profile
		return profile.style, profile.units, unitframes.frames.player[1]
	end
	for _, name in ipairs({"Default", "Older"}) do
		local style, units, player = Use(name)
		Check(style.healthTexture == "Flat" and style.powerTexture == "Flat" and style.castbarTexture == "LUI_Gradient", "the bars get the flat texture: " .. name)
		for _, key in ipairs({"player", "target"}) do
			local unit = units[key]
			Check(unit.health.height == 28 and unit.power.height == 10 and unit.power.y == 0 and unit.foot == 0, "and the line between them: " .. name .. " " .. key)
		end
		Check(player:GetHeight() == 40 and player.Power:GetHeight() == 10 and player.Power:GetBottom() == player:GetBottom(), "the frame and the power stay as they were: " .. name)
		Check(units.focus.style.healthTexture == "Flat" and units.focus.style.powerTexture == "LUIm Smooth", "so does a style of a single unit, but not its other texture: " .. name)
	end
	local style, units = Use("Texture")
	Check(style.healthTexture == "LUIm Neon Bar" and style.powerTexture == "Flat" and style.castbarTexture == "Blizzard" and style.borderSize == 9 and units.player.foot == 0, "what the player has chosen stays")
	local _, taller, player = Use("Taller")
	Check(taller.player.health.height == 48 and player:GetHeight() == 60 and player.Power:GetBottom() == player:GetBottom(), "a frame with another height keeps it")
	_, units = Use("Moved")
	Check(units.player.power.y == 5 and units.player.foot == -2 and units.player.health.height == 30 and units.target.foot == 0, "bars that were moved are left alone")
	style, units = Use("Lui")
	Check(style.healthTexture == "LUIm Flat" and style.powerTexture == "Flat" and units.player.foot == -2, "in another layout only the default changes")
	units = select(2, Use("Default"))
	units.player.power.y, units.player.foot = 2, -2
	unitframes.db.profile.style.healthTexture = "LUIm Flat"
	Use("Lui")
	style, units = Use("Default")
	Check(units.player.foot == -2 and style.healthTexture == "LUIm Flat", "it happens once")
end

-- ##### Not now ######################################################################################################
game, LUIm, installer = Start()
Press(game, "Left", "Not Now")
Check(not installer.window:IsShown() and LUIm.db.profile.installed and not LUIm.db.profile.layout, "it can be left out")
game, LUIm, installer = Start()
installer.window:Hide()
Check(not LUIm.db.profile.installed and not LUIm.isNew, "to be closed, also by the game, is no answer")
game, LUIm, installer = Start({savedVariables = {profileKeys = {}, profiles = {Default = {installed = true}}}})
Check(not installer.window and not LUIm.isNew, "and does not come again")
game, LUIm, installer = Start({savedVariables = {profileKeys = {}, profiles = {Default = {}}}})
Press(game, "Right", "Install")
Check(LUIm.UI.Dialog:IsShown(), "settings from before the installer count as settings")

-- ##### Modules and pages of others ##################################################################################
local order = {}
local other
game, LUIm, installer, unitframes = Start(nil, function(addon)
	other = addon:NewModule("Other", {title = "Other", defaults = {profile = {size = 1, list = {a = 1, b = 2}}}, layouts = {compact = {size = 2, list = {b = 3}}}})
	function other:OnEnable() order[#order + 1] = "enabled " .. self.db.profile.size end
	function other:OnProfileChanged() order[#order + 1] = "changed " .. self.db.profile.size end
	addon.Installer:AddPage({id = "broken", title = "Broken", sections = {}, install = function() error("broken") end})
	addon.Installer:AddPage({id = "more", title = "More", sections = {}, install = function() order[#order + 1] = "page " .. other.db.profile.size end})
end)
game.ui.Click(Cards(installer)[2].frame)
installer:SetWay("steps")
installer.window:OpenPage("modules")
local rows = installer.window.pages.view.blocks[1].entries
Check(#rows == 18, "every module can be chosen")
rows[1].row.spec.set(false)
Check(unitframes.enabled, "which also waits")
Press(game, "Right", "Install")
Check(table.concat(order, ", ") == "enabled 1, page 2, changed 2", "the pages come first, then the modules hear of it once: " .. table.concat(order, ", "))
Check(other.db.profile.list.a == 1 and other.db.profile.list.b == 3, "a layout changes only what it names")
Check(not unitframes.enabled and LUIm.db.profile.modules.UnitFrames == false and other.enabled, "a module that was not wanted is off")
Check(#game.ui.errors == 1 and LUIm.db.profile.installed, "an error on a page does not stop the others")

-- ##### The two ways through it ######################################################################################
do
	local game, LUIm, installer, unitframes = Start()
	local window, ui = installer.window, game.ui
	game.env.LibStub("LibSharedMedia-3.0"):Register("statusbar", "Flat", "Interface\\AddOns\\SharedMedia\\statusbar\\Flat") -- of the addon LUIm requires
	local function Shown(side)
		local names = {}
		for _, button in ipairs(window["footer" .. side]) do if button.frame:IsShown() then names[#names + 1] = button.label:GetText() end end
		return table.concat(names, " ")
	end
	local function Page() return window.pages.view end
	local function Walk()
		local list = {window:GetPage()}
		while Shown("Right"):find("Next") do
			Press(game, "Right", "Next")
			Check(window:GetPage() ~= list[#list] and #ui.errors == 0, "the next page opens: " .. tostring(ui.errors[1]))
			list[#list + 1] = window:GetPage()
		end
		return list
	end
	local function Way(id)
		window:OpenPage("start")
		for _, card in ipairs(Page().customs[Page().blocks[1].entries[1].spec].cards) do if card.item.id == id then ui.Click(card.frame) end end
		ui.Update(1)
	end
	local function Summary()
		window:OpenPage("done")
		local parts = {}
		for _, block in ipairs(Page().blocks) do
			local entry = block.entries[1]
			if not entry.hidden then parts[#parts + 1] = (block.section.title or "") .. "=" .. entry.spec.text() end
		end
		return table.concat(parts, "|")
	end

	Check(window:GetPage() == "start" and installer.way == "quick" and Shown("Right") == "Next" and Shown("Left") == "Not Now", "it begins with the choice of the way")
	Check(table.concat(Walk(), " ") == "start layout addons done", "the quick way has the layout and the other addons")
	Check(Shown("Right") == "Install Back", "only the last page installs")
	Press(game, "Right", "Back")
	Check(window:GetPage() == "addons" and Shown("Right") == "Next Back", "there is a way back")
	Check(not window:OpenPage("modules"), "the other pages are not there")

	Way("steps")
	Check(installer.way == "steps" and window:GetPage() == "start", "a click chooses the other way and stays on the page")
	-- A module that is off by default has its page once it is wanted.
	Check(not installer.IsModuleChosen(LUIm:GetModule("ActionBars")), "the action bars are off by default")
	installer.ChooseModule(LUIm:GetModule("ActionBars"), true)
	local list = Walk()
	Check(#list == #installer.pages + #LUIm.modules + 1, "it has all pages, one for every module, and the last one: " .. #list)
	Check(list[3] == "look" and list[4] == "modules" and list[5] == "module:UnitFrames" and list[#list] == "done", "in their order")

	-- A page of a module.
	for _, module in ipairs(LUIm.modules) do
		window:OpenPage("module:" .. module.name)
		ui.Update(1)
		local rows = Page().blocks[1].entries
		Check(rows[1].spec.get() == true, "the switch is on: " .. module.name)
		Check(rows[2] and Page().customs[rows[2].spec].canvas.used > 0, "with a picture: " .. module.name)
		local settings = module.info.defaults.profile
		Check(module.info.choices and #Page().blocks[2].entries > 0, "and something to choose: " .. module.name)
		for i, choice in ipairs(module.info.choices) do
			Check(choice.key == nil or settings[choice.key] ~= nil, module.name .. " has the setting " .. tostring(choice.key))
			local row = Page().blocks[2].entries[i].spec
			local value = row.get()
			Check(value ~= nil, "it has a value: " .. module.name .. " " .. choice.name)
			if choice.kind == "toggle" then
				row.set(not value)
				Check(row.get() == not value, "and can be turned: " .. choice.name)
				row.set(value)
			elseif choice.kind == "slider" then
				Check(value >= choice.min and value <= choice.max, "within its limits: " .. choice.name)
			else
				local found
				for _, item in ipairs(type(choice.items) == "function" and choice.items() or choice.items) do found = found or item.value == value end
				Check(found, "one of its entries: " .. choice.name)
			end
		end
		window:RefreshPage()
		Check(#ui.errors == 0, "the page of " .. module.name .. ": " .. tostring(ui.errors[1]))
	end
	Way("quick")
	Way("steps")

	local map, bags = LUIm:GetModule("Minimap"), LUIm:GetModule("Bags")
	window:OpenPage("module:Minimap")
	local size = Page().blocks[2].entries[1].spec
	Check(size.get() == 250, "it begins with the settings of the layout")
	size.set(180)
	Check(size.get() == 180 and map.db.profile.size == 250, "a choice waits for the click on Install")
	Check(installer.GetChosenSettings(map).size == 180, "but is in the picture")
	window:OpenPage("module:UnitFrames")
	Page().blocks[2].entries[3].spec.set(false)
	window:OpenPage("module:Bags")
	Page().blocks[1].entries[1].spec.set(false)
	window:RefreshPage()
	Check(Page().blocks[2].entries[1].spec.disabled(), "nothing to choose for a module that is off")
	for _, id in ipairs(Walk()) do Check(id ~= "module:Bags" or window:GetPage() ~= id, "and nothing to stop for") end
	window:OpenPage("module:DamageMeter")
	Press(game, "Right", "Next")
	Check(window:GetPage() == "module:Bank", "its page is skipped: " .. window:GetPage())
	Press(game, "Right", "Back")
	Check(window:GetPage() == "module:DamageMeter", "also on the way back")
	ui.Click(Cards(installer)[2].frame)
	local text = Summary()
	Check(text:find("Layout=Compact", 1, true) and text:find("Turned off: Bags, Action Bars.", 1, true) and text:find("With your choices: Unit Frames, Minimap.", 1, true), "the last page says what happens: " .. text)
	Check(not text:find("are replaced", 1, true), "there is nothing to lose the first time")

	-- The dock: its bars go where the map will be, and there is a picture of one that was not made yet.
	do
		local dock = LUIm:GetModule("Dock")
		local real, given = dock.info.getAreas, nil
		dock.info.getAreas = function(add, settings, getSettings) given = getSettings return real(add, settings, getSettings) end
		window:OpenPage("module:Dock")
		ui.Update(1)
		Check(given and given(map).point == "BOTTOMRIGHT" and given(map).size == 180, "the picture of the dock knows the chosen place of the map")
		dock.info.getAreas = real
		local canvas = Page().customs[Page().blocks[1].entries[2].spec].canvas
		local frame, without = dock.frame, nil
		dock.frame = nil
		canvas:DrawChosen(400, nil, dock)
		without = canvas.used
		canvas:DrawModule(400, dock)
		Check(canvas.used == without + 3, "a dock that is not there yet is drawn: the shade, a bar and its line")
		dock.frame = frame
	end

	-- Color and font.
	do
		window:OpenPage("look")
		local rows = Page().blocks[1].entries
		Check(rows[1].spec.get() == false and rows[2].spec.disabled() and rows[3].spec.get() == "LUIm Noto Sans", "the color of the class and the usual font")
		Check(not Summary():find("Accent color", 1, true), "nothing chosen, nothing to say")
		window:OpenPage("look")
		rows = Page().blocks[1].entries
		rows[1].spec.set(true)
		rows[2].spec.set(1, 0.5, 0)
		rows[3].spec.set("LUIm Prototype")
		local r, g, b = rows[2].spec.get()
		Check(r == 1 and g == 0.5 and b == 0 and not rows[2].spec.disabled() and rows[3].spec.get() == "LUIm Prototype", "the page shows what was chosen")
		Check(not LUIm.db.profile.accent.custom and LUIm.db.profile.font == "LUIm Noto Sans", "which waits for the click")
		Check(Summary():find("Accent color: Custom. Font: LUIm Prototype.", 1, true), "the last page says it")
	end

	-- What is not on the way does not happen.
	Way("quick")
	text = Summary()
	Check(not text:find("Bags", 1, true) and not text:find("choices", 1, true) and text:find("Layout=Compact", 1, true), "the quick way forgets what was chosen on other pages: " .. text)
	Check(not text:find("Accent color", 1, true), "the color and the font too")
	Way("steps")
	window:OpenPage("look") Page().blocks[1].entries[1].spec.set(true) Page().blocks[1].entries[2].spec.set(1, 0.5, 0)
	Page().blocks[1].entries[3].spec.set("LUIm Prototype")
	window:OpenPage("module:Minimap") Page().blocks[2].entries[1].spec.set(180)
	window:OpenPage("module:UnitFrames") Page().blocks[2].entries[3].spec.set(true)
	window:OpenPage("module:Bags") Page().blocks[1].entries[1].spec.set(false)
	Press(game, "Right", "Install")
	Check(map.db.profile.size == 180 and map.db.profile.point == "BOTTOMRIGHT" and unitframes.db.profile.units.raid.enabled, "Install writes the choices over the layout")
	Check(not bags.enabled and LUIm.db.profile.modules.Bags == false and LUIm.db.profile.modules.Minimap == nil, "and only the modules that are not as by default")

	Check(LUIm.db.profile.accent.custom and select(2, LUIm:GetAccent()) == 0.5 and LUIm.GetFontName() == "LUIm Prototype", "with the color and the font")

	-- Again: what is off stays off, although the layout starts from the defaults.
	installer:Show()
	Check(window:GetPage() == "start", "it begins at the beginning again")
	Way("quick")
	Check(Summary():find("Turned off: Bags, Action Bars.", 1, true) and Summary():find("are replaced", 1, true), "it says what stays off, and what is lost")
	installer:Install()
	Check(not bags.enabled and LUIm.db.profile.modules.Bags == false and map.db.profile.size == 250, "a module that was off stays off, the rest are the defaults")
	Check(LUIm.GetFontName() == "LUIm Noto Sans" and not LUIm.db.profile.accent.custom, "the color and the font are the usual ones again")
	Check(#ui.errors == 0, "without errors: " .. tostring(ui.errors[1]))
end

-- ##### Every layout #################################################################################################
-- A key with a mistake in it would do nothing, and nobody would notice.
local function Compare(changes, defaults, path)
	for key, value in pairs(changes) do
		local default = defaults[key]
		Check(type(value) == type(default), path .. "." .. key .. " is a setting")
		if type(value) == "table" then Compare(value, default, path .. "." .. key) end
	end
end
for _, forever in ipairs({false, true}) do
	game, LUIm, installer = Start({forever = forever})
	for _, module in ipairs(LUIm.modules) do
		for id, changes in pairs(module.info.layouts or {}) do
			Check(LUIm:GetLayout(id), module.name .. " knows a layout that is not there: " .. id)
			Compare(changes, module.info.defaults.profile, id)
		end
	end
	for _, layout in ipairs(LUIm.layouts) do
		if layout.profile then Compare(layout.profile, LUIm.defaults.profile, layout.id) end
		LUIm:SetLayout(layout.id)
		LUIm:ApplyProfile()
		game.ui.Update(1)
		Check(#game.ui.errors == 0, layout.id .. " works: " .. tostring(game.ui.errors[1]))
	end
end
Check(not pcall(LUIm.SetLayout, LUIm, "nothing"), "a layout that is not there is refused")
game.ui.combat = true
LUIm:SetLayout("lui")
LUIm:ApplyProfile()
game.ui.Update(1)
game.EndCombat()
game.ui.Update(1)
Check(#game.ui.errors == 0 and LUIm:GetModule("UnitFrames").frames.player[1]:GetHeight() == 43, "in combat the frames wait for its end: " .. tostring(game.ui.errors[1]))

-- ##### Values nobody planned for ####################################################################################
-- Every choice of every module at its ends, on two screens and with both layouts: the picture is drawn, and nothing in it has less than no size.
for _, screen in ipairs({{1920, 1080}, {1024, 768}}) do
	local game, LUIm, installer = Start({width = screen[1], height = screen[2]})
	local window, ui = installer.window, game.ui
	installer:SetWay("steps")
	for i, layout in ipairs(LUIm.layouts) do
		ui.Click(Cards(installer)[i].frame)
		for _, module in ipairs(LUIm.modules) do
			window:OpenPage("module:" .. module.name)
			ui.Update(1)
			local view = window.pages.view
			local canvas = view.customs[view.blocks[1].entries[2].spec].canvas
			local function CheckPicture(why)
				window:RefreshPage()
				ui.Update(0)
				why = ("%d wide, %s, %s, %s"):format(screen[1], layout.id, module.name, why)
				for index = 1, canvas.used do
					local box = canvas.boxes[index]
					Check(box:GetWidth() >= -0.001 and box:GetHeight() >= -0.001, why .. ": a box has a size")
				end
				Check(#ui.errors == 0, why .. ": " .. tostring(ui.errors[1]))
			end
			CheckPicture("by default")
			local ends = {}
			for _, entry in ipairs(view.blocks[2] and view.blocks[2].entries or {}) do
				local row, values = entry.spec, nil
				if row.kind == "slider" then values = {row.min, row.max} elseif row.kind == "toggle" then values = {false, true} else
					values = {}
					for index, item in ipairs(type(row.items) == "function" and row.items() or row.items or {}) do values[index] = item.value end
				end
				local before = row.get()
				for _, value in ipairs(values) do
					row.set(value)
					CheckPicture(row.name .. " = " .. tostring(value))
				end
				row.set(before)
				if row.kind == "slider" then ends[#ends + 1] = row end
			end
			for _, key in ipairs({"min", "max"}) do
				for _, row in ipairs(ends) do row.set(row[key]) end
				CheckPicture("everything at its " .. key)
			end
		end
		-- And it can be installed like this, with everything as large as it can be.
		installer:Install()
		ui.Update(1)
		Check(#ui.errors == 0, "it was installed: " .. tostring(ui.errors[1]))
		installer:Show()
		ui.Update(1)
	end
end

print("Installer checks passed: " .. passed)
