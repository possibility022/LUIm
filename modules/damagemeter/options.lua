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
	local function Row(kind, name, key, row)
		row.kind, row.name = kind, name
		row.get = function() return self.db.profile[key] end
		row.set = function(value)
			self.db.profile[key] = value
			if self.enabled then self:Update() end
		end
		return row
	end
	return {
		{hidden = function() return not IsTurnedOff() end, rows = {
			{kind = "text", text = L["The damage meter is turned off in the game. The switch \"Damage\" of the dock turns it on."]},
		}},
		{title = L["Window"], rows = {
			Row("slider", L["Background"], "opacity", {min = 0, max = 1, step = 0.05, percent = true, desc = L["How dark the panel behind the entries is. It takes the place of the background of the game."]}),
			Row("dropdown", L["Neon line"], "neon", {items = {
				{value = "top", text = L["Top"]}, {value = "bottom", text = L["Bottom"]}, {value = "both", text = L["Both"]}, {value = "none", text = L["None"]},
			}}),
			Row("dropdown", L["Title"], "title", {items = {
				{value = "mouse", text = L["Under the mouse"]}, {value = "always", text = L["Always"]},
			}, desc = L["The time, the name of the list and the buttons. Their place stays free while they are hidden."]}),
			Row("slider", L["Size of the title"], "titleSize", {min = 8, max = 18, step = 1}),
		}},
		{title = L["Entries"], rows = {
			Row("toggle", L["Icons"], "icons", {desc = L["The class or specialization beside the name. The spells of one player always have their icon."]}),
			Row("dropdown", L["Font"], "font", {items = function() return LUIm:GetMediaItems("font") end}),
			Row("slider", L["Size of the text"], "fontSize", {min = 8, max = 24, step = 1, desc = L["The text is smaller where the entries are too low for it."]}),
			Row("toggle", L["Names in the color of the class"], "classNames", {desc = L["Turned off, they are white. The line keeps its color."]}),
		}},
		{title = L["Line of an entry"], rows = {
			Row("slider", L["Thickness"], "line", {min = 1, max = 12, step = 1, desc = L["The text gets smaller when it has to make room. In low entries a thick line is cut down."]}),
			Row("dropdown", L["Texture"], "texture", {preview = "texture", items = GetTextures}),
			Row("toggle", L["Glow"], "glow", {}),
			Row("slider", L["Dark line behind it"], "emptyAlpha", {min = 0, max = 1, step = 0.05, percent = true, desc = L["It is as long as the whole entry."]}),
		}},
		{title = L["Edit Mode"], rows = {
			{kind = "text", text = DescribeEditMode},
			{kind = "text", hidden = IsLayoutHidden, text = function()
				return self.DescribeLayout() .. " " .. L["LUIm can set height, space and numbers there by itself, in a layout of its own. This is new and has not been proven in the game yet: if something is wrong afterwards, go back with the button here, or choose your old layout in the Edit Mode."]
			end},
			{kind = "buttons", hidden = IsLayoutHidden, buttons = {{text = L["Set up the Edit Mode"], onClick = function() self:AskForLayout() end}}},
			{kind = "buttons", hidden = function() return IsLayoutHidden() or not self:CanReturn() end, buttons = {{text = L["Back to your layout"], onClick = function() self:AskForReturn() end}}},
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
	if settings.neon == "top" or settings.neon == "both" then
		local line = canvas:Box(2, LUIm:GetAccent())
		line:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
		line:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, 0)
		line:SetHeight(1)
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
	{kind = "dropdown", key = "neon", name = L["Neon line"], items = {
		{value = "top", text = L["Top"]}, {value = "bottom", text = L["Bottom"]}, {value = "both", text = L["Both"]}, {value = "none", text = L["None"]},
	}},
	{kind = "toggle", key = "icons", name = L["Icons"], desc = L["The class or specialization beside the name. The spells of one player always have their icon."]},
}
