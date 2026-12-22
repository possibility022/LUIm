--- Short animations of one number, driven by a single OnUpdate that only runs while something moves.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI

---@class UITween
local Tween = {}
UI.Tween = Tween

local next, pairs, pcall = next, pairs, pcall

local EASE = {
	linear = function(t) return t end,
	outCubic = function(t) local left = 1 - t return 1 - left * left * left end,
	inOutQuad = function(t)
		if t < 0.5 then return 2 * t * t end
		local left = 1 - t
		return 1 - 2 * left * left
	end,
}

local playing = {} -- owner -> state
local driver = CreateFrame("Frame")
driver:Hide()

-- ####################################################################################################################
-- ##### Playback #####################################################################################################
-- ####################################################################################################################

local function Finish(owner, state)
	playing[owner] = nil
	state.onUpdate(state.to)
	if state.onDone then state.onDone() end
end

local function Advance(owner, state, elapsed)
	state.time = state.time + elapsed
	local region = state.region
	-- Nobody sees a hidden owner move: go straight to the end.
	if state.time >= state.duration or (region and not region:IsVisible()) then
		return Finish(owner, state)
	end
	state.onUpdate(state.from + (state.to - state.from) * state.ease(state.time / state.duration))
end

driver:SetScript("OnUpdate", function(self, elapsed)
	-- Callbacks may start or stop animations, so walk over a copy.
	local list = {}
	for owner, state in pairs(playing) do list[owner] = state end
	for owner, state in pairs(list) do
		if playing[owner] == state then
			local ok, err = pcall(Advance, owner, state, elapsed)
			if not ok then
				if playing[owner] == state then playing[owner] = nil end
				geterrorhandler()(err)
			end
		end
	end
	if not next(playing) then self:Hide() end
end)

--- Move a number from `from` to `to`. An owner has one animation at a time: a new one replaces the old one, whose onDone is
--- not called. The last update is always exactly `to`.
---@param owner table
---@param options table @ {from, to, duration, ease?, onUpdate, onDone?, region?}; region defaults to owner.frame
function Tween:Play(owner, options)
	local state = {
		from = options.from, to = options.to, duration = options.duration or 0, time = 0,
		ease = EASE[options.ease or "outCubic"], onUpdate = options.onUpdate, onDone = options.onDone,
		region = options.region or owner.frame,
	}
	playing[owner] = state
	if state.duration <= 0 or state.from == state.to then
		return Finish(owner, state)
	end
	driver:Show()
end

--- Stop where it is, without onDone.
function Tween:Stop(owner)
	playing[owner] = nil
end

---@return boolean
function Tween:IsPlaying(owner)
	return playing[owner] ~= nil
end
