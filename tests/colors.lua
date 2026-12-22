-- Run from the repository root with Lua 5.1: the shared colors, the accent and their callback.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local game = dofile("tests/fixtures/addon.lua")()
local LUIm, ui = game.LUIm, game.ui
game.Login()

local function Is(r, g, b, ...)
	local x, y, z = ...
	return x == r and y == g and z == b
end

-- ##### Defaults #####################################################################################################
local seen = {}
for _, group in ipairs(LUIm.ColorGroups) do
	for _, color in ipairs(group.colors) do
		Check(not seen[color[1]], "the key " .. color[1] .. " is used once")
		seen[color[1]] = true
		Check(Is(color[3], color[4], color[5], LUIm:GetColor(color[1])), color[1] .. " has its default")
		for i = 3, 5 do Check(color[i] >= 0 and color[i] <= 1, color[1] .. " is a color") end
	end
end
for _, class in ipairs(game.env.CLASS_SORT_ORDER) do Check(seen[class], "there is a color for the class " .. class) end
for i = 1, 8 do Check(seen["Standing" .. i], "there is a color for reaction " .. i) end
Check(Is(1, 1, 1, LUIm:GetColor("Unknown")) and Is(1, 1, 1, LUIm:GetColor(nil)), "an unknown color is white")
Check(Is(1, 1, 1, LUIm:GetColor(game.SECRET)), "a secret key is not looked at")

-- ##### Changes ######################################################################################################
local fired = 0
local owner = {}
LUIm.RegisterCallback(owner, "ColorsChanged", function() fired = fired + 1 end)
LUIm:SetColor("MANA", 0.1, 0.2, 0.3)
Check(fired == 1 and Is(0.1, 0.2, 0.3, LUIm:GetColor("MANA")), "a changed color is told about")
LUIm:SetColor("WARRIOR", 0, 0, 0)
LUIm:ResetColors(LUIm.ColorGroups[1])
Check(fired == 3 and Is(1, 0.78, 0.55, LUIm:GetColor("WARRIOR")), "a group can be reset")
Check(Is(0.1, 0.2, 0.3, LUIm:GetColor("MANA")), "the other groups are left alone")
LUIm.db:SetProfile("Other")
Check(fired == 4 and Is(0.31, 0.45, 0.63, LUIm:GetColor("MANA")), "another profile has its own colors")
LUIm.db:SetProfile("Default")
Check(Is(0.1, 0.2, 0.3, LUIm:GetColor("MANA")), "which come back with it")
LUIm.db:ResetProfile()
Check(Is(0.31, 0.45, 0.63, LUIm:GetColor("MANA")), "a reset brings the defaults")

-- ##### Accent #######################################################################################################
Check(Is(0.12, 0.58, 0.89, LUIm:GetAccent()), "the accent is the class color")
LUIm:SetColor("MAGE", 0.5, 0.5, 0.5)
Check(Is(0.5, 0.5, 0.5, LUIm:GetAccent()), "also when that is changed")
fired = 0
LUIm:SetAccentColor(1, 0, 0)
Check(fired == 1 and Is(0.5, 0.5, 0.5, LUIm:GetAccent()), "a custom accent waits until it is chosen")
LUIm:SetAccentCustom(true)
Check(fired == 2 and Is(1, 0, 0, LUIm:GetAccent()), "then it is used")

LUIm.RegisterCallback("broken", "ColorsChanged", function() error("broken callback") end)
fired = 0
LUIm:SetAccentCustom(false)
Check(fired == 1 and #ui.errors == 1 and ui.errors[1]:find("broken callback"), "an error in one callback does not stop the others")

print("Color checks passed: " .. passed)
