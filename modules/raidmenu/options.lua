--- The page "Group Menu" in the settings window.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local RaidMenu = LUIm:GetModule("RaidMenu") ---@type LUImRaidMenu

-- Shown without a group until the next fight, see options/window.lua.
RaidMenu.info.preview = {
	isShown = function(self) return self.previewing == true end,
	set = function(self, shown) self:SetPreview(shown) end,
}

-- Then there is nothing to unfold.
local function IsEmpty()
	local settings = RaidMenu.db.profile
	return not (settings.targets or settings.ground and RaidMenu.HasGroundMarks() or settings.commands)
end

function RaidMenu:CreateSections()
	local rows = LUIm.CreateRows({module = self, update = function() self:Update() end})
	return {
		{rows = {
			{kind = "text", text = L["In a fight the menu stays as it was when the fight began: the game does not let it be folded, unfolded or moved. Its signs and marks work there too, so unfold it before a fight if you want them."]},
			{kind = "text", text = L["\"Show Preview\" below brings the menu up without a group, to see it and to put it in its place. It lasts until the next fight, and the commands do nothing then."]},
		}},
		LUIm.CreateSection(L["Look"], {
			rows.Scale("scale"),
			rows.Background("opacity", {desc = L["Of the handle and the menu."]}), rows.NeonLine("neon"),
			rows.Percent(L["Opacity of the handle"], "handleAlpha", 0, 1, {desc = L["While the menu is folded and the mouse is somewhere else. At 0 the handle only appears under the mouse."]}),
		}),
		LUIm.CreateSection(L["Contents"], {
			rows.Toggle(L["Signs for the target"], "targets", {desc = L["The eight signs, and one button that takes them away."]}),
			rows.Toggle(L["Marks on the ground"], "ground", {desc = L["The eight colors, and one button that takes them away."],
				disabled = function() return not self.HasGroundMarks() end}),
			rows.Toggle(L["Commands"], "commands", {desc = L["Ready check, roles, countdown, party or raid, everybody an assistant, and leaving."]}),
		}, {note = L["Only what you may do at the moment is shown, and it changes with your rank in the group."]}),
		LUIm.CreateSection(L["Use"], {
			rows.Toggle(L["Unfolded"], "unfolded", {desc = L["The same as a click on the handle."], disabled = IsEmpty}),
			rows.Toggle(L["Tooltips"], "tooltips", {desc = L["What the handle and each button do."]}),
			rows.Toggle(L["Hide the game's raid manager"], "hideGameManager", {
				desc = L["The tab at the left edge of the screen. It also has the difficulty, the filters of the game's raid frames and who may ping, which are not in this menu. If you join a group in a fight, it is there until the fight is over."]}),
		}),
		rows.CreatePositionSection({lock = "locked", desc = L["Unlocked, the handle and every empty place of the menu can be dragged, outside of combat."]}),
	}
end

-- What the installer asks for, and its picture, see installer/steps.lua.
RaidMenu.info.choices = {
	{kind = "slider", key = "scale", name = L["Scale"], min = 0.5, max = 2, step = 0.05, percent = true},
	{kind = "toggle", key = "unfolded", name = L["Unfolded"], desc = L["The same as a click on the handle."]},
}
local MENU_WIDTH, MENU_HEIGHT = 235, 150 -- about; the real height depends on what is in it
function RaidMenu.info.drawPreview(canvas, settings)
	RaidMenu.info.getAreas(function(_, left, bottom, right, top)
		canvas:Outline(left, bottom, right, top)
		if not settings.unfolded then return end
		local scale = canvas.scale
		local isLeft, isTop = left + right < UIParent:GetWidth(), top + bottom > UIParent:GetHeight()
		local menu = canvas:Box(1, 0.04, 0.04, 0.04)
		menu:SetSize(MENU_WIDTH * settings.scale * scale, MENU_HEIGHT * settings.scale * scale)
		menu:SetPoint((isTop and "TOP" or "BOTTOM") .. (isLeft and "LEFT" or "RIGHT"), canvas, "BOTTOMLEFT",
			(isLeft and right + 7 * settings.scale or left - 7 * settings.scale) * scale, (isTop and top or bottom) * scale)
		canvas:Lines(menu, 4, 22 * settings.scale, 12)
	end, settings)
end
