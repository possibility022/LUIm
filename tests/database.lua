-- Run from the repository root with Lua 5.1: the saved settings and profiles, with the real AceDB.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Addon = dofile("tests/fixtures/addon.lua")

local function Start(savedVariables)
	local game = Addon({savedVariables = savedVariables})
	game.LUIm:NewModule("Sample", {title = "Sample", defaults = {profile = {size = 5}, global = {gold = 0}}})
	game.Login()
	Check(#game.ui.errors == 0, "no errors at startup: " .. tostring(game.ui.errors[1]))
	return game, game.LUIm
end

-- ##### A new player #################################################################################################
local game, LUIm = Start()
Check(LUIm.db:GetCurrentProfile() == "Default", "characters share one profile at first")
local order = {}
LUIm.RegisterCallback(order, "ColorsChanged", function() order[#order + 1] = "colors" end)
LUIm.RegisterCallback(order, "ProfileChanged", function() order[#order + 1] = "profile" end)
LUIm:GetModule("Sample").OnProfileChanged = function() order[#order + 1] = "module" end
LUIm.db:SetProfile("Healer")
Check(table.concat(order, " ") == "colors module profile", "colors are right before the modules, and those before the rest")
LUIm.db:SetProfile("Healer")
Check(#order == 3, "choosing the same profile changes nothing")
LUIm:SetColor("MANA", 0.5, 0.5, 0.5)
LUIm:GetModule("Sample").db.profile.size = 8
LUIm:GetModule("Sample").db.global.gold = 100
LUIm:GetModule("Sample"):SetEnabled(false)

-- ##### The next session #############################################################################################
game.ui.Fire("PLAYER_LOGOUT")
local saved = game.env.LUImDB
Check(saved.profiles.Healer.colors.MANA.r == 0.5 and saved.profiles.Healer.colors.RAGE == nil, "only what differs from the defaults is saved")
Check(saved.namespaces.Sample.profiles.Healer.size == 8, "modules save in a namespace of their own")
game, LUIm = Start(saved)
Check(LUIm.db:GetCurrentProfile() == "Healer" and LUIm:GetColor("MANA") == 0.5, "the profile is in use again")
Check(not LUIm:GetModule("Sample").enabled and LUIm:GetModule("Sample").db.profile.size == 8, "with the settings of the modules")
Check(LUIm:GetColor("RAGE") == 0.69, "and the defaults around them")

-- ##### Copying and deleting #########################################################################################
LUIm.db:SetProfile("Default")
Check(LUIm:GetModule("Sample").enabled and LUIm:GetColor("MANA") == 0.31, "the other profile is untouched")
LUIm.db:CopyProfile("Healer")
Check(LUIm:GetColor("MANA") == 0.5 and not LUIm:GetModule("Sample").enabled, "a copy has everything")
LUIm:SetColor("MANA", 0, 0, 1)
LUIm.db:SetProfile("Healer")
Check(LUIm:GetColor("MANA") == 0.5, "and shares nothing with its source")
LUIm.db:DeleteProfile("Default")
Check(LUIm:GetColor("MANA") == 0.5 and LUIm.db.sv.profiles.Default == nil, "a deleted profile is gone")
Check(LUIm:GetModule("Sample").db.global.gold == 100, "what is not in a profile stays")
Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))

print("Database checks passed: " .. passed)
