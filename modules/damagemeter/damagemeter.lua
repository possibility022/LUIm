--- The damage meter of the game in the look of LUIm. It counts, sorts, fills and scrolls as before; only its surface is drawn here. This file
--- has the windows: background, neon line and title, entries.lua has the entries, editmode.lua writes what belongs to the game into its Edit Mode,
--- options.lua has the settings and the picture in the installer.
---
--- In a fight the values are secret, and the code of the game calculates with them, which it can only do as long as nothing of an addon is in
--- its tables. So the frames are changed with their own methods and watched with secure hooks, and what is known about them is kept here. No
--- function that changes a setting of the meter is ever called, and no value or size is read from the frames. The one exception is editmode.lua, which
--- reloads the interface right after it.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local hooksecurefunc, ipairs, issecretvalue, max, pairs = hooksecurefunc, ipairs, issecretvalue, math.max, pairs
local type, unpack = type, unpack

---@class LUImMeterSurface @ what lies behind a list, see CreateSurface
---@field body LUImPanel @ behind the list
---@field top LUImNeon
---@field bottom LUImNeon

---@class LUImMeterWindow
---@field frame Frame @ of the game
---@field content Frame @ what is hidden while the window is minimized
---@field source Frame? @ the window for one player that opens beside it
---@field surface LUImMeterSurface?
---@field whole LUImPanel? @ in place of surface.body while the title is there
---@field head LUImPanel? @ behind the title of a minimized window
---@field sourceSurface LUImMeterSurface?
---@field hovered boolean?
---@field ownPlaced boolean? @ the game has laid the player's own entry over the list
---@field ownAtTop boolean? @ over its first entry, not the last one
---@field taken boolean?

---@class LUImDamageMeter : LUImModule
---@field windows table<number, LUImMeterWindow>
local Meter = LUIm:NewModule("DamageMeter", {
	title = L["Damage Meter"], desc = L["The damage meter of the game with thin lines in the colors of the classes on a dark panel."],
	-- line: how thick the one of an entry is; texture: its medium, or "" for one plain color; emptyAlpha: the dark line behind it.
	defaults = {profile = {opacity = 0.3, neon = "top", title = "mouse", titleSize = 13, icons = false, font = "LUIm Prototype", fontSize = 16,
		classNames = true, line = 3, texture = "", glow = true, emptyAlpha = 0.35},
		-- What editmode.lua has done for this character: the names of its layout, of the one before, and of the one to look for after the reload.
		char = {}},
	sharing = {line = LUIm.Sharing.Range(1, 12), titleSize = LUIm.Sharing.Range(8, 18), fontSize = LUIm.Sharing.Range(8, 24)},
	options = function(self) return self:CreateSections() end,
	layouts = {compact = {neon = "none"}},
})

Meter.windows = {}

local TITLE = {"SessionTimer", "DamageMeterTypeDropdown", "SessionDropdown", "SettingsDropdown", "MinimizeButton"}
local MENUS = {"DamageMeterTypeDropdown", "SessionDropdown", "SettingsDropdown"}
-- How far the visible part of the window for one player is inside of its frame. The background of the game has a wide shadow there.
local SOURCE_X, SOURCE_Y = 8, 6
local SOURCE_OPACITY = 0.8 -- at least: it opens above whatever is beside the meter

-- ####################################################################################################################
-- ##### Fonts ########################################################################################################
-- ####################################################################################################################

local fonts = {} -- what the texts had before

--- Give a text of the game the font of the module.
---@param text FontString?
---@param size number
function Meter:TakeFont(text, size)
	if not text then return end
	local font = self.db.profile.font
	local saved = fonts[text]
	if not saved then
		saved = {before = {text:GetFont()}, color = {text:GetTextColor()}}
		fonts[text] = saved
	elseif saved.font == font and saved.size == size then
		return
	end
	saved.font, saved.size = font, size
	LUIm.SetFont(text, size, "OUTLINE", font)
end

---@param text FontString?
function Meter:GiveFontBack(text)
	local saved = text and fonts[text]
	if not saved then return end
	fonts[text] = nil
	local file, before, flags = unpack(saved.before)
	if file then text:SetFont(file, before, flags or "") end
	text:SetTextColor(unpack(saved.color))
end

-- ####################################################################################################################
-- ##### Surface ######################################################################################################
-- ####################################################################################################################

-- Everything is a child of what it lies behind, so it comes and goes with it, whoever shows or hides that.
local function CreateSurface(parent)
	local surface = {body = LUIm:CreatePanel(parent), top = LUIm:CreateNeonLine(parent), bottom = LUIm:CreateNeonLine(parent)}
	for _, line in ipairs({surface.top, surface.bottom}) do line:SetFrameLevel(parent:GetFrameLevel()) end -- its glow stays below the list
	surface.bottom:SetPoint("BOTTOMLEFT", surface.body, "BOTTOMLEFT", 0, 0)
	surface.bottom:SetPoint("BOTTOMRIGHT", surface.body, "BOTTOMRIGHT", 0, 0)
	return surface
