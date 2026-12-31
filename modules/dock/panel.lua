--- Panels that open from an entry of the dock or of another bar: the lists of friends and of the guild in people.lua, and the buttons of addons in
--- buttons.lua. Here is what they have in common: the look of the tooltip, the place beside the bar, and when they open and close. What is in one
--- is drawn by its entry. Only one is open at a time. Nothing here is protected, so it works in a fight too.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Dock = LUIm:GetModule("Dock") ---@type LUImDock
local UI, Pixel, KeepOnScreen = LUIm.UI, LUIm.UI.Pixel, LUIm.KeepOnScreen

local CreateFrame, C_Timer, max, min, pairs = CreateFrame, C_Timer, math.max, math.min, pairs

local GAP = 4 -- between the bar and the panel
local MARGIN = 8 -- to the end of the screen
local DELAY = 0.3 -- seconds until it closes, so that the mouse can cross the gap
local EDGE = {Color = {0, 0, 0}, Size = 1}

-- The one that is open.
local current

-- ####################################################################################################################
-- ##### Panel ########################################################################################################
-- ####################################################################################################################

---@class LUImDockPanel : Frame
---@field cell Button? @ the one it belongs to while it is open; `cell.info` is the entry
local Panel = {}

local function GetScreenScale(frame) return frame:GetEffectiveScale() / UIParent:GetEffectiveScale() end

-- The side of the bar the panel is on, and the end of it that is nearer to the bar, in units of the screen; the room there is.
local function GetSide(bar)
	local anchor, scale, height = Dock.GetTooltipAnchor(bar), GetScreenScale(bar), UIParent:GetHeight()
	if anchor == "ANCHOR_BOTTOM" then
		local top = bar:GetBottom() * scale - GAP
		return anchor, top, top - MARGIN
	elseif anchor == "ANCHOR_TOP" then
		local bottom = bar:GetTop() * scale + GAP
		return anchor, bottom, height - bottom - MARGIN
	end
	return anchor, (anchor == "ANCHOR_LEFT" and bar:GetLeft() or bar:GetRight()) * scale, height - 2 * MARGIN
end

--- How high the panel can be where it opens, in its own units.
---@return number
function Panel:GetRoom()
	local _, _, room = GetSide(self.cell.bar)
	return max(0, room / self:GetScale())
end

local function Place(panel)
	local cell, scale = panel.cell, panel:GetScale()
	local width, height = panel:GetWidth() * scale, panel:GetHeight() * scale
	local side, near = GetSide(cell.bar)
	local cellScale = GetScreenScale(cell)
	local x, y = (cell:GetLeft() + cell:GetWidth() / 2) * cellScale - width / 2, cell:GetTop() * cellScale - height
	if side == "ANCHOR_BOTTOM" then
		y = near - height
	elseif side == "ANCHOR_TOP" then
		y = near
	elseif side == "ANCHOR_LEFT" then
		x = near - GAP - width
	else
		x = near + GAP
	end
	x, y = KeepOnScreen("BOTTOMLEFT", x, y, width, height)
	x, y = Pixel:Snap(UIParent, x), Pixel:Snap(UIParent, y)
	panel:ClearAllPoints()
	panel:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
end

-- The scale at which it fits beside the bar as it is drawn now, if the one it has is too large.
local function GetFittingScale(panel)
	local _, _, room = GetSide(panel.cell.bar)
	return min(panel:GetScale(), (UIParent:GetWidth() - 2 * MARGIN) / max(1, panel:GetWidth()), max(1, room) / max(1, panel:GetHeight()))
end

--- Draw what is in it again, for new data. `draw` of the entry also gives the panel its size.
function Panel:Redraw()
	local cell = self.cell
	if not cell then return end
	local scale = cell.bar:GetScale()
	self:SetScale(scale)
	LUIm.Call(cell.info.draw, cell.info, self)
	local fitting = GetFittingScale(self)
	if fitting < scale then
		self:SetScale(fitting)
		LUIm.Call(cell.info.draw, cell.info, self) -- more may fit now
		self:SetScale(GetFittingScale(self))
	end
	UI:PaintEdge(self.edge, EDGE)
	Place(self)
end

--- Open it at a cell. If it is open there already, nothing happens.
---@param cell Button @ of an entry, see Dock:AddPanelEntry
function Panel:Open(cell)
	if self.cell == cell then return end
	if current then current:Close() end
	current, self.cell = self, cell
	self.neon:SetColor(LUIm:GetAccent())
	self:Show()
	self:Redraw()
	Dock.UpdateConcealed(cell.bar)
	if cell.info.opened then LUIm.Call(cell.info.opened, cell.info) end
end

function Panel:Close()
	if self.timer then self.timer:Cancel() end
	local cell = self.cell
	self.timer, self.cell = nil, nil
	if current == self then current = nil end
	self:Hide()
	if cell then Dock.UpdateConcealed(cell.bar) end
