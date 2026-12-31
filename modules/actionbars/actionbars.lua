--- LUIm's own action bars: settings, the bars with their buttons, paging, keys, and the bars of the game, which are put away while these are on.
--- look.lua draws the buttons, glow.lua lights up procs, pet.lua has the bars of the pet and of stances, leave.lua the button to land early or to leave a vehicle, options.lua the pages.
---
--- The buttons are those of LibActionButton-1.0, the library Bartender4 uses too: it copes with secret cooldowns and with everything else a button shows.
--- Everything here is protected, so it is only changed outside of fights: see Bars:Update().
---
--- Bar numbers are those of the game and of Bartender4: bar n has the action slots from (n - 1) * 12 + 1 on, so spells stay where the player put them.
--- Keys are those of the game, and those the player gave the same button in Bartender4: both are bindings of the game, which are only read.
---
--- With another addon for action bars turned on, nothing is made here.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local CreateFrame, floor, ipairs, max, min, select = CreateFrame, math.floor, ipairs, math.max, math.min, select
local KeepOnScreen = LUIm.KeepOnScreen

local BUTTON, SMALL_BUTTON = 45, 30
local PER_BAR = 12

--- In the order of the settings. 11 and 12 are pages the game uses by itself.
local IDS = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 13, 14, 15}

-- The bindings of the game for the bars that have some.
local GAME_KEYS = {
	[1] = "ACTIONBUTTON", [3] = "MULTIACTIONBAR3BUTTON", [4] = "MULTIACTIONBAR4BUTTON", [5] = "MULTIACTIONBAR2BUTTON",
	[6] = "MULTIACTIONBAR1BUTTON", [13] = "MULTIACTIONBAR5BUTTON", [14] = "MULTIACTIONBAR6BUTTON", [15] = "MULTIACTIONBAR7BUTTON",
}

-- point: of the bar and of the screen. x, y: from there. perRow: buttons beside each other.
local function Bar(point, x, y, perRow, more)
	local bar = {enabled = true, point = point, x = x, y = y, buttons = PER_BAR, perRow = perRow, scale = 1, mouseOnly = false}
	for key, value in pairs(more or {}) do bar[key] = value end
	return bar
end
local function Unused(y) return Bar("CENTER", 0, y, PER_BAR, {enabled = false}) end

-- As the installer arranges the bars of Bartender4 with "Rows and columns": three rows in the middle, three columns at the right edge.
local COLUMN = 0.89
local DEFAULTS = {
	bar1 = Bar("BOTTOM", 0, 5, 12), bar6 = Bar("BOTTOM", 0, 55, 12), bar5 = Bar("BOTTOM", 0, 105, 12),
	bar13 = Bar("TOPRIGHT", -94, -302, 1, {scale = COLUMN}), bar3 = Bar("TOPRIGHT", -50, -302, 1, {scale = COLUMN}),
	bar4 = Bar("TOPRIGHT", -5, -302, 1, {scale = COLUMN}),
	bar2 = Unused(-150), bar7 = Unused(-100), bar8 = Unused(-50), bar9 = Unused(0), bar10 = Unused(50), bar14 = Unused(100), bar15 = Unused(150),
	pet = Bar("BOTTOM", -387, 5, 5, {buttons = 10}), stance = Bar("BOTTOM", 387, 5, 5, {buttons = 10}),
}

local COMPACT = 0.75
local function Compact(point, x, y, perRow, scale) return {point = point, x = x, y = y, perRow = perRow, scale = scale or COMPACT} end

local Range = LUIm.Sharing.Range

---@class LUImActionBars : LUImModule
---@field bars table<string, LUImActionBar> @ by the key of their settings
local Bars = LUIm:NewModule("ActionBars", {
	title = L["Action Bars"], desc = L["Bars for spells, items and macros, of LUIm itself, in place of those of the game or of Bartender4."],
	enabled = false,
	defaults = {profile = {
		locked = true, spacing = 5, showEmpty = false, hotkeys = true, macroNames = true, tooltips = true,
		bars = DEFAULTS, leave = {point = "BOTTOM", x = 320, y = 80}, -- beside the rows, above the bar of stances
	}},
	sharing = {spacing = Range(0, 20), buttons = Range(1, 12), perRow = Range(1, 12)},
	layouts = {compact = {leave = {x = 245, y = 60}, bars = {
		bar1 = Compact("BOTTOM", 0, 5, 12), bar6 = Compact("BOTTOM", 0, 43, 12), bar5 = Compact("BOTTOM", 0, 81, 4),
		bar13 = Compact("BOTTOMRIGHT", -100, 310, 1, 0.95), bar3 = Compact("BOTTOMRIGHT", -52, 310, 1, 0.95),
		bar4 = Compact("BOTTOMRIGHT", -5, 310, 1, 0.95),
		pet = Compact("BOTTOM", -291, 5, 5), stance = Compact("BOTTOM", 291, 5, 5),
	}}},
	options = function(self) return self:CreateSections() end,
})

