--- The tabs of the chat windows, and the buttons beside them. The game fades its tabs in while the mouse is over the chat and out again
--- later, but never fully, and a tab with a new whisper stays bright. LUIm listens to that and makes tabs, panel and buttons follow: what
--- is faint in the game is gone here. So nothing has to look for the mouse, and nothing comes back while the windows are hidden.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local Chat = LUIm:GetModule("Chat") ---@type LUImChat

local hooksecurefunc, ipairs, max, min, next, pairs = hooksecurefunc, ipairs, math.max, math.min, next, pairs
local type, unpack = type, unpack

local LINE_HEIGHT, LINE_BOTTOM, LINE_SIDE = 2, 3, 8
local QUIET = 0.75 -- how bright the name of a tab is that is not chosen

-- Parts of a tab the game never shows again by itself, and the ones it shows for the chosen tab.
local TEXTURES = {"Left", "Middle", "Right", "HighlightLeft", "HighlightMiddle", "HighlightRight"}
local CHOSEN_TEXTURES = {"ActiveLeft", "ActiveMiddle", "ActiveRight"}

local byTab = {} ---@type table<Button, LUImChatWindow>

local setting = false -- an alpha is set here, not by the game

local function SetAlpha(region, alpha)
	setting = true
	region:SetAlpha(alpha)
	setting = false
end

local function GetSelected()
	local dock = _G.GENERAL_CHAT_DOCK
	return dock and type(_G.FCFDock_GetSelectedWindow) == "function" and _G.FCFDock_GetSelectedWindow(dock) or nil
end

-- A window that stands alone has one tab, which is always the chosen one.
local function IsChosen(window) return not window.frame.isDocked or window.frame == GetSelected() end

-- ####################################################################################################################
-- ##### Look #########################################################################################################
-- ####################################################################################################################

local function PlaceLine(line, tab)
	line:ClearAllPoints()
	line:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", LINE_SIDE, LINE_BOTTOM)
	line:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -LINE_SIDE, LINE_BOTTOM)
	line:SetHeight(LINE_HEIGHT)
end

-- What blinks when there is something new. Its color comes from the game: orange, or the one of the whisper.
local function TakeGlow(window)
	local glow = window.tab.glow
	if not glow or window.glow then return end
	local saved = {texture = glow:GetTexture(), points = {}}
	for i = 1, glow:GetNumPoints() do saved.points[i] = {glow:GetPoint(i)} end
	window.glow = saved
	glow:SetColorTexture(1, 1, 1)
	PlaceLine(glow, window.tab)
end

local function GiveGlowBack(window)
	local glow, saved = window.tab.glow, window.glow
	if not saved then return end
	window.glow = nil
	glow:SetTexture(saved.texture)
	glow:ClearAllPoints()
	for _, point in ipairs(saved.points) do glow:SetPoint(unpack(point)) end
	glow:SetHeight(0) -- as high as its picture again
end

local function SetTexturesShown(tab, names, shown)
	for _, name in ipairs(names) do
		if tab[name] then tab[name]:SetShown(shown) end
	end
end

-- Runs after the game has colored a tab, too. The name of a whisper keeps its color.
local function PaintTab(window, chosen)
	local tab = window.tab
	SetTexturesShown(tab, CHOSEN_TEXTURES, false)
	window.line:SetShown(chosen)
	if tab.selectedColorTable or not tab.Text then return end
	local bright = chosen and 1 or QUIET
	tab.Text:SetTextColor(bright, bright, bright)
end

local function TakeTab(window)
	local tab = window.tab
	if not window.line then
		window.line, window.hover = tab:CreateTexture(nil, "ARTWORK"), tab:CreateTexture(nil, "HIGHLIGHT")
		PlaceLine(window.line, tab)
		PlaceLine(window.hover, tab)
		window.hover:SetColorTexture(1, 1, 1, 0.4)
	end
	window.tabTaken = true
	SetTexturesShown(tab, TEXTURES, false)
	TakeGlow(window)
	Chat:SetTextFont(window.tabFonts, tab.Text)
	window.line:SetColorTexture(LUIm:GetAccent())
	window.hover:Show()
	PaintTab(window, IsChosen(window))
end

local function GiveTabBack(window)
	local tab, chosen = window.tab, IsChosen(window)
	window.tabTaken = false
	window.line:Hide()
	window.hover:Hide()
	SetTexturesShown(tab, TEXTURES, true)
	SetTexturesShown(tab, CHOSEN_TEXTURES, chosen)
	GiveGlowBack(window)
	Chat:RestoreFonts(window.tabFonts)
	local color = tab.selectedColorTable or _G.NORMAL_FONT_COLOR
	if tab.Text and color then tab.Text:SetTextColor(color.r, color.g, color.b) end
	SetAlpha(tab, window.alpha)
end

---@param window LUImChatWindow
---@param wanted boolean
function Chat:UpdateTab(window, wanted)
	if wanted then TakeTab(window) elseif window.tabTaken then GiveTabBack(window) end
end

-- ####################################################################################################################
-- ##### Fading #######################################################################################################
-- ####################################################################################################################

-- What the game does with a tab: `over` is its alpha while the mouse is over the chat, `rest` the one without. They are the same for a tab
-- with something new.
local function ReadShare(window)
	local tools = _G.ChatFrameUtil
	local over, rest
	if tools and type(tools.GetTabAlphas) == "function" then over, rest = tools.GetTabAlphas(window.tab) end
	over, rest = over or 1, rest or 0.4
	window.alerting = over <= rest
	window.share = window.alerting and 1 or max(0, min(1, (window.alpha - rest) / (over - rest)))
