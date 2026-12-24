--- The settings page of the damage meter, and its picture in the installer.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Meter = LUIm:GetModule("DamageMeter") ---@type LUImDamageMeter

local ipairs, issecretvalue, type = ipairs, issecretvalue, type

local function GetMeter()
	local meter = _G.DamageMeter
	return meter and type(meter.GetBarHeight) == "function" and type(meter.GetBarSpacing) == "function" and meter or nil
end

local function IsTurnedOff()
	local cvars = _G.C_CVar
	return GetMeter() ~= nil and cvars ~= nil and cvars.GetCVar("damageMeterEnabled") == "0"
end

local function DescribeEditMode()
	local meter = GetMeter()
	if not meter then return L["There is no damage meter in this game."] end
	return L["Height of the entries, space between them, numbers, place and size belong to the game and are changed in its Edit Mode; the menu behind the wheel of the meter opens it. The look is made for entries %d high and %d apart, now they are %d and %d."]
		:format(Meter.HEIGHT, Meter.SPACE, meter:GetBarHeight(), meter:GetBarSpacing())
end

local function GetTextures()
	local items = LUIm:GetMediaItems("statusbar")
	table.insert(items, 1, {value = "", text = L["Plain"]})
	return items
end

local function IsLayoutHidden() return not Meter.enabled or GetMeter() == nil end

function Meter:CreateSections()
	local rows = LUIm.CreateRows({module = self, update = function()
		if self.enabled then self:Update() end
	end})
	return {
		{hidden = function() return not IsTurnedOff() end, rows = {
			{kind = "text", text = L["The damage meter is turned off in the game. The switch \"Damage\" of the dock turns it on."]},
		}},
		LUIm.CreateSection(L["Window"], {
			rows.Dropdown(L["Title"], "title", {{value = "mouse", text = L["Under the mouse"]}, {value = "always", text = L["Always"]}},
				{desc = L["The time, the name of the list and the buttons. Their place stays free while they are hidden."]}),
			rows.Font("font", {desc = L["For the title and the entries."]}),
			rows.Slider(L["Font size of the title"], "titleSize", 8, 18),
			rows.Background("opacity", {desc = L["How dark the panel behind the entries is. It takes the place of the background of the game."]}),
			rows.NeonLine("neon"),
		}),
		LUIm.CreateSection(L["Entries"], {
			rows.Toggle(L["Icons"], "icons", {desc = L["The class or specialization beside the name. The spells of one player always have their icon."]}),
			rows.FontSize("fontSize", 8, 24, {desc = L["The text is smaller where the entries are too low for it."]}),
			rows.Toggle(L["Names in the color of the class"], "classNames", {desc = L["Turned off, they are white. The line keeps its color."]}),
		}),
		LUIm.CreateSection(L["Line of an entry"], {
			rows.Slider(L["Thickness"], "line", 1, 12, {desc = L["The text gets smaller when it has to make room. In low entries a thick line is cut down."]}),
			rows.Dropdown(L["Texture"], "texture", GetTextures), rows.Toggle(L["Glow"], "glow"),
			rows.Background("emptyAlpha", {desc = L["The dark line behind it, which is as long as the whole entry."]}),
		}),
		{title = L["Edit Mode"], rows = {
			{kind = "text", text = DescribeEditMode},
			{kind = "text", hidden = IsLayoutHidden, text = function()
				return self.DescribeLayout() .. " " .. L["LUIm can set height, space and numbers there by itself, in a layout of its own. This is new and has not been proven in the game yet: if something is wrong afterwards, go back with the button here, or choose your old layout in the Edit Mode."]
			end},
			{kind = "buttons", hidden = IsLayoutHidden, buttons = {{text = L["Set Up the Edit Mode"], onClick = function() self:AskForLayout() end}}},
			{kind = "buttons", hidden = function() return IsLayoutHidden() or not self:CanReturn() end, buttons = {{text = L["Back to Your Layout"], onClick = function() self:AskForReturn() end}}},
		}},
	}
end

-- The window stands where the player has it, because no layout moves it.
-- The game keeps its place, so no layout changes it.
function Meter.info.getAreas(add)
	if _G.DamageMeter and _G.DamageMeter:IsShown() then add(Meter.info.title, LUIm.GetArea(_G.DamageMeter)) end
end

function Meter.info.drawLayout(canvas, settings)
	local frame = _G.DamageMeter
	local left, bottom, width, height
	if frame then left, bottom, width, height = frame:GetRect() end
	if issecretvalue(left) or not left then return end
	local scale = canvas.scale
	local box = canvas:Box(1, 0, 0, 0, settings.opacity)
	box:SetSize(width * scale, height * scale)
	box:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", left * scale, bottom * scale)
	for _, side in ipairs({"TOP", "BOTTOM"}) do
		if settings.neon == "both" or settings.neon == side:lower() then
			local line = canvas:Box(2, LUIm:GetAccent())
			line:SetPoint(side .. "LEFT", box, side .. "LEFT", 0, 0)
			line:SetPoint(side .. "RIGHT", box, side .. "RIGHT", 0, 0)
			line:SetHeight(1)
		end
	end
	for i, class in ipairs({"MAGE", "WARRIOR", "HUNTER"}) do
		local r, g, b = LUIm:GetColor(class)
		local bar = canvas:Box(2, r, g, b)
		bar:SetSize(width * (1.1 - i / 5) * scale, 1)
		bar:SetPoint("TOPLEFT", box, "TOPLEFT", 1, -i * height * scale / 4)
	end
end

-- What the installer asks for, and its picture, see installer/steps.lua.
Meter.info.choices = {
	{kind = "slider", key = "opacity", name = L["Background"], min = 0, max = 1, step = 0.05, percent = true},
	{kind = "dropdown", key = "neon", name = L["Neon line"], items = LUIm.GetNeonItems()},
	{kind = "toggle", key = "icons", name = L["Icons"], desc = L["The class or specialization beside the name. The spells of one player always have their icon."]},
}