Bars.IDS, Bars.bars = IDS, {}

-- ####################################################################################################################
-- ##### Places #######################################################################################################
-- ####################################################################################################################

--- How large a bar is in its own units.
---@param settings table @ of the module
---@param key string @ of the bar
---@param count number? @ buttons, if not the ones of the settings
---@return number width, number height
function Bars.GetSize(settings, key, count)
	local bar = settings.bars[key]
	local button = (key == "pet" or key == "stance") and SMALL_BUTTON or BUTTON
	count = count or bar.buttons
	local columns = max(1, min(bar.perRow, count))
	local rows = max(1, math.ceil(count / columns))
	return columns * (button + settings.spacing) - settings.spacing, rows * (button + settings.spacing) - settings.spacing
end

--- Where a bar is on the screen, in units of UIParent from the bottom left.
---@return number left, number bottom, number right, number top
function Bars.GetArea(settings, key, count)
	local bar = settings.bars[key]
	local width, height = Bars.GetSize(settings, key, count)
	width, height = width * bar.scale, height * bar.scale
	local x, y = KeepOnScreen(bar.point, bar.x, bar.y, width, height)
	local fromLeft, fromBottom = LUIm.GetFractions(bar.point)
	local left, bottom = fromLeft * (UIParent:GetWidth() - width) + x, fromBottom * (UIParent:GetHeight() - height) + y
	return left, bottom, left + width, bottom + height
end

--- Put a frame where its bar is. Outside of combat only.
function Bars.Place(header)
	local settings = Bars.db.profile
	local bar = settings.bars[header.key]
	local width, height = Bars.GetSize(settings, header.key, header.count)
	local x, y = KeepOnScreen(bar.point, bar.x, bar.y, width * bar.scale, height * bar.scale)
	header:SetScale(bar.scale)
	header:SetSize(width, height)
	header:ClearAllPoints()
	header:SetPoint(bar.point, UIParent, bar.point, x / bar.scale, y / bar.scale)
	local columns = max(1, min(bar.perRow, header.count))
	for i, button in ipairs(header.buttons) do
		button:ClearAllPoints()
		if i <= header.count then
			local step = button:GetWidth() + settings.spacing
			button:SetPoint("TOPLEFT", header, "TOPLEFT", (i - 1) % columns * step, -floor((i - 1) / columns) * step)
		end
	end
end

-- ####################################################################################################################
-- ##### A Bar ########################################################################################################
-- ####################################################################################################################

-- A flyout of spells belongs to its button, but lies outside of the bar.
local function HasFlyoutOpen(header)
	local library = LibStub("LibActionButton-1.0", true)
	local flyout = library and library:GetSpellFlyoutFrame()
	local owner = flyout and flyout:IsShown() and flyout:GetParent()
	return owner ~= nil and owner ~= false and owner.header == header
end

local function IsShownByFade(header)
	return not Bars.db.profile.bars[header.key].mouseOnly or not Bars.db.profile.locked or Bars.dragging or header:IsMouseOver()
		or HasFlyoutOpen(header)
end

--- A bar with "mouseOnly" is only seen under the mouse. Its opacity is no protected matter, so this works in fights.
function Bars.Fade(header) header:SetAlpha(IsShownByFade(header) and 1 or 0) end

local function OnLeaveButton(button)
	local header = button.header
	-- The mouse may be on its way to the next button.
	C_Timer.After(0.2, function() Bars.Fade(header) end)
end

local function OnEnterButton(button) button.header:SetAlpha(1) end

--- Make a button of a bar fade with it.
function Bars.Watch(button, header)
	button.header = header
	button:HookScript("OnEnter", OnEnterButton)
	button:HookScript("OnLeave", OnLeaveButton)
end

local holder

--- The frame all bars are in. While the game shows its bar for vehicles, which has a look of its own, LUIm's are away: a frame on that bar, which the
--- game shows and hides with it, does the same the other way round to this one, also in fights. A vehicle without such a look uses the first bar.
function Bars.GetHolder()
	if holder then return holder end
	holder = CreateFrame("Frame", "LUImActionBarHolder", UIParent, "SecureHandlerBaseTemplate")
	holder:SetAllPoints(UIParent)
	local game = _G.OverrideActionBar
	if game then
		local watcher = CreateFrame("Frame", "LUImActionBarWatcher", game, "SecureHandlerShowHideTemplate")
		watcher:SetFrameRef("holder", holder)
		watcher:SetAttribute("_onshow", [[ self:GetFrameRef("holder"):Hide() ]])
		watcher:SetAttribute("_onhide", [[ self:GetFrameRef("holder"):Show() ]])
		holder:SetShown(not game:IsShown())
	end
	return holder
