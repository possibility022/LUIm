--- A switch: a track with a knob that slides to the side it is on.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Pixel, Tween = UI.Pixel, UI.Tween

---@class UIToggle
---@field frame Button
local Toggle = {}
Toggle.__index = Toggle

-- ####################################################################################################################
-- ##### Creation #####################################################################################################
-- ####################################################################################################################

---@param parent Frame
---@param options table @ {value?, onChange = function(checked), tooltip?}
---@return UIToggle
function UI:CreateToggle(parent, options)
	local frame = CreateFrame("Button", nil, parent)
	local toggle = setmetatable({
		frame = frame, value = options.value == true, onChange = options.onChange, tooltip = options.tooltip,
	}, Toggle)
	-- How far it is switched on, from 0 to 1; between them only while the knob slides.
	toggle.amount = toggle.value and 1 or 0
	toggle.off = frame:CreateTexture(nil, "BACKGROUND", nil, 0)
	toggle.off:SetAllPoints(frame)
	toggle.on = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
	toggle.on:SetAllPoints(frame)
	toggle.shine = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
	toggle.shine:SetAllPoints(frame)
	toggle.edge = UI:CreateEdge(frame)
	toggle.knob = frame:CreateTexture(nil, "ARTWORK")
	UI:AttachStates(toggle)
	UI:Register(toggle)
	toggle:Style()
	return toggle
end

-- ####################################################################################################################
-- ##### Drawing ######################################################################################################
-- ####################################################################################################################

function Toggle:Style()
	local theme = UI:Token("Controls", "Toggle")
	Pixel:Size(self.frame, theme.Width, theme.Height)
	Pixel:Size(self.knob, theme.KnobSize)
	self:Paint()
	self:Move(self.amount)
end

function Toggle:Paint()
	local theme = UI:Token("Controls", "Toggle")
	local enabled = self.frame:IsEnabled()
	local hovered = self.hovered and enabled
	UI:Paint(self.off, theme.Off)
	UI:Paint(self.shine, hovered and theme.Hover or false)
	UI:PaintEdge(self.edge, hovered and theme.HoverEdge or theme.Edge)
	self.frame:SetAlpha(enabled and 1 or UI:Token("Controls", "DisabledAlpha"))
end

-- Place the knob and blend in the track's color.
function Toggle:Move(amount)
	local theme = UI:Token("Controls", "Toggle")
	local frame, knob = self.frame, self.knob
	self.amount = amount
	local inset = Pixel:Center(frame, frame:GetHeight(), knob:GetHeight())
	local travel = frame:GetWidth() - 2 * inset - knob:GetWidth()
	knob:ClearAllPoints()
	knob:SetPoint("TOPLEFT", frame, "TOPLEFT", inset + travel * amount, -inset)
	if theme.On and amount > 0 then
		local _, _, _, strength = UI:Color(theme.On)
		UI:Paint(self.on, theme.On, strength * amount)
	else
		self.on:Hide()
	end
	UI:Paint(knob, amount >= 0.5 and theme.KnobOn or theme.Knob)
end

-- ####################################################################################################################
-- ##### Value ########################################################################################################
-- ####################################################################################################################

---@return boolean
function Toggle:GetValue()
	return self.value
end

--- Show a value. Told the value it is already sliding to, the knob keeps sliding.
---@param value boolean
---@param animate boolean?
function Toggle:SetValue(value, animate)
	value = value and true or false
	if value == self.value and (Tween:IsPlaying(self) or self.amount == (value and 1 or 0)) then return end
	self.value = value
	local target = value and 1 or 0
	if not animate then
		Tween:Stop(self)
		return self:Move(target)
	end
	Tween:Play(self, {
		from = self.amount, to = target, duration = UI:Token("Time", "Toggle"),
		onUpdate = function(amount) self:Move(amount) end,
	})
end

-- Called by the button's OnClick.
function Toggle:onClick()
	self:SetValue(not self.value, true)
	if self.onChange then self.onChange(self.value) end
end

Toggle.SetEnabled = UI.SetControlEnabled
