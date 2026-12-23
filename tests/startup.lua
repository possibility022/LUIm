-- Run from the repository root with Lua 5.1: loading, client flags, globals and the chat command.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Addon = dofile("tests/fixtures/addon.lua")

-- ##### Globals ######################################################################################################
local game = Addon({files = false})
local before = {}
for key in pairs(game.env) do before[key] = true end
game.LoadAddon()
game.Login()
local LUIm, ui, env = game.LUIm, game.ui, game.env
Check(#ui.errors == 0, "the addon starts without errors: " .. tostring(ui.errors[1]))
Check(rawget(env, "LUIm") == LUIm and type(env.LUImDB) == "table", "the addon and its settings are global")
for key in pairs(env) do
	Check(before[key] or key == "LibStub" or key == "SLASH_LUIM1" or key:find("^LUIm"), "a global that is not ours: " .. tostring(key))
end
Check(rawget(env, "LUI") == nil and rawget(env, "LUI_ExteDB") == nil, "nothing of the old addon is touched")

-- ##### Version ######################################################################################################
Check(LUIm.GetVersion() == "0.1.0", "the version of the TOC")
env.C_AddOns.GetAddOnMetadata = function() return "@project-version@" end
Check(LUIm.GetVersion() == "dev", "a working tree, where the packager has filled in nothing")
env.C_AddOns.GetAddOnMetadata = function() return "v1.2.0-beta1" end
Check(LUIm.GetVersion() == "v1.2.0-beta1", "a tag as it is")

-- ##### Client #######################################################################################################
Check(LUIm.IsRetail and not LUIm.IsForever, "Retail is recognized")
local forever = Addon({forever = true}).LUIm
Check(forever.IsForever and not forever.IsRetail, "Forever is recognized")
forever = Addon({forever = true, project = 1}).LUIm
Check(forever.IsForever and not forever.IsRetail, "also when it reports the project of Retail")

-- ##### Texts ########################################################################################################
Check(LUIm.L["Some text"] == "Some text", "a text without a translation is its key")
LUIm.L["Some text"] = "Ein Text"
Check(LUIm.L["Some text"] == "Ein Text", "a translation replaces it")

-- ##### Chat command #################################################################################################
local Slash = env.SlashCmdList.LUIM
Check(env.SLASH_LUIM1 == "/luim" and not LUIm.Options.window, "the settings window is not made at startup")
Slash("")
ui.Update(1)
Check(LUIm.Options.window:IsShown(), "/luim opens the settings")
Slash("  ")
ui.Update(1)
Check(not LUIm.Options.window:IsShown(), "and closes them")
Slash(" UI ")
ui.Update(1)
Check(LUIm.UI.Gallery.window:IsShown(), "/luim ui opens the gallery")
Check(#game.printed == 0, "nothing was printed so far")
Slash("nonsense")
Check(#game.printed == 5 and game.printed[2]:find("/luim", 1, true), "an unknown word prints a short help")

-- ##### Bridge #######################################################################################################
local r, g, b = LUIm.UI:Color("Accent")
Check(r == 0.12 and g == 0.58 and b == 0.89, "the toolkit has the class color as accent")
LUIm:SetAccentColor(1, 0, 0)
LUIm:SetAccentCustom(true)
Check(LUIm.UI:Color("Accent") == 1, "and follows the setting")
Check(#LUIm:GetMediaItems("font") > 0 and LUIm:GetMediaItems("statusbar")[1].texture, "media are listed with a preview")
Check(LUIm:GetMedia("statusbar", "not installed") == LUIm:GetMedia("statusbar", "Blizzard"), "a missing texture is replaced by the default")
Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))

print("Startup checks passed: " .. passed)