end

-- The flyout is made with the first button, and tells nobody else that it closed.
local hooked
local function WatchFlyout(library)
	local flyout = not hooked and library:GetSpellFlyoutFrame()
	if not flyout then return end
	hooked = true
	local function Fade()
		for _, header in pairs(Bars.bars) do Bars.Fade(header) end
	end
	flyout:HookScript("OnShow", Fade)
	flyout:HookScript("OnHide", Fade)
end

--- The frame of a bar, which the buttons belong to.
---@class LUImActionBar : Frame
---@field key string
---@field count number @ buttons in use
---@field buttons table[]
function Bars.CreateHeader(key, name)
	local header = CreateFrame("Frame", "LUImActionBar" .. name, Bars.GetHolder(), "SecureHandlerStateTemplate")
	header:SetFrameStrata("MEDIUM")
	header:Hide()
	header.key, header.count, header.buttons = key, 0, {}
	header.mover = LUIm:CreateMover(header, function()
		local bar = Bars.db.profile.bars[key]
		local width, height = Bars.GetSize(Bars.db.profile, key, header.count)
		return KeepOnScreen(bar.point, bar.x, bar.y, width * bar.scale, height * bar.scale)
	end, function(x, y)
		local bar = Bars.db.profile.bars[key]
		local width, height = Bars.GetSize(Bars.db.profile, key, header.count)
		x, y = KeepOnScreen(bar.point, x, y, width * bar.scale, height * bar.scale)
		bar.x, bar.y = floor(x + 0.5), floor(y + 0.5)
		Bars.Place(header)
	end)
	Bars.bars[key] = header
	return header
end

--- Place a bar and show it under a condition of the game, or never.
---@param header LUImActionBar
---@param condition string @ for a state driver of visibility
function Bars.Show(header, condition)
	local settings = Bars.db.profile
	local unlocked = not settings.locked
	Bars.Place(header)
	UnregisterStateDriver(header, "visibility")
	if settings.bars[header.key].enabled and header.count > 0 then
		RegisterStateDriver(header, "visibility", unlocked and "show" or condition)
	else
		header:Hide()
	end
	header.mover:Update(unlocked)
	Bars.Fade(header)
end

-- ####################################################################################################################
-- ##### Action Buttons ###############################################################################################
-- ####################################################################################################################

local PAGE = [[
	if newstate == "override" then
		if HasVehicleActionBar() then
			newstate = GetVehicleBarIndex()
		elseif HasOverrideActionBar() then
			newstate = GetOverrideBarIndex()
		elseif HasTempShapeshiftActionBar() then
			newstate = GetTempShapeshiftBarIndex()
		elseif HasBonusActionBar() then
			newstate = GetBonusBarIndex()
		else
			return -- a vehicle without a bar of its own
		end
	end
	self:SetAttribute("state", newstate)
	control:ChildUpdate("state", newstate)
]]
-- The first that fits counts. The bonus bars are those of forms, stances and stealth, which the game has on the pages from 7 on.
local PAGES = "[overridebar][possessbar][shapeshift][vehicleui] override; [bar:2] 2; [bar:3] 3; [bar:4] 4; [bar:5] 5; [bar:6] 6; "
	.. "[bonusbar:5] 11; [bonusbar:1] 7; [bonusbar:2] 8; [bonusbar:3] 9; [bonusbar:4] 10; 1"
Bars.PAGES = PAGES
local LAST_PAGE = 18

local SHORT = {{"SHIFT%-", "s"}, {"CTRL%-", "c"}, {"ALT%-", "a"}, {"META%-", "m"}, {"MOUSEWHEELUP", "WU"}, {"MOUSEWHEELDOWN", "WD"}, {"BUTTON", "M"}, {"NUMPAD", "N"}}

--- A key as short as it fits on a button.
function Bars.ShortKey(key)
	if not key then return end
	for _, rule in ipairs(SHORT) do key = key:gsub(rule[1], rule[2]) end
	return key
end

-- The bindings that press a button: one of the game, and one the player made in Bartender4.
local function GetBindings(id, i)
	local game = GAME_KEYS[id]
	return game and game .. i or nil, ("CLICK BT4Button%d:Keybind"):format((id - 1) * PER_BAR + i)
