--- The glow of a button whose spell the game lights up, a proc. The library of the buttons draws it only through another library, which LUIm does
--- not have, so LUIm asks the game itself and draws a pulsing edge. The game's own manager of these glows is left alone: calling it would taint it.

---@class LUIm
local LUIm = select(2, ...)
local Bars = LUIm:GetModule("ActionBars") ---@type LUImActionBars

local ipairs, issecretvalue, pairs = ipairs, issecretvalue, pairs

local TEXTURE = "Interface\\AddOns\\" .. LUIm.name .. "\\media\\borders\\iconedgeaction"
local REACH = 3

local function IsProc(button)
	local spell = button.GetSpellId and button:GetSpellId()
	if not spell or issecretvalue(spell) then return false end
	local api = _G.C_SpellActivationOverlay
	local ask = api and api.IsSpellOverlayed or _G.IsSpellOverlayed
	local on = ask and ask(spell)
	return not issecretvalue(on) and on == true
end

local function Pulse(button)
	if button.luimGlow:IsShown() and button:IsVisible() then button.luimPulse:Play() end
end

local function Create(button)
	local glow = button:CreateTexture(nil, "OVERLAY")
	glow:SetTexture(TEXTURE)
	glow:SetBlendMode("ADD")
	glow:SetPoint("TOPLEFT", button, "TOPLEFT", -REACH, REACH)
	glow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", REACH, -REACH)
	local group = glow:CreateAnimationGroup()
	group:SetLooping("BOUNCE")
	local fade = group:CreateAnimation("Alpha")
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0.3)
	fade:SetDuration(0.5)
	button.luimGlow, button.luimPulse = glow, group
	-- An animation does not start on a button nobody sees.
	button:HookScript("OnShow", Pulse)
end

--- Light up a button, or stop it.
function Bars.UpdateGlow(button)
	local on = IsProc(button)
	if on and not button.luimGlow then Create(button) end
	local glow = button.luimGlow
	if not glow then return end
	glow:SetShown(on)
	if on then
		glow:SetVertexColor(LUIm:GetColor("Warning"))
		if not button.luimPulse:IsPlaying() then Pulse(button) end
	else
		button.luimPulse:Stop()
	end
end

function Bars:UpdateGlows()
	for key, header in pairs(self.bars) do
		if key ~= "pet" and key ~= "stance" then
			for _, button in ipairs(header.buttons) do self.UpdateGlow(button) end
		end
	end
end
