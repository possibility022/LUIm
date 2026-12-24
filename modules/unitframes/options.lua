--- The pages of the unit frames in the settings window: the shared style, and a page for every unit.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames

local format, ipairs, unpack = string.format, ipairs, unpack

local function Style() return UnitFrames.db.profile.style end

local POINTS = {
	{value = "TOPLEFT", text = L["Top Left"]}, {value = "TOP", text = L["Top"]}, {value = "TOPRIGHT", text = L["Top Right"]},
	{value = "LEFT", text = L["Left"]}, {value = "CENTER", text = L["Center"]}, {value = "RIGHT", text = L["Right"]},
	{value = "BOTTOMLEFT", text = L["Bottom Left"]}, {value = "BOTTOM", text = L["Bottom"]}, {value = "BOTTOMRIGHT", text = L["Bottom Right"]},
}
local DIRECTIONS = {
	{value = "UP", text = L["Up"]}, {value = "DOWN", text = L["Down"]}, {value = "LEFT", text = L["Left"]}, {value = "RIGHT", text = L["Right"]},
}
local VERTICAL = {{value = "UP", text = L["Up"]}, {value = "DOWN", text = L["Down"]}}
local HORIZONTAL = {{value = "LEFT", text = L["Left"]}, {value = "RIGHT", text = L["Right"]}}

local OUTLINES = {{value = "", text = L["None"]}, {value = "OUTLINE", text = L["Thin"]}, {value = "THICKOUTLINE", text = L["Thick"]}}
local RELOAD = L["Needs a /reload when the auras are shown already."]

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
	--- Rows for a place at a corner.
	function make.Offsets(range, x, y)
		return make.Slider(L["Horizontal"], x or "x", -range, range), make.Slider(L["Vertical"], y or "y", -range, range)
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
		kind = "toggle", name = L["Show all frames"], desc = L["Fills every frame with yourself, to set them up. Frames and cast bars can be dragged with the mouse then. Ends when a fight starts."],
		disabled = function() return not UnitFrames.enabled end,
		get = function() return UnitFrames.previewing end,
		set = function(shown) if shown then UnitFrames:StartPreview() else UnitFrames:StopPreview() end end,
	}
end

