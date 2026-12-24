--- The entries of the damage meter, those of the players and those of the spells of one player: the text at the top, below it a thin line as long
--- as the value. The game uses the entries again while it scrolls, so each one is arranged once and only its color follows whom it shows.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local Meter = LUIm:GetModule("DamageMeter") ---@type LUImDamageMeter

local hooksecurefunc, ipairs, max, min, pairs, type = hooksecurefunc, ipairs, math.max, math.min, pairs, type

local PLAIN = "Interface\\Buttons\\WHITE8X8"
local LINE, LINE_BOTTOM = 3, 2
local LEAST_TEXT = 8 -- as high as the text can be at least, however thick the line is
local GLOW, GLOW_ALPHA = 7, 0.5 -- how far the glow reaches beyond the line
local TEXT_SPACE = LINE_BOTTOM + 1 -- what is below and above the line
local GAP, ICON_GAP = 8, 5 -- between name and number, and beside the icon
local BEYOND = 4 -- how far the game puts the player's own entry beyond the edge of the list

---@class LUImMeterEntry
---@field window LUImMeterWindow
---@field spell boolean @ of the window for one player
---@field empty Texture
---@field glow Texture
---@field ground Texture? @ behind the player's own entry, which lies on others
---@field texture string? @ the one of the bar, as in the settings
---@field atlas string? @ of the bar in the game
---@field color table? @ what the bar has now
---@field taken boolean?

local entries = {} ---@type table<Button, LUImMeterEntry>

-- ####################################################################################################################
-- ##### Look #########################################################################################################
-- ####################################################################################################################

local classes -- which of the game's colors is the one of a class

-- The color belongs to the class or the kind of somebody, which is never secret. Classes get the color they have everywhere in LUIm.
local function Paint(entry, state, color)
	if not color then return end
	state.color = color
	if not classes then
		classes = {}
		for class, each in pairs(_G.RAID_CLASS_COLORS or {}) do classes[each] = class end
	end
	local r, g, b
	if classes[color] then r, g, b = LUIm:GetColor(classes[color]) else r, g, b = color:GetRGB() end
	entry.StatusBar:GetStatusBarTexture():SetVertexColor(r, g, b)
	if Meter.db.profile.classNames then entry.StatusBar.Name:SetTextColor(r, g, b) else entry.StatusBar.Name:SetTextColor(1, 1, 1) end
	state.glow:SetVertexColor(r, g, b, GLOW_ALPHA)
end

-- After the game has arranged an entry in one of its styles. The height comes from the window, because the one of the entry can be secret.
local function Arrange(entry, state)
	local settings, frame = Meter.db.profile, state.window.frame
	local bar, height = entry.StatusBar, frame:GetBarHeight()
	local name, value = bar.Name, bar.Value

	bar.Background:Hide()
	bar.BackgroundEdge:Hide()
	-- The one of a spell always stays: it is where the tooltip of the spell opens.
	local icons = state.spell or settings.icons and not entry.suppressIcon
	entry.Icon:SetShown(icons)
	entry.Icon:SetSize(height, height)
	local left = icons and height + ICON_GAP or 0

	bar:ClearAllPoints()
	bar:SetPoint("BOTTOMLEFT", entry, "BOTTOMLEFT", left, LINE_BOTTOM)
	bar:SetPoint("BOTTOMRIGHT", entry, "BOTTOMRIGHT", 0, LINE_BOTTOM)
	-- The line of LUIm fits into the lowest entries. A thicker one is cut down before there is no room for the text.
	local line = min(settings.line, max(LINE, height - TEXT_SPACE - LEAST_TEXT))
	bar:SetHeight(line)
	value:ClearAllPoints()
	value:SetPoint("TOPRIGHT", entry, "TOPRIGHT", -1, 0)
	name:ClearAllPoints()
	name:SetPoint("TOPLEFT", entry, "TOPLEFT", left + 1, 0)
	name:SetPoint("TOPRIGHT", value, "TOPLEFT", -GAP, 0)

	-- The size of the text in the Edit Mode comes on top of it.
	local size = min(settings.fontSize, (height - TEXT_SPACE - line) / frame:GetTextScale())
	Meter:TakeFont(name, size)
	Meter:TakeFont(value, size)
end

local function CreateParts(entry, state)
	local bar = entry.StatusBar
	state.empty = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
	state.empty:SetAllPoints(bar)
	state.glow = bar:CreateTexture(nil, "BORDER")
	LUIm.SetNeonGlow(state.glow)
	if entry == state.window.content.LocalPlayerEntry then
		state.ground = entry:CreateTexture(nil, "BACKGROUND")
		state.ground:SetAllPoints(entry)
		state.ground:SetColorTexture(0, 0, 0, 1) -- the names below must not shine through
	end
end

