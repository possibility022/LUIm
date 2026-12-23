--- Arranging the entries and their bars with the mouse. While it is on, everything that can be moved is lit up and nothing else reacts. An
--- entry goes to another place on its bar, to another bar, or to a free place where it becomes a new one; a bar is dragged by its handle.
--- It is never saved that this is on, and a fight ends it.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UI = LUIm.UI
local Dock = LUIm:GetModule("Dock") ---@type LUImDock

local CreateFrame, InCombatLockdown, ipairs, max, min, pairs = CreateFrame, InCombatLockdown, ipairs, math.max, math.min, pairs

local HANDLE = 16 -- how wide the handle of a bar is
local MARGIN = 4 -- how far beside a bar an entry still falls on it
local MARKER = 3 -- the line where an entry would go
local EPSILON = 0.01
local ABOVE = 10 -- frame levels of what can be used above of what is only covered

-- ####################################################################################################################
-- ##### Dragging an Entry ############################################################################################
-- ####################################################################################################################

local dragged -- the cell
local target, before -- the bar it is over, and the entry it would be put in front of
local ghost, marker

local function GetRect(region)
	local scale = region:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return region:GetLeft() * scale, region:GetBottom() * scale, region:GetWidth() * scale, region:GetHeight() * scale
end

local function GetMiddle(region)
	local left, bottom, width, height = GetRect(region)
	return left + width / 2, bottom + height / 2
end

local function ShowMarker(region, point, column)
	marker:ClearAllPoints()
	marker:SetPoint("CENTER", region, point, 0, 0)
	local _, _, width, height = GetRect(region)
	marker:SetSize(column and width or MARKER, column and MARKER or height)
	marker:Show()
end

-- Find the bar under the mouse and the place on it. The dock comes first.
local function FindTarget(x, y)
	target, before = nil, nil
	marker:Hide()
	for i, frame in ipairs(Dock.bars) do
		local left, bottom, width, height = 0, 0, 0, 0
		if frame:IsShown() then left, bottom, width, height = GetRect(frame) end
		if width > 0 and x >= left - MARGIN and x <= left + width + MARGIN and y >= bottom - MARGIN and y <= bottom + height + MARGIN then
			target = i
			y = max(bottom, min(bottom + height, y)) -- a little beside the bar it is still in its first or last row
			local last
			for _, cell in ipairs(frame.cells) do
				if cell ~= dragged then
					local middleX, middleY = GetMiddle(cell)
					local _, cellBottom, _, cellHeight = GetRect(cell)
					local inRow = y >= cellBottom - EPSILON and x < middleX or y > cellBottom + cellHeight + EPSILON
					if frame.column and y > middleY or not frame.column and inRow then
						before = cell.info.id
						return ShowMarker(cell, frame.column and "TOP" or "LEFT", frame.column)
					end
					last = cell
				end
			end
			if last then
				ShowMarker(last, frame.column and "BOTTOM" or "RIGHT", frame.column)
			elseif i == 1 then
				ShowMarker(frame, "RIGHT")
			end
			return
		end
	end
end

local function EndDrag()
	dragged = nil
	if ghost then
		ghost:SetScript("OnUpdate", nil)
		ghost:Hide()
		marker:Hide()
	end
end

local function FollowMouse()
	if InCombatLockdown() then return EndDrag() end
	local x, y = LUIm.GetCursor()
	local scale = ghost:GetScale()
	ghost:ClearAllPoints()
	ghost:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
	FindTarget(x, y)
end

local function CreateGhost()
	ghost = CreateFrame("Frame", "LUImDockGhost", UIParent)
	ghost:SetFrameStrata("TOOLTIP")
	Dock.CreateSurface(ghost)
	ghost.icon = Dock.CreateIcon(ghost, "menu", 13)
	ghost.label = Dock.CreateText(ghost)
	LUIm.SetFont(ghost.label, 11)
	marker = CreateFrame("Frame", nil, UIParent)
	marker:SetFrameStrata("TOOLTIP")
	marker.fill = marker:CreateTexture(nil, "OVERLAY")
	marker.fill:SetAllPoints(marker)
	marker.fill:SetColorTexture(1, 1, 1, 1) -- the edges around it have the accent
