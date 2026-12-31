--- The pages of the unit frames in the settings window: the shared style, and a page for every unit.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames
local CreateSection, OUTLINES, POINTS = LUIm.CreateSection, LUIm.OUTLINES, LUIm.POINTS

local format, ipairs = string.format, ipairs

local DIRECTIONS = {
	{value = "UP", text = L["Up"]}, {value = "DOWN", text = L["Down"]}, {value = "LEFT", text = L["Left"]}, {value = "RIGHT", text = L["Right"]},
}
local VERTICAL = {{value = "UP", text = L["Up"]}, {value = "DOWN", text = L["Down"]}}
local HORIZONTAL = {{value = "LEFT", text = L["Left"]}, {value = "RIGHT", text = L["Right"]}}
local BAR_COLORS = {{value = "class", text = L["Class"]}, {value = "custom", text = L["Custom"]}}

local INSIDE = 300 -- how far something can be moved away from its place at a frame
local RELOAD = L["Needs a /reload when the auras are shown already."]

-- The pages show frames without a group or a boss, see options/window.lua.
UnitFrames.info.preview = {
	isShown = function(self) return self.previewing end,
	set = function(self, shown) if shown then self:StartPreview() else self:StopPreview() end end,
}

-- ####################################################################################################################
-- ##### Rows #########################################################################################################
-- ####################################################################################################################

--- Makes rows for settings of a unit, or for the shared ones without a key.
---@param key string? @ of the unit
---@param part string? @ of its settings
---@param text string? @ of its texts or icons, when that is the part
local function Rows(key, part, text)
	return LUIm.CreateRows({
		module = UnitFrames, update = function() UnitFrames:Update(key) end,
		find = function(profile)
			local settings = profile
			if key then settings = settings.units[key] end
			if part then settings = settings[part] end
			if text then settings = settings[text] end
			return settings
		end,
	})
end

local function GetDefaults(key) return UnitFrames.info.defaults.profile.units[key] end

local function Append(list, ...)
	for _, row in ipairs({...}) do list[#list + 1] = row end
	return list
end

--- A color by a rule, and the own one that belongs to it. Two rows.
local function CreateColorRule(rows, rules)
	return rows.Dropdown(L["Color"], "color", rules), rows.Color(L["Custom color"], "custom", {disabled = function() return rows.Find().color ~= "custom" end})
end

--- Which corner of something stands at which corner of the frame it belongs to, and how far away.
local function CreatePlace(rows)
	return rows.Dropdown(L["Own corner"], "point", POINTS), rows.Dropdown(L["Corner of the frame"], "relativePoint", POINTS), rows.Offsets(INSIDE)
end

local function CreateWidth(rows) return rows.Slider(L["Width"], "width", 0, 500, {desc = L["0 is the width of the frame."]}) end

-- ####################################################################################################################
-- ##### Style ########################################################################################################
-- ####################################################################################################################

--- The sections of a style: of the shared one, or of the own one of a unit.
---@param sections table[] @ they are added to
---@param rows LUImRows
---@param isHidden function?
local function AddStyleSections(sections, rows, isHidden)
	local function Add(title, list, note) sections[#sections + 1] = CreateSection(title, list, {note = note, hidden = isHidden}) end
	Add(L["Textures of the bars"], {
		rows.Media(L["Health"], "healthTexture", "statusbar"), rows.Media(L["Power"], "powerTexture", "statusbar"),
		rows.Media(L["Cast bar"], "castbarTexture", "statusbar"), rows.Media(L["Empty part of the cast bar"], "castbarEmptyTexture", "statusbar"),
		rows.Media(L["Class resource"], "pointsTexture", "statusbar", {desc = L["Combo points, runes and the like."]}),
		rows.Media(L["Second resource"], "manaTexture", "statusbar", {desc = L["The mana of a druid in a form and the like."]}),
	})
	Add(L["Bars"], {
		rows.Toggle(L["Smooth bars"], "smooth", {desc = L["Bars glide to a new value instead of jumping."]}),
		rows.Toggle(L["Light under the mouse"], "highlight", {desc = L["A faint light on the frame the mouse is over."]}),
		rows.Percent(L["Brightness of the empty part"], "empty", 0, 1),
		rows.Percent(L["Opacity of the empty part"], "emptyAlpha", 0, 1),
	})
	Add(L["Texts"], {
		rows.Font("font"),
		rows.Media(L["Font of numbers"], "numberFont", "font", {desc = L["Health, power, times and the like. Names and other words have the font above."]}),
		rows.Outline("outline"),
	}, L["each text of a unit has its size, and can have an outline of its own"])
	Add(L["Border and background"], {
		rows.Media(L["Border"], "border", "border"),
		rows.Color(L["Border color"], "borderColor", {hasAlpha = true}),
		rows.Slider(L["Thickness"], "borderSize", 1, 50),
		rows.Slider(L["Distance"], "padding", 1, 20, {desc = L["How far the border reaches beyond the frame."]}),
		rows.Color(L["Background color"], "background", {hasAlpha = true}),
	})
end

function UnitFrames:CreateStyleSections()
	local sections = {{title = L["Preview"], rows = {{
		kind = "toggle", name = L["Show all frames"],
		desc = L["Fills every frame with yourself, to set them up. Frames and cast bars can be dragged with the mouse then. Ends when a fight starts. The button at the lower edge of this window does the same on every page of the unit frames."],
		disabled = function() return not self.enabled end,
		get = function() return self.previewing end, set = function(shown) self.info.preview.set(self, shown) end,
	}}}}
	AddStyleSections(sections, LUIm.CreateRows({module = self, update = function() self:Update() end, find = function(profile) return profile.style end}))
	sections[#sections + 1] = {rows = {{kind = "buttons", buttons = {{
		text = L["Reset the Style"], style = "Danger", confirm = L["Reset the style to the one of the installed layout? The settings of the units stay."],
		onClick = function() self:Reset() end,
	}}}}}
	return sections
