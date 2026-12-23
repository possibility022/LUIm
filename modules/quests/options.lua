--- The page "Quests" in the settings window.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Quests = LUIm:GetModule("Quests") ---@type LUImQuests

local function Row(kind, name, key, row)
	row.kind, row.name = kind, name
	row.get = function() return Quests.db.profile[key] end
	row.set = function(value)
		Quests.db.profile[key] = value
		if Quests.frame then Quests:Update() end
	end
	return row
end

-- The place in the layout that was installed, or else the default.
local function ResetPosition()
	local settings, place = Quests.db.profile, LUIm:GetLayoutSettings(Quests, LUIm.db.profile.layout or "")
	for _, key in ipairs({"point", "x", "y", "width", "height"}) do settings[key] = place[key] end
	if Quests.frame then Quests:Update() end
	LUIm.callbacks:Fire("OptionsChanged")
end

function Quests:CreateSections()
	return {
		{title = L["List"], rows = {
			{kind = "text", text = L["LUIm draws quests and achievements. While the game has something else for its list, such as a scenario, a bonus objective or a recipe, you see the list of the game, in the place it has in the Edit Mode."]},
			Row("dropdown", L["Direction"], "direction", {desc = L["Up: the lower edge stays where it is, and more quests make the list higher. The order of the quests is the same. Automatic: up near the lower edge of the screen, down everywhere else."],
				items = {{value = "auto", text = L["Automatic"]}, {value = "down", text = L["Down"]}, {value = "up", text = L["Up"]}}}),
			Row("toggle", L["Tabs"], "tabs", {desc = L["Quests and achievements each have a tab. Without tabs they are below each other."]}),
			Row("toggle", L["Scrolling"], "scrolling", {desc = L["What does not fit is reached with the mouse wheel. Without it the list becomes as long as it has to be."]}),
			Row("toggle", L["Levels of the quests"], "levels", {}),
			Row("slider", L["Font size"], "fontSize", {min = 8, max = 24, step = 1}),
			Row("slider", L["Background"], "opacity", {min = 0, max = 1, step = 0.05, percent = true}),
		}},
		{title = L["Items and sound"], rows = {
			Row("toggle", L["Buttons for items"], "items", {
				desc = L["The items to use for quests, beside the list in the order of the quests. The game lets them come and go outside of fights only."]}),
			Row("slider", L["Size of the items"], "itemSize", {min = 16, max = 60, step = 1, disabled = function() return not Quests.db.profile.items end}),
			Row("toggle", L["Play button of Spoken"], "spoken", {desc = L["For quests the addon Spoken can read aloud."], disabled = function() return _G.Spoken == nil end}),
		}},
		{title = L["Position"], rows = {
			{kind = "toggle", name = L["Lock position"], desc = L["Unlocked, the list can be dragged anywhere with the mouse, outside of combat."],
				get = function() return not self.db.profile.unlocked end,
				set = function(value)
					self.db.profile.unlocked = not value
					if self.frame then self:Update() end
				end},
			Row("slider", L["Width"], "width", {min = 160, max = 500, step = 1}),
			Row("slider", L["Greatest height"], "height", {min = 80, max = 1200, step = 1, disabled = function() return not Quests.db.profile.scrolling end}),
			Row("slider", L["Horizontal"], "x", {min = -2500, max = 2500, step = 1}),
			Row("slider", L["Vertical"], "y", {min = -1500, max = 1500, step = 1}),
			{kind = "buttons", buttons = {{text = L["Reset Position"], onClick = ResetPosition}}},
		}},
	}
end
