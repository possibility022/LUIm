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

-- ##### Settings #####################################################################################################
units.player.width, units.player.power.enabled = 300, false
Update("player")
Check(player:GetWidth() == 300 and player:GetHeight() == 30 and player.Health:GetWidth() == 300 and not player.elements.Power, "size and power can be changed")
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
units.player.health.prediction = true
Update("player")
Check(player.Health.HealingAll and player.Health.DamageAbsorb and player.elements.Health, "heals and shields can be shown")
units.player.health.prediction = false
Update("player")
Check(player.Health.HealingAll == nil and player.elements.Health, "and taken away")
local calls = module.frames.target[1].debuffs.calls
units.target.debuffs.size, units.target.debuffs.mine, units.target.debuffs.count = 52, true, 3
Update("target")
Check(calls.SetAuraGroupFilterString[2] == "HARMFUL|PLAYER" and calls.SetAuraGroupMaxFrameCount[2] == 3, "auras can be filtered")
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
Check(player.Health.barTexture:find("gradient") and units.target.debuffs.count == 3, "or the style")
Check(module.info.defaults.profile.units.player.width == 250 and module.info.defaults.profile.style.borderColor.r == 0, "the defaults are not touched")
Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))

-- ##### Texts ########################################################################################################
local Tags = oUF.Tags.Methods
for _, info in ipairs(module.units) do
	for id, settings in pairs(units[info.key].texts) do
		local found = false
		for _, item in ipairs(module.textFormats[id]) do found = found or item.value == settings.format end
		Check(found, info.key .. ": the text " .. id .. " shows something that can be chosen")
	end
end
for id, formats in pairs(module.textFormats) do
	for _, item in ipairs(formats) do
		local tag = module:GetTagString(id, {format = item.value, color = "class"})
		Check(tag:find("[luim:unitcolor]", 1, true) and not tag:find("{"), id .. " can have a color: " .. tag)
		for name in tag:gmatch("%[(luim:%a+)%]") do Check(Tags[name] and oUF.Tags.Events[name], "there is a tag " .. name) end
	end
end
game.units.enemy = {class = "WARRIOR", reaction = 2, level = 62, health = 1234000, percent = 12.34}
Check(Tags["luim:hp"]("enemy") == "1234K" and Tags["luim:status"]("enemy") == "12.3%", "numbers")
local r, g = LUIm:GetColor("Standing2")
Check(Tags["luim:unitcolor"]("enemy") == ("|cff%02x%02x00"):format(r * 255, g * 255), "others have the color of their reaction")
Check(Tags["luim:unitcolor"]("player") == "|cff1e93e2", "players the one of their class: " .. Tags["luim:unitcolor"]("player"))
Check(Tags["luim:level"]("enemy"):find("62|r"), "the level has the color of the difficulty")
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
Check(party.driver == "[group:raid] hide; [group:party] show; hide" and #module.headers.raid == 8, "headers show themselves in a group")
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
for _, info in ipairs(module.units) do
	for _, tab in ipairs({"frame", "texts", "castbar", "auras", "icons"}) do
		local wanted = tab == "castbar" and units[info.key].castbar or tab == "auras" and units[info.key].debuffs or tab ~= "castbar" and tab ~= "auras"
		if wanted then
			Check(window:OpenPage("unit:" .. info.key, tab), info.key .. " has a tab " .. tab)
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
Check(rows > 500, "with many settings")
window:OpenPage("unit:player", "frame")
for _, block in ipairs(window.pages.view.blocks) do
	for _, entry in ipairs(block.entries) do
		if entry.row and entry.row.nameText == "Show all frames" then ui.Click(entry.row.control.frame) end
	end
end
ui.Update(0)
Check(module.previewing, "the preview is started from there")
Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))

print("Unit frame checks passed: " .. passed)
