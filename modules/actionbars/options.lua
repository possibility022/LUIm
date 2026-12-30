--- The pages "Action Bars" in the settings window, and what the installer shows and asks for.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bars = LUIm:GetModule("ActionBars") ---@type LUImActionBars

local ipairs, min = ipairs, math.min

local function GetName(key)
	if key == "pet" then return L["Pet bar"] end
	if key == "stance" then return L["Stance bar"] end
	return L["Bar %d"]:format(tonumber(key:sub(4)))
end

local KEYS = {}
for _, id in ipairs(Bars.IDS) do KEYS[#KEYS + 1] = "bar" .. id end
KEYS[#KEYS + 1], KEYS[#KEYS + 2] = "pet", "stance"

local function Update() Bars:Update() end

local function CreateBarSection(key)
	local rows = LUIm.CreateRows({module = Bars, update = Update, find = function(profile) return profile.bars[key] end})
	local most = (key == "pet" or key == "stance") and 10 or 12
	local line, x, y = rows.Offsets()
	return LUIm.CreateSection(GetName(key), rows.Part({
		rows.Enabled(),
		rows.Slider(L["Buttons"], "buttons", 1, most),
		rows.Slider(L["Buttons in a row"], "perRow", 1, most, {desc = L["1 makes a column."]}),
		rows.Scale("scale"),
		rows.Toggle(L["Only under the mouse"], "mouseOnly", {desc = L["The bar is not seen until the mouse is on it, or something is dragged."]}),
		rows.Dropdown(L["Corner"], "point", LUIm.POINTS, {desc = L["The corner or side of the screen the bar is measured from."]}),
		line, x, y,
	}), {fold = function() return true end, note = function() if not Bars.db.profile.bars[key].enabled then return L["off"] end end})
end

function Bars:CreateSections()
	local rows = LUIm.CreateRows({module = self, update = Update})
	return {
		{rows = {
			{kind = "text", text = function() return Bars.GetProblem() or L["Spells, items and macros stay where they are: these are the bars of the game, drawn by LUIm. Keys are those of the game, and those you set in Bartender4."] end},
			{kind = "text", text = L["Unlocked, every bar can be dragged, outside of combat. Turned off, the bars of the game come back after /reload."]},
		}},
		LUIm.CreateSection(L["All bars"], {
			rows.Toggle(L["Lock position"], "locked"),
			rows.Slider(L["Space between the buttons"], "spacing", 0, 20),
			rows.Toggle(L["Empty buttons"], "showEmpty", {desc = L["Show places that have nothing on them."]}),
			rows.Toggle(L["Key names"], "hotkeys"),
			rows.Toggle(L["Macro names"], "macroNames"),
			rows.Toggle(L["Tooltips"], "tooltips"),
		}),
	}
end

Bars.info.pages = function()
	local sections = {}
	for _, key in ipairs(KEYS) do sections[#sections + 1] = CreateBarSection(key) end
	return {{id = "actionbars:bars", title = L["Single Bars"], sections = sections}}
end

-- What the installer asks for, and what it shows, see installer/steps.lua.
Bars.info.choices = {
	{kind = "slider", key = "spacing", name = L["Space between the buttons"], min = 0, max = 20, step = 1},
	{kind = "toggle", key = "hotkeys", name = L["Key names"], desc = L["The key on each button."]},
}

-- The pet bar has ten places; stances only as many as the character has.
local function GetCount(settings, key)
	local count = settings.bars[key].buttons
	if key == "stance" then return min(count, GetNumShapeshiftForms()) end
	return count
end

local function ForEachBar(settings, func)
	for _, key in ipairs(KEYS) do
		local count = settings.bars[key].enabled and GetCount(settings, key) or 0
		if count > 0 then func(key, count) end
	end
end

Bars.info.getAreas = function(add, settings)
	if Bars.GetOtherAddon() then return end
	ForEachBar(settings, function(key, count) add(GetName(key), Bars.GetArea(settings, key, count)) end)
end

Bars.info.drawLayout = function(canvas, settings)
	local scale = canvas.scale
	local r, g, b = LUIm:GetAccent()
	ForEachBar(settings, function(key, count)
		local bar = settings.bars[key]
		local left, _, _, top = Bars.GetArea(settings, key, count)
		local size = ((key == "pet" or key == "stance") and 30 or 45) * bar.scale
		local step = size + settings.spacing * bar.scale
		local columns = math.max(1, min(bar.perRow, count))
		for i = 0, count - 1 do
			local box = canvas:Box(2, r, g, b, 0.85)
			box:SetSize(size * scale, size * scale)
			box:SetPoint("TOPLEFT", canvas, "BOTTOMLEFT", (left + i % columns * step) * scale, (top - math.floor(i / columns) * step) * scale)
		end
	end)
end
