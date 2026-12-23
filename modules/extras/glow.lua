--- How things to use are marked in the world: settings of the game (CVars), which the client draws by itself. LUIm only writes them when the player
--- chooses something, here or in the installer, and never at a login or for another profile. So they are not in the profile, and what the player
--- changes in the settings of the game stays. What they were before LUIm first changed them is kept and can be brought back.
---
--- - The glow is the outline of the game. With `graphicsOutlineMode` 0 there is none, and `outlineModeShowLootEffectWhenDisabled` puts the sparkles of
---   loot in its place.
--- - The icon above the nearest thing belongs to the key for interacting: `SoftTargetInteract` says when the game looks for one (3 always, 1 only with a
---   gamepad), the others where and for what.
--- An addon may not write some of them in a fight, so that waits for its end.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Extras = LUIm:GetModule("Extras") ---@type LUImExtras

local InCombatLockdown, ipairs, next, pairs, tonumber, tostring = InCombatLockdown, ipairs, next, pairs, tonumber, tostring

-- For each kind what can be chosen: {id, text, cvars, least}. The game is set like this when all of the values fit; with `least` a higher one does too.
local KINDS = {
	glow = {
		{id = "sparkles", text = L["Sparkles"], cvars = {graphicsOutlineMode = 0, raidGraphicsOutlineMode = 0, outlineModeShowLootEffectWhenDisabled = 1}},
		{id = "outline", text = L["Outline"], cvars = {graphicsOutlineMode = 2, raidGraphicsOutlineMode = 2}, least = 1},
		{id = "none", text = L["None"], cvars = {graphicsOutlineMode = 0, raidGraphicsOutlineMode = 0, outlineModeShowLootEffectWhenDisabled = 0}},
	},
	icon = {
		{id = "far", text = L["Always, also from afar"],
			cvars = {SoftTargetInteract = 3, SoftTargetInteractArc = 2, SoftTargetInteractRange = 60, SoftTargetIconInteract = 1, SoftTargetIconGameObject = 1, SoftTargetLowPriorityIcons = 1}},
		{id = "usual", text = L["As the game has it at first"],
			cvars = {SoftTargetInteract = 1, SoftTargetInteractArc = 0, SoftTargetInteractRange = 10, SoftTargetIconInteract = 1, SoftTargetIconGameObject = 0, SoftTargetLowPriorityIcons = 0}},
		{id = "none", text = L["None"], cvars = {SoftTargetIconInteract = 0, SoftTargetIconGameObject = 0, SoftTargetLowPriorityIcons = 0}},
	},
}

local wanted = {} -- by kind the last choice, which may still wait for the end of a fight

local function Read(name) return tonumber(_G.C_CVar.GetCVar(name)) end

--- Whether the client has all the settings of a kind.
---@param kind "glow"|"icon"
function Extras:HasMarks(kind)
	if not _G.C_CVar then return false end
	for _, choice in ipairs(KINDS[kind]) do
		for name in pairs(choice.cvars) do
			if not Read(name) then return false end
		end
	end
	return true
end

local function IsSet(choice)
	for name, value in pairs(choice.cvars) do
		local now = Read(name)
		if not now or choice.least and now < choice.least or not choice.least and now ~= value then return false end
	end
	return true
end

--- What the game is set to now. "other" is something that LUIm does not offer.
---@param kind "glow"|"icon"
---@return string id
function Extras:GetMark(kind)
	for _, choice in ipairs(KINDS[kind]) do
		if IsSet(choice) then return choice.id end
	end
	return "other"
end

--- For a dropdown.
function Extras:GetMarkItems(kind)
	local items = {}
	for i, choice in ipairs(KINDS[kind]) do items[i] = {value = choice.id, text = choice.text} end
	if self:GetMark(kind) == "other" then items[#items + 1] = {value = "other", text = L["Set in the game"]} end
	return items
end

-- Everything here runs after a click of the player, but maybe only at the end of a fight.
local function Change(func, ...)
	if InCombatLockdown() then LUIm:Print(L["The settings of the game change after the fight."]) end
	LUIm:RunOutOfCombat(func, ...)
end

local function Write(name, value)
	if Read(name) ~= tonumber(value) then LUIm.Call(_G.C_CVar.SetCVar, name, tostring(value)) end
end

-- What is again as it was does not have to be brought back.
local function ForgetSame()
	local saved = Extras.db.global.marks
	for name, value in pairs(saved) do
		local now = Read(name)
		if not now or now == tonumber(value) then saved[name] = nil end
	end
end

-- What another choice of this kind has changed goes back, so that nothing of it stays unseen.
local function UndoOthers(kind, choice)
	local saved = Extras.db.global.marks
	for _, other in ipairs(KINDS[kind]) do
		for name in pairs(other.cvars) do
			if saved[name] and not choice.cvars[name] then Write(name, saved[name]) end
		end
	end
end

local function SetMark(kind, id)
	if wanted[kind] ~= id then return end -- something else was chosen since
	wanted[kind] = nil
	if id == Extras:GetMark(kind) or not Extras:HasMarks(kind) then return end
	local saved = Extras.db.global.marks
	for _, choice in ipairs(KINDS[kind]) do
		if choice.id == id then
			for name, value in pairs(choice.cvars) do
				local old = _G.C_CVar.GetCVar(name)
				Write(name, value)
				if Read(name) ~= tonumber(old) then saved[name] = saved[name] or old end
			end
			UndoOthers(kind, choice)
			if not IsSet(choice) then LUIm:Print(L["The game did not take over the setting."]) end
		end
	end
	ForgetSame()
	LUIm.callbacks:Fire("OptionsChanged")
end

--- Change how things to use are marked. Only for a click of the player.
---@param kind "glow"|"icon"
---@param id string
function Extras:SetMark(kind, id)
	if id == self:GetMark(kind) and not InCombatLockdown() then return end
	wanted[kind] = id
	Change(SetMark, kind, id)
end

--- Whether there is something to bring back.
function Extras:HasOldMarks() return next(self.db.global.marks) ~= nil end

local function Restore()
	for name, value in pairs(Extras.db.global.marks) do
		if Read(name) then Write(name, value) end
	end
	ForgetSame()
	if Extras:HasOldMarks() then LUIm:Print(L["The game did not take over the setting."]) end
	LUIm.callbacks:Fire("OptionsChanged")
end

--- Bring back what the game had before LUIm first changed it. Only for a click of the player.
function Extras:RestoreMarks()
	wanted = {}
	Change(Restore)
end