end

local function PlaceTop(surface, region)
	surface.top:ClearAllPoints()
	surface.top:SetPoint("TOPLEFT", region, "TOPLEFT", 0, 0)
	surface.top:SetPoint("TOPRIGHT", region, "TOPRIGHT", 0, 0)
end

local function PaintSurface(surface, opacity)
	local settings, r, g, b = Meter.db.profile, LUIm:GetAccent()
	surface.body:SetOpacity(opacity)
	surface.body:Show()
	surface.top:SetShown(settings.neon == "top" or settings.neon == "both")
	surface.bottom:SetShown(settings.neon == "bottom" or settings.neon == "both")
	surface.top:SetColor(r, g, b)
	surface.bottom:SetColor(r, g, b)
end

local function HideSurface(surface)
	surface.body:Hide()
	surface.top:Hide()
	surface.bottom:Hide()
end

local function CreateSurfaces(window)
	local frame, header = window.frame, window.frame.Header
	window.surface = CreateSurface(window.content)
	window.surface.body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, 0)
	window.surface.body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	window.whole = LUIm:CreatePanel(window.content)
	window.whole:SetAllPoints(frame)
	window.head = LUIm:CreatePanel(frame)
	window.head:SetPoint("TOPLEFT", header, "TOPLEFT", 0, 0)
	window.head:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0)
	if window.source then
		window.sourceSurface = CreateSurface(window.source)
		window.sourceSurface.body:SetPoint("TOPLEFT", window.source, "TOPLEFT", SOURCE_X, -SOURCE_Y)
		window.sourceSurface.body:SetPoint("BOTTOMRIGHT", window.source, "BOTTOMRIGHT", -SOURCE_X, SOURCE_Y)
		PlaceTop(window.sourceSurface, window.sourceSurface.body)
	end
end

-- The game never shows these again by itself, it only changes how see-through they are.
local function SetTexturesShown(window, shown)
	window.frame.Header:SetShown(shown)
	window.content.Background:SetShown(shown)
	if window.source and window.source.Background then window.source.Background:SetShown(shown) end
end

-- ####################################################################################################################
-- ##### Title ########################################################################################################
-- ####################################################################################################################

local owners = {} ---@type table<Frame, LUImMeterWindow>

local function IsMenuOpen(window)
	for _, name in ipairs(MENUS) do
		local menu = window.frame[name]
		if menu and type(menu.IsMenuOpen) == "function" and menu:IsMenuOpen() then return true end
	end
	return false
end

-- Nothing moves when the title comes: its place stays free, and the panel reaches up behind it. Of a minimized window it is all there is, and
-- a window that the player took the mouse away from could not bring it any more.
local function UpdateTitle(window)
	local frame, minimized = window.frame, not window.content:IsShown()
	local shown = not window.taken or minimized or window.hovered or Meter.db.profile.title == "always"
		or type(frame.IsNonInteractive) == "function" and frame:IsNonInteractive() or IsMenuOpen(window)
	for _, name in ipairs(TITLE) do
		if frame[name] then frame[name]:SetAlpha(shown and 1 or 0) end
	end
	if not window.surface then return end
	window.whole:SetAlpha(shown and 1 or 0)
	window.surface.body:SetAlpha(shown and 0 or 1)
	window.head:SetShown(window.taken and minimized or false)
end

local function OnEnter(piece)
	local window = owners[piece]
	if window.hovered then return end
	window.hovered = true
	if window.taken then UpdateTitle(window) end
end

-- From one piece to the next the mouse stays over the window. Where the window is can be secret, then the next piece brings the title back.
local function OnLeave(piece)
	local window = owners[piece]
	local over = window.frame:IsMouseOver()
	if not issecretvalue(over) and over then return end
	window.hovered = false
	if window.taken then UpdateTitle(window) end
end

--- Let a piece of the window bring the title while the mouse is over it.
---@param window LUImMeterWindow
---@param piece Frame?
function Meter:WatchMouse(window, piece)
	if not piece or owners[piece] then return end
	owners[piece] = window
	piece:HookScript("OnEnter", OnEnter)
	piece:HookScript("OnLeave", OnLeave)
end

