--- Small things that are too little for a module of their own. Each is off until the player wants it, and then costs nothing: no event, no hook and no
--- filter is registered before. The other files have one or two of them each and add a function that turns them on or off, whichever is due:
---   invite.lua    whoever whispers a word is invited to the group
---   messages.lua  the red error messages, and the lines in the chat about learned and unlearned spells
---   windows.lua   the size of the windows of the game
---   numbers.lua   font and size of the numbers above enemies, and the font of the scrolling text
---   glow.lua      how things to use are marked in the world, which is a setting of the game and works without this module being on
--- options.lua is the page in the settings.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Sharing = LUIm.Sharing

local ipairs, next, pairs = ipairs, next, pairs

---@class LUImExtras : LUImModule
local Extras = LUIm:NewModule("Extras", {
	title = L["Extras"], desc = L["Small additions to the game. All of them are off until you turn them on."],
	defaults = {
		profile = {
			invite = false, inviteWord = "inv", inviteKnown = true,
			hideErrors = false, errorsInFight = false, hideTalents = false,
			windowScale = 1, -- 1 leaves the windows alone
			numbers = false, numbersFont = "LUIm Prototype", numbersScale = 1, numbersGravity = 0.5, numbersDuration = 1,
			scrolling = false, scrollingFont = "LUIm Prototype",
		},
		-- What the settings of the game were before LUIm changed them. They belong to the computer and not to a profile.
		global = {cvars = {}, marks = {}}, -- numbers.lua, glow.lua
	},
	-- A little wider than the sliders, whose ends are not exact.
	sharing = {
		windowScale = Sharing.Range(0.4, 2.1), numbersScale = Sharing.Range(0.2, 5.1), numbersGravity = Sharing.Range(-10, 10), numbersDuration = Sharing.Range(0.05, 3.1),
	},
	-- Without these a profile of somebody else could invite people unasked, or later everybody instead of friends only.
	trusted = {"invite", "inviteWord", "inviteKnown"},
	options = function(self) return self:CreateSections() end,
})

local parts = {}

---@param update fun(self: LUImExtras) @ runs whenever something may have changed, also when the module is turned off
function Extras:AddPart(update) parts[#parts + 1] = update end

function Extras:Update()
	for _, update in ipairs(parts) do LUIm.Call(update, self) end
end

local watchers = {}

--- Call a function when a fight begins or ends. A module has only one handler for an event, so the parts share this one.
---@param func fun(fighting: boolean)
---@param wanted boolean @ false: not any more
function Extras:WatchFights(func, wanted)
	watchers[func] = wanted or nil
	if not self.enabled then return end -- the core takes the events away
	for _, event in ipairs({"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED"}) do
		if next(watchers) then self:RegisterEvent(event, "OnFight") else self:UnregisterEvent(event) end
	end
end

function Extras:OnFight(event)
	for func in pairs(watchers) do LUIm.Call(func, event == "PLAYER_REGEN_DISABLED") end
end

-- By the profile in use, and false while the module is off.
function Extras:IsOn(key) return self.enabled and self.db.profile[key] == true end

function Extras:OnEnable() self:Update() end
function Extras:OnDisable() self:Update() end
function Extras:OnProfileChanged() self:Update() end
