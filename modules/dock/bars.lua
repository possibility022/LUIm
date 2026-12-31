--- The entries with information and the bars they are on. The first bar is the dock itself; the others are as large as their entries need, can be
--- a row or a column, and are gone while they have none. The bars are not protected. The dock waits for the end of a fight, because the buttons of
--- its menu have to stay above their icons.
---
--- An entry with `native` has such a protected button too, which clicks one of the game. On another bar the button is on a holder, a frame of its own
--- that is tied to the screen by the same numbers as the bar. In a fight it cannot follow, so that one bar keeps its place and its form until the end,
--- and stays there if the dock is turned off: there is never a button where nothing can be seen.
---
--- An entry can ask to be noticed: its icon and its value pulse then. That is an animation of the client, which runs only while it can be seen.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local Dock = LUIm:GetModule("Dock") ---@type LUImDock
local Pixel, SetFont, KeepOnScreen = LUIm.UI.Pixel, LUIm.SetFont, LUIm.KeepOnScreen

local CreateFrame, floor, ipairs, issecretvalue, max, min, pairs, select, tinsert, tremove, type =
	CreateFrame, math.floor, ipairs, issecretvalue, math.max, math.min, pairs, select, table.insert, table.remove, type
local InCombatLockdown = InCombatLockdown

local HEIGHT = 26
local ICON, FONT, SPACE = 13, 11, 5 -- as on the switches; between the icon and the value
local PADDING = 8 -- at both ends of a cell
local ICON_WIDTH = 28 -- of a cell without a value
local SEPARATOR = 14
local GAP = 6 -- between the dock or the map and the bars that follow it
local LINE = 16 -- height of a bar that is a line at the top of the screen
local SNAP = 12 -- this near to an edge of the screen a bar goes there
local ABOVE = 20 -- frame levels of a protected button above its bar, as in the menu
local UNKNOWN = "\226\128\147" -- a dash
local ICON_COLOR = {0.68, 0.725, 0.765}
local PULSES = {slow = 1.2, fast = 0.35} -- seconds from the full to the lowest alpha
local PULSE_ALPHA = 0.4

---@class LUImDockEntry
---@field id string @ saved in the settings, never changes
---@field title string
---@field desc string? @ for the settings
---@field icon string @ in media/icons
---@field place "dock"|"bar"|"off" @ where it is until the player changes it: on the dock, on the bar that follows the dock, or nowhere
---@field available function? @ () whether the client has it now
---@field value function? @ (self) returns the text and the key of its color, by default the accent; nothing if it is not known. Without this function there is only the icon.
---The third value asks to be noticed: "slow" or "fast". With "fast" a bar that is only there under the mouse shows itself
---@field sample string|function? @ the cell is at least as wide as this text needs; or () that returns it
---@field events string[]? @ the value is read again after these; they are only listened to while the entry is shown
---@field onEvent function? @ (self, event, ...) before that
---@field timer boolean? @ read the value every second while it can be seen; only for what has no events
---@field start function? @ (self) it is shown from now on
---@field stop function? @ (self) it is gone
---@field open function? @ (self) the mouse is there, before the tooltip is written
---@field tooltip function? @ (self) writes into the GameTooltip
---@field click function? @ (self, cell, button)
---@field native function? @ () returns a button of the game that every click on the entry goes to, for windows of the game; or nothing if there is none now. `click` is then only for a time without one. In the tooltip ask Dock:IsClickable
---@field split function? @ () whether the left mouse button is for `click` and only the others go to the button of the game
---@field used function? @ (self) the button of the game was clicked
---@field enter function? @ (self, cell) in place of the tooltip, for an entry that opens a panel
---@field leave function? @ (self, cell)

