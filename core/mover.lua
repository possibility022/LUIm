--- Moving a frame with the mouse: a colored cover with "Drag to move" that lies over it while its place is unlocked. And keeping it on
--- the screen.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local CreateFrame, GetCursorPosition, InCombatLockdown, max, min = CreateFrame, GetCursorPosition, InCombatLockdown, math.max, math.min

-- How far something may be moved along one side of the screen, when it is tied to its start, its end or its middle.
local function GetRange(room, atStart, atEnd)
	room = max(0, room)
	if atStart then return 0, room end
	if atEnd then return -room, 0 end
	return -room / 2, room / 2
end

--- The place next to x and y where a frame is completely on the screen. It is tied to the same point of the screen.
---@param point string
---@param x number
---@param y number
---@param width number @ of the frame, in units of UIParent as all the others
---@param height number
---@return number x, number y
function LUIm.KeepOnScreen(point, x, y, width, height)
	local left, right = GetRange(UIParent:GetWidth() - width, point:find("LEFT"), point:find("RIGHT"))
	local bottom, top = GetRange(UIParent:GetHeight() - height, point:find("BOTTOM"), point:find("TOP"))
	return max(left, min(right, x)), max(bottom, min(top, y))
end

--- Where a corner, a side or the middle is in a rectangle: 0 to 1 from the left and from the bottom.
---@param point string
---@return number x, number y
function LUIm.GetFractions(point)
	return point:find("LEFT") and 0 or point:find("RIGHT") and 1 or 0.5, point:find("BOTTOM") and 0 or point:find("TOP") and 1 or 0.5
end

--- Where a frame is, in units of UIParent from the bottom left. Nothing while it has no place, or when that is secret.
---@param frame Region
---@return number? left, number? bottom, number? right, number? top
function LUIm.GetArea(frame)
	local left, bottom, width, height = frame:GetLeft(), frame:GetBottom(), frame:GetWidth(), frame:GetHeight()
	if issecretvalue(left) or issecretvalue(width) or issecretvalue(height) or not left or not bottom then return end
	local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return left * scale, bottom * scale, (left + width) * scale, (bottom + height) * scale
end

--- Where the mouse is, in units of UIParent from the bottom left.
---@return number x, number y
function LUIm.GetCursor()
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	return x / scale, y / scale
end
local GetCursor = LUIm.GetCursor

local function OnDragStop(handle)
	if not handle:GetScript("OnUpdate") then return end
	handle:SetScript("OnUpdate", nil)
	LUIm.callbacks:Fire("OptionsChanged")
end

local function OnUpdate(handle)
	if InCombatLockdown() then return OnDragStop(handle) end
	local x, y = GetCursor()
	handle.move(handle.startX + x - handle.cursorX, handle.startY + y - handle.cursorY)
end

local function OnDragStart(handle)
	if InCombatLockdown() then return end
	handle.startX, handle.startY = handle.get()
	if not handle.startX then return end
	handle.cursorX, handle.cursorY = GetCursor()
	handle:SetScript("OnUpdate", OnUpdate)
end

--- Let something be dragged by a part of it, or by its whole background, outside of combat. What lies on the handle and takes the mouse for itself, such as a
--- button, is not dragged.
---@param handle Frame
---@param get function @ () returns x and y, in units of UIParent, or nothing while it may not be moved
---@param move function @ (x, y) keeps the place on the screen, saves it and puts the frame there; only called outside of combat
function LUIm.MakeDraggable(handle, get, move)
	handle.get, handle.move = get, move
	handle:EnableMouse(true)
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", OnDragStart)
	handle:SetScript("OnDragStop", OnDragStop)
	handle:HookScript("OnHide", OnDragStop) -- a scrolling area has something to do there too
end

---@class LUImMover : Button
local Mover = {}

--- Show the mover while it is wanted, but not in combat. Call it for a change of the setting and of the colors, and with their name for
--- PLAYER_REGEN_DISABLED and PLAYER_REGEN_ENABLED.
---@param unlocked boolean
---@param event string?
function Mover:Update(unlocked, event)
	-- The event comes shortly before the lockdown.
	local fighting = event == "PLAYER_REGEN_DISABLED" or InCombatLockdown()
	if unlocked and not fighting then
		local r, g, b = LUIm:GetAccent()
		self.fill:SetColorTexture(r * 0.55, g * 0.55, b * 0.55, 1) -- dark enough for white letters
	end
	self:SetShown(unlocked and not fighting)
end

--- It covers the whole frame, so that nothing on it can be clicked by accident while it is dragged. Make it when it is first needed.
---@param owner Frame
---@param get function @ see LUIm.MakeDraggable
---@param move function
---@return LUImMover
function LUIm:CreateMover(owner, get, move)
	local mover = CreateFrame("Button", nil, owner)
	mover.Update = Mover.Update
	mover:SetAllPoints(owner)
	mover:SetFrameStrata("HIGH") -- buttons may lie above the frame without belonging to it
	mover.fill = mover:CreateTexture(nil, "BACKGROUND")
	mover.fill:SetAllPoints(mover)
	mover.text = mover:CreateFontString(nil, "OVERLAY")
	mover.text:SetPoint("CENTER", mover, "CENTER", 0, 0)
	mover.text:SetWordWrap(false)
	mover.text:SetTextColor(1, 1, 1)
	LUIm.SetFont(mover.text, 12)
	mover.text:SetText(L["Drag to move"])
	LUIm.MakeDraggable(mover, get, move)
	mover:Hide()
	return mover
end
