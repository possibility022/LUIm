--- Work that has to wait for the end of a fight. Protected frames cannot be changed in combat.

---@class LUIm
local LUIm = select(2, ...)

local InCombatLockdown, ipairs, select, unpack = InCombatLockdown, ipairs, select, unpack

local queue = {}

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", function()
	local waiting = queue
	queue = {}
	for _, work in ipairs(waiting) do
		LUIm.Call(work.func, unpack(work, 1, work.count))
	end
end)

--- Call a function now, or when the fight is over. The order of the calls is kept.
--- Things can change until then: a function that waited has to check that its work is still wanted.
---@param func function
function LUIm:RunOutOfCombat(func, ...)
	if InCombatLockdown() then
		queue[#queue + 1] = {func = func, count = select("#", ...), ...}
	else
		LUIm.Call(func, ...)
	end
end
