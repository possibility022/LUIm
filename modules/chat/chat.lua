--- The chat windows of the game in the look of LUIm: one see-through panel behind each window and its tabs. What stands in the chat is the
--- work of the game and of the addon Prat; no message is ever read here. This file has the windows, the panel and the font, tabs.lua the
--- tabs and the buttons beside the chat, box.lua the box to type into, prat.lua says what Prat takes care of, options.lua has the settings.
---
--- The frames belong to the game, whose code for whispers and for sending goes through them. They are only changed with their own methods
--- and watched with secure hooks. What is known about them is kept here and never written on them.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local floor, hooksecurefunc, ipairs, pairs, select, type = math.floor, hooksecurefunc, ipairs, pairs, select, type

local SAVED_WINDOWS = _G.NUM_CHAT_WINDOWS or 10

---@class LUImChatWindow
---@field name string @ global name of the window
---@field frame Frame
---@field tab Button
---@field background Texture @ of the game: hidden, but it still marks the place
---@field box EditBox? @ what the player types into
---@field whole LUImPanel? @ behind text and tabs
---@field text LUImPanel? @ behind the text only
---@field hidden table<Texture, true> @ textures of the game that were hidden here
---@field font table? @ font and outline of the window before LUIm
---@field flags string? @ the outline as LUIm left it; another one was set by somebody else since
---@field fading boolean? @ whether old lines went before LUIm kept them
---@field typing boolean? @ the player types into its box
---@field share number @ how much of the tabs the game would show, 0 to 1

---@class LUImChat : LUImModule
---@field windows LUImChatWindow[]
local Chat = LUIm:NewModule("Chat", {
	title = L["Chat"], desc = L["The chat windows on one dark panel, with tabs that appear under the mouse."],
	defaults = {profile = {opacity = 0.3, boxOpacity = 0.7, font = "LUIm Noto Sans", outline = "", -- as the game has it, usually without one
		keepMessages = false, boxBelow = false, keepTabs = false, hideButtons = true}},
	sharing = {outline = LUIm.Sharing.OneOf("", "OUTLINE", "THICKOUTLINE")},
	options = function(self) return self:CreateSections() end,
})

Chat.HEAD_HEIGHT = 26 -- of the tabs, and of the box that takes their place
Chat.windows = {}

-- ####################################################################################################################
-- ##### Panel ########################################################################################################
-- ####################################################################################################################

-- The background of the game and its frame. When the player opens the settings of a window, the game only changes their color and how
-- see-through they are, and never shows them again. So they can stay hidden, and the setting of the window is not touched.
local function HideTextures(window)
	local function Hide(texture)
		if texture and texture:IsShown() then
			texture:Hide()
			window.hidden[texture] = true
		end
	end
	for _, name in ipairs(_G.CHAT_FRAME_TEXTURES or {}) do Hide(_G[window.name .. name]) end
	local filters = window.frame.CombatLogQuickButtonFrame -- the bar above the combat log
	if filters then Hide(_G[filters:GetName() .. "Texture"]) end
end

-- Both are children of the window, so they come and go with it, whoever shows or hides it.
local function CreatePanels(window)
	window.whole, window.text = LUIm:CreatePanel(window.frame), LUIm:CreatePanel(window.frame)
	window.text:SetAllPoints(window.background)
	window.whole:SetPoint("TOPLEFT", window.background, "TOPLEFT", 0, Chat.HEAD_HEIGHT)
	window.whole:SetPoint("BOTTOMRIGHT", window.background, "BOTTOMRIGHT", 0, 0)
end

local function UpdatePanel(window, wanted)
	if wanted then
		if not window.whole then CreatePanels(window) end
		HideTextures(window)
		local opacity = Chat.db.profile.opacity
		window.whole:SetOpacity(opacity)
		window.text:SetOpacity(opacity)
	else
		-- Prat hides them too and draws its own.
		if not Chat:IsLeftToPrat("background") then
			for texture in pairs(window.hidden) do texture:Show() end
		end
		window.hidden = {}
	end
	if window.whole then
		window.whole:SetShown(wanted)
		window.text:SetShown(wanted)
	end
end

--- Show the panel with its part behind the tabs, without it, or anything between.
---@param window LUImChatWindow
---@param share number @ 0 to 1
function Chat:SetPanelHead(window, share)
	if not window.whole then return end
	window.whole:SetAlpha(share)
	window.text:SetAlpha(1 - share)
end

-- ####################################################################################################################
-- ##### Font #########################################################################################################
-- ####################################################################################################################

--- Give a text of the game the font of the chat. Its size stays.
---@param fonts table @ what the texts had before, see Chat:RestoreFonts
---@param text FontString|EditBox?
function Chat:SetTextFont(fonts, text)
	if not text then return end
	local file, size, flags = text:GetFont()
	if not file then return end
	fonts[text] = fonts[text] or {file, size, flags}
	LUIm.SetFont(text, size, flags, self.db.profile.font)
end

---@param fonts table
function Chat:RestoreFonts(fonts)
	for text, font in pairs(fonts) do
		text:SetFont(font[1], font[2], font[3] or "")
		fonts[text] = nil
	end
