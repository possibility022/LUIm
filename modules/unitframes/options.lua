--- The pages of the unit frames in the settings window: the shared style, and a page for every unit.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames

local format, ipairs = string.format, ipairs

local function Style() return UnitFrames.db.profile.style end

local POINTS = {
	{value = "TOPLEFT", text = L["Top Left"]}, {value = "TOP", text = L["Top"]}, {value = "TOPRIGHT", text = L["Top Right"]},
	{value = "LEFT", text = L["Left"]}, {value = "CENTER", text = L["Center"]}, {value = "RIGHT", text = L["Right"]},
	{value = "BOTTOMLEFT", text = L["Bottom Left"]}, {value = "BOTTOM", text = L["Bottom"]}, {value = "BOTTOMRIGHT", text = L["Bottom Right"]},
}
local VERTICAL = {{value = "UP", text = L["Up"]}, {value = "DOWN", text = L["Down"]}}
local HORIZONTAL = {{value = "LEFT", text = L["Left"]}, {value = "RIGHT", text = L["Right"]}}

-- ####################################################################################################################
-- ##### Rows #########################################################################################################
-- ####################################################################################################################

--- Makes rows for a table of settings. `find` is asked for the table every time: it is another one after a change of the profile.
---@param find function
---@param key string? @ the unit to update, all without it
local function Rows(find, key)
	local make = {}
	local function Row(kind, name, setting, row)
		row = row or {}
		row.kind, row.name = kind, name
		row.get = row.get or function() return find()[setting] end
		row.set = row.set or function(value)
			find()[setting] = value
			UnitFrames:Update(key)
		end
		return row
	end
	local function Off() return not find().enabled end
	function make.Toggle(name, setting, row) return Row("toggle", name, setting, row) end
	function make.Slider(name, setting, low, high, row)
		row = row or {}
		row.min, row.max, row.step = low, high, row.step or 1
		return Row("slider", name, setting, row)
	end
	function make.Dropdown(name, setting, items, row)
		row = row or {}
		row.items = items
		return Row("dropdown", name, setting, row)
	end
	function make.Media(name, setting, kind, row)
		return make.Dropdown(name, setting, function() return LUIm:GetMediaItems(kind) end, row)
	end
	function make.Color(name, setting, row)
		row = row or {}
		row.set = function(r, g, b, a)
			local color = find()[setting]
			color.r, color.g, color.b, color.a = r, g, b, a or 1
			UnitFrames:Update(key)
		end
		return Row("color", name, setting, row)
	end
	--- Every row but the first is disabled while the part is turned off.
	function make.Part(rows)
		for i = 2, #rows do
			local own = rows[i].disabled
			rows[i].disabled = own and function() return Off() or own() end or Off
		end
		return rows
	end
	--- A color by a rule, and the own one that belongs to it.
	function make.ColorRule(name, rules)
		return make.Dropdown(name, "color", rules),
			make.Color(L["Custom color"], "custom", {disabled = function() return find().color ~= "custom" end})
	end
	return make
end

-- ####################################################################################################################
-- ##### Style ########################################################################################################
-- ####################################################################################################################

local function CreateResetSection(text, question, reset)
	return {rows = {{kind = "buttons", buttons = {{text = text, style = "Danger", confirm = question, onClick = reset}}}}}
end

local function CreatePreviewRow()
	return {
		kind = "toggle", name = L["Show all frames"], desc = L["Fills every frame with yourself, to set them up. Ends when a fight starts."],
		disabled = function() return not UnitFrames.enabled end,
		get = function() return UnitFrames.previewing end,
		set = function(shown) if shown then UnitFrames:StartPreview() else UnitFrames:StopPreview() end end,
	}
end

function UnitFrames:CreateStyleSections()
	local make = Rows(Style)
	return {
		{title = L["Preview"], rows = {CreatePreviewRow()}},
		{title = L["Bars"], rows = {
			make.Media(L["Health texture"], "healthTexture", "statusbar"),
			make.Media(L["Power texture"], "powerTexture", "statusbar"),
			make.Media(L["Cast bar texture"], "castbarTexture", "statusbar"),
			make.Toggle(L["Smooth bars"], "smooth", {desc = L["Bars glide to a new value instead of jumping."]}),
		}},
		{title = L["Border and background"], rows = {
			make.Media(L["Border"], "border", "border"),
			make.Color(L["Border color"], "borderColor", {hasAlpha = true}),
			make.Slider(L["Thickness"], "borderSize", 1, 20),
			make.Slider(L["Distance"], "padding", 1, 20, {desc = L["How far the border reaches beyond the frame."]}),
			make.Color(L["Background color"], "background", {hasAlpha = true}),
		}},
		{title = L["Texts"], rows = {
			make.Media(L["Font"], "font", "font"),
			make.Dropdown(L["Outline"], "outline", {
				{value = "", text = L["None"]}, {value = "OUTLINE", text = L["Thin"]}, {value = "THICKOUTLINE", text = L["Thick"]},
			}),
		}},
		CreateResetSection(L["Reset the Style"], L["Reset the style to its default values? The settings of the units stay."], function() self:Reset() end),
	}
