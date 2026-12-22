-- Run from the repository root with Lua 5.1: the queue for work that has to wait for the end of a fight.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local game = dofile("tests/fixtures/addon.lua")()
local LUIm, ui = game.LUIm, game.ui
game.Login()

local calls = {}
local function Note(...) calls[#calls + 1] = {select("#", ...), ...} end

LUIm:RunOutOfCombat(Note, "now")
Check(#calls == 1 and calls[1][2] == "now", "out of combat the work is done at once")
ui.combat = true
LUIm:RunOutOfCombat(Note, "first", nil, nil)
LUIm:RunOutOfCombat(function() error("broken work") end)
LUIm:RunOutOfCombat(Note, "last")
Check(#calls == 1, "in combat it waits")
game.EndCombat()
Check(#calls == 3 and calls[2][2] == "first" and calls[3][2] == "last", "it is done in order when the fight is over")
Check(calls[2][1] == 3, "arguments that are nil are kept")
Check(#ui.errors == 1 and ui.errors[1]:find("broken work"), "an error is reported and does not stop the rest")
ui.Fire("PLAYER_REGEN_ENABLED")
Check(#calls == 3, "nothing is done twice")

ui.combat = true
LUIm:RunOutOfCombat(function()
	ui.combat = true
	LUIm:RunOutOfCombat(Note, "next fight")
end)
game.EndCombat()
Check(#calls == 3, "work that is added while the queue runs waits when there is a new fight")
game.EndCombat()
Check(#calls == 4 and calls[4][2] == "next fight", "and is done after that one")

print("Combat queue checks passed: " .. passed)