end

-- Instead of the one of the library, which knows one binding only.
local function GetHotkey(button)
	local own, other = GetBindings(button.bar, button.id)
	return Bars.ShortKey(own and GetBindingKey(own) or GetBindingKey(other))
end

local function CreateButtons(library, header, id)
	for i = 1, PER_BAR do
		local button = library:CreateButton(i, "LUImActionButton" .. ((id - 1) * PER_BAR + i), header)
		button.bar, button.id = id, i
		if id == 1 then
			for page = 1, LAST_PAGE do button:SetState(page, "action", (page - 1) * PER_BAR + i) end
			button:SetState(0, "action", i)
		else
			button:SetState(0, "action", (id - 1) * PER_BAR + i)
		end
		button.GetHotkey = GetHotkey
		-- The game's settings for casting on oneself, the focus and what is under the mouse.
		button:SetAttribute("checkselfcast", true)
		button:SetAttribute("checkfocuscast", true)
		button:SetAttribute("checkmouseovercast", true)
		Bars.Look.Apply(button, BUTTON)
		Bars.Watch(button, header)
		header.buttons[i] = button
	end
	if id == 1 then header:SetAttribute("_onstate-page", PAGE) end
end

local function GetConfig(id, i)
	local settings = Bars.db.profile
	return {
		tooltip = settings.tooltips and "enabled" or "disabled",
		showGrid = settings.showEmpty,
		hideElements = {hotkey = not settings.hotkeys, macro = not settings.macroNames},
		keyBoundTarget = GAME_KEYS[id] and GAME_KEYS[id] .. i or false,
		keyBoundClickButton = "Keybind",
		actionButtonUI = true,
	}
end

-- The library would set a font by itself, and stop at a file that does not load. So it keeps the font of the game, and this follows.
local function SetFonts(button)
	LUIm.SetFont(button.HotKey, 13, "OUTLINE")
	LUIm.SetFont(button.Count, 15, "OUTLINE")
	LUIm.SetFont(button.Name, 10, "OUTLINE")
end

local function ArrangeActionBar(library, id)
	local key = "bar" .. id
	local settings = Bars.db.profile
	local bar = settings.bars[key]
	local header = Bars.bars[key]
	if not header then
		if not bar.enabled then return end
		header = Bars.CreateHeader(key, id)
		CreateButtons(library, header, id)
	end
	header.count = bar.enabled and bar.buttons or 0
	local locked = GetCVarBool("lockActionBars")
	for i, button in ipairs(header.buttons) do
		button:SetAttribute("buttonlock", locked)
		button:SetShown(i <= header.count)
		button:UpdateConfig(GetConfig(id, i))
		SetFonts(button)
		Bars.Look.Apply(button, BUTTON)
	end
	if id == 1 then
		UnregisterStateDriver(header, "page")
		header:SetAttribute("state-page", "0")
		if bar.enabled then RegisterStateDriver(header, "page", PAGES) end
	end
	Bars.Show(header, "[petbattle] hide; show")
end

-- ####################################################################################################################
-- ##### Keys #########################################################################################################
-- ####################################################################################################################

local function Bind(header, button, click, ...)
	for i = 1, select("#", ...) do
		local key = select(i, ...)
		if key and key ~= "" then SetOverrideBindingClick(header, false, key, button:GetName(), click) end
	end
end

local function BindBar(header)
	ClearOverrideBindings(header)
	local bar = Bars.db.profile.bars[header.key]
	-- In a pet battle the keys are those of the battle.
	if not Bars.enabled or not bar.enabled or Bars.petBattle then return end
	for i = 1, header.count do
		local button = header.buttons[i]
		if header.key == "pet" or header.key == "stance" then
			local game, other = Bars.GetSmallBindings(header.key, i)
			Bind(header, button, "LeftButton", GetBindingKey(game))
			Bind(header, button, "LeftButton", GetBindingKey(other))
		else
			local game, other = GetBindings(button.bar, i)
			if game then Bind(header, button, "Keybind", GetBindingKey(game)) end
			Bind(header, button, "Keybind", GetBindingKey(other))
		end
	end
end

local function BindAll()
	for _, header in pairs(Bars.bars) do BindBar(header) end
end

function Bars:UpdateKeys() LUIm:RunOutOfCombat(BindAll) end

-- ####################################################################################################################
-- ##### The Bars of the Game #########################################################################################
-- ####################################################################################################################

local GAME_BARS = {
	"MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7",
	"StanceBar", "PetActionBar", "PossessActionBar",
	-- The bags of the game at the bar. Bartender4 puts them away too; LUIm has them on the dock.
	"BagsBar",
}
local hider

