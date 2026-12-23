--- The page "Group Menu" in the settings window.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local RaidMenu = LUIm:GetModule("RaidMenu") ---@type LUImRaidMenu

local function Row(kind, name, key, row)
	row.kind, row.name = kind, name
	row.get = function() return RaidMenu.db.profile[key] end
	row.set = function(value)
		RaidMenu.db.profile[key] = value
		RaidMenu:Update()
	end
	return row
end

-- The place in the layout that was installed, or else the default.
local function ResetPosition()
	local settings, place = RaidMenu.db.profile, LUIm:GetLayoutSettings(RaidMenu, LUIm.db.profile.layout or "")
	settings.point, settings.x, settings.y = place.point, place.x, place.y
	RaidMenu:Update()
	LUIm.callbacks:Fire("OptionsChanged")
end

function RaidMenu:CreateSections()
	return {
		{title = L["Menu"], rows = {
			{kind = "text", text = L["In a fight the menu stays as it was when the fight began: the game does not let it be folded, unfolded or moved. Its signs and marks work there too, so unfold it before a fight if you want them."]},
			{kind = "toggle", name = L["Show it without a group"], desc = L["To see it and to put it in its place. It lasts until the next fight. The commands do nothing then."],
				get = function() return self.previewing == true end, set = function(value) self:SetPreview(value) end, disabled = function() return not self.enabled end},
			Row("toggle", L["Unfolded"], "unfolded", {desc = L["The same as a click on the handle."]}),
			Row("slider", L["Scale"], "scale", {min = 0.6, max = 2, step = 0.05, percent = true}),
		}},
		{title = L["What is in it"], note = L["Only what you may do at the moment is shown, and it changes with your rank in the group."], rows = {
			Row("toggle", L["Signs for the target"], "targets", {desc = L["The eight signs, and one button that takes them away."]}),
			Row("toggle", L["Marks on the ground"], "ground", {desc = L["The eight colors, and one button that takes them away."],
				disabled = function() return not self.HasGroundMarks() end}),
			Row("toggle", L["Commands"], "commands", {desc = L["Ready check, roles, countdown, party or raid, everybody an assistant, and leaving."]}),
		}},
		{title = L["Raid manager of the game"], rows = {
			Row("toggle", L["Hide it"], "hideGameManager", {
				desc = L["The tab at the left edge of the screen. It also has the difficulty, the filters of the game's raid frames and who may ping, which are not in this menu. If you join a group in a fight, it is there until the fight is over."]}),
		}},
		{title = L["Position"], rows = {
			Row("toggle", L["Lock position"], "locked", {desc = L["Unlocked, the handle and every empty place of the menu can be dragged, outside of combat."]}),
			Row("slider", L["Horizontal"], "x", {min = -2500, max = 2500, step = 1}),
			Row("slider", L["Vertical"], "y", {min = -1500, max = 1500, step = 1}),
			{kind = "buttons", buttons = {{text = L["Reset Position"], onClick = ResetPosition}}},
		}},
	}
end