--- Add something that can be shown. Files that are loaded later come behind the others, at the right end of the dock.
---@param entry LUImDockEntry
function Dock:AddEntry(entry)
	self.entries[#self.entries + 1] = entry
	self.entriesById[entry.id] = entry
end

---@param entry LUImDockEntry?
function Dock:IsEntryAvailable(entry)
	local available = false
	if entry then LUIm.Call(function() available = not entry.available or entry.available() end) end
	return available
end

-- ####################################################################################################################
-- ##### Arrangement ##################################################################################################
-- ####################################################################################################################

-- What is saved: {bars = {bar, ...}, off = {[id] = true}}. The first bar is the dock and only has its entries. An id that is unknown here is kept.
-- An entry that is neither on a bar nor off is new, and goes to its default place. Until the player changes something `false` is saved.

---@class LUImDockBar
---@field entries string[]
---@field follow boolean @ it has its place from something else, see `to`; otherwise it is at point, x and y as for LUIm.KeepOnScreen
---@field to "dock"|"below"|"above"|"top"|"off" @ below the dock, or above it in the lower half of the screen; below or above the map; a line along the top of the screen; nowhere
---@field direction "auto"|"row"|"column" @ auto: a column at the left and right edge of the screen
---@field size number @ next to the scale of the dock
local NEW_BAR = {follow = true, to = "dock", direction = "auto", size = 1, space = 0, background = true, hover = false, locked = false}

local function CreateBar()
	local bar = LUIm.Copy(NEW_BAR)
	bar.entries = {}
	return bar
end

-- The bar for entries that are not on the dock by default. It is below the map. One that was saved before there was a choice stays at the dock.
local function GetFollower(arrangement)
	for i = 2, #arrangement.bars do
		if arrangement.bars[i].follow then return arrangement.bars[i] end
	end
	local bar = CreateBar()
	bar.to = "below"
	arrangement.bars[#arrangement.bars + 1] = bar
	return bar
end

-- Add what is missing, from an earlier version for example.
local function Complete(arrangement)
	arrangement.bars, arrangement.off = arrangement.bars or {}, arrangement.off or {}
	local bars, placed = arrangement.bars, {}
	bars[1] = bars[1] or {}
	for i, bar in ipairs(bars) do
		bar.entries = bar.entries or {}
		for _, id in ipairs(bar.entries) do placed[id] = true end
		if i > 1 then
			bar.follow = bar.follow or not bar.point
			for key, value in pairs(NEW_BAR) do
				if bar[key] == nil then bar[key] = value end
			end
		end
	end
	for _, entry in ipairs(Dock.entries) do
		if not placed[entry.id] and not arrangement.off[entry.id] and entry.place ~= "off" then
			local bar = entry.place == "dock" and bars[1] or GetFollower(arrangement)
			bar.entries[#bar.entries + 1] = entry.id
		end
	end
	return arrangement
end

-- What may be in the text of a profile, see core/sharing.lua. It has bars and entries of its own, so the defaults do not tell.
do
	local Sharing = LUIm.Sharing
	local MOST = 40 -- bars, and entries on one of them
	local RULES = {
		point = Sharing.Point, x = Sharing.Place, y = Sharing.Place, size = Sharing.Scale, space = Sharing.Range(0, 100), direction = Sharing.OneOf("auto", "row", "column"),
		to = Sharing.OneOf("dock", "below", "above", "top", "off"),
	}
	for key, value in pairs(NEW_BAR) do
		if type(value) == "boolean" then RULES[key] = function(saved) if type(saved) == "boolean" then return saved end end end
	end
	local function IsEntry(id) return type(id) == "string" and Dock.entriesById[id] and id or nil end
	local GetOff = Sharing.Map(IsEntry, Sharing.Yes)

	function Dock.info.sharing.arrangement(saved)
		if type(saved) ~= "table" or type(saved.bars) ~= "table" then return end
		local placed = {}
		local GetEntries = Sharing.List(function(id)
			if not IsEntry(id) or placed[id] then return end
			placed[id] = true
			return id
		end, MOST)
		local result = {bars = {}, off = GetOff(saved.off)}
		for i = 1, MOST do
			local bar = saved.bars[i]
			if type(bar) ~= "table" then break end
			local new = {entries = GetEntries(bar.entries) or {}}
			if i > 1 then
				for key, rule in pairs(RULES) do
					if bar[key] ~= nil then new[key] = rule(bar[key]) end
				end
				-- A place is needed as a whole.
				if not new.point or not new.x or not new.y then new.follow = true end
			end
			result.bars[i] = new
		end
		return result
	end
end

local default

--- The bars and their entries as they are now. Only to be read, see Dock:ChangeArrangement.
function Dock:GetArrangement()
	local saved = self.db.profile.arrangement
	if saved then return Complete(saved) end
	default = default or Complete({})
	return default
end

--- What a bar has while nothing was changed. No layout of the installer has an arrangement of its own. Only to be read.
---@param index number
function Dock:GetInstalledBar(index)
	default = default or Complete({})
	return default.bars[index] or NEW_BAR
end

-- The one in the settings, which may be changed.
local function GetSaved()
	local settings = Dock.db.profile
	settings.arrangement = settings.arrangement or LUIm.Copy(Dock:GetArrangement())
	return Complete(settings.arrangement)
end

--- Change the arrangement and show it. Bars that lost all their entries are removed.
---@param change function @ (arrangement)
function Dock:ChangeArrangement(change)
	local arrangement = GetSaved()
	change(arrangement)
	for i = #arrangement.bars, 2, -1 do
		if #arrangement.bars[i].entries == 0 then tremove(arrangement.bars, i) end
	end
	if self.enabled then self:Update() end
	LUIm.callbacks:Fire("OptionsChanged")
end

--- Change one setting of a bar.
---@param index number
function Dock:SetBar(index, key, value)
	local bar = GetSaved().bars[index]
	if not bar then return end
	bar[key] = value
	if self.enabled then self:Update() end
end

--- Give a bar one of the places that are ready made.
---@param index number
---@param to string @ see LUImDockBar
function Dock:SetBarTo(index, to)
	local bar = GetSaved().bars[index]
	if not bar or index < 2 then return end
	bar.follow, bar.to = true, to
	if self.enabled then self:Update() end
end

--- Where an entry is.
---@param id string
---@return number|"off" place @ index of the bar
---@return number? position
function Dock:FindEntry(id)
	for i, bar in ipairs(self:GetArrangement().bars) do
		for position, other in ipairs(bar.entries) do
			if other == id then return i, position end
		end
	end
	return "off"
end

--- Whether an entry is on no bar, or on one that is off.
---@param id string
---@return boolean
function Dock:IsEntryOff(id)
	local place = self:FindEntry(id)
	local bar = place ~= "off" and self:GetArrangement().bars[place]
	return not bar or place > 1 and bar.follow and bar.to == "off"
end

--- Put an entry somewhere else, or turn it off.
---@param id string
---@param place number|"new"|"off" @ index of a bar; "new" is one that follows the dock
---@param before string? @ the entry it is put in front of, otherwise it is the last one
function Dock:MoveEntry(id, place, before)
	local from, position = self:FindEntry(id)
	self:ChangeArrangement(function(arrangement)
		if position then tremove(arrangement.bars[from].entries, position) end
		arrangement.off[id] = place == "off" or nil
		if place == "off" then return end
		if place == "new" then
			place = #arrangement.bars + 1
			arrangement.bars[place] = CreateBar()
		end
		local entries = arrangement.bars[place].entries
		for i, other in ipairs(entries) do
			if other == before then return tinsert(entries, i, id) end
		end
		entries[#entries + 1] = id
	end)
end

--- Exchange an entry with its neighbor, leaving out those that cannot be seen.
---@param id string
---@param step number @ -1 or 1
function Dock:ShiftEntry(id, step)
	local place, position = self:FindEntry(id)
	if not position then return end
	local entries = self:GetArrangement().bars[place].entries
	local other = position + step
	while entries[other] and not self:IsEntryAvailable(self.entriesById[entries[other]]) do other = other + step end
	if not entries[other] then return end
	self:ChangeArrangement(function(arrangement)
		local list = arrangement.bars[place].entries
		list[position], list[other] = list[other], list[position]
	end)
end

--- Remove a bar. Its entries go back to the dock.
---@param index number
function Dock:RemoveBar(index)
	if index < 2 then return end
	self:ChangeArrangement(function(arrangement)
		local bar = tremove(arrangement.bars, index)
		for _, id in ipairs(bar and bar.entries or {}) do tinsert(arrangement.bars[1].entries, id) end
	end)
end

--- The arrangement of the layout that was installed, or else the default.
function Dock:ResetArrangement()
	self.db.profile.arrangement = LUIm:GetLayoutSettings(self, LUIm.db.profile.layout or "").arrangement
	if self.enabled then self:Update() end
	LUIm.callbacks:Fire("OptionsChanged")
end

-- ####################################################################################################################
-- ##### Values #######################################################################################################
-- ####################################################################################################################

local value, color, pulse -- what an entry answered

local function Ask(entry) value, color, pulse = entry:value() end

local measure -- a text nobody sees

local function MeasureText(text)
	measure:SetText(text)
	return floor(measure:GetUnboundedStringWidth() + 1.5)
end

-- Read the value of an entry, and how wide its cell has to be: `cell.need`. It is not written here, because the cell may have no place yet.
local function ReadValue(cell)
	local entry = cell.info
	if not entry.value then return end
	value, color, pulse = nil, nil, nil
	LUIm.Call(Ask, entry)
	if value == nil or issecretvalue(value) then value, color, pulse = UNKNOWN, nil, nil end
	cell.color, cell.pulse = color, pulse
	if value ~= cell.value then
		cell.need = 2 * PADDING + ICON + SPACE + max(cell.least, MeasureText(value))
		cell.value, cell.written = value, false
	end
end

-- Show what was read. The cell has to be where it belongs, with its size: the client may leave out a text that was written before, and
-- writing the same one again later is not sure to help. The switches and the clock are written in this order too.
local function WriteValue(cell)
	if not cell.label or cell.written then return end
	cell.label:SetText(cell.value)
	cell.written = true
end

local function PaintEntry(cell)
	if not cell.label then return end
	if cell.color then
		cell.label:SetTextColor(LUIm:GetColor(cell.color))
	elseif Dock.db.profile.valueColor == "white" then
		cell.label:SetTextColor(1, 1, 1)
	else
		cell.label:SetTextColor(LUIm:GetAccent())
	end
	if cell.pulse and cell.color then
		cell.icon:SetVertexColor(LUIm:GetColor(cell.color))
	else
		cell.icon:SetVertexColor(ICON_COLOR[1], ICON_COLOR[2], ICON_COLOR[3])
	end
end

local function CreateFades(cell)
	local group = cell:CreateAnimationGroup()
	group:SetLooping("BOUNCE")
	cell.fades = {group = group}
	for i, region in ipairs({cell.icon, cell.label}) do
		local fade = group:CreateAnimation("Alpha")
		fade:SetTarget(region)
		fade:SetFromAlpha(1)
		fade:SetToAlpha(PULSE_ALPHA)
		fade:SetSmoothing("IN_OUT")
		cell.fades[i] = fade
	end
end

-- Start or end the pulsing. Once it ends the game puts the alpha back that was there before.
local function UpdatePulse(cell)
	local wanted = cell.info.running and cell:IsVisible() and not cell.bar.concealed and cell.pulse or nil
	if wanted == cell.pulsing then return end
	cell.pulsing = wanted
	if cell.fades then cell.fades.group:Stop() end
	if not wanted then return end
	if not cell.fades then CreateFades(cell) end
	for _, fade in ipairs(cell.fades) do fade:SetDuration(PULSES[wanted]) end
	cell.fades.group:Play()
end

-- A bar that is only there under the mouse is as good as gone otherwise, but it still has to notice the mouse.
local function UpdateConcealed(frame)
	if not frame.cells then return end -- the menu on a bar of its own, where a panel hangs too
	local settings = frame.settings
	local concealed = settings ~= nil and settings.hover and Dock.enabled and not Dock.arranging and not frame:IsMouseOver() and not Dock.HasOpenPanel(frame)
	for _, cell in ipairs(frame.cells) do
		if cell.pulse == "fast" then concealed = false end
	end
	if concealed == frame.concealed then return end
	frame.concealed = concealed
	frame:SetAlpha(concealed and 0 or 1)
	for _, cell in ipairs(frame.cells) do
		if not concealed and cell.info.timer then Dock:RefreshEntry(cell.info) end
		UpdatePulse(cell)
	end
	Dock:UpdateTicker()
end

Dock.UpdateConcealed = UpdateConcealed -- for panel.lua: a bar stays while a panel hangs at it

--- The colors of all entries.
function Dock:PaintEntries()
	for _, cell in pairs(self.entryCells) do PaintEntry(cell) end
end

--- Read the value of an entry again and show it; also its tooltip if that is open.
---@param entry LUImDockEntry
function Dock:RefreshEntry(entry)
	if not entry.running then return end
	local cell = self.entryCells[entry.id]
	local need, before = cell.need, cell.pulse
	ReadValue(cell)
	PaintEntry(cell)
	if cell.pulse ~= before then
		UpdateConcealed(cell.bar)
		UpdatePulse(cell)
	end
	if cell.need ~= need then
		-- On the dock everything moves with it, so that waits for the end of a fight; until then the value may be cut off.
		if cell.bar == self.frame then self:ArrangeOutOfCombat() else self:ArrangeBars() end
	end
	WriteValue(cell)
	if entry.tooltip and GameTooltip:IsOwned(cell) then
		entry:tooltip()
		GameTooltip:Show()
	end
end

local ticker

local function Tick()
	for _, entry in ipairs(Dock.entries) do
		if entry.running and entry.timer and not Dock.entryCells[entry.id].bar.concealed then Dock:RefreshEntry(entry) end
	end
end

-- One timer for all, and only while there is something for it.
function Dock:UpdateTicker()
	local wanted = false
	for _, entry in ipairs(Dock.entries) do
		if entry.running and entry.timer and not Dock.entryCells[entry.id].bar.concealed then wanted = true end
	end
	if wanted and not ticker then
		ticker = C_Timer.NewTicker(1, Tick)
	elseif ticker and not wanted then
		ticker:Cancel()
		ticker = nil
	end
end

local function OnEvent(frame, event, ...)
	local entry = frame.entry
	if entry.onEvent then LUIm.Call(entry.onEvent, entry, event, ...) end
	Dock:RefreshEntry(entry)
end

local function StartEntry(entry)
	if entry.running then return end
	entry.running = true
	if entry.events then
		if not entry.frame then
			entry.frame = CreateFrame("Frame")
			entry.frame.entry = entry
			entry.frame:SetScript("OnEvent", OnEvent)
		end
		-- An event the client does not know would be an error to register.
		local utils = _G.C_EventUtils
		for _, event in ipairs(entry.events) do
			if not utils or utils.IsEventValid(event) then entry.frame:RegisterEvent(event) end
		end
	end
	if entry.start then LUIm.Call(entry.start, entry) end
end

local function StopEntry(entry)
	if not entry.running then return end
	entry.running = false
	if entry.frame then entry.frame:UnregisterAllEvents() end
	if entry.stop then LUIm.Call(entry.stop, entry) end
	UpdatePulse(Dock.entryCells[entry.id])
end

-- ####################################################################################################################
-- ##### Cells ########################################################################################################
-- ####################################################################################################################

local function Enter(cell)
	if not Dock.enabled then return end
	local entry = cell.info
	cell.hover:Show()
	UpdateConcealed(cell.bar)
	if entry.open then LUIm.Call(entry.open, entry) end
	Dock:RefreshEntry(entry)
	if entry.enter then
		entry:enter(cell)
	elseif entry.tooltip then
		GameTooltip:SetOwner(cell, Dock.GetTooltipAnchor(cell.bar))
		entry:tooltip()
		GameTooltip:Show()
	end
end

local function Leave(cell)
	cell.hover:Hide()
	UpdateConcealed(cell.bar)
	if GameTooltip:IsOwned(cell) then GameTooltip:Hide() end
	if cell.info.leave then cell.info:leave(cell) end
end

local function CreateEntryCell(entry)
	local cell = Dock.CreateCell()
	cell.info = entry
	cell:SetScript("OnEnter", Enter)
	cell:SetScript("OnLeave", Leave)
	cell:SetScript("OnShow", UpdatePulse)
	cell:SetScript("OnHide", UpdatePulse)
	cell.icon = Dock.CreateIcon(cell, entry.icon, ICON)
	cell.icon:SetVertexColor(ICON_COLOR[1], ICON_COLOR[2], ICON_COLOR[3])
	cell.separator = cell:CreateTexture(nil, "BORDER")
	cell.separator:SetColorTexture(1, 1, 1, 0.12)
	if entry.value then
		cell.icon:SetPoint("LEFT", cell, "LEFT", PADDING, 0)
		cell.label = Dock.CreateText(cell)
		cell.label:SetJustifyH("LEFT")
		-- Tied to both sides, so that a value that has no room yet is cut off.
		cell.label:SetPoint("LEFT", cell, "LEFT", PADDING + ICON + SPACE, 0)
		cell.label:SetPoint("RIGHT", cell, "RIGHT", -2, 0)
	else
		cell.icon:SetPoint("CENTER", cell, "CENTER", 0, 0)
		cell.need = ICON_WIDTH
	end
	if entry.click then
		cell:RegisterForClicks("AnyUp")
		cell:SetScript("OnClick", function(_, button) entry:click(cell, button) end)
	end
	return cell
end

-- Where a cell is on its bar, and the line that separates it from the one before.
local function PlaceCell(cell, x, y, width, separated, space)
	local column = cell.bar.column
	cell.x, cell.y = x, y
	cell:ClearAllPoints()
	cell:SetPoint("TOPLEFT", cell.bar, "TOPLEFT", x, -y)
	local height = cell.bar.line and LINE or HEIGHT
	cell:SetSize(width, height)
	local unit = Pixel:Length(cell, 1)
	cell.separator:ClearAllPoints()
	if column then
		cell.separator:SetPoint("CENTER", cell, "TOP", 0, space / 2)
		cell.separator:SetSize(max(1, width - 2 * PADDING), unit)
	else
		cell.separator:SetPoint("CENTER", cell, "LEFT", -space / 2, 0)
		cell.separator:SetSize(unit, height - HEIGHT + SEPARATOR)
	end
	local onArrow = cell.bar == Dock.frame and Dock:IsArrow()
	cell.separator:SetShown(separated and not onArrow)
	Dock.ArrangeHover(cell, onArrow)
end

--- The entries on the dock have a stretch of it, which is wider than they need when there are no switches.
---@param start number
---@param length number
---@param behind boolean @ whether something stands left of them on the same side of the clock
function Dock:ArrangeDockEntries(start, length, behind)
	local cells = self.frame.cells
	local spare = max(0, length)
	for _, cell in ipairs(cells) do spare = spare - cell.need end
	local x = start
	for i, cell in ipairs(cells) do
		local width = cell.need + floor(spare * i / #cells + 0.5) - floor(spare * (i - 1) / #cells + 0.5)
		PlaceCell(cell, x, 0, width, x > start or behind, 0)
		x = x + width
	end
end

-- ####################################################################################################################
-- ##### Bars #########################################################################################################
-- ####################################################################################################################

local function CreateBarFrame(index)
	local frame = CreateFrame("Frame", "LUImDockBar" .. index - 1, UIParent)
	Dock.CreateSurface(frame)
	frame.cells = {}
	-- For the space between the entries; clicks there belong to the world.
	frame:SetScript("OnEnter", UpdateConcealed)
	frame:SetScript("OnLeave", UpdateConcealed)
	frame:SetMouseClickEnabled(false)
	frame:SetMouseMotionEnabled(true)
	return frame
end

--- Find out what is on which bar now, and start and stop the entries. ArrangeDockEntries and ArrangeBars have to follow; the latter writes
--- the values. All of them are measured and written anew, in case the font was not ready the last time.
---@return number width @ what the entries on the dock need
function Dock:CollectEntries()
	local wanted = {}
	local bars = self:GetArrangement().bars
	if not measure then
		measure = Dock.CreateText(self.frame)
		measure:Hide()
	end
	SetFont(measure, FONT)
	for i, bar in ipairs(bars) do
		local frame = self.bars[i] or CreateBarFrame(i)
		self.bars[i] = frame
		frame.cells = {}
		frame.settings = i > 1 and bar or nil
		local off = i > 1 and bar.follow and bar.to == "off"
		for _, id in ipairs(bar.entries) do
			local entry = self.entriesById[id]
			if not off and not wanted[id] and self:IsEntryAvailable(entry) then
				wanted[id] = true
				local cell = self.entryCells[id] or CreateEntryCell(entry)
				self.entryCells[id] = cell
				cell:SetParent(frame)
				cell:SetFrameLevel(frame:GetFrameLevel() + 1)
				cell.bar = frame
				frame.cells[#frame.cells + 1] = cell
				if cell.label then
					SetFont(cell.label, FONT)
					local sample = entry.sample or ""
					cell.least, cell.value = MeasureText(type(sample) == "function" and sample() or sample), nil
				end
				StartEntry(entry)
				ReadValue(cell)
				cell:Show()
			end
		end
	end
	for i = #bars + 1, #self.bars do self.bars[i].cells, self.bars[i].settings = {}, nil end
	for id, cell in pairs(self.entryCells) do
		if not wanted[id] then
			StopEntry(cell.info)
			cell:Hide()
		end
	end
	local width = 0
	for _, cell in ipairs(self.frame.cells) do width = width + cell.need end
	return width
end

-- ##### Buttons of the Game ##########################################################################################

-- A bar with a protected button on it cannot change in a fight.
local function IsHeld(frame) return frame.hasButton == true and InCombatLockdown() end

-- The frame for the button lies exactly over the bar, but is tied to the screen: tied to the bar it would protect it.
local function PlaceHolder(frame)
	local point, _, _, x, y = frame:GetPoint(1)
	local holder = frame.holder
	holder:SetScale(frame:GetScale())
	holder:SetSize(frame:GetWidth(), frame:GetHeight())
	holder:ClearAllPoints()
	holder:SetPoint(point, UIParent, point, x, y)
end

local function GetHolder(frame)
	if frame == Dock.frame then return Dock.holder end
	if not frame.holder then
		frame.holder = CreateFrame("Frame", nil, UIParent)
		frame.holder:SetFrameLevel(frame:GetFrameLevel() + ABOVE)
	end
	return frame.holder
end

-- Runs behind the protected click and is no part of it, so it may do what an addon may do.
local function OnNativeClick(button, mouseButton)
	local entry, native = button.cell.info, button:GetAttribute("clickbutton")
	if button.split and mouseButton == "LeftButton" then
		entry:click(button.cell, mouseButton)
	elseif entry.used and native:IsEnabled() then
		entry:used()
	end
end

local function CreateButton(cell, holder, native)
	local button = Dock.CreateNativeButton(holder, cell, native)
	button.cell = cell
	button:SetScript("PostClick", OnNativeClick)
	return button
end

--- Lay the protected buttons over their entries, and take away those that are not needed. Outside of combat only; the bars have their places.
function Dock:PlaceNativeButtons()
	if not self.holder or InCombatLockdown() then return end
	for _, frame in ipairs(self.bars) do frame.hasButton = false end
	for _, cell in pairs(self.entryCells) do
		local native = cell:IsShown() and cell.bar:IsShown() and cell.info.native and cell.info.native()
		if native then
			local frame, holder = cell.bar, GetHolder(cell.bar)
			cell.button = cell.button or CreateButton(cell, holder, native)
			cell.button:SetAttribute("clickbutton", native)
			-- An empty type does nothing. With the star it counts for clicks with Shift and the like too.
			cell.button.split = cell.info.split ~= nil and cell.info.split()
			cell.button:SetAttribute("*type1", cell.button.split and "" or nil)
			cell.button:SetParent(holder)
			cell.button:SetFrameLevel(holder:GetFrameLevel() + 1)
			cell.button:ClearAllPoints()
			cell.button:SetPoint("TOPLEFT", holder, "TOPLEFT", cell.x, -cell.y)
			cell.button:SetSize(cell:GetWidth(), cell:GetHeight())
			cell.button:Show()
			frame.hasButton = true
			if frame ~= self.frame then PlaceHolder(frame) end
		elseif cell.button then
			cell.button:Hide()
		end
	end
	for i = 2, #self.bars do
		local frame = self.bars[i]
		if frame.holder then frame.holder:SetShown(frame.hasButton) end
	end
end

--- Whether a click on an entry reaches a button of the game now.
---@param entry LUImDockEntry
---@return boolean
function Dock:IsClickable(entry)
	local cell = self.entryCells and self.entryCells[entry.id] -- the dock may never have been made
	return cell ~= nil and cell.button ~= nil and cell.button:IsVisible()
end

--- Show or hide the bars with what is on them, without arranging anything.
---@param shown boolean
function Dock:SetBarsShown(shown)
	for i, frame in ipairs(self.bars) do
		for _, cell in ipairs(frame.cells or {}) do
			if shown then StartEntry(cell.info) else StopEntry(cell.info) end
		end
		if i > 1 then
			if IsHeld(frame) then
				UpdateConcealed(frame) -- seen until the end of the fight, see HideBars
			else
				frame:SetShown(shown and #frame.cells > 0)
			end
		end
	end
	self:UpdateTicker()
end

--- The dock is off and there is no fight, or no longer one: nothing of the bars stays.
function Dock:HideBars()
	for i = 2, #self.bars do self.bars[i]:Hide() end
	self:PlaceNativeButtons()
end

local function IsColumn(settings)
	if settings.direction ~= "auto" then return settings.direction == "column" end
	return not settings.follow and settings.x == 0 and (settings.point:find("LEFT") or settings.point:find("RIGHT")) ~= nil
end

-- How large a bar is as a row or as a column, in its own units.
local function Measure(frame, column)
	local length, width = 0, 0
	for _, cell in ipairs(frame.cells) do length, width = length + cell.need, max(width, cell.need) end
	local spaces = frame.settings.space * (#frame.cells - 1)
	if column then return width, #frame.cells * HEIGHT + spaces end
	return length + spaces, HEIGHT
end

-- ##### Following ####################################################################################################

-- Where the map of LUIm is: {left, bottom, right, top}. Nothing while the game has its own.
local function GetMapArea()
	local left, bottom, right, top = LUIm:GetModule("Minimap"):GetArea()
	return left and {left, bottom, right, top}
end

-- What a bar follows now: "dock", "map" or "top". Without the map it is the dock.
local function GetLeader(settings, map)
	if not settings.follow then return end
	if settings.to == "top" then return "top" end
	return map and (settings.to == "below" or settings.to == "above") and "map" or "dock"
end

-- The place of a bar at the map: on the side that was chosen, or on the other one if there is only room for it there. `taken` is the space the ones
-- before it have on each side.
local function GetPlaceAtMap(map, to, height, taken)
	local left, bottom, _, top = map[1], map[2], map[3], map[4]
	local below, above = bottom - GAP - taken.below, UIParent:GetHeight() - top - GAP - taken.above
	if to == "below" and below < height and above > below then to = "above" elseif to == "above" and above < height and below > above then to = "below" end
	local y = to == "below" and below - height or top + GAP + taken.above
	return "BOTTOMLEFT", left, y, to
end

-- The place of a bar that follows the dock. `taken` is the space the ones before it have.
local function GetPlaceAtDock(taken)
	local scale, height = Dock.frame:GetScale(), UIParent:GetHeight()
	local x, y = Dock:GetPlace()
	if height + y > height / 2 then
		local progress = Dock:IsArrow() and Dock.GetHeadDepth() or Dock.progress and Dock.progress:IsShown() and Dock:GetProgressDepth() or 0
		return "TOP", x, y - (Dock.frame:GetHeight() + progress) * scale - GAP - taken
	end
	return "BOTTOM", x, height + y + GAP + taken
end

local function PlaceBar(frame, point, x, y, width, height)
	x, y = KeepOnScreen(point, x, y, width, height)
	frame.point, frame.x, frame.y = point, x, y
	-- In the middle of the screen an odd width would begin on half a pixel, where thin lines get lost.
	if not (point:find("LEFT") or point:find("RIGHT")) then
		local left = (UIParent:GetWidth() - width) / 2
		x = Pixel:Snap(UIParent, left + x) - left
	end
	if not (point:find("TOP") or point:find("BOTTOM")) then
		local bottom = (UIParent:GetHeight() - height) / 2
		y = Pixel:Snap(UIParent, bottom + y) - bottom
	end
	local scale = frame:GetScale()
	frame:ClearAllPoints()
	frame:SetPoint(point, UIParent, point, x / scale, y / scale)
	if frame.hasButton then PlaceHolder(frame) end
end

-- A thin line along the top of the screen. Its entries are in the middle, or if the dock is there too on its left: on the right the game has its buffs.
-- Where the left is too narrow, or the map is there, they are on the right all the same.
local function ArrangeLine(frame, map)
	local scale, space = frame:GetScale(), frame.settings.space
	local screen, edge = UIParent:GetWidth(), UIParent:GetHeight() - LINE * scale
	local length = Measure(frame, false)
	local x = (screen / scale - length) / 2
	local dockX, dockY = Dock:GetPlace()
	local arrow = Dock:IsArrow()
	if arrow or dockY > -LINE * scale then
		local dockWidth = (Dock.frame:GetWidth() + (arrow and Dock.ARROW_ENDS or 0)) * Dock.frame:GetScale()
		local left = (screen - dockWidth) / 2 + dockX
		local free = map and map[4] > edge and map[1] < left and map[3] or 0
		x = left / scale - GAP - length
		if x * scale < free then
			local taken = arrow and Dock:GetArrowClockSpace(Dock.clock.time:GetWidth()) * Dock.frame:GetScale() or 0
			x = min((left + dockWidth) / scale + GAP, (screen - taken) / scale - length)
		end
	end
	x = floor(max(0, x))
	frame.middle = (x + length / 2) * scale - screen / 2 -- of what is on it, where it goes when it is moved
	for i, cell in ipairs(frame.cells) do
		PlaceCell(cell, x, 0, cell.need, i > 1, space)
		x = x + cell.need + space
	end
end

--- Put all bars where they belong, but never off the screen. What is saved stays.
function Dock:PlaceBars()
	local atDock, atTop, atMap = 0, self:GetArrowDrop() * self.frame:GetScale(), {below = 0, above = 0}
	self.taken = 0 -- by the bars below the dock
	local map = GetMapArea()
	for i = 2, #self.bars do
		local frame, settings = self.bars[i], self.bars[i].settings
		if settings and #frame.cells > 0 then
			local scale = frame:GetScale()
			local width, height = frame:GetWidth() * scale, frame:GetHeight() * scale
			local point, x, y = settings.point, settings.x, settings.y
			local leader = GetLeader(settings, map)
			if leader == "map" then
				local side
				point, x, y, side = GetPlaceAtMap(map, settings.to, height, atMap)
				x, y = Pixel:Snap(UIParent, x), Pixel:Snap(UIParent, y)
				atMap[side] = atMap[side] + height + GAP
			elseif leader == "top" then
				point, x, y = "TOP", 0, -atTop
				atTop = atTop + height
			elseif leader then
				point, x, y = GetPlaceAtDock(atDock)
				atDock = atDock + height + GAP
				self.taken = atDock
			end
			if IsHeld(frame) then
				self:ArrangeOutOfCombat()
			else
				-- What is on the line gives way to the dock, which may have moved.
				if leader == "top" then ArrangeLine(frame, map) end
				PlaceBar(frame, point, x, y, width, height)
				if leader == "top" then
					frame.x = frame.middle
					if frame.hasButton then self:PlaceNativeButtons() end
				end
			end
		end
	end
end

-- In a row or a column, and the bar is as large as they are.
local function ArrangeFree(frame)
	local settings = frame.settings
	local column, space = IsColumn(settings), settings.space
	frame.column = column
	frame:SetSize(Measure(frame, column))
	local x, y = 0, 0
	for i, cell in ipairs(frame.cells) do
		PlaceCell(cell, x, y, column and frame:GetWidth() or cell.need, i > 1, space)
		if column then y = y + HEIGHT + space else x = x + cell.need + space end
	end
end

-- As wide as the map, in as many rows as that takes; each of them is filled.
local function FillWidth(frame, width)
	local cells, space, single = frame.cells, frame.settings.space, frame.settings.direction == "column"
	local first, y = 1, 0
	while cells[first] do
		local last, length = first, cells[first].need
		while not single and cells[last + 1] and length + space + cells[last + 1].need <= width do
			last = last + 1
			length = length + space + cells[last].need
		end
		local count, x = last - first + 1, 0
		local spare = width - length
		for i = first, last do
			local n = i - first + 1
			local cellWidth = cells[i].need + floor(spare * n / count + 0.5) - floor(spare * (n - 1) / count + 0.5)
			if i == last then cellWidth = width - x end -- the size of the map does not have to be a whole number here
			PlaceCell(cells[i], x, y, cellWidth, i > first, space)
			x = x + cellWidth + space
		end
		first, y = last + 1, y + HEIGHT + space
	end
	frame:SetSize(width, y - space)
	return y - space
end

-- Smaller when an entry would be wider than the map, or all rows higher than the screen.
local function ArrangeAtMap(frame, scale, width)
	local widest = Measure(frame, true)
	scale = min(scale, width / widest)
	local height = FillWidth(frame, width / scale)
	local fitting = Dock.FitScale(scale, 0, height)
	if fitting < scale then
		scale = fitting
		FillWidth(frame, width / scale)
	end
	frame:SetScale(scale)
end

local function ArrangeBar(frame, map)
	local settings = frame.settings
	if not settings or #frame.cells == 0 then return frame:Hide() end
	local scale, leader = Dock.db.profile.scale * settings.size, GetLeader(settings, map)
	frame.column, frame.line = false, leader == "top"
	frame:SetFrameStrata(frame.line and "BACKGROUND" or "MEDIUM") -- everything else at the top of the screen lies on the line
	if frame.line then
		-- What is on it gets its place together with the line, see PlaceBars.
		scale = Dock.FitScale(scale, Measure(frame, false), LINE)
		frame:SetScale(scale)
		frame:SetSize(UIParent:GetWidth() / scale, LINE)
	elseif leader == "map" then
		ArrangeAtMap(frame, scale, map[3] - map[1])
	else
		frame:SetScale(Dock.FitScale(scale, Measure(frame, IsColumn(settings))))
		ArrangeFree(frame)
	end
	Dock.ArrangeSurface(frame)
	Dock.ShowSurface(frame, settings.background and not (frame.line and Dock:IsArrow())) -- the strip of the arrow is already there
	frame:Show()
	UpdateConcealed(frame)
end

--- Bring the bars beside the dock in line with what is on them. Works in combat too, but for one with a protected button that waits.
function Dock:ArrangeBars()
	local map = GetMapArea()
	for i = 2, #self.bars do
		if not IsHeld(self.bars[i]) then ArrangeBar(self.bars[i], map) end
	end
	self:PlaceBars()
	for _, frame in ipairs(self.bars) do
		for _, cell in ipairs(frame.cells) do
			WriteValue(cell)
			UpdatePulse(cell)
		end
	end
	self:UpdateTicker()
	self:PlaceNativeButtons()
	self:UpdateArranging()
end

--- The map has come, gone, moved or changed its size.
function Dock:OnMinimapChanged()
	if not self.arranged then return end
	self:UpdateArrowTime()
	for i = 2, #self.bars do
		local settings = self.bars[i].settings
		if settings and settings.follow and settings.to ~= "dock" and settings.to ~= "off" then return self:ArrangeBars() end
	end
end

-- One side of the screen for a bar that begins at `from`: at an edge it is tied to that, and so it is in the outer thirds.
local function Tie(from, size, screen, low, high)
	local center = from + size / 2
	if from <= SNAP and (from + size < screen - SNAP or center <= screen / 2) then return low, 0 end
	if from + size >= screen - SNAP then return high, 0 end
	if center < screen / 3 then return low, from end
	if center > screen * 2 / 3 then return high, from + size - screen end
	return "", center - screen / 2
end
Dock.Tie = Tie -- for the menu on a bar of its own

--- Put a bar with its middle there, snapping to the edges of the screen, and remember it.
---@param index number
---@param x number @ from the bottom left of the screen, in units of UIParent
---@param y number
function Dock:MoveBar(index, x, y)
	local settings, frame = GetSaved().bars[index], self.bars[index]
	frame.settings = settings
	local scale = frame:GetScale()
	local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
	-- Whether it is near an edge is asked for the row, also while it is a column. Otherwise it would change back and forth.
	local width, height = Measure(frame, settings.direction == "column")
	width, height = width * scale, height * scale
	local side, offsetX = Tie(x - width / 2, width, screenWidth, "LEFT", "RIGHT")
	if settings.direction == "auto" and side ~= "" and offsetX == 0 then
		height = select(2, Measure(frame, true)) * scale
	end
	local edge, offsetY = Tie(y - height / 2, height, screenHeight, "BOTTOM", "TOP")
	local point = edge .. side
	settings.follow = false
	settings.point = point == "" and "CENTER" or point
	settings.x, settings.y = floor(offsetX + 0.5), floor(offsetY + 0.5)
	self:ArrangeBars()
end

--- Set one side of the place of a bar by a number. It no longer follows anything then.
---@param index number
---@param axis "x"|"y"
function Dock:SetBarPlace(index, axis, offset)
	local settings, frame = GetSaved().bars[index], self.bars and self.bars[index]
	if settings.follow then
		settings.follow = false
		settings.point, settings.x, settings.y = "TOP", 0, 0
		if frame and frame.point then settings.point, settings.x, settings.y = frame.point, floor(frame.x + 0.5), floor(frame.y + 0.5) end
	end
	settings[axis] = offset
	if self.enabled then self:Update() end
end

-- ####################################################################################################################
-- ##### Space ########################################################################################################
-- ####################################################################################################################

-- What the bars need on the screen, see core/layouts.lua. The other bars are taken from where they are now.
function Dock.info.getAreas(add, settings, getSettings)
	local frame = Dock.frame
	if not frame then return end
	local scale = Dock.GetFittingScale(settings)
	if settings.shape == "arrow" then
		Dock:AddArrowAreas(add, Dock.info.title, scale)
	else
		local width, height = frame:GetWidth() * scale, frame:GetHeight() * scale
		local x, y = KeepOnScreen("TOP", settings.x, settings.y, width, height)
		local left, top = (UIParent:GetWidth() - width) / 2 + x, UIParent:GetHeight() + y
		add(Dock.info.title, left, top - height, left + width, top)
	end
	-- At the map a bar goes where that will be.
	local Map = LUIm:GetModule("Minimap")
	local map, taken = getSettings and GetMapArea() and {Map:GetPlaceOf(getSettings(Map))}, {below = 0, above = 0}
	for i = 2, #Dock.bars do
		local bar = Dock.bars[i]
		if bar:IsShown() then
			local area = {LUIm.GetArea(bar)}
			if map and area[1] and GetLeader(bar.settings, map) == "map" then
				local size = area[4] - area[2]
				local _, x, y, side = GetPlaceAtMap(map, bar.settings.to, size, taken)
				taken[side] = taken[side] + size + GAP
				area = {x, y, x + map[3] - map[1], y + size}
			end
			add(Dock.info.title, area[1], area[2], area[3], area[4])
		end
	end
end