-- They are only hung away, not emptied: nothing of the game is written to. A /reload brings them back after the module is turned off.
local function HideGameBars()
	if hider then return end
	hider = CreateFrame("Frame")
	hider:Hide()
	for _, name in ipairs(GAME_BARS) do
		local frame = _G[name]
		if frame then
			-- The Edit Mode replaces Hide, and calling that one from here would taint it.
			if frame.HideBase then frame:HideBase() else frame:Hide() end
			frame:SetParent(hider)
		end
	end
end

--- Whether the bars of the game were put away, so that only a reload brings them back.
function Bars:HasHiddenGameBars() return hider ~= nil end

-- ####################################################################################################################
-- ##### Module #######################################################################################################
-- ####################################################################################################################

local OTHERS = {"Bartender4", "Dominos"}

--- The other addon for action bars that is on, if there is one.
---@return string?
function Bars.GetOtherAddon()
	for _, name in ipairs(OTHERS) do
		if _G.C_AddOns.IsAddOnLoaded(name) then return name end
	end
end

--- Why there are no bars although the module is on, or nil.
---@return string?
function Bars.GetProblem()
	local other = Bars.GetOtherAddon()
	if other then return L["%s is turned on and has the action bars. Turn it off in the list of addons to use those of LUIm."]:format(other) end
	if not LibStub("LibActionButton-1.0", true) then return L["The library for action buttons is missing."] end
end

local function OnButtonUpdate(_, button)
	if button.header and button.header.key and button.header.key:find("^bar") then Bars.UpdateGlow(button) end
end

local waiting, told = false, false

-- Runs outside of combat only, where the module may be off again by now.
local function Arrange()
	local self = Bars
	waiting = false
	if not self.enabled then
		for _, header in pairs(self.bars) do
			UnregisterStateDriver(header, "visibility")
			UnregisterStateDriver(header, "page")
			ClearOverrideBindings(header)
			header:Hide()
		end
		self:UpdateLeave()
		return
	end
	local problem = self.GetProblem()
	if problem then
		if not told then LUIm:Print(problem) end
		told = true
		return
	end
	local library = LibStub("LibActionButton-1.0")
	HideGameBars()
	for _, id in ipairs(IDS) do ArrangeActionBar(library, id) end
	WatchFlyout(library)
	library.RegisterCallback(self, "OnButtonUpdate", OnButtonUpdate)
	self:UpdateGlows()
	LUIm.Call(self.ArrangeSmallBars)
	LUIm.Call(self.ArrangeLeave, self)
	BindAll()
end

--- Bring everything up to date, after the fight if there is one.
function Bars:Update()
	if waiting then return end
	waiting = true
	LUIm:RunOutOfCombat(Arrange)
end

function Bars:OnGrid(event)
	self.dragging = event == "ACTIONBAR_SHOWGRID"
	for _, header in pairs(self.bars) do self.Fade(header) end
end

function Bars:OnPetBattle(event)
	self.petBattle = event == "PET_BATTLE_OPENING_START"
	self:UpdateKeys()
end

-- A bar cannot be moved in a fight.
function Bars:OnFight(event)
	for _, header in pairs(self.bars) do header.mover:Update(not self.db.profile.locked, event) end
end

function Bars:OnCVar(_, name)
	if name == "lockActionBars" then self:Update() end
end

function Bars:OnEnable()
	self:RegisterEvent("UPDATE_BINDINGS", "UpdateKeys")
	for _, event in ipairs({"UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "PLAYER_ENTERING_WORLD"}) do self:RegisterEvent(event, "Update") end
	self:RegisterEvent("CVAR_UPDATE", "OnCVar")
	self:RegisterEvent("PLAYER_REGEN_DISABLED", "OnFight")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", "OnFight")
	self:RegisterEvent("ACTIONBAR_SHOWGRID", "OnGrid")
	self:RegisterEvent("ACTIONBAR_HIDEGRID", "OnGrid")
	self:RegisterEvent("PET_BATTLE_OPENING_START", "OnPetBattle")
	self:RegisterEvent("PET_BATTLE_CLOSE", "OnPetBattle")
	for _, name in ipairs({"ColorsChanged", "IconsChanged"}) do LUIm.RegisterCallback(self, name, "Update") end
	self:EnableSmallBars()
	self:EnableLeave()
	self:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "UpdateGlows")
	self:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", "UpdateGlows")
	self:Update()
end

function Bars:OnDisable()
	self.dragging = nil
	if hider then LUIm:Print(L["The action bars of the game come back after /reload."]) end
	self:Update()
end

function Bars:OnProfileChanged() self:Update() end
