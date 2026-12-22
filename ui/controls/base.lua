--- What all controls share: mouse states, Escape handling and tooltips.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI

local remove = table.remove

-- ####################################################################################################################
-- ##### Mouse States #################################################################################################
-- ####################################################################################################################

--- Give a control made of a Button its mouse states. It gets `hovered` and `pressed`, is drawn with :Paint() on every
--- change, shows its `tooltip`, and `onClick(control)` is called for clicks.
---@param control table @ {frame = Button, tooltip?, onClick?}
function UI:AttachStates(control)
	local frame = control.frame
	frame:RegisterForClicks("LeftButtonUp")
	-- A disabled button still shows its tooltip.
	frame:SetMotionScriptsWhileDisabled(true)
	frame:SetScript("OnEnter", function()
		control.hovered = true
		control:Paint()
		if control.tooltip then UI:ShowTooltip(frame, nil, control.tooltip) end
	end)
	frame:SetScript("OnLeave", function()
		control.hovered = false
		control:Paint()
		UI:HideTooltip(frame)
	end)
	frame:SetScript("OnMouseDown", function(_, button)
		if button ~= "LeftButton" or not frame:IsEnabled() then return end
		control.pressed = true
		control:Paint()
	end)
	frame:SetScript("OnMouseUp", function()
		control.pressed = false
		control:Paint()
	end)
	-- A button hidden under the pointer gets no OnLeave or OnMouseUp.
	frame:SetScript("OnHide", function()
		control.hovered, control.pressed = false, false
		control:Paint()
		UI:HideTooltip(frame)
	end)
	frame:SetScript("OnClick", function()
		if control.onClick then control.onClick(control) end
	end)
end

--- The SetEnabled method of controls made of a Button.
function UI.SetControlEnabled(control, enabled)
	control.frame:SetEnabled(enabled and true or false)
	if not enabled then control.pressed = false end
	control:Paint()
end

-- ####################################################################################################################
-- ##### Escape #######################################################################################################
-- ####################################################################################################################
-- Escape closes the innermost open thing: a menu, then a dialog, then the window. The client hides every shown frame named in
-- UISpecialFrames, so the toolkit lists one invisible frame there and never touches the list again. When the client hides
-- it, the top of our own stack is closed and the frame is shown again for the next one.

local stack = {} -- {key, close}, innermost last
local sentinelName = UI.addonName .. "UIEscape"
-- No parent: hiding the whole UI (Alt-Z) must not count as Escape.
local sentinel = CreateFrame("Frame", sentinelName)
sentinel:Hide()
table.insert(UISpecialFrames, sentinelName)

local releasing = false

local function Rearm()
	if #stack > 0 then sentinel:Show() end
end

sentinel:SetScript("OnHide", function()
	if releasing then return end
	local top = remove(stack)
	-- Not before the next frame: the client may still be walking through its list.
	C_Timer.After(0, Rearm)
	if top then top.close() end
end)

--- Make `key` the first thing Escape closes. `close` runs once, after `key` has left the stack.
---@param key any
---@param close function
function UI:PushEscape(key, close)
	self:ReleaseEscape(key)
	stack[#stack + 1] = {key = key, close = close}
	sentinel:Show()
end

---@param key any
---@return boolean
function UI:HasEscape(key)
	for i = 1, #stack do
		if stack[i].key == key then return true end
	end
	return false
end

--- Call when `key` was closed some other way. Does nothing when it is not in the stack.
function UI:ReleaseEscape(key)
	for i = #stack, 1, -1 do
		if stack[i].key == key then remove(stack, i) end
	end
	if #stack == 0 and sentinel:IsShown() then
		releasing = true
		sentinel:Hide()
		releasing = false
	end
end

-- ####################################################################################################################
-- ##### Keyboard #####################################################################################################
-- ####################################################################################################################
-- The client leaves the keyboard with a field until something takes it away. Here a field gives it back, and with that keeps
-- what was typed, as soon as the player presses a mouse button anywhere else. That is before the click arrives, so a button
-- finds the new value.

-- The control whose box has the keyboard: {frame, box, focusArea? = more than its frame, selfFocused? = nobody clicked it}
local holder
local listener = CreateFrame("Frame")

listener:SetScript("OnEvent", function(_, event)
	if not holder then return end
	if event == "GLOBAL_MOUSE_DOWN" then
		if not (holder.focusArea or holder.frame):IsMouseOver() then holder.box:ClearFocus() end
	elseif holder.selfFocused then
		-- A fight begins: the player did not ask for this field and needs the keys.
		holder.box:ClearFocus()
	end
end)

--- Fields call these two when their box gets and loses the keyboard.
function UI:FocusGained(control)
	holder = control
	listener:RegisterEvent("GLOBAL_MOUSE_DOWN")
	listener:RegisterEvent("PLAYER_REGEN_DISABLED")
end

function UI:FocusLost(control)
	if holder ~= control then return end
	holder = nil
	listener:UnregisterEvent("GLOBAL_MOUSE_DOWN")
	listener:UnregisterEvent("PLAYER_REGEN_DISABLED")
end

--- Whether one of the toolkit's fields has the keyboard.
---@param within Frame? @ only when the field is inside this frame
---@return boolean
function UI:HasFocus(within)
	if not holder then return false end
	local frame = holder.frame
	while within and frame and frame ~= within do frame = frame:GetParent() end
	return frame ~= nil
end

--- Take the keyboard from the toolkit's field that has it, which keeps what was typed there.
---@param within Frame? @ only when the field is inside this frame
function UI:ClearFocus(within)
	if self:HasFocus(within) then holder.box:ClearFocus() end
end

-- ####################################################################################################################
-- ##### Tooltips #####################################################################################################
-- ####################################################################################################################

---@param owner Frame
---@param title string?
---@param text string?
function UI:ShowTooltip(owner, title, text)
	if type(text) == "function" then text = text() end
	if (not title or title == "") and (not text or text == "") then return end
	GameTooltip:SetOwner(owner, "ANCHOR_TOP")
	if title and title ~= "" then
		GameTooltip:SetText(title, 1, 1, 1, 1, true)
		if text and text ~= "" then GameTooltip:AddLine(text, nil, nil, nil, true) end
	else
		GameTooltip:SetText(text, nil, nil, nil, 1, true)
	end
	GameTooltip:Show()
end

---@param owner Frame
function UI:HideTooltip(owner)
	if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end