local function WatchTitle(window)
	local frame, content = window.frame, window.content
	local bar = content.ScrollBar
	local track = bar and bar.Track
	Meter:WatchMouse(window, frame)
	for _, name in ipairs(TITLE) do
		if name ~= "SessionTimer" then Meter:WatchMouse(window, frame[name]) end
	end
	-- Only what takes the mouse in the game, so that nothing covers the window that did not before.
	for _, piece in pairs({content.ResizeButton, track, track and track.Thumb, bar and bar.Back, bar and bar.Forward}) do
		Meter:WatchMouse(window, piece)
	end
	-- The game itself looks whether the mouse is still there, once it was over the window.
	if type(frame.SetOnUpdateReason) == "function" then
		hooksecurefunc(frame, "SetOnUpdateReason", function(_, reason, enabled)
			if reason == "MouseOver" and not enabled and window.hovered then OnLeave(frame) end
		end)
	end
	for _, name in ipairs(MENUS) do
		if frame[name] and type(frame[name].OnMenuClosed) == "function" then
			hooksecurefunc(frame[name], "OnMenuClosed", function()
				if window.taken then OnLeave(frame) end
			end)
		end
	end
	for _, method in ipairs({"SetMinimized", "SetNonInteractive"}) do
		if type(frame[method]) == "function" then
			hooksecurefunc(frame, method, function()
				if window.taken then UpdateTitle(window) end
			end)
		end
	end
end

-- ####################################################################################################################
-- ##### Windows ######################################################################################################
-- ####################################################################################################################

local function ForEachText(window, func)
	local frame = window.frame
	func(frame.SessionTimer)
	func(frame.DamageMeterTypeDropdown and frame.DamageMeterTypeDropdown.TypeName)
	func(frame.SessionDropdown and frame.SessionDropdown.SessionName)
	func(window.content.NotActive)
end

local function TakeTitleFont(text)
	if not text then return end
	Meter:TakeFont(text, Meter.db.profile.titleSize)
	text:SetTextColor(1, 1, 1)
end

local function TakeWindow(window)
	if not window.surface then CreateSurfaces(window) end
	window.taken = true
	SetTexturesShown(window, false)
	local settings = Meter.db.profile
	PlaceTop(window.surface, settings.title == "always" and window.whole or window.surface.body)
	PaintSurface(window.surface, settings.opacity)
	window.whole:SetOpacity(settings.opacity)
	window.whole:Show()
	window.head:SetOpacity(settings.opacity)
	if window.sourceSurface then PaintSurface(window.sourceSurface, max(settings.opacity, SOURCE_OPACITY)) end
	ForEachText(window, TakeTitleFont)
	UpdateTitle(window)
end

local function GiveWindowBack(window)
	window.taken = false
	HideSurface(window.surface)
	window.whole:Hide()
	if window.sourceSurface then HideSurface(window.sourceSurface) end
	SetTexturesShown(window, true)
	ForEachText(window, function(text) Meter:GiveFontBack(text) end)
	UpdateTitle(window)
end

local function AddWindow(index, frame)
	local content = frame.MinimizeContainer
	if not (frame.Header and content and content.Background and content.ScrollBox) then return end
	local window = {frame = frame, content = content, source = content.SourceWindow}
	Meter.windows[index] = window
	WatchTitle(window)
	Meter:WatchEntries(window)
end

--- Bring everything up to date, or give it back when the module is off. Nothing here is protected, so this works in combat too.
function Meter:Update()
	local meter = _G.DamageMeter
	if not meter or type(meter.GetSessionWindow) ~= "function" then return end
	if self.enabled then
		for index = 1, max(type(meter.GetMaxSessionWindowCount) == "function" and meter:GetMaxSessionWindowCount() or 1, 1) do
			local frame = meter:GetSessionWindow(index)
			if frame and not self.windows[index] then AddWindow(index, frame) end
		end
	end
	for _, window in pairs(self.windows) do
		if self.enabled then TakeWindow(window) elseif window.taken then GiveWindowBack(window) end
	end
	self:UpdateEntries()
end

-- ####################################################################################################################
-- ##### Module #######################################################################################################
-- ####################################################################################################################

local hooked = false

-- The game makes the second and the third window when the player asks for them.
local function Watch()
	local meter = _G.DamageMeter
	if hooked or not meter then return end
	hooked = true
	local function Follow(method, func)
		if type(meter[method]) ~= "function" then return end
		hooksecurefunc(meter, method, function()
			if Meter.enabled then Meter[func](Meter) end
		end)
	end
	Follow("SetupSessionWindow", "Update")
	-- Set in the Edit Mode. The entries that are already there only hear of the text.
	Follow("OnBarHeightChanged", "UpdateEntries")
	Follow("OnTextScaleChanged", "UpdateEntries")
end

function Meter:OnAddonLoaded(_, name)
	if name ~= "Blizzard_DamageMeter" then return end
	Watch()
	self:Update()
end

function Meter:OnEnable()
	Watch()
	if not hooked then self:RegisterEvent("ADDON_LOADED", "OnAddonLoaded") end
	LUIm.RegisterCallback(self, "ColorsChanged", "Update")
	self:Update()
	self:CheckLayout()
end

function Meter:OnDisable() self:Update() end
function Meter:OnProfileChanged() self:Update() end
