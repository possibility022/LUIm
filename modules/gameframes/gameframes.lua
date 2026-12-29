--- Small frames of the game: their look and their places. This file has the settings; the others do the work, each for itself:
---   timers.lua   the bars for breath, fatigue and feigned death in the look of LUIm
---   eye.lua      the look of the button of the group finder
---   places.lua   objectives of a zone, bars for capturing and rolls for loot at a place of the player
---   buffs.lua    the font of the time below the buffs of the player
---   options.lua  the page in the settings
---
--- All of these frames belong to the game, which shows, fills and hides them. LUIm calls methods of the frames themselves (points, parent, textures,
--- fonts) and hooks functions, but writes no field of theirs and calls no function that the game wrote in Lua: both would taint what the game does
--- with them afterwards.
---
--- What the Edit Mode of the game moves, LUIm does not move: the timers, the eye and the buffs, on both clients. It is recognized by the field `system`.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local ipairs, unpack = ipairs, unpack

---@class LUImGameFrames : LUImModule
local GameFrames = LUIm:NewModule("GameFrames", {
	title = L["Game Frames"], desc = L["Timers like breath, the eye of the group finder, the time below your buffs, and places for more."],
	defaults = {profile = {
		timers = true, width = 250, height = 20, fontSize = 12, texture = "LUIm Gradient",
		eye = true,
		buffTimes = true, buffFont = "LUIm Prototype", buffFontSize = 12, buffOutline = "",
		unlocked = false,
		-- own: at this place and not where the game has it, and as large as `scale` says. The ids are those of places.lua.
		places = {
			objectives = {own = true, scale = 1, point = "TOP", x = 0, y = -82}, -- below the dock with its bars
			capture = {own = false, scale = 1, point = "TOPRIGHT", x = -8, y = -312}, -- below the minimap and the bar there
			loot = {own = false, scale = 1, point = "BOTTOM", x = 0, y = 300},
		},
	}},
	sharing = {
		width = LUIm.Sharing.Range(100, 500), height = LUIm.Sharing.Range(10, 50), fontSize = LUIm.Sharing.Range(8, 24),
		buffFontSize = LUIm.Sharing.Range(8, 20), buffOutline = LUIm.Sharing.OneOf("", "OUTLINE", "THICKOUTLINE"),
	},
	layouts = {
		compact = {places = {capture = {point = "BOTTOMRIGHT", x = -35, y = 344}}}, -- the minimap is at the bottom there
	},
	options = function(self) return self:CreateSections() end,
	getAreas = function(add, settings)
		LUIm:GetModule("GameFrames"):AddTimerArea(add, settings)
		LUIm:GetModule("GameFrames"):AddPlaceAreas(add, settings)
	end,
})

local parts = {}

---@param update fun(self: LUImGameFrames) @ makes the frames as the settings say; runs outside of combat only, also when the module is turned off
function GameFrames:AddPart(update) parts[#parts + 1] = update end

--- The points of a frame, to give it back later.
---@param region Region
function GameFrames.GetPoints(region)
	local points = {}
	for i = 1, region:GetNumPoints() do points[i] = {region:GetPoint(i)} end
	return points
end

---@param region Region
---@param points table[] @ from GameFrames.GetPoints
function GameFrames.SetPoints(region, points)
	region:ClearAllPoints()
	for _, point in ipairs(points) do region:SetPoint(unpack(point)) end
end

local waiting = false

local function Arrange()
	waiting = false
	for _, update in ipairs(parts) do LUIm.Call(update, GameFrames) end
end

--- Bring everything up to date, after the fight if there is one.
function GameFrames:Update()
	if waiting then return end
	waiting = true
	LUIm:RunOutOfCombat(Arrange)
end

function GameFrames:OnEnable()
	self:RegisterEvent("UI_SCALE_CHANGED", "Update")
	self:RegisterEvent("DISPLAY_SIZE_CHANGED", "Update")
	self:RegisterEvent("PLAYER_REGEN_DISABLED", "UpdateMovers")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", "UpdateMovers")
	LUIm.RegisterCallback(self, "ColorsChanged", "OnColorsChanged")
	LUIm.RegisterCallback(self, "DockChanged", "Update") -- the objectives stand below it
	self:Update()
end

function GameFrames:OnDisable() self:Update() end
function GameFrames:OnProfileChanged() self:Update() end

function GameFrames:OnColorsChanged()
	self:PaintTimers()
	self:PaintEye()
	self:UpdateMovers()
end
