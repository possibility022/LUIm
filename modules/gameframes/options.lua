--- The page "Game Frames" in the settings window.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local GameFrames = LUIm:GetModule("GameFrames") ---@type LUImGameFrames

local ipairs = ipairs

local function Update() GameFrames:Update() end

local function NoBuffTimes() return not GameFrames.HasBuffTimes() end

-- Then there is nothing to drag.
local function HasNoPlace()
	for _, place in ipairs(GameFrames.places) do
		if GameFrames.db.profile.places[place.id].own and GameFrames.IsPlaceAvailable(place) then return false end
	end
	return true
end

-- One of the frames of places.lua. The switch, the size and the place are set back together.
local function CreatePlaceSection(place)
	local rows = LUIm.CreateRows({module = GameFrames, update = Update, find = function(profile) return profile.places[place.id] end})
	local function IsMissing() return not GameFrames.IsPlaceAvailable(place) end
	local line, x, y = rows.Offsets()
	x.keys = {"x", "point"}
	local section = rows.CreatePart(place.title, {
		rows.Toggle(L["Enabled"], "own", {desc = place.desc .. "\n\n"
			.. L["Turned on, it has a place of your own. Turned off, it is where the game puts it. If it is on the screen at that moment, the game arranges it anew the next time something there changes."]}),
		rows.Scale("scale"), line, x, y,
	}, {fold = true, isOff = IsMissing, note = place.note})
	local Describe = section.note
	section.note = function()
		if not IsMissing() then return Describe() end
		local _, other = GameFrames.IsPlaceAvailable(place)
		return other and L["off, the addon %s takes care of it"]:format(other) or L["off, this client has no such frame, or its Edit Mode moves it"]
	end
	return section
end

function GameFrames:CreateSections()
	local rows = LUIm.CreateRows({module = self, update = Update})
	local resized = L["Bars that run while this is changed are arranged anew when the next one begins or ends."]
	local sections = {
		rows.CreatePart(L["Timers"], {
			rows.Toggle(L["Enabled"], "timers", {desc = L["The bars for breath, fatigue and feigned death in the look of LUIm."]}),
			rows.Slider(L["Width"], "width", 100, 500, {desc = resized}), rows.Slider(L["Height"], "height", 10, 50, {desc = resized}),
			rows.FontSize("fontSize", 8, 24, {desc = L["Never higher than the bar."]}), rows.Texture("texture", {preview = "texture"}),
		}, {note = L["The Edit Mode of the game moves them. Their colors are on the page \"Colors\"."]}),
		rows.CreatePart(L["Group finder"], {
			rows.Toggle(L["Enabled"], "eye", {desc = L["The eye in the look of LUIm."]}),
		}, {note = L["The eye while you wait for a group. The Edit Mode of the game moves it."]}),
		rows.CreatePart(L["Time below your buffs"], {
			rows.Toggle(L["Enabled"], "buffTimes", {desc = L["A font of your own for the numbers below your buffs and debuffs. The game gives them their color."]}),
			rows.Font("buffFont"), rows.FontSize("buffFontSize", 8, 20), rows.Outline("buffOutline", {desc = L["For a bright background."]}),
		}, {isOff = NoBuffTimes, note = L["The Edit Mode of the game moves the buffs and has their size."]}),
		LUIm.CreateSection(L["Places"], {
			rows.Toggle(L["Lock position"], "unlocked", {
				disabled = HasNoPlace, desc = L["Unlocked, a colored area for each frame below with a place of its own can be dragged with the mouse, outside of combat."],
				get = function() return not self.db.profile.unlocked end,
				set = function(locked)
					self.db.profile.unlocked = not locked
					self:Update()
				end,
			}),
		}, {note = L["What appears during a fight stands where the game puts it, until the fight is over."]}),
	}
	for _, place in ipairs(self.places) do sections[#sections + 1] = CreatePlaceSection(place) end
	return sections
end

-- What the installer asks for, and its picture, see installer/steps.lua.
GameFrames.info.choices = {
	{kind = "toggle", key = "timers", name = L["Timers in the look of LUIm"], desc = L["The bars for breath, fatigue and feigned death."]},
	{kind = "toggle", key = "buffTimes", name = L["Own font for the time"], hidden = NoBuffTimes, desc = L["The numbers below your buffs and debuffs. The game gives them their color."]},
}