end

-- The style of a single unit.
local function CreateOwnStyleSections(info)
	local rows = Rows(info.key, "style")
	local sections = {{rows = {{
		kind = "toggle", name = L["Own style"], desc = L["Otherwise the unit has the style that all share."],
		get = function() return rows.Find().own end,
		set = function(own) UnitFrames:SetOwnStyle(info.key, own) end,
	}}}}
	AddStyleSections(sections, rows, function() return not rows.Find().own end)
	return sections
end

-- ####################################################################################################################
-- ##### Units: Frame #################################################################################################
-- ####################################################################################################################

-- The screen and every single frame, without those that would close a circle.
local function CreateAnchorItems(key)
	local units = UnitFrames.db.profile.units
	local items = {{value = "", text = L["Screen"]}}
	for _, info in ipairs(UnitFrames.units) do
		if not info.parent and not info.group and not info.count and info.key ~= key then
			local current, steps = info.key, 0
			while units[current] and current ~= key and steps < #UnitFrames.units do
				current, steps = units[current].anchor, steps + 1
			end
			if not units[current] then items[#items + 1] = {value = info.key, text = info.title} end
		end
	end
	return items
end

local PORTRAITS = {{value = "model", text = L["Moving model"]}, {value = "picture", text = L["Picture"]}, {value = "class", text = L["Class icon"]}}
local ORDERS = {{value = "group", text = L["As in the group"]}, {value = "role", text = L["Tanks, healers, others"]}, {value = "name", text = L["By name"]}}
local PARTY_IN_RAID = {
	{value = "never", text = L["Never"]}, {value = "small", text = L["Up to 5 players"]}, {value = "always", text = L["Always"]},
}

local function CreatePositionSection(info, rows)
	local line, x, y = rows.Offsets()
	if info.parent then
		return CreateSection(L["Position"], {
			rows.Dropdown(L["Own corner"], "point", POINTS), rows.Dropdown(L["Corner of the other frame"], "relativePoint", POINTS), line, x, y,
		}, {note = format(L["tied to: %s"], UnitFrames.unitInfo[info.parent].title)})
	end
	local function IsOnScreen() return rows.Find().anchor == "" end
	return CreateSection(L["Position"], {
		rows.Dropdown(L["Tied to"], "anchor", function() return CreateAnchorItems(info.key) end, {
			desc = L["It stays where it is, and then goes where the other one goes."], set = function(anchor) UnitFrames:SetAnchor(info.key, anchor) end,
		}),
		rows.Dropdown(function() return IsOnScreen() and L["Place on the screen"] or L["Own corner"] end, "point", POINTS, {set = function(point)
			rows.Find().point = point
			if IsOnScreen() then UnitFrames:KeepOnScreen(info.key) else UnitFrames:Update(info.key) end
		end}),
		rows.Dropdown(L["Corner of the other frame"], "relativePoint", POINTS, {
			disabled = IsOnScreen, get = function() return rows.Find().relativePoint or rows.Find().point end,
		}), line, x, y,
	})
end

-- How the frames of several units stand together.
local function CreateArrangementSection(rows, defaults)
	local list = {}
	if defaults.grow then Append(list, rows.Dropdown(L["Direction"], "grow", DIRECTIONS)) end
	if defaults.order then Append(list, rows.Dropdown(L["Order"], "order", ORDERS)) end
	if defaults.spacing then Append(list, rows.Slider(L["Spacing"], "spacing", 0, 150)) end
	if defaults.groupsPerRow then
		Append(list, rows.Slider(L["Spacing of the groups"], "groupSpacing", 0, 50), rows.Slider(L["Groups per row"], "groupsPerRow", 1, 8),
			rows.Toggle(L["Narrow frames in large raids"], "compact", {
				desc = L["All eight groups share the space of one row, or as many as leave enough of the frames. Changes after a fight."],
				disabled = function() return not UnitFrames.GetNarrowLayout(rows.Find()) end,
			}))
	end
	return #list > 0 and CreateSection(L["Arrangement"], list) or nil
end

local function CreateVisibilitySection(info, rows, defaults)
	local list = {}
	if defaults.fade then Append(list, rows.Percent(L["Opacity out of range"], "fade", 0.1, 1)) end
	if not info.suffix then
		local fading = Rows(info.key, "fading")
		Append(list, unpack(fading.Part({
			fading.Toggle(L["Fade outside of fights"], "enabled"), fading.Percent(L["Opacity outside of fights"], "alpha", 0, 1),
			fading.Toggle(L["Not while there is a target"], "target"),
		})))
	end
	return #list > 0 and CreateSection(L["Visibility"], list, {fold = true}) or nil
end

local function CreateMarkSection(info, rows, defaults)
	local list = {}
	if defaults.aggro ~= nil then
		Append(list, rows.Toggle(L["Aggro"], "aggro", {desc = L["Colors the border while the unit is attacked, where the game lets addons know."]}))
	end
	if defaults.mark then
		local mark = Rows(info.key, "mark")
		Append(list, unpack(mark.Part({
			mark.Toggle(L["Your target"], "enabled", {desc = L["A second border around the frame of the unit that is your target."]}), mark.Color(L["Color of your target"], "custom"),
		})))
	end
	return #list > 0 and CreateSection(L["Colored borders"], list, {fold = true}) or nil
end

local function CreatePortraitSection(info, defaults)
	if not defaults.portrait then return end
	local rows = Rows(info.key, "portrait")
	return rows.CreatePart(L["Portrait"], {
		rows.Enabled(), rows.Dropdown(L["Kind"], "kind", PORTRAITS),
		rows.Dropdown(L["Side"], "side", HORIZONTAL, {
			desc = L["Of a picture or an icon. A model fills the whole frame."], disabled = function() return rows.Find().kind == "model" end,
		}),
		rows.Percent(L["Opacity"], "alpha", 0.05, 1),
	}, {fold = true})
end

local function CreateFrameSections(info)
	local key = info.key
	local rows, defaults = Rows(key), GetDefaults(key)

	local general = {rows.Enabled(), rows.Slider(L["Width"], "width", 30, 500)}
	if not info.suffix and key ~= "raid" then Append(general, rows.Scale("scale")) end
	if defaults.showPlayer ~= nil then Append(general, rows.Toggle(L["Show yourself"], "showPlayer")) end
	if defaults.inRaid then Append(general, rows.Dropdown(L["In a raid"], "inRaid", PARTY_IN_RAID)) end
	if defaults.line ~= nil then Append(general, rows.Toggle(L["Connecting line"], "line", {desc = L["A line to the frame this one belongs to."]})) end

	local others = {}
	for _, other in ipairs(UnitFrames.units) do
		if other ~= info and UnitFrames:IsAvailable(other.key) then others[#others + 1] = {value = other.key, text = other.title} end
	end
	local sections = {CreateSection(L["General"], general, {note = L["the height comes from the bars"]})}
	-- Not every unit has all of them, and a list may not have holes.
	local function Add(section) if section then sections[#sections + 1] = section end end
	Add(CreateArrangementSection(rows, defaults))
	Add(CreatePositionSection(info, rows))
	Add(CreateVisibilitySection(info, rows, defaults))
	Add(CreateMarkSection(info, rows, defaults))
	Add(CreatePortraitSection(info, defaults))
	Add({title = L["Copy and reset"], rows = {
		{
			kind = "dropdown", name = L["Copy from"], placeholder = L["Choose a unit"], items = others, desc = L["Takes over everything but the position."],
			confirm = format(L["Replace the settings of \"%s\"?"], info.title),
			get = function() end, set = function(from) UnitFrames:CopySettings(from, key) end,
		},
		{kind = "buttons", buttons = {{
			text = L["Reset This Unit"], style = "Danger", tooltip = L["The settings on all tabs of this page."],
			confirm = format(L["Reset all settings of \"%s\" to those of the installed layout?"], info.title),
			onClick = function() UnitFrames:Reset(key) end,
		}}},
	}})
	return sections
end

-- ####################################################################################################################
-- ##### Units: Bars ##################################################################################################
-- ####################################################################################################################

local HEALTH_COLORS = {{value = "class", text = L["Class or reaction"]}, {value = "health", text = L["Health left"]}, BAR_COLORS[2]}
local POWER_COLORS = {BAR_COLORS[1], {value = "power", text = L["Resource"]}, BAR_COLORS[2]}

local function CreateBarSections(info)
	local key = info.key
	local defaults = GetDefaults(key)
	local health, power, heals, shields = Rows(key, "health"), Rows(key, "power"), Rows(key, "heals"), Rows(key, "shields")

	local function CreateBar(list, rows, colors)
		Append(list, rows.Slider(L["Height"], "height", 1, 100), CreateColorRule(rows, colors))
		if rows == health then
			Append(list, rows.Toggle(L["Gray when claimed by others"], "tapping", {desc = L["A creature that gives you no experience and no loot."]}))
		end
		return Append(list, rows.Toggle(L["Dark on bright"], "inverted", {desc = L["The full part of the bar is dark and the empty one bright."]}),
			CreateWidth(rows), rows.Offsets(INSIDE))
	end
	local sections = {
		CreateSection(L["Health"], CreateBar({}, health, HEALTH_COLORS)),
		power.CreatePart(L["Power"], CreateBar({power.Enabled()}, power, POWER_COLORS)),
		heals.CreatePart(L["Heals on their way"], {
			heals.Enabled(), heals.Color(L["Your own"], "own", {hasAlpha = true}), heals.Color(L["Those of others"], "others", {hasAlpha = true}),
		}, {fold = true}),
		shields.CreatePart(L["Absorbing shields"], {shields.Enabled(), shields.Color(L["Color"], "custom", {hasAlpha = true})}, {fold = true}),
	}
	if defaults.classpower then
		local points, mana = Rows(key, "classpower"), Rows(key, "mana")
		sections[#sections + 1] = points.CreatePart(L["Class resource"], Append(
			{points.Enabled(), points.Slider(L["Height"], "height", 2, 40), CreateWidth(points), points.Slider(L["Spacing"], "spacing", 0, 10)},
			points.Offsets(INSIDE)), {fold = true, note = L["combo points, runes and others"]})
		-- Without a power bar it is never inside of one.
		local function IsInside() return mana.Find().inside and power.Find().enabled end
		local place = Append({mana.Slider(L["Height"], "height", 2, 40)}, mana.Offsets(INSIDE))
		for _, row in ipairs(place) do row.disabled = IsInside end
		sections[#sections + 1] = mana.CreatePart(L["Second resource"], Append({mana.Enabled(), mana.Toggle(L["Inside of the power bar"], "inside")}, unpack(place)),
			{fold = true, note = L["mana of a druid in a form and the like"]})
	end
	if defaults.altpower then
		local rows = Rows(key, "altpower")
		sections[#sections + 1] = rows.CreatePart(L["Alternative power"], Append({rows.Enabled(), rows.Slider(L["Height"], "height", 2, 40), CreateWidth(rows)},
			rows.Offsets(INSIDE)), {fold = true, note = L["of some quests and bosses"]})
	end
	return sections
end

-- ####################################################################################################################
-- ##### Units: Texts #################################################################################################
-- ####################################################################################################################

local TEXTS = {
	{"name", L["Name"]}, {"health", L["Health"]}, {"percent", L["Percent"]}, {"missing", L["Missing health"]}, {"power", L["Power"]},
	{"powerpercent", L["Percent of power"]}, {"powermissing", L["Missing power"]}, {"absorb", L["Shields"]}, {"group", L["Raid group"]},
	{"points", L["Class resource"]}, {"mana", L["Second resource"]}, {"altpower", L["Alternative power"]}, {"pvp", L["PvP time"]},
}
local TEXT_OUTLINES = {{value = "shared", text = L["Of the style"]}, OUTLINES[1], OUTLINES[2], OUTLINES[3]}
local KINDS = {{value = "none", text = L["None"]}, {value = "long", text = L["Elite, rare, boss"]}, {value = "short", text = "+, R, B"}}
local TEXT_COLORS = POWER_COLORS

local function CreateTextSection(info, id, title)
	local own, formats = GetDefaults(info.key).texts[id], UnitFrames.textFormats[id]
	local rows = Rows(info.key, "texts", id)
	local list = {rows.Enabled()}
	if formats and #formats > 1 then Append(list, rows.Dropdown(L["Shows"], "format", formats)) end
	if own.firstName ~= nil and LUIm.IsForever then Append(list, rows.Toggle(L["First name only"], "firstName", {desc = L["Leaves out the surname."]})) end
	if own.whenFull ~= nil then Append(list, rows.Toggle(L["Also when full"], "whenFull")) end
	if own.whenEmpty ~= nil then Append(list, rows.Toggle(L["Also when empty"], "whenEmpty")) end
	if own.classification then
		local function HasNoLevel() return not UnitFrames.HasLevel(rows.Find().format) end
		Append(list, rows.Dropdown(L["Kind after the level"], "classification", KINDS, {disabled = HasNoLevel}),
			rows.Toggle(L["Level by difficulty"], "levelColor", {desc = L["Colors the level by how hard the unit is."], disabled = HasNoLevel}))
	end
	Append(list, rows.FontSize("size", 6, 48), rows.Dropdown(L["Outline"], "outline", TEXT_OUTLINES))
	if formats and formats[1].tag:find("{color}", 1, true) then
		Append(list, CreateColorRule(rows, TEXT_COLORS))
	else
		Append(list, rows.Color(L["Color"], "custom"))
	end
	Append(list, rows.Slider(L["Longest width"], "width", 0, 400, {desc = L["A longer text is cut off. 0 is no limit."]}), CreatePlace(rows))
	return rows.CreatePart(title, list, {fold = true})
end

local function CreateTextSections(info)
	local defaults, sections = GetDefaults(info.key), {}
	for _, text in ipairs(TEXTS) do
		if defaults.texts[text[1]] then sections[#sections + 1] = CreateTextSection(info, text[1], text[2]) end
	end
	if defaults.labels then
		local rows = Rows(info.key, "labels")
		sections[#sections + 1] = rows.CreatePart(L["Numbers of the groups"], {
			rows.Enabled(), rows.FontSize("size", 6, 30), rows.Color(L["Color"], "custom"), rows.Slider(L["Distance"], "spacing", 0, 50),
		}, {fold = true})
	end
	return sections
end

-- ####################################################################################################################
-- ##### Units: Cast Bar ##############################################################################################
-- ####################################################################################################################

local function CreateCastbarSections(info)
	local rows, defaults = Rows(info.key, "castbar"), GetDefaults(info.key).castbar
	local function IsOff() return not rows.Find().enabled end
	-- A part of the cast bar with a switch of its own, which is the first of the rows.
	local function CreatePart(title, list) return rows.CreatePart(title, list, {fold = true, isOff = IsOff}) end
	-- One without a switch.
	local function CreateRest(title, list, fold)
		for _, row in ipairs(list) do row.disabled = IsOff end
		return CreateSection(title, list, {fold = fold})
	end

	local bar = {
		rows.Enabled({desc = info.key == "player" and L["While it is off, the cast bar of the game is used."] or nil}),
		rows.Slider(L["Width"], "width", 30, 800), rows.Slider(L["Height"], "height", 6, 80), rows.Percent(L["Opacity"], "alpha", 0.1, 1, {step = 0.01}),
	}
	Append(bar, CreateColorRule(rows, BAR_COLORS))
	if defaults.vehicle ~= nil then
		Append(bar, rows.Toggle(L["Game's cast bar in vehicles"], "vehicle", {desc = L["Leaves the cast bar to the game while the action bar of a vehicle or a quest is shown."]}))
	end

	-- One at its frame can be dragged far away from it.
	local line, x, y = rows.Offsets(not defaults.screen and 1500 or nil)
	local function CreateCorner(name, key)
		return rows.Dropdown(name, key, POINTS, {set = function(point)
			rows.Find()[key] = point
			if defaults.screen then UnitFrames:KeepOnScreen(info.key, true) else UnitFrames:Update(info.key) end
		end})
	end
	local sections = {
		rows.CreatePart(L["Cast bar"], bar),
		CreateRest(L["Position"], {
			CreateCorner(L["Own corner"], "point"),
			CreateCorner(defaults.screen and L["Place on the screen"] or L["Corner of the frame"], "relativePoint"), line, x, y,
		}),
		CreateRest(L["Border and background"], {
			rows.Color(L["Border color"], "border", {hasAlpha = true}), rows.Slider(L["Thickness"], "borderSize", 1, 20),
			rows.Color(L["Background color"], "background", {hasAlpha = true}),
		}, true),
		CreatePart(L["Icon"], {
			rows.Toggle(L["Enabled"], "icon"), rows.Slider(L["Size"], "iconSize", 8, 80), rows.Dropdown(L["Side"], "side", HORIZONTAL),
			rows.Slider(L["Distance"], "iconGap", 0, 60),
		}),
		CreatePart(L["Name"], Append({rows.Toggle(L["Enabled"], "name"), rows.FontSize("size", 6, 40), rows.Color(L["Color"], "nameColor")},
			rows.Offsets(INSIDE, "nameX", "nameY"))),
		CreatePart(L["Time"], Append({
			rows.Toggle(L["Enabled"], "time"), rows.Toggle(L["With the whole time"], "total", {desc = L["Shows \"1.5 / 3.0\" instead of \"1.5\"."]}),
			rows.FontSize("timeSize", 6, 40), rows.Color(L["Color"], "timeColor"),
		}, rows.Offsets(INSIDE, "timeX", "timeY"))),
	}
	if defaults.latency ~= nil then
		sections[#sections + 1] = CreatePart(L["Latency"], {
			rows.Toggle(L["Enabled"], "latency", {desc = L["Marks the end of a cast, when the next one can already be started."]}),
			rows.Color(L["Color"], "latencyColor", {hasAlpha = true}),
		})
	end
	sections[#sections + 1] = CreatePart(L["Casts that cannot be interrupted"], {
		rows.Toggle(L["Enabled"], "shielded", {desc = L["Turned off, such casts are not shown at all."]}),
		rows.Color(L["Color on top"], "shieldColor", {hasAlpha = true}), rows.Toggle(L["Say so on the bar"], "shieldText"),
		rows.Toggle(L["Own border color"], "shieldBorder"),
		rows.Color(L["Border color"], "shieldBorderColor", {hasAlpha = true, disabled = function() return not rows.Find().shieldBorder end}),
	})
	sections[#sections + 1] = CreateRest(L["Interrupted or failed casts"], {
		rows.Color(L["Color"], "failColor"), rows.Slider(L["Seconds they stay"], "hold", 0, 3, {step = 0.1}),
	}, true)
	return sections
