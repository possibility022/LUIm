--- The page "Quests" in the settings window.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Quests = LUIm:GetModule("Quests") ---@type LUImQuests

local ceil, format = math.ceil, string.format

-- What the setting does right now: a list that fits looks the same with and without it.
local function DescribeScrolling()
	local settings, needed = Quests.db.profile, Quests.enabled and Quests.needed
	if not needed then return L["Only a list that is higher than this scrolls. LUIm shows no list right now."] end
	needed = ceil(needed)
	local most = Quests.GetMostHeight(settings)
	if needed <= most then
		return format(L["Right now the setting changes nothing: the list needs %d and may be %d high, so all of it is seen. Make the height smaller to scroll."], needed, most)
	elseif settings.scrolling then
		return format(L["The list needs %d and may be %d high: the mouse wheel over it moves it."], needed, most)
	end
	return format(L["The list needs %d. With scrolling it would end at %d, and the mouse wheel would move it."], needed, most)
end

function Quests:CreateSections()
	local rows = LUIm.CreateRows({module = self, update = function()
		if self.frame then self:Update() end
	end})
	return {
		{rows = {
			{kind = "text", text = L["LUIm draws quests and achievements. While the game has something else for its list, such as a scenario, a bonus objective or a recipe, you see the list of the game, in the place it has in the Edit Mode."]},
		}},
		LUIm.CreateSection(L["Look"], {
			rows.Toggle(L["Tabs"], "tabs", {desc = L["Quests and achievements each have a tab. Without tabs they are below each other."]}),
			rows.Toggle(L["Levels of the quests"], "levels"),
			rows.Toggle(L["Hide what is done"], "hideDone", {desc = L["Objectives of a quest that are finished, while others are still open."]}),
			rows.Toggle(L["Buttons of Spoken"], "spoken", {desc = L["To play the quests that the addon Spoken can read aloud."], hidden = function() return _G.Spoken == nil end}),
			rows.Slider(L["Width"], "width", 160, 500), rows.FontSize("fontSize", 8, 24), rows.Background("opacity"), rows.NeonLine("neon"),
		}),
		rows.CreatePart(L["Scrolling"], {
			rows.Toggle(L["Enabled"], "scrolling", {desc = L["What does not fit into the height is reached with the mouse wheel. Without it the list becomes as long as it has to be."]}),
			rows.Slider(L["Height"], "height", 80, 1200, {desc = L["At most, and never more than the screen. The list is lower when there is less in it. Its place moves when there is no room for that height."]}),
			{kind = "text", text = DescribeScrolling},
		}),
		rows.CreatePart(L["Buttons for items"], {
			rows.Toggle(L["Enabled"], "items", {desc = L["The items to use for quests, beside the list in the order of the quests. The game lets them come and go outside of fights only."]}),
			rows.Slider(L["Size"], "itemSize", 16, 60),
		}),
		LUIm.CreateSection(L["Visibility"], {
			rows.Dropdown(L["In fights"], "fights", {{value = "show", text = L["Always there"]}, {value = "boss", text = L["Hidden against bosses"]}, {value = "hide", text = L["Hidden in every fight"]}},
				{desc = L["The buttons of the items stay, and so does the list of the game while it is shown instead."]}),
		}),
		rows.CreatePositionSection({unlock = "unlocked", desc = L["Unlocked, the list can be dragged anywhere with the mouse, outside of combat."], rows = {
			rows.Dropdown(L["Direction"], "direction", {{value = "auto", text = L["Automatic"]}, {value = "down", text = L["Down"]}, {value = "up", text = L["Up"]}},
				{desc = L["Up: the lower edge stays where it is, and more quests make the list higher. The order of the quests is the same. Automatic: up near the lower edge of the screen, down everywhere else."]}),
		}}),
	}
end

-- What the installer asks for, and its picture, see installer/steps.lua.
Quests.info.choices = {
	{kind = "slider", key = "opacity", name = L["Background"], min = 0, max = 1, step = 0.05, percent = true},
	{kind = "slider", key = "width", name = L["Width"], min = 160, max = 500, step = 1},
	{kind = "toggle", key = "tabs", name = L["Tabs"], desc = L["Quests and achievements each have a tab. Without tabs they are below each other."]},
	{kind = "toggle", key = "items", name = L["Buttons for items"]},
}
function Quests.info.drawPreview(canvas, settings)
	Quests.info.drawLayout(canvas, settings)
	local scale = canvas.scale
	local left, _, right, top = Quests:GetPlaceOf(settings)
	if settings.tabs then
		local r, g, b = LUIm:GetAccent()
		for i = 1, 2 do -- the chosen one, and the other
			local tab = canvas:Box(3, i == 1 and r or 0.5, i == 1 and g or 0.5, i == 1 and b or 0.5)
			tab:SetSize((right - left) * 0.3 * scale, 2)
			tab:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", (left + (i - 1) * (right - left) * 0.35) * scale, top * scale)
		end
	end
	if not settings.items then return end
	local isRight = (left + right) / 2 > UIParent:GetWidth() / 2
	local item = canvas:Box(3, 0.45, 0.45, 0.5)
	item:SetSize(settings.itemSize * scale, settings.itemSize * scale)
	item:SetPoint(isRight and "TOPRIGHT" or "TOPLEFT", canvas, "BOTTOMLEFT", (isRight and left - 4 or right + 4) * scale, top * scale)
end
