-- Run from the repository root with Lua 5.1: the unit frames, on the stand-in for oUF in tests/fixtures/ouf.lua.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Addon = dofile("tests/fixtures/addon.lua")

local function Start(options)
	local game = Addon(options)
	game.Login()
	return game, game.LUIm, game.ui, game.LUIm:GetModule("UnitFrames")
end
local game, LUIm, ui, module = Start()
local env, oUF = game.env, LUIm.oUF
local units = module.db.profile.units
local function Update(key) module:Update(key) ui.Update(0) end
local function Near(a, b) return math.abs(a - b) < 0.001 end
Check(#ui.errors == 0, "they start without errors: " .. tostring(ui.errors[1]))

-- ##### Frames #######################################################################################################
local counts = {player = 1, target = 1, targettarget = 1, focus = 1, pet = 1, pettarget = 1, party = 5, partypet = 5, partytarget = 5, raid = 40, boss = 5, arena = 5, arenapet = 5, arenatarget = 5}
for _, info in ipairs(module.units) do
	Check(#(module.frames[info.key] or {}) == (counts[info.key] or 0), info.key .. " has its frames, and none while it is off: " .. #(module.frames[info.key] or {}))
end
local player = module.frames.player[1]
Check(player:GetWidth() == 250 and player:GetHeight() == 43 and player.Health:GetHeight() == 30 and player.Power:GetHeight() == 10, "the sizes are the ones of LUI")
Check(Near(player.Health:GetBottom() - player.Power:GetTop(), 2), "with a gap between the bars")
Check(player.name == "LUIm_player" and player.watched, "a frame is shown while there is a unit")
Check(module.frames.pettarget[1]:GetHeight() == 24 and not module.frames.pettarget[1].elements.Power, "a frame without power is lower")
Check(module.frames.boss[2]:GetTop() == module.frames.boss[1]:GetBottom() - units.boss.spacing, "bosses stand below each other")
Check(not module.frames.partytarget[1].watched, "the targets of the party are made with it but are off")
Check(module.frames.targettarget[1].Castbar == nil and module.frames.target[1].elements.Castbar, "units without events have no cast bar")
Check(module.frames.target[1].buffs and not player.buffs, "aura containers are only made where they are wanted")
local forever = select(4, Start({forever = true}))
Check(not forever.frames.arena and forever.frames.party and forever.frames.boss, "there is no arena in Forever")

-- An error in the settings of a frame must not cost its unit, which clicks need.
local broken = Addon()
broken.LUIm:GetModule("UnitFrames").ApplyFading = function() error("broken") end
broken.Login()
local brokenPlayer = broken.LUIm:GetModule("UnitFrames").frames.player[1]
Check(#broken.ui.errors > 0 and brokenPlayer.attributes.unit == "player" and brokenPlayer.watched, "a frame with an error can still be clicked")

-- ##### Settings #####################################################################################################
for _, frame in ipairs({player, module.frames.raid[40], module.frames.boss[5]}) do
	Check(frame.Health.barTexture == LUIm:GetMedia("statusbar", "Flat") and (frame.key == "boss" or frame.Power.barTexture == frame.Health.barTexture), "the bars are flat: " .. frame.key)
end
units.player.width, units.player.power.enabled = 300, false
Update("player")
Check(player:GetWidth() == 300 and player:GetHeight() == 31 and player.Health:GetWidth() == 300 and not player.elements.Power, "size and power can be changed")
units.player.power.enabled = true
Update("player")
Check(player:GetHeight() == 43 and player.elements.Power, "and power comes back")
module.db.profile.style.healthTexture = "LUIm Smooth"
module.db.profile.style.borderColor.r = 1
Update()
for _, frame in ipairs({player, module.frames.raid[40], module.frames.boss[5]}) do
	Check(frame.Health.barTexture:find("smooth"), "the style is the one of all frames: " .. frame.key)
	Check(frame.backdrop.pieces[1].color[1] == 1, "with its border: " .. frame.key)
end
Check(module.frames.target[1].Power.colorClass and module.frames.target[1].Power.colorClassNPC, "power in the color of the class, also of creatures")
units.player.health.color = "class"
units.player.power.color = "custom"
Update("player")
Check(player.Health.colorClass and player.Health.colorReaction, "health in the color of the class")
units.player.health.color = "health"
Update("player")
player.Health:PostUpdateColor("player", player.colors.health)
Check(player.Health.barColor[2] == 0.25 and player.Health.empty.color[2] == 0.25, "or by how much is left")
player.Health:PostUpdateColor("player", oUF.colors.class.MAGE)
Check(player.Health.empty.color[2] == oUF.colors.class.MAGE.g, "unless oUF has a reason for another color")
Check(not player.Health.colorSmooth, "not with the way of oUF, which fails in Forever")
player.Power:PostUpdateColor("player")
Check(player.Power.barColor[1] == 0.8 and player.Power.empty.color[1] == 0.8, "power in a color of its own")
units.player.heals.enabled = true
Update("player")
Check(player.Health.HealingPlayer and player.Health.HealingOther and not player.Health.DamageAbsorb and player.elements.Health, "heals can be shown")
units.player.heals.enabled, units.player.shields.enabled = false, true
Update("player")
Check(player.Health.HealingPlayer == nil and player.Health.DamageAbsorb and player.elements.Health, "or shields")
local debuffs = module.frames.target[1].debuffs
local own, others = debuffs.groups[1], debuffs.groups[2]
Check(own.calls.SetAuraGroupFilterString == "HARMFUL|PLAYER" and others.filter == "HARMFUL|!PLAYER" and others.options.dimmed and others.calls.SetAuraGroupEnabled, "debuffs of others are apart")
units.target.debuffs.dim = false
Update("target")
Check(own.calls.SetAuraGroupFilterString == "HARMFUL" and not others.calls.SetAuraGroupEnabled, "unless that is turned off")
units.target.debuffs.dim = true
-- The game makes the buttons and hands them over.
local function MakeButton(container, options)
	local button = env.CreateFrame("Button", nil, container)
	button:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 0, 0)
	for _, name in ipairs({"SetTooltipAnchorPoint", "SetIcon", "SetDurationCooldown", "SetApplicationCount", "SetDurationText"}) do
		button[name] = function(self, region) self[name .. "Result"] = region end
	end
	function button:AddDispelTypeTexture(texture, settings) self.kindTexture, self.kindSettings = texture, settings end
	container:CreateButton(options or {}, button)
	return button
end
local button = MakeButton(debuffs)
Check(units.target.debuffs.kind and button.kindTexture.color[1] == 1 and not button.kindSettings.showWithoutDispelType, "an aura shows its kind, which the game colors")
Check(button:GetWidth() == 26 and button.SetIconResult:GetWidth() == 22, "with an edge of 2")
units.target.debuffs.kind = false
Check(not rawget(MakeButton(debuffs), "kindSettings"), "unless that is turned off")
units.target.debuffs.kind = true
Check(own.calls.SetAuraGroupLayout.elementSpacing == 5, "auras are 5 apart")
Check(#module.frames.party[1].debuffs.groups == 1, "the group is only made where it is wanted")
units.target.debuffs.size, units.target.debuffs.mine, units.target.debuffs.count = 52, true, 3
Update("target")
Check(own.calls.SetAuraGroupFilterString == "HARMFUL|PLAYER" and own.calls.SetAuraGroupMaxFrameCount == 3 and not others.calls.SetAuraGroupEnabled, "auras can be filtered")
Check(module.frames.target[1].debuffs:GetScale() == 2, "and get larger with their container")
units.target.enabled = false
Update("target")
Check(not module.frames.target[1].watched and not module.frames.target[1]:IsShown(), "a unit can be turned off")
units.targettargettarget.enabled = true
Update("targettargettarget")
Check(#module.frames.targettargettarget == 1, "or on, which makes its frame")
units.boss.enabled = false
Update("boss")
units.bosstarget.enabled = true
Update("bosstarget")
Check(not module.frames.bosstarget, "frames tied to another unit need that one")
units.boss.enabled = true
Update("boss")
Check(#module.frames.bosstarget == 5 and module.frames.bosstarget[3].points[1][2] == module.frames.boss[3], "and follow it")

local before = player.updates
for width = 100, 200 do units.player.width = width module:Update("player") end
ui.Update(0)
Check(player.updates == before + 1 and player:GetWidth() == 200, "a slider that is dragged is applied once")

module:Reset("player")
ui.Update(0)
Check(player:GetWidth() == 250 and units.player.health.color == "custom" and units.target.debuffs.count == 3, "one unit can be reset")
module:Reset()
ui.Update(0)
Check(player.Health.barTexture:find("flat") and units.target.debuffs.count == 3, "or the style")
Check(module.info.defaults.profile.units.player.width == 250 and module.info.defaults.profile.style.borderColor.r == 0, "the defaults are not touched")
Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))

-- ##### Texts ########################################################################################################
local Tags = oUF.Tags.Methods
for _, info in ipairs(module.units) do
	for id, settings in pairs(units[info.key].texts) do
		local found = id == "points" -- written by its bar
		for _, item in ipairs(module.textFormats[id] or {}) do found = found or item.value == settings.format end
		Check(found, info.key .. ": the text " .. id .. " shows something that can be chosen")
	end
end
for id, formats in pairs(module.textFormats) do
	for _, item in ipairs(formats) do
		local tag = module:GetTagString(id, {format = item.value, color = "class"})
		Check((tag:find("[luim:" .. (id == "name" and "name" or "unit") .. "color]", 1, true) or not item.tag:find("{color}", 1, true)) and not tag:find("{"), id .. " can have a color: " .. tag)
		for name in tag:gmatch("%[(luim:%a+)%]") do Check(Tags[name] and oUF.Tags.Events[name], "there is a tag " .. name) end
	end
end
game.units.enemy = {class = "WARRIOR", reaction = 2, level = 62, health = 1234000, percent = 12.34}
Check(Tags["luim:hp"]("enemy") == "1234K" and Tags["luim:status"]("enemy") == "12.3%", "numbers")
local function Hex(key) local r, g, b = LUIm:GetColor(key) return ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255) end
Check(Tags["luim:unitcolor"]("enemy") == Hex("WARRIOR"), "creatures have the color of their class, as in LUI")
Check(Tags["luim:namecolor"]("enemy") == Hex("MANA"), "and their name the one of their resource")
game.units.enemy.resource = "RAGE"
Check(Tags["luim:namecolor"]("enemy") == Hex("RAGE"), "whatever it is")
game.units.enemy.resource = game.SECRET
Check(Tags["luim:namecolor"]("enemy") == Hex("WARRIOR"), "unless it is a secret")
Check(Tags["luim:namecolor"]("player") == Hex("MAGE"), "the name of a player has the one of the class")
Check(Tags["luim:unitcolor"]("player") == "|cff1e93e2", "players the one of their class: " .. Tags["luim:unitcolor"]("player"))
Check(Tags["luim:level"]("enemy"):find("62|r"), "the level has the color of the difficulty")
-- Only the first name, without the surname of Forever.
do
	local settings = {format = "levelname", color = "class", firstName = true}
	Check(module:GetTagString("name", settings) == "[level] [luim:namecolor][name]", "Retail has no surnames to leave out")
	local other = Start({forever = true})
	local theirs = other.LUIm:GetModule("UnitFrames")
	local tag = theirs:GetTagString("name", settings)
	Check(tag == "[level] [luim:namecolor][luim:firstname]", "the first name only in Forever: " .. tag)
	Check(theirs:GetTagString("name", theirs.db.profile.units.raid.texts.name):find("[name]", 1, true), "which is off by default")
	other.env.UnitName = function(unit)
		if unit == "vehicle" then return "Driver", "Surname" end
		return other.SECRET, "Surname"
	end
	local first = other.LUIm.oUF.Tags.Methods["luim:firstname"]
	Check(select("#", first("raid1")) == 1 and first("raid1") == other.SECRET, "a secret name is handed on as it is")
	Check(first("pet", "vehicle") == "Driver", "in a vehicle it is the name of who sits in it")
	-- The switch is on the page in Forever only.
	local function HasSwitch(owner)
		for _, page in ipairs(owner:CreateUnitPages()[1].pages) do
			for _, tab in ipairs(page.tabs) do
				for _, section in ipairs(tab.sections()) do
					for _, row in ipairs(section.rows) do
						for _, key in ipairs(row.keys or {}) do if key == "firstName" then return true end end
					end
				end
			end
		end
		return false
	end
	Check(HasSwitch(theirs) and not HasSwitch(module), "Forever has a switch for the first name, Retail none")
	theirs.db.profile.units.raid.texts.name.firstName = true
	theirs:Update("raid")
	other.ui.Update(0)
	Check(#other.ui.errors == 0, "no errors: " .. tostring(other.ui.errors[1]))
end
game.units.enemy.level = -1
Check(Tags["luim:level"]("enemy"):find("??", 1, true), "a level that is too high is not known")
game.units.enemy.dead = true
Check(Tags["luim:status"]("enemy") == "Dead", "the dead have no percentage")
game.units.enemy.offline = true
Check(Tags["luim:status"]("enemy") == "Offline", "nor has who is offline")
game.units.secret = {player = true, class = game.SECRET, level = game.SECRET, health = game.SECRET}
Check(Tags["luim:unitcolor"]("secret") == "|cff7f7f7f" and Tags["luim:level"]("secret") == game.SECRET and Tags["luim:hp"]("secret") == game.SECRET,
	"secret values are passed on")

-- ##### Colors #######################################################################################################
LUIm:SetColor("MAGE", 1, 0, 0)
ui.Update(0)
Check(oUF.colors.class.MAGE.r == 1 and oUF.colors.class.MAGE.g == 0, "frames use the shared colors")
units.player.health.custom.g = 0.5
Update("player")
Check(player.colors.health.g == 0.5 and module.frames.target[1].colors.health.g == 0.25, "but each has its own for the health")

-- ##### Combo points #################################################################################################
do
	local rogue = Addon({files = false})
	rogue.env.UnitClass = function() return "Rogue", "ROGUE" end
	rogue.LoadAddon()
	rogue.Login()
	local frame = rogue.LUIm:GetModule("UnitFrames").frames.player[1]
	local points = frame.ClassPower
	points.Override(frame, "UNIT_POWER_UPDATE", "player", "COMBO_POINTS")
	Check(points[5]:IsShown() and not points[6]:IsShown() and points[3].low == 2 and points[3].high == 3 and points[3].value == 3, "every point shows its part of the number")
	Check(Near(points[5]:GetRight(), points.holder:GetRight()), "together they are as wide as the frame")
	rogue.units.player.power, rogue.units.player.maxPower = rogue.SECRET, rogue.SECRET
	points.Override(frame, "UNIT_POWER_UPDATE", "player", "COMBO_POINTS")
	Check(points[1].value == rogue.SECRET and points[5]:IsShown(), "also when it is secret")
	Check(#rogue.ui.errors == 0, tostring(rogue.ui.errors[1]))
end

-- ##### Groups #######################################################################################################
local party = module.headers.party[1]
Check(party.attributes.initialConfigFunction == nil and party.attributes.startingIndex == 1, "headers run no restricted code")
Check(party.driver == "[@raid6,exists] hide; [group] show; hide" and #module.headers.raid == 8, "headers show themselves in a group")
Check(module.frames.party[1].attributes["*type1"] == "target" and module.frames.partypet[1].attributes.unitsuffix == "pet", "their frames can be clicked")
units.party.grow = "UP"
Update("party")
Check(party.attributes.point == "BOTTOM" and party.attributes.yOffset == units.party.spacing, "a group can grow upwards")

-- ##### Preview ######################################################################################################
local boss = module.frames.boss[3]
module:StartPreview()
ui.Update(0)
Check(module.previewing and boss.attributes.unit == "player" and boss:IsShown(), "the preview shows the player in every frame")
Check(module.frames.raid[40].attributes.unit == "player" and module.frames.raid[40]:IsVisible(), "in groups too")
Check(module.frames.partypet[1].attributes.unitsuffix == nil and not module.frames.partytarget[1]:IsShown(), "but not where they are turned off")
Check(player.Castbar:IsShown() and player.Castbar.value == 0.6 and not player.elements.Castbar, "with an example of a cast")
units.boss.width = 222
Update("boss")
Check(boss:GetWidth() == 222 and boss.attributes.unit == "player", "settings are applied to it")
ui.Fire("PLAYER_REGEN_DISABLED")
Check(not module.previewing and boss.attributes.unit == "boss3" and module.frames.partypet[1].attributes.unitsuffix == "pet", "a fight ends it")
Check(player.elements.Castbar and not player.Castbar:IsShown(), "at once, so that the example is not there during the fight")
Check(party.driver and party.attributes.startingIndex == 1, "headers are their own again")
ui.combat = true
units.player.width = 280
ui.Update(0)
Update("player")
module:StartPreview()
Check(player:GetWidth() == 250 and not module.previewing, "nothing protected is changed in combat")
game.EndCombat()
Check(player:GetWidth() == 280 and player.elements.Castbar and not player.Castbar:IsShown(), "but afterwards")

-- ##### Parts of some units ##########################################################################################
Check(player.elements.Totems and not player.elements.AlternativePower and not player.elements.ThreatIndicator, "what is on at first")
Check(player.Totems[1].attributes["totem-slot"] == 1 and player.Totems[1]:GetBottom() > player.classPoints.holder:GetBottom(), "totems stand above the class resource")
units.player.altpower.enabled, units.player.aggro, units.player.portrait.enabled = true, true, true
Update("player")
Check(Near(player.AlternativePower:GetTop(), player:GetBottom() - 4), "the alternative power is below the frame")
player.AdditionalPower:PostVisibility(true)
Check(player.Power:GetHeight() == 4 and player.AdditionalPower:GetHeight() == 4 and Near(player.AdditionalPower:GetBottom(), player.Power:GetTop() - 10), "the second resource shares the space of the power")
player.AdditionalPower:PostVisibility(false)
Check(player.Power:GetHeight() == 10, "while it is there")
units.player.mana.inside = false
Update("player")
Check(player.AlternativePower:GetTop() < player.AdditionalPower:GetBottom() and player.AdditionalPower:GetHeight() == 10, "or stands below the frame")
Check(player.elements.Portrait and player.Portrait.kind == "PlayerModel" and player.Portrait:GetWidth() == 280, "a portrait over the whole frame")
units.player.portrait.kind = "class"
Update("player")
Check(player.Portrait.kind == "Texture" and player.Portrait.showClass and player.Portrait:GetWidth() == player:GetHeight(), "or as a picture")
game.units.player.threat = 3
player.ThreatIndicator.Override(player, "event", "player")
Check(player.Totems[2]:GetLeft() - player.Totems[1]:GetRight() == 5 and player.Totems[1].Icon:GetWidth() == 20, "with the look and the space of all icons")
Check(player.backdrop.pieces[1].color[2] == 0.75, "aggro colors the border")
game.units.player.threat = game.SECRET
player.ThreatIndicator.Override(player, "event", "player")
Check(player.backdrop.pieces[1].color[1] == 0, "but not when the game keeps it a secret")
Check(Tags["luim:pvptimer"]("player") == nil, "there is no PvP time outside of PvP")
game.units.player.pvp = true
Check(Tags["luim:pvptimer"]("player") == "PvP", "none while it does not run")
game.pvpTimer = 272000
Check(Tags["luim:pvptimer"]("player") == "PvP 4:32", "then minutes and seconds: " .. Tags["luim:pvptimer"]("player"))
Check(player.texts.pvp.frequentUpdates == 1 and player.texts.mana.parent.parent == player.AdditionalPower, "a text on a bar belongs to it")
-- Numbers have a font of their own.
local function HasFont(text, name) return text.font.file:find(name, 1, true) ~= nil end
Check(HasFont(player.texts.health, "Prototype") and HasFont(player.texts.power, "Prototype") and HasFont(player.Castbar.Time, "Prototype"), "numbers are in Prototype")
Check(HasFont(module.frames.target[1].texts.name, "Prototype") and HasFont(player.Castbar.Text, "Prototype"), "names too")
module.db.profile.style.font = "LUIm Noto Sans"
module:UpdateNow()
Check(HasFont(player.Castbar.Text, "NotoSans") and HasFont(player.Castbar.Time, "Prototype"), "but they have a font of their own to choose")
module.db.profile.style.font = "LUIm Prototype"
module:UpdateNow()
-- The arguments of these callbacks are the ones oUF uses, which differ from element to element.
player.ClassPower:PostUpdate(3, 5, true, true)
Check(player.texts.points:GetText() == "3", "the class resource as a number")
player.ClassPower:PostUpdate(3, 6, false, true)
Check(player.classPoints.count == 6, "another maximum arranges the points again")
player.ClassPower:PostUpdate(29 / 50, 1, false, true)
Check(player.texts.points:GetText() == "58%", "one bar that fills is a share: " .. tostring(player.texts.points:GetText()))
player.ClassPower:PostUpdate(3, 5, false, true)
Check(player.texts.points:GetText() == "3", "points are counted again")
units.player.texts.mana.whenFull = false
player.AdditionalPower:PostUpdate(game.SECRET, game.SECRET)
Check(player.texts.mana.alpha == 50, "the text of the mana asks for the player, also when the mana is secret")
player.AdditionalPower:PostUpdateColor(oUF:CreateColor(0.1, 0.2, 0.3))
Check(player.AdditionalPower.empty.color[2] == 0.2, "the empty part of the mana gets its color")
-- What each part is drawn with, as the owner had it in LUI. "Flat" of SharedMedia is not there in the tests, and the one of LUIm stands in.
local function Drawn(bar) return bar.barTexture:match("(%w+)%.tga$") end
local function File(texture) return texture:GetTexture():match("(%w+)%.tga$") end
Check(Drawn(player.Health) == "flat" and Drawn(player.Power) == "flat", "flat bars")
for _, texture in ipairs({player.Castbar.barTexture, player.classPoints[1].barTexture, player.AdditionalPower.barTexture, player.backdrop.pieces[1]:GetTexture()}) do
	Check(texture:find("\\media\\lui\\", 1, true), "the files of LUI itself: " .. texture)
end
Check(Drawn(player.classPoints[1]) == "gradient" and Drawn(player.AdditionalPower) == "minimalist", "the points of a class with a gradient, the second resource smooth")
Check(player.classPoints[1].empty.color[1] == 0.08 and not player.classPoints[1].shade:IsShown(), "points that are not there are nearly black")
Check(Drawn(player.Castbar) == "gradient" and File(player.Castbar.empty) == "minimalist" and File(player.Castbar.latency) == "minimalist", "the cast bar with a gradient on a smooth ground")
Check(player.Castbar.latency.color[1] == 0.11 and player.Castbar.empty.color[1] == 0.15, "in the colors of LUI")
module.db.profile.style.pointsTexture = "LUIm Smooth"
Update()
Check(Drawn(player.classPoints[1]) == "smooth" and Drawn(player.Health) == "flat", "each can be chosen")
module.db.profile.style.pointsTexture = "LUI_Gradient"
module.db.profile.style.empty = 1
Update()
Check(player.Health.shade.color[4] == 0, "the empty part can be as bright as the bar")
units.maintank.enabled, units.maintanktargettarget.enabled = true, true
Update("maintank")
Check(#module.frames.maintanktargettarget == 4 and module.frames.maintanktargettarget[1].polled, "main tanks have third targets")

-- ##### Vehicles #####################################################################################################
game.vehicle = true
ui.Fire("UPDATE_VEHICLE_ACTIONBAR")
Check(player.elements.Castbar, "in a vehicle the cast bar stays")
units.player.castbar.vehicle = true
ui.Fire("UPDATE_VEHICLE_ACTIONBAR")
Check(not player.elements.Castbar, "or is left to the game")
Update("player")
Check(not player.elements.Castbar and not player.Castbar:IsShown(), "also after a change of the settings")
game.vehicle = false
ui.Fire("UPDATE_VEHICLE_ACTIONBAR")
Check(player.elements.Castbar, "until the player leaves it")
-- With an interface of its own the vehicle takes the place of the player in the frame.
game.vehicle, player.__unit = true, "vehicle"
ui.Fire("UPDATE_VEHICLE_ACTIONBAR")
Check(not player.elements.Castbar and game.hasOwnCastbar == true, "the game really has its cast bar there")
ui.Fire("UPDATE_VEHICLE_ACTIONBAR")
game.vehicle = false
ui.Fire("UPDATE_VEHICLE_ACTIONBAR")
Check(player.elements.Castbar == "player" and game.hasOwnCastbar == false, "and loses it again, also while the frame still has the vehicle")
player.__unit = "player"
game.possessing = true
ui.Fire("UPDATE_POSSESS_BAR")
Check(not player.elements.Castbar, "the bar for somebody who is possessed counts too")
game.possessing = false
ui.Fire("UPDATE_POSSESS_BAR")
Check(player.elements.Castbar, "until that is over")
units.player.castbar.vehicle = false

-- ##### The Cast Bar of the Game #####################################################################################
units.player.castbar.enabled = false
Update("player")
Check(game.hasOwnCastbar == true, "without the one of LUIm the game has its cast bar")
module:StartPreview()
ui.Update(0)
Check(module.frames.focus[1].__unit == "player", "in the preview all frames have the player")
module:StopPreview()
ui.Update(0)
Check(game.hasOwnCastbar == true and module.frames.focus[1].elements.Castbar == "focus", "the preview does not take it away: the other frames get back what is theirs")
Check(module.frames.party[1].elements.Health == "party", "those of a group listen to what a group needs")
units.player.castbar.enabled = true
Update("player")
Check(game.hasOwnCastbar == false, "with the one of LUIm there is only that")

-- ##### Fading #######################################################################################################
units.player.fading.enabled, units.party.fading.enabled = true, true
Update()
local member = module.frames.party[1]
Check(player.alpha == 0.35 and member.alpha == 0.35 and module.frames.target[1].alpha == 1, "frames fade outside of a fight")
Check(File(player.highlight) == "highlight" and not player.highlight:IsShown(), "no light without the mouse")
ui.Run(player, "OnEnter")
Check(player.highlight:IsShown() and player.highlight.parent == player.Health and player.highlight.color[4] == 0.1, "a faint light on the frame under the mouse")
ui.Run(player, "OnLeave")
Check(not player.highlight:IsShown(), "and it goes with it")
module.db.profile.style.highlight = false
ui.Run(player, "OnEnter")
Check(not player.highlight:IsShown(), "it can be turned off")
module.db.profile.style.highlight = true
Check(player.alpha == 1, "not under the pointer")
player.scripts.OnLeave(player)
member.Range.PostUpdate(member.Range, member, false, true)
ui.Fire("PLAYER_REGEN_DISABLED")
Check(player.alpha == 1 and member.alpha == 0.5, "in a fight only the distance counts")
ui.Fire("PLAYER_REGEN_ENABLED")
Check(player.alpha == 0.35 and Near(member.alpha, 0.175), "afterwards both")
units.player.fading.target = true
game.units.target = {}
ui.Fire("PLAYER_TARGET_CHANGED")
Check(player.alpha == 1, "a target can keep a frame visible")
units.player.fading.enabled, units.party.fading.enabled = false, false
Update()
Check(player.alpha == 1 and member.alpha == 0.5, "turned off")
do
	local fresh, _, freshUi, frames = Start()
	frames.db.profile.units.player.fading.enabled = true
	frames:Update()
	freshUi.Update(0)
	local own = frames.frames.player[1]
	freshUi.Fire("PLAYER_REGEN_DISABLED")
	freshUi.combat = true
	Check(own.alpha == 1, "a fight brings a faded frame back")
	frames:SetEnabled(false)
	fresh.EndCombat()
	frames:SetEnabled(true)
	freshUi.Update(0)
	Check(own.alpha == 0.35, "a fight that ended while the module was off is over")
end

-- ##### Places #######################################################################################################
units.target.enabled, units.target.anchor, units.target.point, units.target.relativePoint = true, "player", "LEFT", "RIGHT"
units.target.x, units.target.y = 10, 0
Update("target")
Check(Near(module.frames.target[1]:GetLeft(), player:GetRight() + 10), "a frame can be tied to another one")
units.player.anchor = "target"
Update()
Check(player.points[1][2] == env.UIParent and #ui.errors == 0, "a circle is not followed")
units.player.anchor = ""
Update()

local raid = module.frames.raid
game.members = 25
ui.Fire("GROUP_ROSTER_UPDATE")
ui.Update(0)
Check(raid[1]:GetWidth() == 77.5 and raid[1].overlay.regions[#raid[1].overlay.regions]:GetText() == "Group 1", "up to 25 players there is one row, with numbers above")
game.members = 26
ui.combat = true
ui.Fire("GROUP_ROSTER_UPDATE")
ui.Update(0)
Check(raid[1]:GetWidth() == 77.5, "frames keep their size in a fight")
game.EndCombat()
Check(Near(raid[1]:GetWidth(), (5 * 77.5 - 3 * 4) / 8), "then eight groups share the space")
Check(module.headers.raid[8].points[1][5] == 0, "in one row")
units.raid.compact = false
Update("raid")
Check(raid[1]:GetWidth() == 77.5 and module.headers.raid[6].points[1][5] > 0, "or stand in two")

-- ##### LUI ##########################################################################################################
-- The same numbers as in LUI Exte: left, top, width, height on a screen of 1920 x 1080 with a scale of 1.
do
	local fresh, _, _, frames = Start({height = 768, width = 768 * 16 / 9})
	local screen = fresh.env.UIParent
	local function At(key, point, x, y, width, height)
		local frame, middle, center = frames.frames[key][1], screen:GetWidth() / 2, screen:GetHeight() / 2
		local left = point == "CENTER" and middle + x - width / 2 or point == "RIGHT" and screen:GetWidth() + x - width or x
		local top = point == "CENTER" and center + y + height / 2 or screen:GetHeight() + y
		Check(Near(frame:GetLeft(), left) and Near(frame:GetTop(), top) and Near(frame:GetWidth(), width) and Near(frame:GetHeight(), height),
			key .. (" is where LUI has it: %.1f %.1f %.1f %.1f"):format(frame:GetLeft() - left, frame:GetTop() - top, frame:GetWidth(), frame:GetHeight()))
	end
	At("player", "CENTER", -200, -200, 250, 43)
	At("target", "CENTER", 200, -200, 250, 43)
	At("targettarget", "CENTER", 435, -250, 200, 24)
	At("focus", "CENTER", -435, -250, 200, 24)
	At("pet", "CENTER", 0, -200, 130, 43)
	At("pettarget", "CENTER", 0, -160, 130, 24)
	At("boss", "RIGHT", -25, -250, 130, 24)
	-- Three enemies are around the place, as with LUI.
	Check(Near(frames.frames.arena[2]:GetBottom() + 21.5, screen:GetHeight() / 2 + 100), "arena enemies are centered")
	Check(Near(frames.raidHolder:GetWidth(), 403.5) and Near(frames.raidHolder:GetHeight(), 181), "the raid has the size it has in LUI")
	Check(frames.frames.boss[1]:GetBottom() - frames.frames.boss[2]:GetTop() == 6, "so has the space between bosses")
	-- Lines.
	local lines = frames.frames.targettarget[1].lines
	local target, tot = frames.frames.target[1], frames.frames.targettarget[1]
	Check(Near(lines.up:GetTop(), target:GetBottom()) and lines.up:GetLeft() < target:GetRight() and lines.up:IsShown(), "a line leaves the target below")
	Check(Near(lines.across:GetRight(), tot:GetLeft()) and Near(lines.across:GetBottom(), lines.up:GetBottom()), "and leads to its target")
	Check(Near(lines.tail:GetLeft(), tot:GetRight()) and Near(lines.dot:GetLeft() + 3, lines.tail:GetRight()), "with a dot on the other side")
	local focus = frames.frames.focus[1]
	Check(Near(focus.lines.across:GetLeft(), focus:GetRight()) and Near(focus.lines.tail:GetRight(), focus:GetLeft()), "the focus has one to the right")
	frames.db.profile.units.focus.line = false
	frames:Update("focus")
	fresh.ui.Update(0)
	Check(not focus.lines.across:IsShown(), "which can be left out")
	Check(#fresh.ui.errors == 0, tostring(fresh.ui.errors[1]))
end

-- ##### Styles and copies ############################################################################################
module:SetOwnStyle("target", true)
units.target.style.healthTexture = "LUIm Smooth"
Update("target")
Check(module.frames.target[1].Health.barTexture:find("smooth") and player.Health.barTexture:find("flat"), "a unit can have its own style")
module:SetOwnStyle("target", false)
ui.Update(0)
Check(module.frames.target[1].Health.barTexture:find("flat"), "and give it up")
units.player.texts.health.size, units.player.castbar.height = 40, 50
local place = units.target.x
module:CopySettings("player", "target")
ui.Update(0)
Check(units.target.texts.health.size == 40 and units.target.castbar.height == 50 and units.target.x == place, "settings can be copied, without the place")
Check(units.target.classpower == nil and units.player.texts.health.size == 40, "only those that both have")
module:CopySettings("player", "targettarget")
Check(units.targettarget.castbar == nil and #ui.errors == 0, "also to a unit with less")
units.boss.scale = 2
Update("boss")
Check(module.frames.boss[1]:GetScale() == 2 and Near(module.frames.boss[1]:GetRight() * 2, env.UIParent:GetWidth() + units.boss.x), "a scale does not move the place")
units.boss.scale, units.boss.grow = 1, "LEFT"
Update("boss")
Check(module.frames.boss[2]:GetRight() == module.frames.boss[1]:GetLeft() - units.boss.spacing, "a stack can grow to the side")
units.party.grow, units.party.inRaid = "RIGHT", "always"
Update("party")
Check(party.attributes.point == "LEFT" and party.attributes.xOffset == units.party.spacing and party.driver == "[group] show; hide", "a party too, and it can stay in a raid")
units.player.health.inverted = true
Update("player")
Check(player.Health.shade.points[1][2] == player.Health:GetStatusBarTexture(), "a bar can be dark on bright")
units.player.castbar.shielded = false
Update("player")
player.Castbar:PostCastStart("player", 1, true)
Check(player.Castbar.alpha == 0, "casts that cannot be interrupted can be left out")
player.Castbar:PostCastStart("player", 1, false)
Check(player.Castbar.alpha == 1, "the others are there")
game.units.enemy = {level = 62, classification = "elite", race = "Orc", creature = "Humanoid"}
Check(module:GetTagString("name", units.boss.texts.name) == "[name]", "a plain name")
Check(module:GetTagString("name", {format = "levelname", color = "class", classification = "long", levelColor = true}) == "[luim:level][ $>luim:longkind] [luim:namecolor][name]", "a name with everything")
Check(Tags["luim:longkind"]("enemy") == "Elite" and Tags["luim:shortkind"]("enemy") == "+" and Tags["luim:race"]("enemy") == "Humanoid", "the kind of a unit")

-- ##### Dragging #####################################################################################################
module:StartPreview()
ui.Update(0)
local function Mover(title)
	for _, frame in ipairs(ui.frames) do if frame.title == title and frame:IsShown() then return frame end end
end
local mover = Mover("Bosses")
local x, second = units.boss.x, module.frames.boss[2]:GetLeft()
ui.cursor = {500, 500}
ui.Run(mover, "OnDragStart")
ui.cursor = {470, 500}
ui.Update(0.1)
ui.Run(mover, "OnDragStop")
Check(units.boss.x == x - 30 and Near(module.frames.boss[2]:GetLeft(), second - 30), "a unit is dragged, all its frames follow")
ui.cursor = {0, 0}
ui.Update(0.1)
Check(units.boss.x == x - 30, "until the button is released")
Check(Mover("Player: cast bar") and Mover("Raid") and not Mover("Party Targets"), "cast bars and groups too, but not what is off")
-- The distance to the frame of a member counts in units of the pet, which have the scale of the group.
units.party.scale = 2
Update("party")
do
	local pet, pets = module.frames.partypet[1], Mover("Party Pets")
	local before, scale = units.partypet.x, pet:GetEffectiveScale() / env.UIParent:GetEffectiveScale()
	Check(scale == 2, "pets are scaled with their group")
	ui.cursor = {500, 500}
	ui.Run(pets, "OnDragStart")
	ui.cursor = {540, 500}
	ui.Update(0.1)
	ui.Run(pets, "OnDragStop")
	Check(units.partypet.x == before + 20, "what is tied to a frame of a group stays under the mouse in every scale")
	units.partypet.x = before
end
units.party.scale = 1
Update("party")
ui.Run(mover, "OnDragStart")
module:StopPreview()
Check(not Mover("Bosses") and not mover.scripts.OnUpdate, "the end of the preview ends it")
ui.Update(0)

-- ##### More to choose ###############################################################################################
do
	local fresh, _, freshUi, frames = Start()
	local all = frames.db.profile.units
	local function Apply() frames:Update() freshUi.Update(0) end
	local me, target, member = frames.frames.player[1], frames.frames.target[1], frames.frames.raid[1]
	local castbar, header, partyHeader = me.Castbar, frames.headers.raid[1], frames.headers.party[1]
	local auras = target.debuffs

	-- As it was before there were settings.
	Check(castbar.iconHolder:GetRight() == castbar:GetLeft() - 13 and castbar.timeToHold == 0.6 and castbar.Time.binding.text == nil, "the cast bar is as before")
	castbar:PostCastFail()
	Check(castbar.barColor[1] == 0.8 and castbar.barColor[2] == 0.1, "with red for what failed")
	Check(auras.groups[1].calls.SetAuraGroupFilterString == "HARMFUL|PLAYER" and auras.groups[2].calls.SetAuraGroupFilterString == "HARMFUL|!PLAYER", "so are the auras")
	Check(auras.groups[1].calls.SetAuraGroupSortMethod == 5 and MakeButton(auras).SetApplicationCountResult.font.size == 12, "their order and their number")
	Check(header.attributes.groupBy == nil and header.attributes.sortMethod == nil and partyHeader.attributes.groupBy == nil, "groups have the order of the game")
	Check(not member.TargetIndicator and not member.elements.ThreatIndicator and not member.buffs, "the raid has no mark, no aggro and no buffs")
	local totemLeft, totemBottom = me.Totems[1]:GetLeft(), me.Totems[1]:GetBottom()

	-- Cast bar.
	local cast = all.player.castbar
	cast.side, cast.iconGap, cast.total, cast.hold, cast.failColor.b = "RIGHT", 0, true, 0, 1
	Apply()
	Check(castbar.iconHolder:GetLeft() == castbar:GetRight() and castbar.timeToHold == 0, "the icon can be on the right")
	Check(castbar.Time.binding.text == "{} / {}" and castbar.Time.binding.parts[2].property == 4, "the time with the whole one")
	castbar:PostCastInterrupted()
	Check(castbar.barColor[3] == 1, "another color for what was interrupted")
	local _, bar = frames.GetUnitArea(all, "player")
	Check(Near(bar.right - bar.left, cast.width + cast.iconSize), "the installer knows about the icon")
	cast.side, cast.total = "LEFT", false
	Apply()
	local _, left = frames.GetUnitArea(all, "player")
	Check(castbar.Time.binding.text == "{}" and #castbar.Time.binding.parts == 1 and Near(left.left, bar.left - cast.iconSize), "and back")
	frames:StartPreview()
	cast.total = true
	Apply()
	Check(castbar.Time:GetText() == "1.5 / 3.0", "the example shows it")
	frames:StopPreview()
	Apply()

	-- Auras.
	local debuff = all.target.debuffs
	for sort, wanted in pairs({time = {5, 0}, timelast = {5, 1}, oldest = {8, 0}, newest = {8, 1}, nonsense = {5, 0}}) do
		debuff.sort = sort
		Apply()
		for _, group in ipairs(auras.groups) do
			Check(group.calls.SetAuraGroupSortMethod == wanted[1] and group.second.SetAuraGroupSortMethod == wanted[2], "auras are sorted by " .. sort)
		end
	end
	debuff.sort, debuff.dispel = "newest", true
	Apply()
	Check(auras.groups[1].calls.SetAuraGroupFilterString == "HARMFUL|RAID|PLAYER" and auras.groups[2].calls.SetAuraGroupFilterString == "HARMFUL|RAID|!PLAYER", "only what can be taken away")
	debuff.countSize = 24
	Check(MakeButton(auras).SetApplicationCountResult.font.size == 24, "with another size of the number")
	all.raid.buffs.enabled = true
	Apply()
	Check(#member.buffs.groups == 1 and member.buffs.groups[1].calls.SetAuraGroupFilterString == "HELPFUL|PLAYER", "the raid can have the own buffs")

	-- Groups.
	all.raid.order, all.party.order = "role", "name"
	Apply()
	Check(header.attributes.groupBy == "ASSIGNEDROLE" and header.attributes.groupingOrder:find("^TANK"), "a raid by roles")
	Check(partyHeader.attributes.sortMethod == "NAME" and partyHeader.attributes.groupBy == nil, "a party by names")
	-- The header of the game asks for the order of the roles as soon as it is told to go by them.
	header.attributes.groupBy, header.attributes.groupingOrder = nil, nil
	local set = header.SetAttribute
	function header:SetAttribute(name, value)
		Check(name ~= "groupBy" or value == nil or self.attributes.groupingOrder, "the order of the roles is there first")
		set(self, name, value)
	end
	Apply()
	all.raid.order, all.party.order = "group", "group"
	Apply()
	Check(header.attributes.groupBy == nil and partyHeader.attributes.sortMethod == nil, "and back to the order of the game")

	-- The mark of the target and aggro.
	all.raid.mark.enabled, all.raid.mark.custom.b, all.raid.aggro = true, 0, true
	Apply()
	local mark = member.TargetIndicator
	Check(member.elements.TargetIndicator and member.elements.ThreatIndicator and mark.pieces[1].color[3] == 0 and mark.fill.color[4] == 0, "a border marks the target")
	Check(mark.points[1][4] == member.backdrop.points[1][4] - 2, "around the one that warns of aggro")
	fresh.target = "raid1"
	member.__unit = "raid1"
	mark.Override(member)
	Check(mark:IsShown() and mark.alpha == 1, "it is seen on the target")
	fresh.target = "raid2"
	mark.Override(member)
	Check(mark.alpha == 0, "and not on others")
	fresh.target = fresh.SECRET
	mark.Override(member)
	Check(#freshUi.errors == 0, "a secret is left to the game")
	all.raid.mark.enabled = false
	Apply()
	Check(not member.elements.TargetIndicator, "it can be turned off")

	-- Places of the parts of the player, at first and with the largest and the smallest values.
	all.player.altpower.enabled, all.player.mana.inside = true, false
	Apply()
	local power, mana = me.AlternativePower, me.AdditionalPower
	local powerLeft, powerTop, manaLeft, manaTop = power:GetLeft(), power:GetTop(), mana:GetLeft(), mana:GetTop()
	Check(power:GetWidth() == all.player.width and powerLeft == me:GetLeft() and manaLeft == me:GetLeft(), "the second bars are as wide as the frame")
	for _, shift in ipairs({-300, 300}) do
		for _, part in ipairs({"totems", "mana", "altpower"}) do all.player[part].x, all.player[part].y = shift, shift end
		all.player.altpower.width = 300 + shift
		Apply()
		Check(me.Totems[1]:GetLeft() == totemLeft + shift and me.Totems[1]:GetBottom() == totemBottom + shift, "totems can be moved by " .. shift)
		Check(power:GetLeft() == powerLeft + shift and Near(power:GetTop(), powerTop + shift), "the alternative power too")
		Check(mana:GetLeft() == manaLeft + shift and Near(mana:GetTop(), manaTop + shift), "and the second resource")
		Check(power:GetWidth() == (shift < 0 and all.player.width or 600), "which can have a width of its own")
	end
	all.player.portrait.enabled, all.player.portrait.kind, all.player.portrait.side = true, "class", "RIGHT"
	Apply()
	Check(me.Portrait:GetRight() == me:GetRight(), "a picture can be on the right")
	all.player.portrait.kind = "model"
	Apply()
	Check(me.Portrait:GetLeft() == me:GetLeft() and me.Portrait:GetWidth() == me:GetWidth(), "a model fills the frame")

	fresh.units.enemy = {percent = 12.34}
	Check(fresh.LUIm.oUF.Tags.Methods["luim:perhpwhole"]("enemy") == "12%" and fresh.LUIm.oUF.Tags.Methods["luim:statuswhole"]("enemy") == "12%", "a percentage without a fraction")

	-- Another profile, and the module turned off.
	fresh.LUIm.db:SetProfile("Other")
	freshUi.Update(0)
	Check(castbar.timeToHold == 0.6 and me.Totems[1]:GetLeft() == totemLeft and castbar.Time.binding.text == "{}" and not member.elements.ThreatIndicator, "another profile has its own")
	Check(auras.groups[1].calls.SetAuraGroupSortMethod == 5 and not member.buffs:IsShown(), "for auras too")
	fresh.LUIm.db:SetProfile("Default")
	freshUi.Update(0)
	Check(castbar.timeToHold == 0 and me.Totems[1]:GetLeft() == totemLeft + 300, "and back")
	frames:SetEnabled(false)
	freshUi.Update(0)
	all.raid.mark.enabled, all.raid.order, all.player.castbar.side = true, "role", "RIGHT"
	Apply()
	Check(not member.elements.TargetIndicator and header.attributes.groupBy == nil, "nothing happens while the module is off")
	frames:SetEnabled(true)
	freshUi.Update(0)
	Check(member.elements.TargetIndicator and header.attributes.groupBy == "ASSIGNEDROLE", "it follows when it is on again")
	Check(#freshUi.errors == 0, "no errors: " .. tostring(freshUi.errors[1]))
end

-- ##### Values nobody planned for ####################################################################################
do
	local fresh = Addon({files = false})
	fresh.env.UnitClass = function() return "Rogue", "ROGUE" end
	fresh.LoadAddon()
	fresh.Login()
	local freshUi, frames = fresh.ui, fresh.LUIm:GetModule("UnitFrames")
	local db, screen = frames.db, fresh.env.UIParent
	local all, style = db.profile.units, db.profile.style
	local function Apply() frames:Update() freshUi.Update(0) end
	local me, target, member = frames.frames.player[1], frames.frames.target[1], frames.frames.raid[1]
	-- Nothing that can be seen may have less than no size.
	local function CheckSizes(why)
		local function Look(region, path)
			if not region.shown then return end
			if #region.points > 0 then
				local width, height = region:GetWidth(), region:GetHeight()
				Check(width >= -0.001 and height >= -0.001, ("%s: %s is %s x %s"):format(why, path, tostring(width), tostring(height)))
			end
			for _, list in ipairs({region.children, region.regions}) do
				for i, child in ipairs(list) do Look(child, path .. " " .. i) end
			end
		end
		for key, list in pairs(frames.frames) do Look(list[1], key) end
		Check(#freshUi.errors == 0, why .. ": " .. tostring(freshUi.errors[1]))
	end

	-- Every setting with its smallest and its largest value: one after the other for units of each sort, and all at once.
	local rows, before = {}, fresh.LUIm.Copy(db.profile)
	local ALONE = {player = true, target = true, targettarget = true, party = true, raid = true, boss = true}
	all.player.altpower.enabled = true
	frames:StartPreview()
	local function Collect(sections, key)
		for _, section in ipairs(sections) do
			for _, row in ipairs(section.rows) do
				-- The place of auras has no setting of its own, see "Sides for Auras" below.
				if row.source and row.keys[1] then rows[#rows + 1] = {spec = row, unit = key, setting = row.keys[1]} end
			end
		end
	end
	Collect(frames:CreateStyleSections())
	for _, page in ipairs(frames:CreateUnitPages()[1].pages) do
		for _, tab in ipairs(page.tabs) do Collect(tab.sections(), page.id:sub(6)) end
	end
	local function GetValues(spec)
		if spec.kind == "slider" then return {spec.min, spec.max} end
		if spec.kind == "toggle" then return {false, true} end
		local values = {}
		if spec.kind == "dropdown" then
			for i, item in ipairs(type(spec.items) == "function" and spec.items() or spec.items) do values[i] = item.value end
		end
		return values
	end
	for _, row in ipairs(rows) do
		local settings = row.spec.source.find()
		local old = settings[row.setting]
		for _, value in ipairs((not row.unit or ALONE[row.unit]) and GetValues(row.spec) or {}) do
			settings[row.setting] = value
			frames:Update(row.unit)
			freshUi.Update(0)
			Check(#freshUi.errors == 0, ("%s, %s = %s: %s"):format(row.unit or "style", row.setting, tostring(value), tostring(freshUi.errors[1])))
		end
		settings[row.setting] = old
	end
	for _, on in ipairs({1, 2}) do
		for _, which in ipairs({1, 2}) do
			for _, row in ipairs(rows) do
				local kind = row.spec.kind
				if kind == "slider" then row.spec.source.find()[row.setting] = GetValues(row.spec)[which]
				elseif kind == "toggle" then row.spec.source.find()[row.setting] = on == 2 end
			end
			Apply()
			CheckSizes((which == 1 and "the smallest" or "the largest") .. (on == 1 and " values" or " values with everything on"))
			-- The thickest border around the smallest frames.
			style.borderSize, style.padding = 50, 1
			for _, unit in pairs(all) do unit.style.borderSize, unit.style.padding = 50, 1 end
			Apply()
			CheckSizes("a thick border on a small frame")
		end
	end
	frames:StopPreview()
	local function Restore(target, source)
		for key, value in pairs(source) do
			if type(value) == "table" then Restore(target[key], value) else target[key] = value end
		end
	end
	for _, unit in pairs(all) do unit.relativePoint = nil end
	Restore(db.profile, before)
	Apply()
	Check(me:GetWidth() == 250 and Near(me:GetLeft(), screen:GetWidth() / 2 - 325), "and back")

	-- Borders.
	style.borderSize, all.raid.mark.enabled = 50, true
	all.target.castbar.borderSize, all.target.castbar.shieldBorder = 20, true
	Apply()
	Check(me.backdrop.pieces[1]:GetHeight() == 25.5, "a border is at most half as thick as the frame is high: " .. me.backdrop.pieces[1]:GetHeight())
	Check(member.TargetIndicator.pieces[1]:GetWidth() == 6, "the mark of the target stays outside of the frame")
	local cast = target.Castbar
	Check(cast.backdrop.pieces[1]:GetRight() == cast:GetLeft() and cast.Shield.backdrop.pieces[1]:GetRight() == cast:GetLeft(), "a thick border of a cast bar grows outwards")
	style.borderSize, all.target.castbar.borderSize = 5, 4
	style.border = "None"
	Apply()
	Check(me.backdrop.pieces[1]:GetTexture() == nil, "without a border nothing is drawn")
	style.border = "Of an addon that is gone"
	Apply()
	Check(File(me.backdrop.pieces[1]) == "glow", "one that is missing is replaced")
	style.border = "LUI_Glow"

	-- Points on a narrow frame.
	all.player.width, all.player.classpower.spacing = 30, 10
	Apply()
	local points = me.classPoints
	Check(Near(points[1]:GetWidth(), 2) and Near(points[points.count]:GetRight(), points.holder:GetRight()), "points come closer together on a narrow frame")
	all.player.width, all.player.classpower.spacing = 250, 1

	-- Texts of the power without its bar.
	all.player.power.enabled = false
	Apply()
	Check(not me.elements.Power and me.texts.power.alpha == 1, "without the bar a text that is always there needs nothing")
	all.player.texts.power.whenEmpty = false
	Apply()
	Check(me.elements.Power and me.Power.alpha == 0, "one that comes and goes follows the bar, which cannot be seen")
	me.texts.power.alpha = 0
	all.player.texts.power.whenEmpty = true
	Apply()
	Check(not me.elements.Power and me.texts.power.alpha == 1, "it does not stay hidden")
	all.player.mana.inside, all.player.altpower.enabled = true, true
	Apply()
	Check(me.AlternativePower:GetTop() < me.AdditionalPower:GetBottom(), "without that bar the second resource is below the frame, and the alternative power below that")
	all.player.power.enabled, all.player.altpower.enabled = true, false
	Apply()
	Check(me.Power.alpha == 1, "the bar comes back")

	-- The name on a cast bar.
	local bar = all.player.castbar
	Check(me.Castbar.Text:GetWidth() == bar.width - 10 - 39, "the name leaves room for the time")
	bar.nameX, bar.timeX = 40, -60
	Apply()
	Check(me.Castbar.Text:GetRight() == me.Castbar.Time.points[1][4] + me.Castbar:GetRight() - 39, "also when both were moved")
	bar.timeX = 300
	Apply()
	Check(me.Castbar.Text:GetRight() == me.Castbar:GetRight() - 5, "it never leaves the bar")
	bar.nameX, bar.timeX = 60, -300
	Apply()
	Check(me.Castbar.Text:IsShown() and me.Castbar.Text:GetWidth() == 295, "a time before the name takes nothing from it")
	bar.nameX, bar.timeX, bar.timeY = 5, -160, -40
	Apply()
	Check(me.Castbar.Text:GetWidth() == 350, "nor does one on another line")
	bar.timeX, bar.timeY, bar.width, bar.total, bar.timeSize = -5, 1, 120, true, 20
	Apply()
	Check(not me.Castbar.Text:IsShown(), "a time as wide as the bar leaves no room for a name")
	bar.width, bar.total, bar.timeSize = 50, false, 13
	Apply()
	Check(not me.Castbar.Text:IsShown() and me.Castbar.Time:IsShown(), "on a bar without room for it there is no name")
	bar.width = 360
	Apply()
	Check(me.Castbar.Text:IsShown(), "it comes back")

	-- Small icons with a thick edge.
	fresh.LUIm:GetIconLook().edge, bar.iconSize, all.player.totems.size = 4, 8, 10
	fresh.LUIm:UpdateIcons()
	Apply()
	Check(me.Castbar.Icon:GetWidth() == 4 and me.Totems[1].Icon:GetWidth() == 5, "at least half of an icon is the picture")
	bar.iconSize, all.player.totems.size = 28.5, 24
	Apply()
	Check(me.Castbar.Icon:GetWidth() == 20.5 and me.Totems[1].Icon:GetWidth() == 16, "larger ones have the whole edge")

	-- A large raid.
	fresh.members = 40
	local raid = all.raid
	raid.debuffs.enabled, raid.health.width, raid.mark.enabled = true, 77.5, false
	Apply()
	Check(member:GetWidth() < 50 and Near(member.Health:GetWidth(), member:GetWidth()), "a bar with a width of its own gets narrower with the frame")
	Check(member.debuffs.calls.SetFlowLayoutMaximumLineSize[1] < 3 * 26, "the auras take another line instead of lying on the next frame")
	raid.groupsPerRow = 2
	Apply()
	local function GetRow(i) return frames.headers.raid[i].points[1][5] end
	Check(member:GetWidth() >= 20 and GetRow(6) == 0 and GetRow(7) ~= 0, "where too little would be left of the frames, a row has fewer groups")
	local area = frames.GetUnitArea(all, "raid")
	Check(Near(area.right - area.left, frames.raidHolder:GetWidth()) and area.top - area.bottom > 2 * 181 and area.top - area.bottom < 3 * 181, "the installer knows about it")
	raid.groupsPerRow = 1
	Apply()
	Check(member:GetWidth() >= 20 and GetRow(3) == 0 and GetRow(7) ~= 0 and frames.headers.raid[7]:GetTop() <= screen:GetHeight(), "all of them are on the screen")
	raid.groupsPerRow = 5
	fresh.members = 0

	-- Frames of bosses with different scales.
	all.boss.scale, all.bosstarget.enabled, all.bosstarget.x, all.bosstarget.y = 2, true, -20, 0
	Apply()
	local boss, bossTarget = frames.frames.boss[1], frames.frames.bosstarget[1]
	Check(Near(bossTarget.lines.across:GetRight(), (boss:GetLeft() + boss:GetWidth() / 6) * 2), "the line ends a little inside of the larger frame")
	all.boss.scale = 1

	-- Copies.
	local place = {all.target.castbar.x, all.target.castbar.y, all.target.castbar.relativePoint}
	bar.height = 44
	frames:CopySettings("player", "target")
	Check(all.target.castbar.height == 44 and all.target.castbar.x == place[1] and all.target.castbar.y == place[2], "the cast bar on the screen keeps its place")
	frames:CopySettings("focus", "player")
	Check(bar.relativePoint == "BOTTOM" and bar.y == 155 and bar.height == 26, "also when the other one stands at its frame")
	frames:CopySettings("player", "focus")
	Check(all.focus.castbar.relativePoint == "TOP" and all.focus.castbar.y == 20, "and the other way round")
	all.player.scale = 1.5
	frames:CopySettings("player", "target")
	Check(all.target.scale == 1.5 and all.target.castbar.x == math.floor(place[1] / 1.5 + 0.5) and all.target.castbar.y == math.floor(place[2] / 1.5 + 0.5), "also with another scale")
	all.party.castbar.x = 44
	frames:CopySettings("party", "arena")
	Check(all.arena.castbar.x == 44, "at a frame the place is a part of the look")

	-- Tying and corners.
	frames:Reset("focus") frames:Reset("player") frames:Reset("target")
	Apply()
	local focus = frames.frames.focus[1]
	local left, bottom = focus:GetLeft(), focus:GetBottom()
	frames:SetAnchor("focus", "target")
	Apply()
	Check(focus.points[1][2] == target and Near(focus:GetLeft(), left) and Near(focus:GetBottom(), bottom), "a frame stays where it is when it is tied")
	all.target.enabled = false
	Apply()
	Check(focus.points[1][2] ~= target and focus.points[1][2] ~= screen and Near(focus:GetLeft(), left) and Near(focus:GetBottom(), bottom), "also when the other one is turned off")
	all.target.x = all.target.x + 10
	Apply()
	Check(Near(focus:GetLeft(), left + 10), "and still follows its settings")
	all.target.enabled, all.target.x = true, 200
	frames:SetAnchor("focus", "")
	Apply()
	Check(all.focus.x == -435 and all.focus.y == -250, "back on the screen it has its old place")
	all.focus.point = "TOPLEFT"
	frames:KeepOnScreen("focus")
	Apply()
	local edge = focus.Castbar.iconHolder:GetLeft() -- distances are whole numbers, the icon is 28.5 wide
	Check(edge >= -0.5 and edge <= 0.5 and focus:GetLeft() > 0 and all.focus.y == -250, "another corner does not take it off the screen, nor its cast bar: " .. edge)
	all.target.castbar.relativePoint = "TOP"
	frames:KeepOnScreen("target", true)
	Apply()
	Check(Near(cast:GetTop(), screen:GetHeight()), "nor a cast bar")
	all.raid.point = "TOPLEFT"
	frames:KeepOnScreen("raid")
	Apply()
	Check(Near(frames.raidHolder:GetLeft(), 0) and frames.raidHolder:GetTop() <= screen:GetHeight(), "nor the raid")

	-- What the settings show.
	local function FindRow(id, setting, path)
		for _, page in ipairs(frames:CreateUnitPages()[1].pages) do
			if page.id == "unit:" .. id or page.id:sub(6) == id then
				for _, tab in ipairs(page.tabs) do
					for _, section in ipairs(tab.sections()) do
						for _, row in ipairs(section.rows) do
							if row.source and row.keys[1] == setting and row.source.find() == path then return row end
						end
					end
				end
			end
		end
	end
	all.target.anchor = "a unit of another version"
	local tied = FindRow("focus", "anchor", all.focus)
	local offered = false
	for _, item in ipairs(tied.items()) do offered = offered or item.value == "target" end
	Check(offered, "a unit that is tied to an unknown one stands on the screen, and others can be tied to it")
	all.target.anchor = ""
	local name = all.target.texts.name
	local kind, format = FindRow("target", "classification", name), name.format
	name.format = "name"
	Check(kind.disabled(), "without a level there is no kind after it")
	name.format = "level"
	Check(not kind.disabled() and frames.textFormats.name[2].tag:find("{color}", 1, true), "the level alone has both the kind and a color")
	name.format = format
	local compact = FindRow("raid", "compact", all.raid)
	Check(not compact.disabled(), "raid frames can be narrowed")
	all.raid.groupsPerRow = 8
	Check(compact.disabled(), "but not when all groups are in a row")
	all.raid.groupsPerRow = 5

	-- An aura button that the game makes while other settings are in use.
	all.target.debuffs.countSize = 20
	fresh.LUIm.db:SetProfile("Other")
	Check(MakeButton(target.debuffs).SetApplicationCountResult.font.size == 12, "a new button has the look of the profile in use")
	fresh.LUIm.db:SetProfile("Default")
	Check(MakeButton(target.debuffs).SetApplicationCountResult.font.size == 20, "also in the first one")
	-- Another profile while the module is off.
	freshUi.Update(0)
	frames:SetEnabled(false)
	freshUi.Update(0)
	fresh.LUIm.db.profiles.Third = {modules = {UnitFrames = false}}
	fresh.LUIm.db:SetProfile("Third")
	fresh.LUIm.db:SetProfile("Other")
	freshUi.Update(0)
	Check(me.settings == db.profile.units.player and me:GetWidth() == 250, "frames have the settings of a profile that was chosen while they were off")
	Check(#freshUi.errors == 0, "no errors: " .. tostring(freshUi.errors[1]))
end

-- ##### Module #######################################################################################################
LUIm.db:SetProfile("Other")
ui.Update(0)
Check(player:GetWidth() == 250 and #module.frames.player == 1, "another profile, the same frames")
LUIm.db:SetProfile("Default")
ui.Update(0)
Check(player:GetWidth() == 280, "and back")
module:SetEnabled(false)
ui.Update(0)
Check(not player.watched and party.driver == "hide" and game.printed[#game.printed]:find("/reload", 1, true), "all of it can be turned off")
module:SetEnabled(true)
ui.Update(0)
Check(player.watched and party.driver ~= "hide", "and on")
Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))

-- ##### Options ######################################################################################################
units = module.db.profile.units
LUIm.Options:Toggle()
ui.Update(1)
local window = LUIm.Options.window
Check(window:OpenPage("module:UnitFrames"), "there is a page for the style")
local rows = 0
local function Unfold()
	for _, block in ipairs(window.pages.view.blocks) do window.pages.view:SetFolded(block.section, false) end
end
for _, info in ipairs(module.units) do
	for _, tab in ipairs({"frame", "bars", "texts", "castbar", "auras", "icons", "style"}) do
		local wanted = tab == "castbar" and units[info.key].castbar or tab == "auras" and units[info.key].debuffs or tab ~= "castbar" and tab ~= "auras"
		if wanted then
			Check(window:OpenPage("unit:" .. info.key, tab), info.key .. " has a tab " .. tab)
			Unfold()
			ui.Update(1)
			for _, block in ipairs(window.pages.view.blocks) do
				for _, entry in ipairs(block.entries) do
					if entry.row then rows = rows + 1 end
				end
			end
			Check(#ui.errors == 0, info.key .. ", " .. tab .. ": " .. tostring(ui.errors[1]))
		end
	end
end
Check(rows > 1500, "with many settings")
window:OpenPage("unit:player", "bars")
Unfold()
local function IsLocked(title, name)
	for _, block in ipairs(window.pages.view.blocks) do
		for _, entry in ipairs(block.entries) do
			if entry.row and block.section.title == title and entry.row.nameText == name then return entry.row.spec.disabled() end
		end
	end
end
units.player.mana.inside, units.player.power.enabled = true, true
Check(IsLocked("Second resource", "Horizontal") and IsLocked("Second resource", "Height"), "inside of the power bar it has no place of its own")
units.player.power.enabled = false
Check(not IsLocked("Second resource", "Horizontal") and not IsLocked("Second resource", "Height"), "without that bar it has one")
units.player.power.enabled = true

-- Every setting of a unit has a row, and no two rows change the same one.
do
	local WITHOUT = {foot = true, screen = true, own = true, anchor = true, format = true, color = true, scale = true,
		firstName = true} -- a row in Forever only, see Texts
	local seen = {}
	local function Look(sections)
		for _, section in ipairs(sections()) do
			for _, row in ipairs(section.rows) do
				for _, key in ipairs(row.keys or {}) do
					local settings = row.source.find()
					seen[settings] = seen[settings] or {}
					Check(not seen[settings][key], "there is one row only for " .. key)
					seen[settings][key] = true
				end
			end
		end
	end
	for _, page in ipairs(module:CreateUnitPages()[1].pages) do
		for _, tab in ipairs(page.tabs) do
			Look(tab.sections)
			if tab.id == "castbar" then
				for _, row in ipairs(tab.sections()[2].rows) do
					if row.name == "Horizontal" then Check(row.min <= -1500 and row.max >= 1500, "a cast bar can be dragged far away, and the slider gets there: " .. page.title) end
				end
			end
		end
	end
	local function Walk(settings, path)
		for key, value in pairs(settings) do
			local where = path .. "." .. key
			if type(value) == "table" and not value.r then
				if not (key == "happiness" or key == "fading") then Walk(value, where) end
			elseif not WITHOUT[key] then
				Check(seen[settings] and seen[settings][key], "there is a row for " .. where)
			end
		end
	end
	Walk(units, "units")
	Check(seen[units.player.fading].alpha and not seen[units.partypet.fading], "fading is a setting of the units that stand on the screen")
end

-- ##### Reset of a Section ###########################################################################################
do
	local Dialog, page = LUIm.UI.Dialog, window.pages.view
	local function Section(title)
		for _, block in ipairs(page.blocks) do if block.section.title == title then return block.section end end
	end
	local function Link(title)
		for i = 1, page.actions.count do
			if page.actions[i].block.title == title then return page.actions[i].frame end
		end
	end
	local function ResetSection(title)
		ui.Click(Link(title))
		ui.Click(Dialog.buttons[2].frame)
		ui.Update(1)
	end
	module:Reset("focus")
	window:OpenPage("unit:focus", "frame")
	Check(Link("Position") == nil and Link("General") == nil, "nothing was changed, so nothing can be set back")
	units.focus.x, units.focus.point, units.focus.relativePoint, units.focus.width = 7, "TOP", "BOTTOM", 222
	window:RefreshPage()
	Check(Link("Position") and Link("General"), "now it can")
	ui.Click(Link("Position"))
	ui.Click(Dialog.buttons[1].frame)
	Check(units.focus.x == 7, "it asks first")
	ResetSection("Position")
	Check(units.focus.x == -435 and units.focus.point == "CENTER" and units.focus.relativePoint == nil and units.focus.width == 222, "only this section is set back")
	Check(Link("Position") == nil and Link("General"), "and has no link any more")
	LUIm.db.profile.layout = "compact"
	window:RefreshPage()
	ResetSection("Position")
	Check(units.focus.x == LUIm:GetLayoutSettings(module, "compact").units.focus.x and units.focus.x ~= -435, "with a layout it is the place in the layout")
	module:Reset("focus")
	Check(units.focus.width == LUIm:GetLayoutSettings(module, "compact").units.focus.width, "so it is with the whole unit")
	LUIm.db.profile.layout = false
	module:Reset("focus")
	Check(units.focus.width == 200 and units.focus.x == -435, "without one there are the defaults")

	-- Tables are copied, or a later change would reach the defaults.
	window:OpenPage("unit:focus", "bars")
	units.focus.health.custom.r = 1
	window:RefreshPage()
	ResetSection("Health")
	units.focus.health.custom.r = 0.9
	Check(module.info.defaults.profile.units.focus.health.custom.r == 0.25 and LUIm.GetInstalledSettings(module).units.focus.health.custom.r == 0.25, "the defaults stay what they are")
	module:Reset("focus")

	window:OpenPage("unit:focus", "auras")
	local look = Section("Look of the buffs")
	Check(look.hidden(), "without buffs there is no look to choose")
	units.focus.buffs.enabled = true
	Check(not look.hidden(), "with them there is")
	units.focus.buffs.enabled = false
	window:OpenPage("unit:focus", "style")
	Check(Section("Texts").hidden(), "the style that all share is not repeated")
	module:SetOwnStyle("focus", true)
	Check(not Section("Texts").hidden(), "an own one is shown")
	module:SetOwnStyle("focus", false)
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

-- ##### Sides for Auras ##############################################################################################
do
	local game, LUIm, ui, module = Start()
	local window
	local function Rows(title)
		for _, block in ipairs(window.pages.view.blocks) do
			if block.section.title == title then return block.section.rows end
		end
	end
	local function Place(title)
		for _, row in ipairs(Rows(title)) do if row.name == "Place" then return row end end
	end
	for _, layout in ipairs({"", "compact"}) do
		if layout ~= "" then LUIm:SetLayout(layout) LUIm:ApplyProfile() ui.Update(0) end
		local units = module.db.profile.units
		local target = units.target
		Check(module.GetAuraSide(target, "debuffs") == (layout == "" and "above" or "below"), "the side of the debuffs is known in the layout '" .. layout .. "'")
		for _, kind in ipairs({"debuffs", "buffs"}) do
			for _, side in ipairs({"below", "left", "right", "above"}) do
				module:SetAuraSide("target", kind, side)
				Check(module.GetAuraSide(target, kind) == side, kind .. " can stand " .. side)
			end
		end
		local buffs, debuffs = target.buffs, target.debuffs
		Check(debuffs.point == "BOTTOMRIGHT" and debuffs.relativePoint == "TOPRIGHT" and debuffs.growY == "UP" and debuffs.growX == "LEFT", "debuffs above grow away from the frame")
		Check(buffs.point == "BOTTOMLEFT" and (buffs.y >= debuffs.y + debuffs.size or debuffs.y >= buffs.y + buffs.size), "the first lines of both do not overlap")
		local name = target.texts.name
		if layout == "compact" then Check(debuffs.y >= name.y + name.size, "and above the name") end
		ui.Update(0)
		local _, anchor, corner, _, y = module.frames.target[1].debuffs:GetPoint(1)
		Check(anchor == module.frames.target[1] and corner == "TOPRIGHT" and math.abs(y - debuffs.y / (debuffs.size / 26)) < 0.001, "the auras in the game follow")
		module:SetAuraSide("target", "debuffs", "below")
		Check(debuffs.y <= -4, "below they are clear of the frame")
	end
	LUIm.Options:Toggle()
	window = LUIm.Options.window
	window:OpenPage("unit:target", "auras")
	local row, debuffs = Place("Debuffs"), module.db.profile.units.target.debuffs
	Check(row and Place("Buffs"), "both kinds have the choice")
	row.set("above")
	Check(row.get() == "above" and debuffs.growY == "UP" and #row.items() == 4, "it can be chosen in the settings")
	debuffs.y = -20
	Check(row.get() == "own" and #row.items() == 5, "a place by hand is shown as one")
	row.set("own")
	Check(debuffs.y == -20, "and choosing it changes nothing")
	window:OpenPage("unit:raid", "auras")
	Check(not Place("Debuffs"), "not in the raid, where there is no room")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

-- ##### Preview ######################################################################################################
window:OpenPage("unit:player", "texts")
local preview = window.footerLeft[1]
Check(preview.frame:IsShown() and preview:GetText() == "Show Preview", "the preview can be started from every page")
ui.Click(preview.frame)
ui.Update(0)
Check(module.previewing and preview:GetText() == "End Preview", "the button says what it does next")
window:OpenPage("module:Minimap")
Check(not preview.frame:IsShown(), "it is not on the pages of others")
window:OpenPage("module:UnitFrames")
module:StopPreview() ui.Update(0)
Check(preview.frame:IsShown() and preview:GetText() == "Show Preview", "it follows when the preview ends by itself")
for _, block in ipairs(window.pages.view.blocks) do
	for _, entry in ipairs(block.entries) do
		if entry.row and entry.row.nameText == "Show all frames" then ui.Click(entry.row.control.frame) end
	end
end
ui.Update(0)
Check(module.previewing and preview:GetText() == "End Preview", "the switch on the first page does the same")
module:SetEnabled(false) ui.Update(0)
Check(not preview.frame:IsShown() and not module.previewing, "a module that is off has none")
module:SetEnabled(true) ui.Update(0)
Check(preview.frame:IsShown(), "and it comes back")
Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))

print("Unit frame checks passed: " .. passed)