end

-- The game keeps the font when the player chooses another size, so the size is always the one of the game.
local function UpdateFont(window, wanted)
	local frame = window.frame
	local file, size, flags = frame:GetFont()
	if not file then return end
	flags = flags or ""
	-- Prat can have an outline of its own while the font is the one of LUIm.
	if window.font and flags ~= window.flags then window.font[2] = flags end
	if wanted then
		window.font = window.font or {file, flags}
		local settings = Chat.db.profile
		LUIm.SetFont(frame, size, settings.outline ~= "" and settings.outline or window.font[2], settings.font)
		window.flags = select(3, frame:GetFont()) or ""
	elseif window.font then
		if not Chat:IsLeftToPrat("font") then frame:SetFont(window.font[1], size, window.font[2]) end
		window.font = nil
	end
end

-- The game lets old lines fade out after a while and offers this to addons. They are all still there: scrolling brings them back.
local function UpdateFading(window, wanted)
	local frame = window.frame
	if type(frame.SetFading) ~= "function" or type(frame.GetFading) ~= "function" then return end
	if wanted then
		if window.fading == nil then window.fading = frame:GetFading() and true or false end
		frame:SetFading(false)
	elseif window.fading ~= nil then
		if not Chat:IsLeftToPrat("fading") then frame:SetFading(window.fading) end
		window.fading = nil
	end
end

--- The size of the text in the main window, a setting of the game that the player changes with a right click on a tab.
---@return number? size @ nil when there is no such window, or its size cannot be saved
function Chat:GetTextSize()
	local main = _G.ChatFrame1
	if not main or type(_G.SetChatWindowSize) ~= "function" then return end
	local _, size = main:GetFont()
	return size and floor(size + 0.5)
end

--- Set it for the main window and for those that have the same size, as the menu of the game does: the window gets it, and the game saves it. Only on a click of the player.
---@param size number
function Chat:SetTextSize(size)
	local before = self:GetTextSize()
	if not before then return end
	for _, name in ipairs(_G.CHAT_FRAMES or {}) do
		local frame = _G[name]
		local file, current, flags = frame:GetFont()
		-- The windows for whispers have higher numbers. They get the size of the main window when they open, and it is not saved.
		if file and floor(current + 0.5) == before then
			frame:SetFont(file, size, flags or "")
			if frame:GetID() <= SAVED_WINDOWS then _G.SetChatWindowSize(frame:GetID(), size) end
		end
	end
end

-- ####################################################################################################################
-- ##### Windows ######################################################################################################
-- ####################################################################################################################

local known = {} -- by name

local function AddWindow(name)
	local frame, tab = _G[name], _G[name .. "Tab"]
	local background = frame and (frame.Background or _G[name .. "Background"])
	if not (background and tab) then return end
	local window = {name = name, frame = frame, tab = tab, background = background, hidden = {}, share = 0}
	known[name] = window
	Chat.windows[#Chat.windows + 1] = window
	Chat:WatchTab(window)
	Chat:WatchBox(window)
end

--- Whether LUIm takes care of a part of the chat: it is on, and Prat does not.
---@param part string @ see prat.lua
---@return boolean
function Chat:Owns(part) return self.enabled and not self:IsLeftToPrat(part) end

--- Bring all windows up to date, or give them back when the module is off. None of them is protected, so this works in combat too.
function Chat:Update()
	if self.enabled then
		-- The game makes a window for a whisper when it needs one, and uses it again later.
		for _, name in ipairs(_G.CHAT_FRAMES or {}) do
			if not known[name] then AddWindow(name) end
		end
	end
	local panel, font, tabs, box = self:Owns("background"), self:Owns("font"), self:Owns("tabs"), self:Owns("box")
	local fading = self.db.profile.keepMessages and self:Owns("fading")
	for _, window in ipairs(self.windows) do
		UpdatePanel(window, panel)
		UpdateFont(window, font)
		UpdateFading(window, fading)
		self:UpdateTab(window, tabs)
		self:UpdateBox(window, box)
	end
	self:UpdateButtons(tabs and self:Owns("buttons") and self.db.profile.hideButtons)
	self:UpdateHeads()
end

-- ####################################################################################################################
-- ##### Module #######################################################################################################
-- ####################################################################################################################

local hooked = false

function Chat:OnAddonLoaded(_, name)
	if name == "Blizzard_CombatLog" then self:Update() end -- it brings the bar with the filters
end

function Chat:OnEnable()
	if not hooked then
		hooked = true
		if type(_G.FCF_OpenTemporaryWindow) == "function" then
			hooksecurefunc("FCF_OpenTemporaryWindow", function()
				if Chat.enabled then Chat:Update() end
			end)
		end
		self:WatchTabs()
		self:WatchPrat()
	end
	self:RegisterEvent("UPDATE_CHAT_WINDOWS", "Update")
	self:RegisterEvent("ADDON_LOADED", "OnAddonLoaded")
	LUIm.RegisterCallback(self, "ColorsChanged", "Update")
	self:Update()
end

function Chat:OnDisable() self:Update() end
function Chat:OnProfileChanged() self:Update() end
