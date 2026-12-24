--- The box to type into. It takes the place of the tabs above the text, or stands below it, and is only seen while the player types. The game
--- opens it, closes it and fills it: LUIm never does, because a chat that an addon opened may not send or whisper everything any more.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local Chat = LUIm:GetModule("Chat") ---@type LUImChat
local UI = LUIm.UI

local hooksecurefunc, InCombatLockdown, ipairs, type, unpack = hooksecurefunc, InCombatLockdown, ipairs, type, unpack

-- The game never shows the first ones again; the others are there while the player types.
local TEXTURES, FOCUS_TEXTURES = {"Left", "Mid", "Right"}, {"focusLeft", "focusMid", "focusRight"}
local TEXTS = {"header", "headerSuffix", "languageHeader", "NewcomerHint", "prompt"}
local SIDES = {"top", "bottom", "left", "right"}
local IDLE_ALPHA = 0.35 -- what the game gives a box that waits
local SHADOW = {padding = 5, edge = 5} -- begins outside of the edge

-- ####################################################################################################################
-- ##### Look #########################################################################################################
-- ####################################################################################################################

local function SetEdgeColor(window, r, g, b)
	for _, side in ipairs(SIDES) do window.boxEdge[side]:SetVertexColor(r, g, b) end
end

-- The surface and the edge belong to the box itself: the game moves it to another level when it opens, and they have to stay below its text.
local function CreateSurface(window)
	local box = window.box
	window.boxFill = box:CreateTexture(nil, "BACKGROUND")
	window.boxFill:SetAllPoints(box)
	window.boxEdge = UI:CreateEdge(box, "BORDER")
	window.boxShadow = LUIm:CreateBackdrop(box, SHADOW)
	window.boxShadow:SetFillColor(0, 0, 0, 0)
end

local function SetSurfaceShown(window, shown)
	window.boxFill:SetShown(shown)
	window.boxShadow:SetShown(shown)
	UI:PaintEdge(window.boxEdge, shown and {Color = {1, 1, 1}, Size = 1})
end

local function SetTexturesShown(window, shown)
	for _, name in ipairs(TEXTURES) do
		local texture = _G[window.name .. "EditBox" .. name]
		if texture then texture:SetShown(shown) end
	end
end

local function SetFocusShown(window, shown)
	for _, name in ipairs(FOCUS_TEXTURES) do
		if window.box[name] then window.box[name]:SetShown(shown) end
	end
end

-- In the style "im" of the game the box is always there, and waits for a click. Here it is only there while the player types.
local function UpdateIdle(window)
	local box = window.box
	if not box:IsShown() then return end
	local idle = not window.typing
	if idle or window.idle then
		box:SetAlpha(idle and 0 or 1)
		box:EnableMouse(not idle)
		if box.prompt then box.prompt:SetAlpha(idle and 0 or 1) end -- it does not follow the box
	end
	window.idle = idle
end

local function PlaceBox(window)
	local box = window.box
	if not window.boxPoints then
		local points = {height = box:GetHeight()}
		for i = 1, box:GetNumPoints() do points[i] = {box:GetPoint(i)} end
		window.boxPoints = points
	end
	box:ClearAllPoints()
	if Chat.db.profile.boxBelow then -- where the game keeps room for its own
		box:SetPoint("TOPLEFT", window.background, "BOTTOMLEFT", 0, 0)
		box:SetPoint("TOPRIGHT", window.background, "BOTTOMRIGHT", 0, 0)
	else
		box:SetPoint("BOTTOMLEFT", window.background, "TOPLEFT", 0, 0)
		box:SetPoint("BOTTOMRIGHT", window.background, "TOPRIGHT", 0, 0)
	end
	box:SetHeight(Chat.HEAD_HEIGHT)
end

local function TakeBox(window)
	local box, active = window.box, _G.ChatFrameUtil
	if not window.boxFill then CreateSurface(window) end
	if not window.boxTaken then
		window.boxTaken = true
		window.typing = active and type(active.GetActiveWindow) == "function" and active.GetActiveWindow() == box or false
	end
	SetTexturesShown(window, false)
	SetFocusShown(window, false)
	PlaceBox(window)
	Chat:SetTextFont(window.boxFonts, box)
	for _, name in ipairs(TEXTS) do Chat:SetTextFont(window.boxFonts, box[name]) end
	local opacity = Chat.db.profile.boxOpacity
	window.boxFill:SetColorTexture(0, 0, 0, opacity)
	window.boxShadow:SetBorderColor(0, 0, 0, opacity)
	SetSurfaceShown(window, true)
	SetEdgeColor(window, unpack(window.boxColor))
	UpdateIdle(window)
end

local function GiveBoxBack(window)
	local box, points = window.box, window.boxPoints
	window.boxTaken, window.boxPoints = false, nil
	SetSurfaceShown(window, false)
	SetTexturesShown(window, true)
	SetFocusShown(window, window.typing or false)
	box:ClearAllPoints()
	for _, point in ipairs(points) do box:SetPoint(unpack(point)) end
	box:SetHeight(points.height)
	Chat:RestoreFonts(window.boxFonts)
	if window.idle then
		window.idle = false
		box:SetAlpha(IDLE_ALPHA)
		box:EnableMouse(true)
		if box.prompt then box.prompt:SetAlpha(1) end
	end
	window.typing = false
end

---@param window LUImChatWindow
---@param wanted boolean
function Chat:UpdateBox(window, wanted)
	local box = window.box
	if not box or not wanted and not window.boxTaken then return end
	-- It is not protected in either client. If another addon ties something protected to it, the fight has to end first.
	if box:IsProtected() and InCombatLockdown() then
		LUIm:RunOutOfCombat(Chat.Update, Chat)
		return
	end
	if wanted then TakeBox(window) else GiveBoxBack(window) end
end

-- ####################################################################################################################
-- ##### Typing #######################################################################################################
-- ####################################################################################################################

local function SetTyping(window, typing)
	if not window.boxTaken then return end
	SetFocusShown(window, false)
	if window.typing ~= typing then
		window.typing = typing
		Chat:UpdateHeads(window)
	end
	UpdateIdle(window)
end

--- Listen to when the player types. The game calls the first method whenever it opens or leaves the box, and the second one with the color of
--- the channel, which is only passed on.
---@param window LUImChatWindow
function Chat:WatchBox(window)
	local box = window.frame.editBox or _G[window.name .. "EditBox"]
	if not (box and type(box.SetFocusRegionsShown) == "function" and type(box.SetFocusRegionVertexColors) == "function") then return end
	-- The one of the window for spoken words is always there, and says what it does.
	if type(_G.IsVoiceTranscription) == "function" and _G.IsVoiceTranscription(window.frame) then return end
	window.box, window.boxFonts, window.boxColor = box, {}, {1, 1, 1}
	if box.header then window.boxColor = {box.header:GetTextColor()} end
	hooksecurefunc(box, "SetFocusRegionsShown", function(_, shown) SetTyping(window, shown and true or false) end)
	hooksecurefunc(box, "SetFocusRegionVertexColors", function(_, color)
		window.boxColor[1], window.boxColor[2], window.boxColor[3] = color.r, color.g, color.b
		if window.boxTaken then SetEdgeColor(window, color.r, color.g, color.b) end
	end)
	box:HookScript("OnHide", function() SetTyping(window, false) end)
end
