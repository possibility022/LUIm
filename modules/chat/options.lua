--- The settings page of the chat, and its picture in the installer.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Chat = LUIm:GetModule("Chat") ---@type LUImChat

local LINES = {0.62, 0.45, 0.8, 0.55} -- how long the texts in the picture are

function Chat:CreateSections()
	local function Row(kind, name, key, part, row)
		row.kind, row.name = kind, name
		row.get = function() return self.db.profile[key] end
		row.set = function(value)
			self.db.profile[key] = value
			if self.enabled then self:Update() end
		end
		row.disabled = function() return self:IsLeftToPrat(part) end
		return row
	end
	local function HasPrat() return self:DescribePrat() ~= nil end
	return {
		{hidden = function() return not HasPrat() end, rows = {{kind = "text", text = function()
			return L["Prat takes care of: %s. LUIm leaves that alone. Turn it off in Prat if LUIm should do it, or let the page \"Other Addons\" of the installer do so in a copy of your profile."]:format(self:DescribePrat() or "")
		end}}},
		{title = L["General"], note = L["The place and the size of the chat are set in the Edit Mode of the game."], rows = {
			Row("slider", L["Background"], "opacity", "background", {min = 0, max = 1, step = 0.05, percent = true, desc = L["How dark the panel behind the chat is. It takes the place of the background the game has for each window."]}),
			Row("dropdown", L["Font"], "font", "font", {items = function() return LUIm:GetMediaItems("font") end,
				desc = L["For the text, the names of the tabs and the box to type into."]}),
			{kind = "slider", name = L["Font size"], min = 10, max = 24, step = 1, setOnRelease = true,
				desc = function()
					if self:HasPratSize() then return L["Prat sets the size now, in its module \"Font\"."] end
					return L["For the main window and those of the same size. The game keeps it for this character. Right click a tab to give one window another size."]
				end,
				hidden = function() return not self:GetTextSize() end, disabled = function() return self:HasPratSize() end,
				get = function() return self:GetTextSize() end, set = function(value) self:SetTextSize(value) end},
			Row("dropdown", L["Outline"], "outline", "font", {items = {{value = "", text = L["As in the game"]}, {value = "OUTLINE", text = L["Thin"]}, {value = "THICKOUTLINE", text = L["Thick"]}}}),
			Row("toggle", L["Keep old lines"], "keepMessages", "fading", {desc = function()
				if self:IsLeftToPrat("fading") then return L["Prat decides about that now, in its module \"Fading\"."] end
				return L["The game lets lines fade out after a while. With this they stay."]
			end}),
			{kind = "text", hidden = function() return not self:HasPratBubbles() end, text = L["Speech bubbles get the same font from Prat. Their size is set there, under \"Bubbles\"."]},
		}},
		{title = L["Tabs"], rows = {
			Row("toggle", L["Always show the tabs"], "keepTabs", "tabs", {desc = L["Otherwise they appear while the mouse is over the chat, and for a new whisper."]}),
			Row("toggle", L["Hide the buttons too"], "hideButtons", "buttons", {desc = L["The buttons beside the chat come and go with the tabs."]}),
		}},
		{title = L["Box to type into"], rows = {
			Row("slider", L["Background"], "boxOpacity", "box", {min = 0, max = 1, step = 0.05, percent = true}),
			Row("toggle", L["Below the text"], "boxBelow", "box", {desc = L["Otherwise it takes the place of the tabs while you type."]}),
		}},
	}
end

-- The window stands where the player has it, because no layout moves it.
-- The game keeps the place of the chat, so no layout changes it.
function Chat.info.getAreas(add)
	if _G.ChatFrame1 then add(L["Chat"], LUIm.GetArea(_G.ChatFrame1)) end
end

function Chat.info.drawLayout(canvas, settings)
	local scale, frame = canvas.scale, _G.ChatFrame1
	local left, bottom, width, height = 32, 95, 430, 120
	if frame and frame:GetLeft() then left, bottom, width, height = frame:GetLeft(), frame:GetBottom(), frame:GetSize() end
	local box = canvas:Box(1, 0, 0, 0, settings.opacity)
	box:SetSize(width * scale, height * scale)
	box:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", left * scale, bottom * scale)
	for i, length in ipairs(LINES) do
		local line = canvas:Box(2, 0.75, 0.75, 0.75, 0.6)
		line:SetSize(width * length * scale, 2)
		line:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 3, (i - 0.5) * height * scale / (#LINES + 1))
	end
end

-- What the installer asks for, and its picture, see installer/steps.lua.
Chat.info.choices = {
	{kind = "slider", key = "opacity", name = L["Background"], min = 0, max = 1, step = 0.05, percent = true},
	{kind = "toggle", key = "keepTabs", name = L["Always show the tabs"], desc = L["Otherwise they appear while the mouse is over the chat, and for a new whisper."]},
	{kind = "toggle", key = "hideButtons", name = L["Hide the buttons too"], desc = L["The buttons beside the chat come and go with the tabs."]},
}