-- What changes with the settings only.
local function Dress(entry, state)
	local settings, bar = Meter.db.profile, entry.StatusBar
	if state.texture ~= settings.texture then
		state.texture = settings.texture
		bar:SetStatusBarTexture(settings.texture ~= "" and LUIm:GetMedia("statusbar", settings.texture) or PLAIN)
		local texture = bar:GetStatusBarTexture()
		-- Tied to the end of the bar, which the game moves, so its length never has to be known.
		state.glow:ClearAllPoints()
		state.glow:SetPoint("TOPLEFT", texture, "TOPLEFT", 0, GLOW)
		state.glow:SetPoint("BOTTOMRIGHT", texture, "BOTTOMRIGHT", 0, -GLOW)
	end
	state.empty:SetColorTexture(0, 0, 0, settings.emptyAlpha)
	state.glow:SetShown(settings.glow)
end

local function SetPartsShown(state, shown)
	state.empty:SetShown(shown)
	state.glow:SetShown(shown)
	if state.ground then state.ground:SetShown(shown) end
end

local function TakeEntry(entry, state)
	if not state.empty then CreateParts(entry, state) end
	if not state.taken then
		state.taken = true
		state.atlas = state.atlas or entry.StatusBar:GetStatusBarTexture():GetAtlas()
		state.color = entry.statusBarColor
		SetPartsShown(state, true)
	end
	Dress(entry, state)
	Arrange(entry, state)
	Paint(entry, state, state.color)
end

local function GiveEntryBack(entry, state)
	local bar = entry.StatusBar
	local texture = bar:GetStatusBarTexture()
	state.taken, state.texture = false, nil
	SetPartsShown(state, false)
	if state.atlas then texture:SetAtlas(state.atlas) end
	-- The game colors it only when the color changes.
	if state.color then texture:SetVertexColor(state.color:GetRGB()) end
	bar.Background:Show()
	Meter:GiveFontBack(bar.Name)
	Meter:GiveFontBack(bar.Value)
	entry.Icon:SetSize(24, 24)
	entry:UpdateStyle() -- arranges everything as the game wants it, and only that
end

-- ####################################################################################################################
-- ##### Watching #####################################################################################################
-- ####################################################################################################################

local function OnUpdateStyle(entry)
	local state = entries[entry]
	if state.taken then Arrange(entry, state) end
end

-- Runs with every new value in a fight.
local function OnSetColor(entry, color)
	local state = entries[entry]
	if state.taken and color ~= state.color then Paint(entry, state, color) end
end

local function AddEntry(window, entry, list)
	if entries[entry] or not (entry and entry.StatusBar and entry.Icon and type(entry.UpdateStyle) == "function") then return end
	local state = {window = window, spell = list ~= nil and list == (window.source and window.source.ScrollBox)}
	entries[entry] = state
	hooksecurefunc(entry, "UpdateStyle", OnUpdateStyle)
	hooksecurefunc(entry, "SetStatusBarColor", OnSetColor)
	if not state.spell then Meter:WatchMouse(window, entry) end
	if Meter.enabled then TakeEntry(entry, state) end
end

-- While the player's own entry is not in sight, the game lays another one over the first or the last entry of the list. It puts it a little beyond the
-- edge, which suits its own look. In the look of LUIm the entry below would show its line there, which lies at the very bottom. So it covers one entry exactly.
local function PlaceOwnEntry(window, beyond)
	local entry, list = window.content.LocalPlayerEntry, window.content.ScrollBox
	local edge, y = window.ownAtTop and "TOP" or "BOTTOM", window.ownAtTop and beyond or -beyond
	entry:ClearAllPoints()
	entry:SetPoint(edge .. "LEFT", list, edge .. "LEFT", 0, y)
	entry:SetPoint(edge .. "RIGHT", list, edge .. "RIGHT", 0, y)
end

local function WatchOwnEntry(window)
	if type(window.frame.ShowLocalPlayerEntry) ~= "function" or not window.content.LocalPlayerEntry then return end
	hooksecurefunc(window.frame, "ShowLocalPlayerEntry", function(_, atTop)
		window.ownAtTop, window.ownPlaced = atTop, true
		if Meter.enabled then PlaceOwnEntry(window, 0) end
	end)
end

local lists = {} -- functions that look for new entries

local function WatchList(window, list)
	local view = list and type(list.GetView) == "function" and list:GetView()
	if not view or type(view.InvokeInitializer) ~= "function" then return end
	hooksecurefunc(view, "InvokeInitializer", function(_, entry)
		if Meter.enabled and not entries[entry] then AddEntry(window, entry, list) end
	end)
	lists[#lists + 1] = function() view:ForEachFrame(function(entry) AddEntry(window, entry, list) end) end
end

--- Take care of the entries of a window and of the one for a single player, also of those the game makes later.
---@param window LUImMeterWindow
function Meter:WatchEntries(window)
	AddEntry(window, window.content.LocalPlayerEntry)
	WatchOwnEntry(window)
	WatchList(window, window.content.ScrollBox)
	WatchList(window, window.source and window.source.ScrollBox)
end

--- Arrange all entries anew, or give them back when the module is off.
function Meter:UpdateEntries()
	if self.enabled then
		for _, look in ipairs(lists) do look() end -- the game may have made some while the module was off
	end
	for entry, state in pairs(entries) do
		if self.enabled then TakeEntry(entry, state) elseif state.taken then GiveEntryBack(entry, state) end
		if state.ground and state.window.ownPlaced then PlaceOwnEntry(state.window, self.enabled and 0 or BEYOND) end
	end
end