end

-- ####################################################################################################################
-- ##### Units: Auras #################################################################################################
-- ####################################################################################################################

local SORTS = {
	{value = "time", text = L["Ends first"]}, {value = "timelast", text = L["Ends last"]}, {value = "newest", text = L["Newest first"]},
	{value = "oldest", text = L["Oldest first"]},
}

local AURAS = {
	{id = "buffs", title = L["Buffs"], look = L["Look of the buffs"], position = L["Position of the buffs"]},
	{id = "debuffs", title = L["Debuffs"], look = L["Look of the debuffs"], position = L["Position of the debuffs"]},
}

local SIDES = {
	{value = "above", text = L["Above the frame"]}, {value = "below", text = L["Below the frame"]},
	{value = "left", text = L["Left of the frame"]}, {value = "right", text = L["Right of the frame"]},
}
local OWN_SIDE = {value = "own", text = L["Own place"]}
local SIDES_AND_OWN = {SIDES[1], SIDES[2], SIDES[3], SIDES[4], OWN_SIDE}

-- A quick way to a place. It writes the settings of the section "Position", which can still be changed there, and which sets them back.
local function CreateSideRow(rows, key, kind)
	local function GetSide() return UnitFrames.GetAuraSide(UnitFrames.db.profile.units[key], kind) or OWN_SIDE.value end
	return rows.Dropdown(L["Place"], "point", function() return GetSide() == OWN_SIDE.value and SIDES_AND_OWN or SIDES end, {
		desc = L["Moves them clear of the texts, the cast bar and the first line of the other auras. The section with the position is for the fine adjustment."],
		keys = {}, get = GetSide,
		set = function(side) if side ~= OWN_SIDE.value then UnitFrames:SetAuraSide(key, kind, side) end end,
	})
