--- The time below the player's buffs and debuffs, in a font that goes with the icons of LUIm (core/masque.lua). A skin of Masque cannot do this: it has a
--- place for such a text, but no font, and the addon that hands the buffs to Masque leaves the text out.
---
--- The game gives these texts a font when it makes them, for all its buttons at the login, and never again, so one call for each is enough. Only in
--- Taiwan it chooses between two fonts all the time, and LUIm leaves them alone. The color says how much time is left and the place depends on the
--- Edit Mode; the game sets both again and again, so they stay as they are.
---
--- The private auras of a boss are drawn by the client itself. The place of the buffs belongs to the Edit Mode, see gameframes.lua.

---@class LUIm
local LUIm = select(2, ...)
local GameFrames = LUIm:GetModule("GameFrames") ---@type LUImGameFrames

local Media = LibStub("LibSharedMedia-3.0")

local ipairs, type = ipairs, type

-- The font of the game for them, from AuraButtonArtTemplate.
local FONT = "GameFontNormalSmall"

local changed = false

--- Whether the game has such texts and leaves their font alone.
---@return boolean
function GameFrames.HasBuffTimes()
	local frame = _G.BuffFrame
	return _G.SMALLER_AURA_DURATION_FONT_MIN_THRESHOLD == nil and type(frame) == "table" and type(frame.auraFrames) == "table"
end

local function EachTime(func, ...)
	local together = _G.BuffFrame.ConsolidatedBuffs -- what the game can put into one icon is in its tooltip
	local tooltip = together and together.Tooltip
	for _, frame in ipairs({_G.BuffFrame, _G.DebuffFrame or false, tooltip and tooltip.Auras or false}) do
		for _, button in ipairs(frame and frame.auraFrames or {}) do
			local text = not button.isAuraAnchor and button.Duration
			if text and text.SetFont then func(text, ...) end
		end
	end
end

-- The font of another addon may come after LUIm.
function GameFrames:OnMediaRegistered(_, kind, name)
	if kind == "font" and name == self.db.profile.buffFont then self:Update() end
end

GameFrames:AddPart(function(self)
	local settings = self.db.profile
	if not self.HasBuffTimes() then return end
	if self.enabled and settings.buffTimes then
		changed = true
		Media.RegisterCallback(self, "LibSharedMedia_Registered", "OnMediaRegistered")
		EachTime(LUIm.SetFont, settings.buffFontSize, settings.buffOutline, settings.buffFont)
	elseif changed then
		changed = false
		Media.UnregisterCallback(self, "LibSharedMedia_Registered")
		EachTime(function(text) text:SetFontObject(FONT) end)
	end
end)