--- The rows of a style: of the shared one, or of the own one of a unit.
local function AddStyleSections(sections, find, key, disabled)
	local make = Rows(find, key)
	local function Section(title, rows)
		for _, row in ipairs(rows) do row.disabled = disabled end
		sections[#sections + 1] = {title = title, rows = rows}
	end
	Section(L["Bars"], {
		make.Media(L["Health texture"], "healthTexture", "statusbar"),
		make.Media(L["Power texture"], "powerTexture", "statusbar"),
		make.Media(L["Cast bar texture"], "castbarTexture", "statusbar"),
		make.Media(L["Cast bar: empty part"], "castbarEmptyTexture", "statusbar"),
		make.Media(L["Class resource texture"], "pointsTexture", "statusbar", {desc = L["Combo points, runes and the like."]}),
		make.Media(L["Second resource texture"], "manaTexture", "statusbar", {desc = L["The mana of a druid in a form and the like."]}),
		make.Toggle(L["Smooth bars"], "smooth", {desc = L["Bars glide to a new value instead of jumping."]}),
		make.Slider(L["Brightness of the empty part"], "empty", 0, 1, {step = 0.05, percent = true}),
		make.Slider(L["Opacity of the empty part"], "emptyAlpha", 0, 1, {step = 0.05, percent = true}),
		make.Toggle(L["Light under the mouse"], "highlight", {desc = L["A faint light on the frame the mouse is over."]}),
	})
	Section(L["Border and background"], {
		make.Media(L["Border"], "border", "border"),
		make.Color(L["Border color"], "borderColor", {hasAlpha = true}),
		make.Slider(L["Thickness"], "borderSize", 1, 50),
		make.Slider(L["Distance"], "padding", 1, 20, {desc = L["How far the border reaches beyond the frame."]}),
		make.Color(L["Background color"], "background", {hasAlpha = true}),
	})
	Section(L["Texts"], {
		make.Media(L["Font"], "font", "font"),
		make.Media(L["Font of numbers"], "numberFont", "font", {desc = L["Health, power, times and the like. Names and other words have the font above."]}),
		make.Dropdown(L["Outline"], "outline", OUTLINES),
	})
end

function UnitFrames:CreateStyleSections()
	local sections = {{title = L["Preview"], rows = {CreatePreviewRow()}}}
	AddStyleSections(sections, Style)
	sections[#sections + 1] = CreateResetSection(L["Reset the Style"], L["Reset the style to its default values? The settings of the units stay."], function() self:Reset() end)
	return sections
end

-- The style of a single unit.
local function CreateOwnStyleSections(info)
	local key = info.key
	local function Find() return UnitFrames.db.profile.units[key].style end
	local sections = {{rows = {{
		kind = "toggle", name = L["Own style"], desc = L["Otherwise the unit has the style that all share."],
		get = function() return Find().own end,
		set = function(own) UnitFrames:SetOwnStyle(key, own) end,
	}}}}
	AddStyleSections(sections, Find, key, function() return not Find().own end)
	return sections
end

-- ####################################################################################################################
-- ##### Units: Frame #################################################################################################
-- ####################################################################################################################

local BAR_COLORS = {{value = "class", text = L["Class"]}, {value = "custom", text = L["Custom"]}}
local HEALTH_COLORS = {{value = "class", text = L["Class or Reaction"]}, {value = "health", text = L["Health Left"]}, BAR_COLORS[2]}
local POWER_COLORS = {BAR_COLORS[1], {value = "power", text = L["Resource"]}, BAR_COLORS[2]}

-- The screen and every single frame, without those that would close a circle.
local function CreateAnchorItems(key)
	local units = UnitFrames.db.profile.units
	local items = {{value = "", text = L["Screen"]}}
	for _, info in ipairs(UnitFrames.units) do
		if not info.parent and not info.group and not info.count and info.key ~= key then
			local current, steps = info.key, 0
			while current ~= "" and current ~= key and steps < #UnitFrames.units do
				current, steps = units[current].anchor, steps + 1
			end
			if current == "" then items[#items + 1] = {value = info.key, text = info.title} end
		end
	end
	return items
end

local PORTRAITS = {{value = "model", text = L["Moving Model"]}, {value = "picture", text = L["Picture"]}, {value = "class", text = L["Class Icon"]}}

--- A section for a part of a unit that can be turned off: its switch and the rows that `create` adds.
local function CreatePart(info, setting, title, note, create)
	local make = Rows(function() return UnitFrames.db.profile.units[info.key][setting] end, info.key)
	local rows = {make.Toggle(L["Enabled"], "enabled")}
	create(make, function(row) rows[#rows + 1] = row end)
	return {title = title, note = note, rows = make.Part(rows)}
end

local ORDERS = {{value = "group", text = L["As in the Group"]}, {value = "role", text = L["Tanks, Healers, Others"]}, {value = "name", text = L["By Name"]}}

local function AddOffsets(make, row)
	local x, y = make.Offsets(300)
	row(x)
	row(y)
end

-- Parts that only some units have.
local function AddExtraSections(sections, info, defaults)
	local function Add(setting, title, note, create)
		if defaults[setting] then sections[#sections + 1] = CreatePart(info, setting, title, note, create) end
	end
	Add("altpower", L["Alternative power"], L["of some quests and bosses"], function(make, row)
		row(make.Slider(L["Height"], "height", 2, 40))
		row(make.Slider(L["Own width"], "width", 0, 500, {desc = L["0 is the width of the frame."]}))
		AddOffsets(make, row)
	end)
	Add("totems", L["Totems"], nil, function(make, row)
		row(make.Slider(L["Size"], "size", 10, 60))
		row(make.Slider(L["Spacing"], "spacing", 0, 30))
		AddOffsets(make, row)
	end)
	Add("labels", L["Group numbers"], nil, function(make, row)
		row(make.Slider(L["Size"], "size", 6, 30))
		row(make.Slider(L["Distance"], "spacing", 0, 50))
		row(make.Color(L["Color"], "custom"))
	end)
	Add("portrait", L["Portrait"], nil, function(make, row)
		row(make.Dropdown(L["Kind"], "kind", PORTRAITS))
		row(make.Dropdown(L["Side"], "side", HORIZONTAL, {
			desc = L["Of a picture or an icon. A model fills the whole frame."],
			disabled = function() return UnitFrames.db.profile.units[info.key].portrait.kind == "model" end,
		}))
		row(make.Slider(L["Opacity"], "alpha", 0.05, 1, {step = 0.05, percent = true}))
	end)
	Add("mark", L["Mark of your target"], L["a border in another color"], function(make, row) row(make.Color(L["Color"], "custom")) end)
	if not info.suffix then
		Add("fading", L["Fade outside of fights"], nil, function(make, row)
			row(make.Slider(L["Opacity"], "alpha", 0, 1, {step = 0.05, percent = true}))
			row(make.Toggle(L["Not while there is a target"], "target"))
		end)
	end
end

local PARTY_IN_RAID = {
	{value = "never", text = L["Never"]}, {value = "small", text = L["Up to 5 Players"]}, {value = "always", text = L["Always"]},
}

local function CreateFrameSections(info)
	local key = info.key
	local function Unit() return UnitFrames.db.profile.units[key] end
	local make = Rows(Unit, key)
	local defaults = UnitFrames.info.defaults.profile.units[key]

	local general = {}
	local function Add(row) general[#general + 1] = row end
	Add(make.Toggle(L["Enabled"], "enabled"))
	Add(CreatePreviewRow())
	Add(make.Slider(L["Width"], "width", 30, 500))
	if not info.suffix and key ~= "raid" then Add(make.Slider(L["Scale"], "scale", 0.5, 2, {step = 0.05, percent = true})) end
	if defaults.showPlayer ~= nil then Add(make.Toggle(L["Show yourself"], "showPlayer")) end
	if defaults.inRaid then Add(make.Dropdown(L["In a raid"], "inRaid", PARTY_IN_RAID)) end
	if defaults.spacing then Add(make.Slider(L["Spacing"], "spacing", 0, 150)) end
	if defaults.grow then Add(make.Dropdown(L["Direction"], "grow", DIRECTIONS)) end
	if defaults.order then Add(make.Dropdown(L["Order"], "order", ORDERS)) end
	if defaults.groupsPerRow then
		Add(make.Slider(L["Groups per row"], "groupsPerRow", 1, 8))
		Add(make.Slider(L["Space between groups"], "groupSpacing", 0, 50))
		Add(make.Toggle(L["Narrow frames in large raids"], "compact", {desc = L["All eight groups share the space of one row. Changes after a fight."]}))
	end
	if defaults.aggro ~= nil then
		Add(make.Toggle(L["Aggro border"], "aggro", {desc = L["Colors the border while the unit is attacked, where the game lets addons know."]}))
	end
	if defaults.line ~= nil then Add(make.Toggle(L["Connecting line"], "line", {desc = L["A line to the frame this one belongs to."]})) end
	if defaults.fade then Add(make.Slider(L["Opacity out of range"], "fade", 0.1, 1, {step = 0.05, percent = true})) end

	local place = {}
	if info.parent then
		place[1] = make.Dropdown(L["Own corner"], "point", POINTS)
		place[2] = make.Dropdown(L["Corner of the other frame"], "relativePoint", POINTS)
	else
		place[1] = make.Dropdown(L["Tied to"], "anchor", function() return CreateAnchorItems(key) end)
		place[2] = make.Dropdown(L["Place"], "point", POINTS)
		place[3] = make.Dropdown(L["Corner of the other frame"], "relativePoint", POINTS, {
			disabled = function() return Unit().anchor == "" end,
			get = function() return Unit().relativePoint or Unit().point end,
		})
	end
	place[#place + 1] = make.Slider(L["Horizontal"], "x", -1500, 1500)
	place[#place + 1] = make.Slider(L["Vertical"], "y", -1000, 1000)

	local sections = {
		{title = L["General"], rows = general},
		{title = L["Position"], note = info.parent and format(L["tied to: %s"], UnitFrames.unitInfo[info.parent].title), rows = place},
	}
	AddExtraSections(sections, info, defaults)

	local items = {}
	for _, other in ipairs(UnitFrames.units) do
		if other ~= info and UnitFrames:IsAvailable(other.key) then items[#items + 1] = {value = other.key, text = other.title} end
	end
	sections[#sections + 1] = {title = L["Copy and reset"], rows = {
		{
			kind = "dropdown", name = L["Copy from"], placeholder = L["Choose a unit"], items = items, desc = L["Takes over everything but the position."],
			confirm = format(L["Replace the settings of \"%s\"?"], info.title),
			get = function() end, set = function(from) UnitFrames:CopySettings(from, key) end,
		},
		{kind = "buttons", buttons = {{
			text = L["Reset This Unit"], style = "Danger", confirm = format(L["Reset all settings of \"%s\" to their default values?"], info.title),
			onClick = function() UnitFrames:Reset(key) end,
		}}},
	}}
	return sections
end

-- ####################################################################################################################
-- ##### Units: Bars ##################################################################################################
-- ####################################################################################################################

local function CreateBarSections(info)
	local key = info.key
	local function Find(part) return function() return UnitFrames.db.profile.units[key][part] end end
	local defaults = UnitFrames.info.defaults.profile.units[key]
	local health, power, heals, shields = Rows(Find("health"), key), Rows(Find("power"), key), Rows(Find("heals"), key), Rows(Find("shields"), key)

	local function Bar(make, colors, first)
		local rows = {first, make.Slider(L["Height"], "height", 1, 100)}
		local function Add(row) rows[#rows + 1] = row end
		local rule, color = make.ColorRule(L["Color"], colors)
		Add(rule)
		Add(color)
		Add(make.Toggle(L["Dark on bright"], "inverted", {desc = L["The full part of the bar is dark and the empty one bright."]}))
		Add(make.Slider(L["Own width"], "width", 0, 500, {desc = L["0 is the width of the frame."]}))
		local x, y = make.Offsets(300)
		Add(x)
		Add(y)
		return rows
	end
	local sections = {
		{title = L["Health"], rows = Bar(health, HEALTH_COLORS, health.Toggle(L["Gray when claimed by others"], "tapping"))},
		{title = L["Power"], rows = power.Part(Bar(power, POWER_COLORS, power.Toggle(L["Enabled"], "enabled")))},
		{title = L["Heals on their way"], rows = heals.Part({
			heals.Toggle(L["Enabled"], "enabled"), heals.Color(L["Your own"], "own", {hasAlpha = true}), heals.Color(L["Those of others"], "others", {hasAlpha = true}),
		})},
		{title = L["Absorbing shields"], rows = shields.Part({shields.Toggle(L["Enabled"], "enabled"), shields.Color(L["Color"], "custom", {hasAlpha = true})})},
	}
	if defaults.classpower then
		local points, mana = Rows(Find("classpower"), key), Rows(Find("mana"), key)
		local x, y = points.Offsets(300)
		sections[#sections + 1] = {title = L["Class resource"], note = L["combo points, runes and others"], rows = points.Part({
			points.Toggle(L["Enabled"], "enabled"), points.Slider(L["Height"], "height", 2, 40),
			points.Slider(L["Own width"], "width", 0, 500, {desc = L["0 is the width of the frame."]}), points.Slider(L["Spacing"], "spacing", 0, 10), x, y,
		})}
		local manaX, manaY = mana.Offsets(300)
		local manaHeight = mana.Slider(L["Height"], "height", 2, 40)
		-- Without a power bar it is never inside of one.
		local function IsInside() return Find("mana")().inside and Find("power")().enabled end
		for _, row in ipairs({manaHeight, manaX, manaY}) do row.disabled = IsInside end
		sections[#sections + 1] = {title = L["Second resource"], note = L["mana of a druid in a form and the like"], rows = mana.Part({
			mana.Toggle(L["Enabled"], "enabled"), mana.Toggle(L["Inside of the power bar"], "inside"),
			manaHeight, manaX, manaY,
		})}
	end
	return sections
end

-- ####################################################################################################################
-- ##### Units: Texts, Cast Bar, Auras, Icons #########################################################################
-- ####################################################################################################################

local TEXTS = {
	{"name", L["Name"]}, {"health", L["Health"]}, {"percent", L["Percent"]}, {"missing", L["Missing health"]}, {"power", L["Power"]},
	{"powerpercent", L["Percent of power"]}, {"powermissing", L["Missing power"]}, {"absorb", L["Shields"]}, {"group", L["Raid group"]},
	{"points", L["Class resource"]}, {"mana", L["Second resource"]}, {"altpower", L["Alternative power"]}, {"pvp", L["PvP time"]},
}
local TEXT_OUTLINES = {{value = "shared", text = L["Of the Style"]}, OUTLINES[1], OUTLINES[2], OUTLINES[3]}
local KINDS = {{value = "none", text = L["None"]}, {value = "long", text = L["Elite, Rare, Boss"]}, {value = "short", text = "+, R, B"}}
local TEXT_COLORS = {BAR_COLORS[1], {value = "power", text = L["Resource"]}, BAR_COLORS[2]}

local function CreateTextSections(info)
	local sections = {}
	for _, text in ipairs(TEXTS) do
		local id = text[1]
		if UnitFrames.info.defaults.profile.units[info.key].texts[id] then
			local make = Rows(function() return UnitFrames.db.profile.units[info.key].texts[id] end, info.key)
			local formats = UnitFrames.textFormats[id]
			local rows = {make.Toggle(L["Enabled"], "enabled")}
			local function Add(row) rows[#rows + 1] = row end
			if formats and #formats > 1 then Add(make.Dropdown(L["Shows"], "format", formats)) end
			local own = UnitFrames.info.defaults.profile.units[info.key].texts[id]
			if own.classification then
				Add(make.Dropdown(L["Kind after the level"], "classification", KINDS))
				Add(make.Toggle(L["Level by difficulty"], "levelColor", {desc = L["Colors the level by how hard the unit is."]}))
			end
			Add(make.Slider(L["Size"], "size", 6, 48))
			Add(make.Dropdown(L["Outline"], "outline", TEXT_OUTLINES))
			Add(make.Slider(L["Longest width"], "width", 0, 400, {desc = L["A longer text is cut off. 0 is no limit."]}))
			if formats and formats[1].tag:find("{color}", 1, true) then
				local rule, color = make.ColorRule(L["Color"], TEXT_COLORS)
				Add(rule)
				Add(color)
			else
				Add(make.Color(L["Color"], "custom"))
			end
			Add(make.Dropdown(L["Own corner"], "point", POINTS))
			Add(make.Dropdown(L["Corner of the frame"], "relativePoint", POINTS))
			Add(make.Slider(L["Horizontal"], "x", -300, 300))
			Add(make.Slider(L["Vertical"], "y", -200, 200))
			if own.whenFull ~= nil then Add(make.Toggle(L["Also when full"], "whenFull")) end
			if own.whenEmpty ~= nil then Add(make.Toggle(L["Also when empty"], "whenEmpty")) end
			sections[#sections + 1] = {title = text[2], rows = make.Part(rows)}
		end
	end
	return sections
end

local function CreateCastbarSections(info)
	local make = Rows(function() return UnitFrames.db.profile.units[info.key].castbar end, info.key)
	local defaults = UnitFrames.info.defaults.profile.units[info.key].castbar
	local function Find() return UnitFrames.db.profile.units[info.key].castbar end
	local function Off() return not Find().enabled end
	-- Rows that need the cast bar and the setting before them.
	local function Needs(setting, ...)
		local rows = {...}
		for _, row in ipairs(rows) do row.disabled = function() return Off() or not Find()[setting] end end
		return unpack(rows)
	end
	local rule, color = make.ColorRule(L["Color"], BAR_COLORS)
	local colorDisabled = color.disabled
	color.disabled = function() return Off() or colorDisabled() end
	rule.disabled = Off

	local bar = {
		make.Toggle(L["Enabled"], "enabled", {desc = info.key == "player" and L["While it is off, the cast bar of the game is used."] or nil}),
		make.Slider(L["Width"], "width", 30, 800), make.Slider(L["Height"], "height", 6, 80),
		make.Slider(L["Opacity"], "alpha", 0.1, 1, {step = 0.01, percent = true}),
		make.Color(L["Background color"], "background", {hasAlpha = true}), make.Color(L["Border color"], "border", {hasAlpha = true}),
		make.Slider(L["Thickness of the border"], "borderSize", 1, 20),
	}
	if defaults.vehicle ~= nil then
		bar[#bar + 1] = make.Toggle(L["Game's cast bar in vehicles"], "vehicle", {desc = L["Leaves the cast bar to the game while the action bar of a vehicle or a quest is shown."]})
	end
	if defaults.latency ~= nil then
		bar[#bar + 1] = make.Toggle(L["Latency"], "latency", {desc = L["Marks the end of a cast, when the next one can already be started."]})
		bar[#bar + 1] = Needs("latency", make.Color(L["Latency color"], "latencyColor", {hasAlpha = true}))
	end
	for i = 2, #bar do bar[i].disabled = bar[i].disabled or Off end
	table.insert(bar, 4, rule)
	table.insert(bar, 5, color)

	local function Section(title, first, ...)
		first.disabled = Off
		return {title = title, rows = {first, Needs(...)}}
	end
	local x, y = make.Offsets(1500)
	local nameX, nameY = make.Offsets(100, "nameX", "nameY")
	local timeX, timeY = make.Offsets(100, "timeX", "timeY")
	local border = make.Toggle(L["Own border color"], "shieldBorder")
	local borderColor = make.Color(L["Border color"], "shieldBorderColor", {hasAlpha = true})
	local failed = {title = L["Interrupted or failed casts"], rows = {
		make.Color(L["Color"], "failColor", {disabled = Off}),
		make.Slider(L["Seconds they stay"], "hold", 0, 3, {step = 0.1, disabled = Off}),
	}}
	local locked = Section(L["Casts that cannot be interrupted"], make.Toggle(L["Show them"], "shielded"), "shielded",
		make.Color(L["Color on top"], "shieldColor", {hasAlpha = true}), make.Toggle(L["Say so on the bar"], "shieldText"), border, borderColor)
	borderColor.disabled = function() return Off() or not Find().shielded or not Find().shieldBorder end
	local place = {
		make.Dropdown(L["Own corner"], "point", POINTS),
		make.Dropdown(defaults.screen and L["Place on the screen"] or L["Corner of the frame"], "relativePoint", POINTS), x, y,
	}
	for _, row in ipairs(place) do row.disabled = Off end
	return {
		{title = L["Cast bar"], rows = bar},
		{title = L["Position"], rows = place},
		Section(L["Icon"], make.Toggle(L["Enabled"], "icon"), "icon", make.Slider(L["Size"], "iconSize", 8, 80), make.Slider(L["Distance"], "iconGap", 0, 60),
			make.Dropdown(L["Side"], "side", HORIZONTAL)),
		Section(L["Name"], make.Toggle(L["Enabled"], "name"), "name", make.Slider(L["Size"], "size", 6, 40), make.Color(L["Color"], "nameColor"), nameX, nameY),
		Section(L["Time"], make.Toggle(L["Enabled"], "time"), "time", make.Slider(L["Size"], "timeSize", 6, 40), make.Color(L["Color"], "timeColor"), timeX, timeY,
			make.Toggle(L["With the whole time"], "total", {desc = L["Shows \"1.5 / 3.0\" instead of \"1.5\"."]})),
		locked, failed,
	}
end

local SORTS = {
	{value = "time", text = L["Ends First"]}, {value = "timelast", text = L["Ends Last"]}, {value = "newest", text = L["Newest First"]},
	{value = "oldest", text = L["Oldest First"]},
}

local function CreateAuraSections(info)
	local sections = {}
	for _, kind in ipairs({{"buffs", L["Buffs"]}, {"debuffs", L["Debuffs"]}}) do
		local id = kind[1]
		if UnitFrames.info.defaults.profile.units[info.key][id] then
			local function Find() return UnitFrames.db.profile.units[info.key][id] end
			local make = Rows(Find, info.key)
			local rows = {
				make.Toggle(L["Enabled"], "enabled"), make.Toggle(L["Only my own"], "mine"),
				make.Toggle(L["Time left"], "time", {desc = RELOAD}),
				make.Slider(L["Size of the time"], "timeSize", 6, 24, {desc = RELOAD, disabled = function() return not Find().time end}),
				make.Toggle(L["Color by kind"], "kind", {desc = L["The border shows magic, curses, diseases and poisons."] .. " " .. RELOAD}),
				make.Toggle(L["Shade by time"], "spiral", {desc = L["The icon gets darker or brighter as the time runs out."] .. " " .. RELOAD}),
				make.Toggle(L["Reverse the shade"], "reverse", {desc = RELOAD, disabled = function() return not Find().spiral end}),
				make.Slider(L["Size of the number"], "countSize", 6, 24, {desc = L["How often an aura is there."] .. " " .. RELOAD}),
				make.Slider(L["Size"], "size", 8, 60),
				make.Slider(L["Number"], "count", 1, 40), make.Slider(L["Per row"], "perRow", 1, 40), make.Slider(L["Spacing"], "spacing", -5, 20),
				make.Dropdown(L["Order"], "sort", SORTS),
				make.Dropdown(L["Horizontal direction"], "growX", HORIZONTAL), make.Dropdown(L["Vertical direction"], "growY", VERTICAL),
				make.Dropdown(L["Own corner"], "point", POINTS), make.Dropdown(L["Corner of the frame"], "relativePoint", POINTS),
				make.Slider(L["Horizontal"], "x", -300, 300), make.Slider(L["Vertical"], "y", -300, 300),
			}
			if UnitFrames.info.defaults.profile.units[info.key][id].dispel ~= nil then
				table.insert(rows, 3, make.Toggle(L["Only what you can take away"], "dispel", {desc = L["Magic, curses, poisons and diseases that a spell of yours removes from friends. The game decides which."]}))
			end
			if UnitFrames.info.defaults.profile.units[info.key][id].dim ~= nil then
				local function NotDimmed() return Find().mine or not Find().dim end
				table.insert(rows, 3, make.Toggle(L["Dim those of others"], "dim", {
					desc = L["Your own come first, then the darker ones of others. The number counts for each of them."],
					disabled = function() return Find().mine end,
				}))
				table.insert(rows, 4, make.Toggle(L["Dimmed icons are gray"], "dimGray", {desc = RELOAD, disabled = NotDimmed}))
				table.insert(rows, 5, make.Slider(L["Brightness of dimmed icons"], "dimBrightness", 0.1, 1, {step = 0.05, percent = true, desc = RELOAD, disabled = NotDimmed}))
			end
			sections[#sections + 1] = {title = kind[2], rows = make.Part(rows)}
		end
	end
	return sections
end

local ICONS = {
	{"raid", L["Raid marker"]}, {"leader", L["Leader"]}, {"role", L["Role"]}, {"ready", L["Ready check"]}, {"resting", L["Resting"]}, {"combat", L["Combat"]},
	{"pvp", L["PvP"]}, {"happiness", L["Happiness of the pet"]},
}

local function CreateIconSections(info)
	local sections = {}
	for _, icon in ipairs(ICONS) do
		local id = icon[1]
		-- Only hunters in Forever have pets with moods.
		local possible = id ~= "happiness" or LUIm.IsForever and LUIm.playerClass == "HUNTER"
		if possible and UnitFrames.info.defaults.profile.units[info.key].icons[id] then
			local make = Rows(function() return UnitFrames.db.profile.units[info.key].icons[id] end, info.key)
			sections[#sections + 1] = {title = icon[2], rows = make.Part({
				make.Toggle(L["Enabled"], "enabled"), make.Slider(L["Size"], "size", 6, 80), make.Dropdown(L["Corner"], "point", POINTS), make.Offsets(150),
			})}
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
				{id = "bars", text = L["Bars"], sections = function() return CreateBarSections(info) end},
				{id = "texts", text = L["Texts"], sections = function() return CreateTextSections(info) end},
			}
			if defaults.castbar then tabs[#tabs + 1] = {id = "castbar", text = L["Cast bar"], sections = function() return CreateCastbarSections(info) end} end
			if defaults.debuffs then tabs[#tabs + 1] = {id = "auras", text = L["Auras"], sections = function() return CreateAuraSections(info) end} end
			tabs[#tabs + 1] = {id = "icons", text = L["Icons"], sections = function() return CreateIconSections(info) end}
			tabs[#tabs + 1] = {id = "style", text = L["Style"], sections = function() return CreateOwnStyleSections(info) end}
			pages[#pages + 1] = {id = "unit:" .. info.key, title = info.title, desc = L["The style all units share is on the first page."], tabs = tabs}
		end
	end
	return {{title = L["Units"], pages = pages}}
end
