--- The page of the conversations in the settings window.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Dialogs = LUIm:GetModule("Dialogs") ---@type LUImDialogs

local function Row(kind, name, key, row)
	row.kind, row.name = kind, name
	row.get = function() return Dialogs.db.profile[key] end
	row.set = function(value)
		Dialogs.db.profile[key] = value
		Dialogs:Update()
	end
	return row
end

local function ResetPosition()
	local place, settings = Dialogs.info.defaults.profile, Dialogs.db.profile
	settings.point, settings.x, settings.y = place.point, place.x, place.y
	Dialogs:Update()
	LUIm.callbacks:Fire("OptionsChanged")
end

--- Show a page without a character, or close it. Nothing happens to a real talk.
function Dialogs:ToggleExample()
	if not self.visit then return self:Begin({kind = "example"}) end
	if self.visit.kind == "example" then self:Leave() end
end

function Dialogs:CreateSections()
	return {
		{hidden = function() return self:GetObstacle() == nil end, rows = {{kind = "text", text = function() return self:GetObstacle() or "" end}}},
		{title = L["Window"], rows = {
			{kind = "buttons", buttons = {{text = L["Show an example"], onClick = function() self:ToggleExample() end,
				disabled = function() return not self.enabled or self:GetObstacle() ~= nil end}}},
			{kind = "text", text = L["Hold Shift while you talk to somebody to get the window of the game."]},
			Row("slider", L["Font size"], "fontSize", {min = 10, max = 24, step = 1}),
			Row("slider", L["Size of the titles"], "titleSize", {min = 12, max = 36, step = 1}),
			Row("slider", L["Space between lines"], "lineSpace", {min = 0, max = 1, step = 0.05, percent = true, desc = L["In parts of the font size."]}),
			Row("slider", L["Width"], "width", {min = 360, max = 800, step = 10}),
			Row("slider", L["Height"], "height", {min = 300, max = 900, step = 10, desc = L["The window is that high on every page, so that the buttons stay at the same place."]}),
			Row("toggle", L["Higher for long quests"], "grow", {desc = L["As far as the screen allows, so that there is less to scroll. The rewards are seen without scrolling either way."]}),
			Row("slider", L["Scale"], "scale", {min = 0.5, max = 2, step = 0.05, percent = true}),
			Row("slider", L["Background"], "opacity", {min = 0, max = 1, step = 0.05, percent = true}),
			Row("dropdown", L["Neon line"], "neon", {items = LUIm.GetNeonItems()}),
			Row("toggle", L["Portrait"], "portrait", {desc = L["The picture of the character beside the name."]}),
		}},
		{title = L["Use"], rows = {
			Row("toggle", L["Keys"], "keys", {desc = L["1 to 9 choose an answer or a reward, Space does what the button at the right does. Not in a fight. Escape always closes."]}),
			Row("toggle", L["Mark the most valuable reward"], "value", {desc = L["With a coin. By the prices of Auctionator, or by what a vendor pays."]}),
			Row("toggle", L["Buttons of Spoken"], "spoken", {hidden = function() return not self:HasSpoken() end, desc = L["To stop, repeat and pause the voice."]}),
		}},
		{title = L["Position"], rows = {
			Row("toggle", L["Lock position"], "locked", {desc = L["Unlocked, the window can be dragged by every empty place of it, outside of combat."]}),
			Row("slider", L["Horizontal"], "x", {min = -2500, max = 2500, step = 1}),
			Row("slider", L["Vertical"], "y", {min = -1500, max = 1500, step = 1}),
			{kind = "buttons", buttons = {{text = L["Reset Position"], onClick = ResetPosition}}},
		}},
	}
end

-- What the installer asks for, and its picture, see installer/steps.lua.
Dialogs.info.choices = {
	{kind = "slider", key = "scale", name = L["Scale"], min = 0.5, max = 2, step = 0.05, percent = true},
	{kind = "slider", key = "fontSize", name = L["Font size"], min = 10, max = 24, step = 1},
	{kind = "slider", key = "opacity", name = L["Background"], min = 0, max = 1, step = 0.05, percent = true},
}
function Dialogs.info.drawPreview(canvas, settings)
	local box = canvas:Window(settings, settings.width * settings.scale, settings.height * settings.scale)
	canvas:Lines(box, 10, settings.fontSize * settings.scale, 40 * settings.scale)
end