end

local wanted, own = {}, {} -- buttons that follow the tabs: their alpha, and the one the game gave them

local function ShowButtons(button, share)
	if not wanted[button] then return end
	wanted[button] = share
	SetAlpha(button, share)
end

-- Whether the box to type into is in the place of the tabs now.
local function IsCovered(window) return window.typing and not Chat.db.profile.boxBelow or false end

-- `share` is how much of the tabs is shown. The box to type into takes their place.
local function ShowHead(window, share, typing)
	local shown = typing and 0 or share
	if window.tabTaken then SetAlpha(window.tab, window.frame.isDocked and 1 or shown) end
	Chat:SetPanelHead(window, window.tabTaken and shown or 0)
	if window.buttons then ShowButtons(window.buttons, share) end
end

local function UpdateDock()
	local dock, selected = _G.GENERAL_CHAT_DOCK, GetSelected()
	if not dock then return end
	local share, typing, taken = Chat.db.profile.keepTabs and 1 or 0, false, false
	for _, window in ipairs(Chat.windows) do
		if window.frame.isDocked then
			if window.alerting then share = 1 elseif window.frame == selected then share = max(share, window.share) end
			typing, taken = typing or IsCovered(window), taken or window.tabTaken
		end
	end
	for _, window in ipairs(Chat.windows) do
		if window.frame.isDocked then ShowHead(window, share, typing) end
	end
	-- The tabs are fully there, and fade with the frame that holds them.
	if taken then
		dock:SetAlpha(typing and 0 or share)
		Chat.dockTaken = true
	elseif Chat.dockTaken then
		dock:SetAlpha(1)
		Chat.dockTaken = false
	end
	local friends = _G.QuickJoinToastButton -- belongs to the screen, not to a window
	if friends then ShowButtons(friends, dock:IsShown() and share or 0) end
end

local function UpdateHead(window)
	if window.frame.isDocked then return UpdateDock() end
	ShowHead(window, Chat.db.profile.keepTabs and 1 or window.share, IsCovered(window))
end

--- Show the tabs, their part of the panels and the buttons as they have to be now.
---@param window LUImChatWindow? @ all without it
function Chat:UpdateHeads(window)
	if window then return UpdateHead(window) end
	for _, each in ipairs(self.windows) do
		ReadShare(each)
		if not each.frame.isDocked then UpdateHead(each) end
	end
	UpdateDock()
end

-- The game fades with this many times a second, but only when the mouse comes or goes. With every other change of a tab it calls it too.
local function OnTabAlpha(tab, alpha)
	local window = byTab[tab]
	if setting or not window then return end
	window.alpha = alpha
	if not window.tabTaken then return end
	local alerting = window.alerting
	ReadShare(window)
	-- The docked ones fade together, so the chosen one is enough.
	if window.frame.isDocked and alerting == window.alerting and window.frame ~= GetSelected() then return SetAlpha(tab, 1) end
	UpdateHead(window)
end

---@param window LUImChatWindow
function Chat:WatchTab(window)
	local tab = window.tab
	byTab[tab], window.tabFonts, window.alpha = window, {}, tab:GetAlpha()
	hooksecurefunc(tab, "SetAlpha", OnTabAlpha)
end

--- What is needed once for all windows.
function Chat:WatchTabs()
	if type(_G.FCFTab_UpdateColors) == "function" then
		hooksecurefunc("FCFTab_UpdateColors", function(tab, chosen)
			local window = byTab[tab]
			if window and window.tabTaken then PaintTab(window, chosen and true or false) end
		end)
	end
	local dock = _G.GENERAL_CHAT_DOCK
	if dock then
		-- The switch in the dock of LUIm hides it with the windows.
		local function OnChange()
			if Chat.enabled then UpdateDock() end
		end
		dock:HookScript("OnShow", OnChange)
		dock:HookScript("OnHide", OnChange)
	end
end

-- ####################################################################################################################
-- ##### Buttons ######################################################################################################
-- ####################################################################################################################

local watched = {}

local function OnButtonAlpha(button, alpha)
	if setting then return end
	own[button] = alpha
	if wanted[button] then SetAlpha(button, wanted[button]) end
end

local function TakeButtons(button)
	if not watched[button] then
		watched[button], own[button] = true, button:GetAlpha()
		hooksecurefunc(button, "SetAlpha", OnButtonAlpha)
	end
	wanted[button] = wanted[button] or 1
end

-- What pops up beside the button for friends has to be seen without the mouse.
local function KeepToasts(kept)
	local friends = _G.QuickJoinToastButton
	for _, name in ipairs({"Toast", "Toast2"}) do
		local toast = friends and friends[name]
		if toast and toast.SetIgnoreParentAlpha then toast:SetIgnoreParentAlpha(kept) end
	end
end

--- Let the buttons beside the chat come and go with the tabs, or give them back.
---@param follow boolean
function Chat:UpdateButtons(follow)
	if follow then
		for _, window in ipairs(self.windows) do
			window.buttons = window.frame.buttonFrame
			if window.buttons then TakeButtons(window.buttons) end
		end
		if _G.QuickJoinToastButton then TakeButtons(_G.QuickJoinToastButton) end
		KeepToasts(true)
	elseif next(wanted) then
		for button in pairs(wanted) do
			wanted[button] = nil
			SetAlpha(button, own[button])
		end
		KeepToasts(false)
	end
end
