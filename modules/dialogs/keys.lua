--- Keys for the window: 1 to 9 choose an answer or a reward, Space does what the button at the right does. Escape is the one of the toolkit.
---
--- - A frame that listens to the keyboard gets every key. All but these are passed on, and so are these while somebody types or holds another key down.
--- - Neither listening nor passing on may be changed in a fight, so the frame stops listening when one begins. Then the mouse is left.
--- - The player may be jumping, or fighting with the number keys, when the window opens or the fight ends. So in the first moment no key counts, and one that is held down
---   then does not either until it is let go. A key that is held down never does something twice.

---@class LUIm
local LUIm = select(2, ...)
local Dialogs = LUIm:GetModule("Dialogs") ---@type LUImDialogs

local CreateFrame, GetTime, InCombatLockdown, ipairs, IsKeyDown, tonumber, wipe = CreateFrame, GetTime, InCombatLockdown, ipairs, IsKeyDown, tonumber, wipe

local PAUSE = 0.4

local listener
local held = {} -- key -> "ours" or "theirs"
local KEYS = {"SPACE", "1", "2", "3", "4", "5", "6", "7", "8", "9"}
local from = 0 -- keys count from this time on

-- What a key does on the page of now.
local function GetAction(key)
	local page = Dialogs.page
	if not page or Dialogs.visit.over or Dialogs.visit.unasked then return end
	if key == "SPACE" then return page.main and page.main.enabled and page.main.onClick end
	local number = tonumber(key)
	return number and page.targets[number]
end

local function OnKeyDown(self, key)
	if InCombatLockdown() then return end
	if held[key] then return self:SetPropagateKeyboardInput(held[key] == "theirs") end
	local free = _G.GetCurrentKeyBoardFocus() == nil and not _G.IsModifierKeyDown() and not Dialogs:IsAsking()
	local action = free and GetAction(key)
	if not action or GetTime() < from then
		if action then held[key] = "theirs" end
		return self:SetPropagateKeyboardInput(true)
	end
	held[key] = "ours"
	self:SetPropagateKeyboardInput(false)
	action()
end

--- Listen as long as it is wanted and allowed. Called when the window opens, when a fight begins, shortly before nothing can be changed any more, and when it is over.
---@param event string?
function Dialogs:UpdateKeys(event)
	if InCombatLockdown() or not self.window then return end
	if not listener then
		listener = CreateFrame("Frame", nil, self.window.frame)
		listener:SetScript("OnKeyDown", OnKeyDown)
		listener:SetScript("OnKeyUp", function(_, key) held[key] = nil end)
	end
	from = GetTime() + PAUSE
	wipe(held)
	for _, key in ipairs(KEYS) do
		if IsKeyDown(key) then held[key] = "theirs" end
	end
	listener:SetPropagateKeyboardInput(true)
	listener:EnableKeyboard(event ~= "PLAYER_REGEN_DISABLED" and self.db.profile.keys == true)
end
