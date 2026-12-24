--- The page of the conversations in the settings window.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Dialogs = LUIm:GetModule("Dialogs") ---@type LUImDialogs

local min = math.min

-- A page without a character, see options/window.lua. A real talk goes first, and nothing happens to it.
Dialogs.info.preview = {
	isPossible = function(self) return self:GetObstacle() == nil and (self.visit == nil or self.visit.kind == "example") end,
	isShown = function(self) return self.visit ~= nil and self.visit.kind == "example" end,
	set = function(self, shown)
		if shown and not self.visit then self:Begin({kind = "example"}) end
		if not shown and self.visit and self.visit.kind == "example" then self:Leave() end
	end,
}

function Dialogs:CreateSections()
	local rows = LUIm.CreateRows({module = self, update = function() self:Update() end})
	return {
		{hidden = function() return self:GetObstacle() == nil end, rows = {{kind = "text", text = function() return self:GetObstacle() or "" end}}},
		LUIm.CreateSection(L["Window"], {
			rows.Toggle(L["Portrait"], "portrait", {desc = L["The picture of the character beside the name."]}),
			rows.Scale("scale"),
			rows.Slider(L["Width"], "width", 360, 800, {step = 10}),
			rows.Slider(L["Height"], "height", 300, 900, {step = 10, desc = L["The window is that high on every page, so that the buttons stay at the same place."]}),
			rows.Toggle(L["Higher for long quests"], "grow", {desc = L["As far as the screen allows, so that there is less to scroll. The rewards are seen without scrolling either way."]}),
			rows.FontSize("fontSize", 10, 24), rows.Slider(L["Font size of the titles"], "titleSize", 12, 36),
			rows.Percent(L["Spacing of the lines"], "lineSpace", 0, 1, {desc = L["In parts of the font size."]}),
			rows.Background("opacity"), rows.NeonLine("neon"),
		}),
		LUIm.CreateSection(L["Use"], {
			rows.Toggle(L["Keys"], "keys", {desc = L["1 to 9 choose an answer or a reward, Space does what the button at the right does. Not in a fight. Escape always closes."]}),
			rows.Toggle(L["Mark the most valuable reward"], "value", {desc = L["With a coin. By the prices of Auctionator, or by what a vendor pays."]}),
			rows.Toggle(L["Buttons of Spoken"], "spoken", {hidden = function() return not self:HasSpoken() end, desc = L["To stop, repeat and pause the voice."]}),
			{kind = "text", text = L["Hold Shift while you talk to somebody to get the window of the game."]},
		}),
		rows.CreatePositionSection({lock = "locked", desc = L["Unlocked, the window can be dragged by every empty place of it, outside of combat."]}),
	}
end

-- What the installer asks for, and its picture, see installer/steps.lua.
Dialogs.info.choices = {
	{kind = "slider", key = "scale", name = L["Scale"], min = 0.5, max = 2, step = 0.05, percent = true},
	{kind = "slider", key = "fontSize", name = L["Font size"], min = 10, max = 24, step = 1},
	{kind = "slider", key = "opacity", name = L["Background"], min = 0, max = 1, step = 0.05, percent = true},
}
function Dialogs.info.drawPreview(canvas, settings)
	local scale = Dialogs.GetScale(settings)
	local box = canvas:Window(settings, settings.width * scale, min(settings.height * scale, UIParent:GetHeight()))
	canvas:Lines(box, 10, settings.fontSize * scale, 40 * scale)
end