end

-- What is shown, how a single one looks, and where they stand.
local function AddAuraSections(sections, info, kind)
	local defaults, rows = GetDefaults(info.key)[kind.id], Rows(info.key, kind.id)
	local Find = rows.Find
	local function IsOff() return not Find().enabled end
	local function IsNotDimmed() return Find().mine or not Find().dim end

	local shown = {rows.Enabled()}
	-- Frames of a raid stand so close that there is no room beside one.
	if info.key ~= "raid" then Append(shown, CreateSideRow(rows, info.key, kind.id)) end
	Append(shown, rows.Toggle(L["Only my own"], "mine"))
	if defaults.dim ~= nil then
		Append(shown, rows.Toggle(L["Dim those of others"], "dim", {
			desc = L["Your own come first, then the darker ones of others. The number counts for each of them."], disabled = function() return Find().mine end,
		}))
	end
	if defaults.dispel ~= nil then
		Append(shown, rows.Toggle(L["Only what you can take away"], "dispel", {desc = L["Magic, curses, poisons and diseases that a spell of yours removes from friends. The game decides which."]}))
	end
	Append(shown, rows.Slider(L["Size"], "size", 8, 60), rows.Slider(L["Spacing"], "spacing", -5, 20), rows.Slider(L["Number"], "count", 1, 40, {desc = L["At most."]}),
		rows.Slider(L["Per row"], "perRow", 1, 40), rows.Dropdown(L["Order"], "sort", SORTS))
	sections[#sections + 1] = rows.CreatePart(kind.title, shown)

	local look = {
		rows.Toggle(L["Color by kind"], "kind", {desc = L["The border shows magic, curses, diseases and poisons."] .. " " .. RELOAD}),
		rows.Slider(L["Font size of the number"], "countSize", 6, 24, {desc = L["How often an aura is there."] .. " " .. RELOAD}),
		rows.Toggle(L["Time left"], "time", {desc = RELOAD}),
		rows.Slider(L["Font size of the time"], "timeSize", 6, 24, {desc = RELOAD, disabled = function() return not Find().time end}),
		rows.Toggle(L["Shade by time"], "spiral", {desc = L["The icon gets darker or brighter as the time runs out."] .. " " .. RELOAD}),
		rows.Toggle(L["Reverse the shade"], "reverse", {desc = RELOAD, disabled = function() return not Find().spiral end}),
	}
	if defaults.dim ~= nil then
		Append(look, rows.Toggle(L["Dimmed icons are gray"], "dimGray", {desc = RELOAD, disabled = IsNotDimmed}),
			rows.Percent(L["Brightness of dimmed icons"], "dimBrightness", 0.1, 1, {desc = RELOAD, disabled = IsNotDimmed}))
	end
	sections[#sections + 1] = CreateSection(kind.look, look, {fold = true, hidden = IsOff, note = L["the edge and the shadow of all icons are on the page \"General\" of the settings"]})
	sections[#sections + 1] = CreateSection(kind.position, Append({
		rows.Dropdown(L["Horizontal direction"], "growX", HORIZONTAL), rows.Dropdown(L["Vertical direction"], "growY", VERTICAL),
	}, CreatePlace(rows)), {fold = true, hidden = IsOff})
