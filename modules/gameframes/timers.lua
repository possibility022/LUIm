--- The bars for breath, fatigue and feigned death (the game calls them mirror timers) in the look of LUIm. They stay the bars of the game, which starts,
--- moves and hides them; LUIm changes their size, texture, color and texts, and writes the time that is left on them.
---
--- Their place is the one of the Edit Mode. The game puts the bars below each other by the size of their frames, so a changed size is enough for that; the
--- frame around them is never touched.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local GameFrames = LUIm:GetModule("GameFrames") ---@type LUImGameFrames

local ceil, CreateFrame, floor, format, hooksecurefunc, ipairs = math.ceil, CreateFrame, math.floor, string.format, hooksecurefunc, ipairs
local issecretvalue, max, min, pairs = issecretvalue, math.max, math.min, pairs

local GAP = 8 -- between two bars, with their shadows
local INSET, SPACE = 6, 4 -- of the texts from the ends of the bar, and between them
local EMPTY = 0.4 -- how bright the empty part is, as for the other bars of LUIm

local COLORS = {BREATH = "Breath", EXHAUSTION = "Fatigue", FEIGNDEATH = "FeignDeath"}

local looks = {} -- timer of the game -> what LUIm added to it, and how it was before

local function IsWanted() return GameFrames.enabled and GameFrames.db.profile.timers end

-- ####################################################################################################################
-- ##### Drawing ######################################################################################################
-- ####################################################################################################################

-- The game sets its own texture whenever a timer starts.
local function Paint(timer)
	local look = looks[timer]
	if not (look and look.on) then return end
	local kind = timer.timer -- only read; nothing while the Edit Mode shows an empty bar
	local r, g, b
	if COLORS[kind] then r, g, b = LUIm:GetColor(COLORS[kind]) else r, g, b = LUIm:GetAccent() end
	local file = LUIm:GetMedia("statusbar", GameFrames.db.profile.texture)
	timer.StatusBar:SetStatusBarTexture(file)
	timer.StatusBar:SetStatusBarColor(r, g, b)
	look.empty:SetTexture(file)
	look.empty:SetVertexColor(r * EMPTY, g * EMPTY, b * EMPTY)
end

-- Runs with every step of the bar, so it only writes when another second has begun.
local function WriteTime(look, value)
	if not look.on or issecretvalue(value) or not value then return end
	local seconds = max(0, ceil(value))
	if seconds == look.seconds then return end
	look.seconds = seconds
	look.time:SetText(seconds >= 60 and format("%d:%02d", floor(seconds / 60), seconds % 60) or format("%d", seconds))
end

function GameFrames:PaintTimers()
	for timer in pairs(looks) do Paint(timer) end
end

-- ####################################################################################################################
-- ##### Taking and Giving Back #######################################################################################
-- ####################################################################################################################

local function CreateLook(timer)
	local bar, text = timer.StatusBar, timer.Text
	local width, height = bar:GetSize()
	local look = {
		barPoints = GameFrames.GetPoints(bar), textPoints = GameFrames.GetPoints(text), barWidth = width, barHeight = height,
		font = text:GetFontObject(), art = {},
	}
	look.width, look.height = timer:GetSize()
	-- The frame around the bar, the box for the text and the background, which has no name.
	for _, region in ipairs({timer:GetRegions()}) do
		if region:IsObjectType("Texture") then look.art[#look.art + 1] = region end
	end
	looks[timer] = look

	look.plate = CreateFrame("Frame", nil, timer)
	look.plate:SetFrameLevel(max(bar:GetFrameLevel() - 1, 0))
	look.plate:SetAllPoints(bar)
	LUIm:CreateBackdrop(look.plate)
	look.empty = look.plate:CreateTexture(nil, "ARTWORK")
	look.empty:SetAllPoints(look.plate)
	look.time = timer:CreateFontString(nil, "OVERLAY")
	look.time:SetPoint("RIGHT", bar, "RIGHT", -INSET, 0)
	look.time:SetWordWrap(false)
	look.time:SetTextColor(1, 1, 1)
	look.time:SetShadowColor(0, 0, 0, 1)
	look.time:SetShadowOffset(1, -1)

	hooksecurefunc(timer, "Setup", Paint)
	bar:HookScript("OnValueChanged", function(_, value) WriteTime(look, value) end)
	return look
end

local function SetArtShown(look, shown)
	for _, region in ipairs(look.art) do region:SetAlpha(shown and 1 or 0) end
end

local function Apply(timer)
	local look = looks[timer] or CreateLook(timer)
	local settings = GameFrames.db.profile
	local bar, text = timer.StatusBar, timer.Text
	look.on = true
	timer:SetSize(settings.width, settings.height + GAP)
	bar:ClearAllPoints()
	bar:SetPoint("TOP", timer, "TOP", 0, 0)
	bar:SetSize(settings.width, settings.height)
	SetArtShown(look, false)
	look.plate:Show()
	local size = min(settings.fontSize, settings.height) -- larger letters would stand on the next bar
	LUIm.SetFont(look.time, size)
	look.time:Show()
	LUIm.SetFont(text, size, "", LUIm.GetFontName()) -- it belongs to the game
	text:SetJustifyH("LEFT")
	text:SetWordWrap(false)
	text:ClearAllPoints()
	text:SetPoint("LEFT", bar, "LEFT", INSET, 0)
	text:SetPoint("RIGHT", look.time, "LEFT", -SPACE, 0)
	Paint(timer)
	look.seconds = nil
	WriteTime(look, bar:GetValue())
end

local function GiveBack(timer)
	local look = looks[timer]
	if not (look and look.on) then return end
	local bar, text = timer.StatusBar, timer.Text
	look.on = false
	look.plate:Hide()
	look.time:Hide()
	timer:SetSize(look.width, look.height)
	bar:SetSize(look.barWidth, look.barHeight)
	GameFrames.SetPoints(bar, look.barPoints)
	SetArtShown(look, true)
	bar:SetStatusBarColor(1, 1, 1)
	local atlas = _G.MirrorTimerAtlas and _G.MirrorTimerAtlas[timer.timer or "EXHAUSTION"]
	if atlas then bar:SetStatusBarTexture(atlas) end
	if look.font then text:SetFontObject(look.font) end
	text:SetJustifyH("CENTER")
	text:SetWordWrap(true)
	GameFrames.SetPoints(text, look.textPoints)
end

GameFrames:AddPart(function()
	local container = _G.MirrorTimerContainer
	for _, timer in ipairs(container and container.mirrorTimers or {}) do
		if IsWanted() and timer.StatusBar and timer.Text and timer.Setup then Apply(timer) else GiveBack(timer) end
	end
end)

--- One bar, where the Edit Mode has them. See core/layouts.lua.
function GameFrames:AddTimerArea(add, settings)
	local container = _G.MirrorTimerContainer
	if not (settings.timers and container) then return end
	local left, _, right, top = LUIm.GetArea(container)
	if not left then return end
	local scale = container:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local center = (left + right) / 2
	add(L["Timers"], center - settings.width * scale / 2, top - settings.height * scale, center + settings.width * scale / 2, top)
end