end

-- ####################################################################################################################
-- ##### Units: Frame #################################################################################################
-- ####################################################################################################################

local BAR_COLORS = {{value = "class", text = L["Class or Reaction"]}, {value = "custom", text = L["Custom"]}}
local HEALTH_COLORS = {BAR_COLORS[1], {value = "health", text = L["Health Left"]}, BAR_COLORS[2]}
local POWER_COLORS = {BAR_COLORS[1], {value = "power", text = L["Resource"]}, BAR_COLORS[2]}

local function CreateFrameSections(info)
	local key = info.key
	local function Unit() return UnitFrames.db.profile.units[key] end
	local make = Rows(Unit, key)
	local health = Rows(function() return Unit().health end, key)
	local power = Rows(function() return Unit().power end, key)
	local defaults = UnitFrames.info.defaults.profile.units[key]

	local general = {make.Toggle(L["Enabled"], "enabled"), CreatePreviewRow(), make.Slider(L["Width"], "width", 30, 500)}
	if defaults.showPlayer ~= nil then general[#general + 1] = make.Toggle(L["Show yourself"], "showPlayer") end
	if defaults.spacing then general[#general + 1] = make.Slider(L["Spacing"], "spacing", 0, 150) end
	if defaults.grow then general[#general + 1] = make.Dropdown(L["Direction"], "grow", VERTICAL) end
	if defaults.groupsPerRow then
		general[#general + 1] = make.Slider(L["Groups per row"], "groupsPerRow", 1, 8)
		general[#general + 1] = make.Slider(L["Space between groups"], "groupSpacing", 0, 50)
	end
	if defaults.fade then
		general[#general + 1] = make.Slider(L["Opacity out of range"], "fade", 0.1, 1, {step = 0.05, percent = true})
	end

	local place = {make.Dropdown(info.parent and L["Own corner"] or L["Place on the screen"], "point", POINTS)}
	if info.parent then place[2] = make.Dropdown(L["Corner of the other frame"], "relativePoint", POINTS) end
	place[#place + 1] = make.Slider(L["Horizontal"], "x", -1500, 1500)
	place[#place + 1] = make.Slider(L["Vertical"], "y", -1000, 1000)

	local healthRule, healthColor = health.ColorRule(L["Color"], HEALTH_COLORS)
	local powerRule, powerColor = power.ColorRule(L["Color"], POWER_COLORS)
	local sections = {
		{title = L["General"], rows = general},
		{title = L["Position"], note = info.parent and format(L["tied to: %s"], UnitFrames.unitInfo[info.parent].title), rows = place},
		{title = L["Health"], rows = {
			health.Slider(L["Height"], "height", 4, 100), healthRule, healthColor,
			health.Toggle(L["Heals and shields"], "prediction", {desc = L["Shows heals on their way and absorbing shields on the bar."]}),
		}},
		{title = L["Power"], rows = power.Part({power.Toggle(L["Enabled"], "enabled"), power.Slider(L["Height"], "height", 1, 50), powerRule, powerColor})},
	}
	if defaults.classpower then
		local points = Rows(function() return Unit().classpower end, key)
		sections[#sections + 1] = {title = L["Class resource"], note = L["combo points, runes and others"], rows = points.Part({
			points.Toggle(L["Enabled"], "enabled"), points.Slider(L["Height"], "height", 2, 40), points.Slider(L["Spacing"], "spacing", 0, 10),
		})}
		local mana = Rows(function() return Unit().mana end, key)
		sections[#sections + 1] = {title = L["Second resource"], note = L["mana of a druid in a form and the like"], rows = mana.Part({
			mana.Toggle(L["Enabled"], "enabled"), mana.Slider(L["Height"], "height", 2, 40),
		})}
	end
	sections[#sections + 1] = CreateResetSection(L["Reset This Unit"], format(L["Reset all settings of \"%s\" to their default values?"], info.title),
		function() UnitFrames:Reset(key) end)
	return sections
end

-- ####################################################################################################################
-- ##### Units: Texts, Cast Bar, Auras, Icons #########################################################################
-- ####################################################################################################################

local TEXTS = {{"name", L["Name"]}, {"health", L["Health"]}, {"percent", L["Percent"]}, {"power", L["Power"]}}
local TEXT_COLORS = {BAR_COLORS[1], {value = "power", text = L["Resource"]}, BAR_COLORS[2]}

local function CreateTextSections(info)
	local sections = {}
	for i, text in ipairs(TEXTS) do
		local id = text[1]
		local make = Rows(function() return UnitFrames.db.profile.units[info.key].texts[id] end, info.key)
		local rule, color = make.ColorRule(L["Color"], TEXT_COLORS)
		local rows = {
			make.Toggle(L["Enabled"], "enabled"), make.Dropdown(L["Shows"], "format", UnitFrames.textFormats[id]),
			make.Slider(L["Size"], "size", 6, 48),
			make.Slider(L["Longest width"], "width", 0, 400, {desc = L["A longer text is cut off. 0 is no limit."]}), rule, color,
			make.Dropdown(L["Own corner"], "point", POINTS), make.Dropdown(L["Corner of the frame"], "relativePoint", POINTS),
			make.Slider(L["Horizontal"], "x", -300, 300), make.Slider(L["Vertical"], "y", -200, 200),
		}
		if id == "percent" then rows[#rows + 1] = make.Toggle(L["Also with full health"], "whenFull") end
		sections[i] = {title = text[2], rows = make.Part(rows)}
	end
	return sections
end

local function CreateCastbarSections(info)
	local make = Rows(function() return UnitFrames.db.profile.units[info.key].castbar end, info.key)
	local defaults = UnitFrames.info.defaults.profile.units[info.key].castbar
	local rule, color = make.ColorRule(L["Color"], BAR_COLORS)
	local rows = {
		make.Toggle(L["Enabled"], "enabled", {desc = info.key == "player" and L["While it is off, the cast bar of the game is used."] or nil}),
		make.Toggle(L["Icon"], "icon"), make.Slider(L["Width"], "width", 30, 800), make.Slider(L["Height"], "height", 6, 80), rule, color,
		make.Slider(L["Text size"], "size", 6, 40), make.Toggle(L["Time"], "time"),
	}
	if defaults.latency ~= nil then
		rows[#rows + 1] = make.Toggle(L["Latency"], "latency", {desc = L["Marks the end of a cast, when the next one can already be started."]})
	end
	rows[#rows + 1] = make.Dropdown(L["Own corner"], "point", POINTS)
	rows[#rows + 1] = make.Dropdown(defaults.screen and L["Place on the screen"] or L["Corner of the frame"], "relativePoint", POINTS)
	rows[#rows + 1] = make.Slider(L["Horizontal"], "x", -1500, 1500)
	rows[#rows + 1] = make.Slider(L["Vertical"], "y", -1000, 1000)
	return {{title = L["Cast bar"], rows = make.Part(rows)}}
end

local function CreateAuraSections(info)
	local sections = {}
	for _, kind in ipairs({{"buffs", L["Buffs"]}, {"debuffs", L["Debuffs"]}}) do
		local id = kind[1]
		if UnitFrames.info.defaults.profile.units[info.key][id] then
			local make = Rows(function() return UnitFrames.db.profile.units[info.key][id] end, info.key)
			sections[#sections + 1] = {title = kind[2], rows = make.Part({
				make.Toggle(L["Enabled"], "enabled"), make.Toggle(L["Only my own"], "mine"), make.Slider(L["Size"], "size", 8, 60),
				make.Slider(L["Number"], "count", 1, 40), make.Slider(L["Per row"], "perRow", 1, 40), make.Slider(L["Spacing"], "spacing", 0, 20),
				make.Dropdown(L["Horizontal direction"], "growX", HORIZONTAL), make.Dropdown(L["Vertical direction"], "growY", VERTICAL),
				make.Dropdown(L["Own corner"], "point", POINTS), make.Dropdown(L["Corner of the frame"], "relativePoint", POINTS),
				make.Slider(L["Horizontal"], "x", -300, 300), make.Slider(L["Vertical"], "y", -300, 300),
			})}
		end
	end
	return sections
end

local ICONS = {
	{"raid", L["Raid marker"]}, {"leader", L["Leader"]}, {"role", L["Role"]}, {"ready", L["Ready check"]}, {"resting", L["Resting"]}, {"combat", L["Combat"]},
}

local function CreateIconSections(info)
	local sections = {}
	for _, icon in ipairs(ICONS) do
		local id = icon[1]
		if UnitFrames.info.defaults.profile.units[info.key].icons[id] then
			local make = Rows(function() return UnitFrames.db.profile.units[info.key].icons[id] end, info.key)
			sections[#sections + 1] = {title = icon[2], rows = make.Part({make.Toggle(L["Enabled"], "enabled"), make.Slider(L["Size"], "size", 6, 80)})}
		end
	end
	return sections
end

-- ####################################################################################################################
-- ##### Pages ########################################################################################################
-- ####################################################################################################################

function UnitFrames:CreateUnitPages()
	local pages = {}
	for _, info in ipairs(self.units) do
		if self:IsAvailable(info.key) then
			local defaults = self.info.defaults.profile.units[info.key]
			local tabs = {
				{id = "frame", text = L["Frame"], sections = function() return CreateFrameSections(info) end},
				{id = "texts", text = L["Texts"], sections = function() return CreateTextSections(info) end},
			}
			if defaults.castbar then tabs[#tabs + 1] = {id = "castbar", text = L["Cast bar"], sections = function() return CreateCastbarSections(info) end} end
			if defaults.debuffs then tabs[#tabs + 1] = {id = "auras", text = L["Auras"], sections = function() return CreateAuraSections(info) end} end
			tabs[#tabs + 1] = {id = "icons", text = L["Icons"], sections = function() return CreateIconSections(info) end}
			pages[#pages + 1] = {id = "unit:" .. info.key, title = info.title, desc = L["The style they all share is on the first page."], tabs = tabs}
		end
	end
	return {{title = L["Units"], pages = pages}}
end