end

--- Whether a panel is open at an entry of a bar.
---@param bar Frame
---@return boolean
function Dock.HasOpenPanel(bar) return current ~= nil and current.cell.bar == bar end

--- Close it in a moment, unless the mouse is on it or on its cell by then. Everything in it that notices the mouse calls this when the
--- mouse leaves.
function Panel:CloseSoon()
	if not self.cell then return end
	if self.timer then self.timer:Cancel() end
	self.timer = C_Timer.NewTimer(DELAY, self.closeUnlessUsed)
end

-- The menus of the game close as soon as what they belong to is hidden, so a panel has to wait for one that was opened in it.
local function IsMenuOpen()
	local menu = _G.Menu
	local manager = menu and menu.GetManager and menu.GetManager()
	return manager ~= nil and manager:IsAnyMenuOpen()
end

--- A panel in the look of the tooltip, still empty and closed.
---@param name string @ of the frame
---@return LUImDockPanel
function Dock.CreatePanel(name)
	local panel = CreateFrame("Frame", name, UIParent)
	for key, method in pairs(Panel) do panel[key] = method end
	panel:Hide()
	panel:SetFrameStrata("HIGH") -- above the bars
	panel:EnableMouse(true)
	panel.fill = panel:CreateTexture(nil, "BACKGROUND")
	panel.fill:SetAllPoints(panel)
	panel.fill:SetColorTexture(0, 0, 0, 0.8)
	panel.edge = UI:CreateEdge(panel)
	panel.neon = LUIm:CreateNeonLine(panel)
	panel.neon:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
	panel.neon:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, 0)
	panel.closeUnlessUsed = function()
		panel.timer = nil
		if not panel.cell or panel.cell:IsMouseOver() or panel:IsMouseOver() then return end
		if IsMenuOpen() then panel:CloseSoon() else panel:Close() end
	end
	panel:SetScript("OnLeave", panel.CloseSoon)
	return panel
end

-- ####################################################################################################################
-- ##### Entries ######################################################################################################
-- ####################################################################################################################

---@class LUImDockPanelEntry : LUImDockEntry
---@field getPanel function @ () the panel, made with Dock.CreatePanel when it is first asked for
---@field draw function @ (self, panel) fills the panel and gives it its size; panel:GetRoom() is how high it can be
---@field opened function? @ (self) it was opened, for a question to the server
---@field byClick function @ () whether it opens by a click and not under the mouse

local function Enter(entry, cell)
	local panel = entry.getPanel()
	if not entry.byClick() then return panel:Open(cell) end
	if panel.cell == cell then return end
	GameTooltip:SetOwner(cell, Dock.GetTooltipAnchor(cell.bar))
	GameTooltip:SetText(entry.title, 1, 1, 1)
	GameTooltip:AddLine(Dock:IsClickable(entry) and L["Left-click for the list, right-click for the window of the game."] or L["Click to open."], nil, nil, nil, true)
	GameTooltip:Show()
end

local function Leave(entry) entry.getPanel():CloseSoon() end

local function Click(entry, cell)
	if not entry.byClick() then return end
	local panel = entry.getPanel()
	if panel.cell == cell then return panel:Close() end
	GameTooltip:Hide()
	panel:Open(cell)
end

-- The entry is gone, or the module is off.
local function Stop(entry)
	if current and current.cell.info == entry then current:Close() end
end

-- The window of the game is open now, and nothing should lie over it.
local function Used(entry)
	GameTooltip:Hide()
	Stop(entry)
end

--- Give an entry that opens a panel, under the mouse or by a click, its `enter`, `leave`, `click` and `stop`.
---@param entry LUImDockPanelEntry
function Dock.SetUpPanelEntry(entry)
	entry.enter, entry.leave, entry.click, entry.stop = Enter, Leave, Click, Stop
	entry.split, entry.used = entry.byClick, Used
end

--- A button that is no entry of a bar, such as one of the menu, opens the panel of an entry. Its scripts for the mouse call `enter` and `leave`.
---@param cell Button
---@param entry LUImDockPanelEntry
---@param bar Frame @ it is on
function Dock.SetUpPanelCell(cell, entry, bar)
	cell.info, cell.bar = entry, bar
	cell:RegisterForClicks("AnyUp")
	cell:SetScript("OnClick", function() entry:click(cell) end)
end

--- Add an entry of a bar that opens a panel. With `native` a click goes to that button of the game; when the panel opens by a click, only the right
--- one does.
---@param entry LUImDockPanelEntry
function Dock:AddPanelEntry(entry)
	Dock.SetUpPanelEntry(entry)
	self:AddEntry(entry)
end

--- Draw the panel of an entry again if it is open.
---@param entry LUImDockPanelEntry
function Dock:RedrawPanel(entry)
	if current and current.cell.info == entry then current:Redraw() end
end