end

-- A copy of the entry goes with the mouse, and the entry itself stays until it is dropped.
local function StartDrag(cover)
	if InCombatLockdown() or not Dock.arranging then return end
	if not ghost then CreateGhost() end
	dragged = cover.cell
	ghost:SetScale(dragged.bar:GetScale())
	ghost:SetSize(dragged.need, dragged:GetHeight())
	Dock.ArrangeSurface(ghost)
	Dock.SetIcon(ghost.icon, dragged.info.icon)
	ghost.icon:ClearAllPoints()
	ghost.label:ClearAllPoints()
	ghost.label:SetShown(dragged.label ~= nil)
	if dragged.label then
		ghost.icon:SetPoint("LEFT", ghost, "LEFT", 8, 0)
		ghost.label:SetPoint("LEFT", ghost.icon, "RIGHT", 5, 0)
		ghost.label:SetText(dragged.value)
	else
		ghost.icon:SetPoint("CENTER", ghost, "CENTER", 0, 0)
	end
	ghost.label:SetTextColor(LUIm:GetAccent())
	marker:SetFrameLevel(ghost:GetFrameLevel() + ABOVE)
	FollowMouse()
	ghost:SetScript("OnUpdate", FollowMouse)
	ghost:Show()
end

local function Drop()
	if not dragged then return end
	local cell, x, y = dragged, LUIm.GetCursor()
	FindTarget(x, y)
	local index, neighbor = target, before
	EndDrag()
	local id = cell.info.id
	if index then return Dock:MoveEntry(id, index, neighbor) end
	-- Alone on its bar it takes the bar along, with its settings, unless that is locked.
	local place = Dock:FindEntry(id)
	local bar = Dock:GetArrangement().bars[place]
	if place == 1 or #bar.entries > 1 or bar.locked then
		Dock:MoveEntry(id, "new")
		place = Dock:FindEntry(id)
	end
	Dock:MoveBar(place, x, y)
	LUIm.callbacks:Fire("OptionsChanged")
end

-- ####################################################################################################################
-- ##### What Is Lit Up ###############################################################################################
-- ####################################################################################################################

local function CreateCover(cell)
	local cover = CreateFrame("Button", nil, cell)
	cover.cell = cell
	cover:SetAllPoints(cell)
	cover:SetFrameStrata("HIGH")
	cover.fill = cover:CreateTexture(nil, "BACKGROUND")
	cover.fill:SetAllPoints(cover)
	cover.edge = UI:CreateEdge(cover)
	cover:RegisterForDrag("LeftButton")
	cover:SetScript("OnDragStart", StartDrag)
	cover:SetScript("OnDragStop", Drop)
	cover:SetScript("OnHide", EndDrag)
	return cover
end

-- The middle of a bar. Of a line along the screen it is the one of its entries.
local function GetBarMiddle(frame)
	local x, y = GetMiddle(frame)
	return frame.line and x + frame.middle or x, y
end

-- The handle is a mover of its own beside the bar, or behind it where there is no room before it.
local function CreateHandle(index)
	local frame = Dock.bars[index]
	local handle = CreateFrame("Frame", nil, frame)
	handle.mover = LUIm:CreateMover(handle, function() return GetBarMiddle(frame) end, function(x, y) Dock:MoveBar(index, x, y) end)
	handle.mover.text:SetText(index - 1) -- the number it has in the settings
	return handle
end

