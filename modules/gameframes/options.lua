--- The page "Game Frames" in the settings window.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local GameFrames = LUIm:GetModule("GameFrames") ---@type LUImGameFrames

local ipairs = ipairs

local function Row(kind, name, key, row)
	row.kind, row.name = kind, name
	row.get = function() return GameFrames.db.profile[key] end
	row.set = function(value)
		GameFrames.db.profile[key] = value
		GameFrames:Update()
	end
	return row
end

local function NoTimers() return not GameFrames.db.profile.timers end
local function NoBuffTimes() return not GameFrames.HasBuffTimes() end
local function BuffTimesOff() return NoBuffTimes() or not GameFrames.db.profile.buffTimes end

local function CreatePlaceSection(place)
	local function GetSettings() return GameFrames.db.profile.places[place.id] end
	local function Set(key)
		return function(value)
			GetSettings()[key] = value
			GameFrames:Update()
		end
	end
	local function IsMissing() return not GameFrames.IsPlaceAvailable(place) end
	local function IsOff() return IsMissing() or not GetSettings().own end
	return {title = place.title, note = place.note, rows = {
		{kind = "text", hidden = function() return not IsMissing() end, text = function()
			local _, other = GameFrames.IsPlaceAvailable(place)
			return other and L["The addon %s takes care of this. LUIm leaves it alone as long as it does."]:format(other) or L["This client has no such frame, or its Edit Mode moves it."]
		end},
		{kind = "toggle", name = L["At a place of your own"], desc = place.desc .. "\n\n" .. L["Turned off, it is where the game puts it. If it is on the screen at that moment, the game arranges it anew the next time something there changes."],
			disabled = IsMissing,
			get = function() return GetSettings().own end, set = Set("own")},
		{kind = "slider", name = L["Scale"], min = 0.5, max = 2, step = 0.05, percent = true, disabled = IsOff,
			get = function() return GetSettings().scale end, set = Set("scale")},
		{kind = "slider", name = L["Horizontal"], min = -2500, max = 2500, step = 1, disabled = IsOff, get = function() return GetSettings().x end, set = Set("x")},
		{kind = "slider", name = L["Vertical"], min = -1500, max = 1500, step = 1, disabled = IsOff, get = function() return GetSettings().y end, set = Set("y")},
	}}
end

function GameFrames:CreateSections()
	local resized = L["Bars that run while this is changed are arranged anew when the next one begins or ends."]
	local sections = {
		{title = L["Timers"], note = L["The Edit Mode of the game moves them. Their colors are on the page \"Colors\"."], rows = {
			Row("toggle", L["In the look of LUIm"], "timers", {desc = L["The bars for breath, fatigue and feigned death."]}),
			Row("slider", L["Width"], "width", {min = 100, max = 500, step = 1, disabled = NoTimers, desc = resized}),
			Row("slider", L["Height"], "height", {min = 10, max = 50, step = 1, disabled = NoTimers, desc = resized}),
			Row("slider", L["Font size"], "fontSize", {min = 8, max = 24, step = 1, disabled = NoTimers}),
			Row("dropdown", L["Texture"], "texture", {preview = "texture", items = function() return LUIm:GetMediaItems("statusbar") end, disabled = NoTimers}),
		}},
		{title = L["Group finder"], note = L["The eye while you wait for a group. The Edit Mode of the game moves it."], rows = {
			Row("toggle", L["In the look of LUIm"], "eye", {}),
		}},
		{title = L["Your buffs"], note = L["The Edit Mode of the game moves them and has their size."], rows = {
			Row("toggle", L["Own font for the time"], "buffTimes", {disabled = NoBuffTimes, desc = L["The numbers below your buffs and debuffs. The game gives them their color."]}),
			Row("dropdown", L["Font"], "buffFont", {items = function() return LUIm:GetMediaItems("font") end, disabled = BuffTimesOff}),
			Row("slider", L["Font size"], "buffFontSize", {min = 8, max = 20, step = 1, disabled = BuffTimesOff}),
			Row("dropdown", L["Outline"], "buffOutline", {disabled = BuffTimesOff, desc = L["For a bright background."], items = {
				{value = "", text = L["None"]}, {value = "OUTLINE", text = L["Thin"]}, {value = "THICKOUTLINE", text = L["Thick"]},
			}}),
		}},
		{title = L["Places"], note = L["What appears during a fight stands where the game puts it, until the fight is over."], rows = {
			{kind = "toggle", name = L["Lock positions"], desc = L["Unlocked, a colored area for each frame below with a place of its own can be dragged with the mouse, outside of combat."],
				get = function() return not self.db.profile.unlocked end,
				set = function(value)
					self.db.profile.unlocked = not value
					self:Update()
				end},
			{kind = "buttons", buttons = {{text = L["Reset Positions"], onClick = function() self:ResetPlaces() end}}},
		}},
	}
	for _, place in ipairs(self.places) do sections[#sections + 1] = CreatePlaceSection(place) end
	return sections
end

-- What the installer asks for, and its picture, see installer/steps.lua.
GameFrames.info.choices = {
	{kind = "toggle", key = "timers", name = L["Timers in the look of LUIm"], desc = L["The bars for breath, fatigue and feigned death."]},
	{kind = "toggle", key = "buffTimes", name = L["Own font for the time"], hidden = NoBuffTimes, desc = L["The numbers below your buffs and debuffs. The game gives them their color."]},
}