end

local function CreateAuraSections(info)
	local sections = {}
	for _, kind in ipairs(AURAS) do
		if GetDefaults(info.key)[kind.id] then AddAuraSections(sections, info, kind) end
	end
	return sections
end

-- ####################################################################################################################
-- ##### Units: Icons #################################################################################################
-- ####################################################################################################################

local ICONS = {
	{"raid", L["Raid marker"]}, {"leader", L["Leader"]}, {"role", L["Role"]}, {"ready", L["Ready check"]}, {"resting", L["Resting"]}, {"combat", L["Combat"]},
	{"pvp", L["PvP"]}, {"happiness", L["Happiness of the pet"]},
}

local function CreateIconSections(info)
	local defaults, sections = GetDefaults(info.key), {}
	for _, icon in ipairs(ICONS) do
		local id = icon[1]
		-- Only hunters in Forever have pets with moods.
		local possible = id ~= "happiness" or LUIm.IsForever and LUIm.playerClass == "HUNTER"
		if possible and defaults.icons[id] then
			local rows = Rows(info.key, "icons", id)
			sections[#sections + 1] = rows.CreatePart(icon[2], Append({rows.Enabled(), rows.Slider(L["Size"], "size", 6, 80), rows.Dropdown(L["Corner"], "point", POINTS)},
				rows.Offsets(INSIDE)), {fold = true})
		end
	end
	if defaults.totems then
		local rows = Rows(info.key, "totems")
		sections[#sections + 1] = rows.CreatePart(L["Totems"], Append({rows.Enabled(), rows.Slider(L["Size"], "size", 10, 60), rows.Slider(L["Spacing"], "spacing", 0, 30)},
			rows.Offsets(INSIDE)), {fold = true})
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
			local defaults = GetDefaults(info.key)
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