local function PlaceHandle(frame)
	local handle = frame.handle
	local left, bottom, _, height = GetRect(frame)
	local size = HANDLE * frame:GetScale()
	handle:ClearAllPoints()
	if frame.line then
		-- Before or behind its entries, which begin somewhere on it.
		local cells = frame.cells
		local ahead = cells[1].x >= HANDLE
		handle:SetPoint(ahead and "RIGHT" or "LEFT", cells[ahead and 1 or #cells], ahead and "LEFT" or "RIGHT", 0, 0)
		handle:SetSize(HANDLE, frame:GetHeight())
	elseif frame.column then
		local above = bottom + height + size <= UIParent:GetHeight()
		handle:SetPoint(above and "BOTTOM" or "TOP", frame, above and "TOP" or "BOTTOM", 0, 0)
		handle:SetSize(frame:GetWidth(), HANDLE)
	else
		local ahead = left >= size
		handle:SetPoint(ahead and "RIGHT" or "LEFT", frame, ahead and "LEFT" or "RIGHT", 0, 0)
		handle:SetSize(HANDLE, frame:GetHeight())
	end
end

-- Nothing on the dock reacts meanwhile. The clock has a button to end it.
local function CreateBlocker()
	local blocker = CreateFrame("Button", nil, Dock.frame)
	blocker:SetAllPoints(Dock.frame)
	blocker:SetFrameStrata("HIGH") -- above the protected buttons
	blocker.fill = blocker:CreateTexture(nil, "BACKGROUND")
	blocker.fill:SetAllPoints(blocker)
	blocker.fill:SetColorTexture(0, 0, 0, 0.45)
	local done = CreateFrame("Button", nil, blocker)
	done:SetAllPoints(Dock.clock)
	done:SetFrameLevel(blocker:GetFrameLevel() + ABOVE)
	done.fill = done:CreateTexture(nil, "BACKGROUND")
	done.fill:SetAllPoints(done)
	done.edge = UI:CreateEdge(done)
	done.text = Dock.CreateText(done)
	LUIm.SetFont(done.text, 12)
	done.text:SetPoint("CENTER", done, "CENTER", 0, 0)
	done.text:SetTextColor(1, 1, 1)
	done.text:SetText(L["Done"])
	done:SetScript("OnClick", function() Dock:SetArranging(false) end)
	blocker.done = done
	return blocker
end

--- The cover for dragging the dock itself lies over all of it; while the entries are arranged only over the menu.
function Dock:PlaceOverlay()
	local overlay = self.overlay
	if not overlay then return end
	if not self.arranging then return overlay:SetAllPoints(self.frame) end
	overlay:ClearAllPoints()
	overlay:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 0, 0)
	overlay:SetPoint("BOTTOMRIGHT", self.clock, "BOTTOMLEFT", 0, 0)
	overlay:SetFrameLevel(self.blocker:GetFrameLevel() + ABOVE)
end

--- Bring covers and handles in line with what is there.
function Dock:UpdateArranging()
	local on = self.arranging == true
	if not self.blocker then
		if not on then return end
		self.blocker = CreateBlocker()
	end
	local r, g, b = LUIm:GetAccent()
	self.blocker.done.fill:SetColorTexture(r * 0.55, g * 0.55, b * 0.55, 1)
	UI:PaintEdge(self.blocker.done.edge, {Color = {r, g, b}, Size = 1})
	self.blocker:SetShown(on)
	for _, cell in pairs(self.entryCells) do
		if on and not cell.cover then cell.cover = CreateCover(cell) end
		if cell.cover then
			cell.cover:SetFrameLevel(self.blocker:GetFrameLevel() + ABOVE)
			cell.cover.fill:SetColorTexture(r, g, b, 0.12)
			UI:PaintEdge(cell.cover.edge, {Color = {r, g, b}, Size = 1})
			cell.cover:SetShown(on)
		end
	end
	for i = 2, #self.bars do
		local frame = self.bars[i]
		local movable = on and frame:IsShown() and frame.settings ~= nil and not frame.settings.locked
		if movable and not frame.handle then frame.handle = CreateHandle(i) end
		if frame.handle then
			if movable then PlaceHandle(frame) end
			frame.handle.mover:Update(movable)
		end
	end
	self:PlaceOverlay()
end

--- Start or end arranging. It cannot start in a fight.
---@param on boolean
---@return boolean? refused @ false, as the settings window wants it
function Dock:SetArranging(on)
	if on and (not self.enabled or InCombatLockdown()) then return false end
	if on == (self.arranging == true) then return end
	EndDrag()
	self.arranging = on
	self:ArrangeBars() -- those that are only there under the mouse are all there now, or gone again
	LUIm.callbacks:Fire("OptionsChanged")
end
