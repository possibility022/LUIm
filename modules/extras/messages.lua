--- Messages of the game that can be hidden: the red error messages in the middle of the screen, and the lines in the chat about learned and unlearned
--- spells, of which there are many when talents change.
---
--- The error messages stop the way the game's own command for macros does it: their frame no longer hears of them. If the player wants that only in
--- fights, it hears of them again after each one.
---
--- For the chat this is the only message filter in LUIm. It is registered for system messages only, and the game never calls it with a secret one. It
--- answers "true" (hide it) or nothing, and never gives back a text: whatever is shown is still what the game wrote.

---@class LUIm
local LUIm = select(2, ...)
local Extras = LUIm:GetModule("Extras") ---@type LUImExtras

local hooksecurefunc, InCombatLockdown, ipairs, issecretvalue, type = hooksecurefunc, InCombatLockdown, ipairs, issecretvalue, type

-- ####################################################################################################################
-- ##### Error Messages ###############################################################################################
-- ####################################################################################################################

local ERROR_EVENT = "UI_ERROR_MESSAGE"
local taken = false -- only what LUIm has taken away is given back: the player may have turned them off with a macro
local hooked = false

local fighting = false

local function IsHidingErrors() return Extras:IsOn("hideErrors") and (fighting or not Extras.db.profile.errorsInFight) end

local function TakeErrors()
	if not IsHidingErrors() or not _G.UIErrorsFrame:IsEventRegistered(ERROR_EVENT) then return end
	_G.UIErrorsFrame:UnregisterEvent(ERROR_EVENT)
	taken = true
end

local function UpdateErrors()
	local frame = _G.UIErrorsFrame
	if not frame then return end
	if IsHidingErrors() then
		-- Macros that turn them off for one spell turn them on again afterwards, and the old LUI does so at the login.
		if not hooked then hooksecurefunc(frame, "RegisterEvent", TakeErrors) end
		hooked = true
		TakeErrors()
	elseif taken then
		taken = false
		frame:RegisterEvent(ERROR_EVENT)
	end
end

local function OnFight(now)
	fighting = now
	UpdateErrors()
end

Extras:AddPart(function(self)
	fighting = InCombatLockdown()
	self:WatchFights(OnFight, self:IsOn("hideErrors") and self.db.profile.errorsInFight)
	UpdateErrors()
end)

-- ####################################################################################################################
-- ##### Learned and Unlearned Spells #################################################################################
-- ####################################################################################################################

local CHAT_EVENT = "CHAT_MSG_SYSTEM"
local TEXTS = {"ERR_LEARN_ABILITY_S", "ERR_LEARN_SPELL_S", "ERR_LEARN_PASSIVE_S", "ERR_SPELL_UNLEARNED_S", "ERR_PET_LEARN_ABILITY_S", "ERR_PET_LEARN_SPELL_S",
	"ERR_PET_SPELL_UNLEARNED_S"}

local patterns

-- The texts of the client in its language, with anything in the place of the spell. Some languages number it: "%1$s".
local function CreatePatterns()
	patterns = {}
	for _, name in ipairs(TEXTS) do
		local text = _G[name]
		if type(text) == "string" and text:find("%%%d?%$?s") then
			patterns[#patterns + 1] = "^" .. text:gsub("%%%d?%$?s", "\1"):gsub("%p", "%%%0"):gsub("\1", ".+") .. "$"
		end
	end
end

local function Filter(_, _, text)
	if issecretvalue(text) or type(text) ~= "string" then return end
	for _, pattern in ipairs(patterns) do
		if text:find(pattern) then return true end
	end
end

local filtering = false

Extras:AddPart(function(self)
	local chat, on = _G.ChatFrameUtil, self:IsOn("hideTalents")
	if on == filtering or not chat or not chat.AddMessageEventFilter or not chat.RemoveMessageEventFilter then return end
	filtering = on
	if not on then return chat.RemoveMessageEventFilter(CHAT_EVENT, Filter) end
	if not patterns then CreatePatterns() end
	chat.AddMessageEventFilter(CHAT_EVENT, Filter)
end)
