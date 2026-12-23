--- What the installer does with Bartender4: the space between the buttons, and arrangements of its bars to choose from. The page is in
--- addons.lua. All of it happens in a copy of the player's profile, see profiles.lua.
---
--- Columns at the right edge would cover the frames of bosses and arena enemies, so those move aside with an arrangement. That is a setting of
--- LUIm. It is taken back when the bars go away, whether by another arrangement or because Bartender4 uses another profile.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Installer = LUIm.Installer ---@type LUImInstaller

local ceil, concat, GetNumShapeshiftForms, ipairs, max, min, next, pairs, setmetatable, type =
	math.ceil, table.concat, GetNumShapeshiftForms, ipairs, math.max, math.min, next, pairs, setmetatable, type
local GetFractions = LUIm.GetFractions

local SAVED = "Bartender4DB"
local SPACE = 5 -- as between the auras of the unit frames
local BUTTON, SMALL_BUTTON = 45, 30 -- in Bartender4; the small ones are for the pet and stances
local ROW, PET_BUTTONS = 12, 10
local TOUCHING = 1 -- less than this is no overlap

-- The bars whose buttons Masque can skin. The menu and the totems keep the look of the game, and their space.
local SINGLE_BARS = {"PetBar", "StanceBar", "BagBar"}

-- The arrangement a copy of a profile got last, by the name of the copy: {id, layout, faded = {[bar] = true}}. faded: columns that faded before.
LUIm.defaults.global.barArrangements = {}
-- The frames that moved aside in this profile of LUIm: {bars = profile of Bartender4, id = arrangement, units = {[key] = {from, x, y, point, anchor}}}, or false.
LUIm.defaults.profile.movedForBars = false
LUIm.Sharing.core.movedForBars = false -- it names a profile of another addon, see also MoveBack

-- ####################################################################################################################
-- ##### Arrangements #################################################################################################
-- ####################################################################################################################

local COLUMN_SIZE = 0.95 -- twelve buttons above each other, on the minimap of Compact
local SHORT_SIZE = 0.89 -- they have to fit between the bar of the dock below the minimap and the numbers above the raid frames
local COMPACT_SIZE = 0.75 -- two rows have to fit below the auras of the target

-- point: of the screen. x, y: of the upper left corner of the buttons, from there. The size does not change these.
local function Row(x, y, size) return {point = "BOTTOM", x = x, y = y, size = size, rows = 1} end
local function Block(x, y, size, rows) return {point = "BOTTOM", x = x, y = y, size = size, rows = rows} end

-- Columns next to each other up to the right edge.
local function AddColumns(places, ids, point, y, size)
	for i, id in ipairs(ids) do
		local x = -SPACE - BUTTON * size - (#ids - i) * (BUTTON + SPACE) * size
		places[id] = {point = point, x = x, y = y, size = size, rows = ROW, column = true}
	end
	return places
end

-- A column at the right edge in its full size, as high on every screen, seen from its middle.
local function Column(x, y) return {point = "RIGHT", x = x, y = y, size = 1, rows = ROW, column = true} end

-- LUI has the minimap in the upper right corner and the raid in the lower one; the cast bar of the player is 155 above the lower edge.
local function AtLUI(places, columns) return AddColumns(places, columns, "TOPRIGHT", -302, SHORT_SIZE) end
-- Compact has the minimap in the lower right corner. The frames of player and target begin 149 above the lower edge, with 220 between them.
local function AtCompact(places, columns) return AddColumns(places, columns, "BOTTOMRIGHT", 875.25, COLUMN_SIZE) end

--- {id, title, desc, places = {[layout] = {[bar] = place}}, visible = the columns do not fade}. Bars keep their numbers, so spells and keys stay. A bar without a place stays
--- where it is; without `places` all of them do. The id is saved and never changes. Another arrangement is one more entry; tests/bars.lua
--- checks that nothing overlaps.
local ARRANGEMENTS = {
	{id = "current", title = L["Current"], desc = L["Every bar stays where it is."]},
	{
		id = "few", visible = true, title = L["Few bars"], desc = L["Two rows in the middle, everything else in four columns at the right edge. Leaves the most room around your character."],
		places = {
			lui = AtLUI({
				[1] = Row(-297.5, 50, 1), [6] = Row(-297.5, 100, 1),
				PetBar = Row(-297.5, 137, 1), StanceBar = Row(52.5, 137, 1),
			}, {5, 13, 3, 4}),
			compact = AtCompact({
				[1] = Row(-223.125, 38.75, COMPACT_SIZE), [6] = Row(-223.125, 76.25, COMPACT_SIZE),
				PetBar = Block(-354.375, 53.75, COMPACT_SIZE, 2), StanceBar = Block(226.875, 53.75, COMPACT_SIZE, 2),
			}, {5, 13, 3, 4}),
		},
	},
	{
		id = "rows", title = L["Rows and columns"], desc = L["Three bars in the middle and three columns at the right edge. Good if you use many buttons and keys."],
		places = {
			lui = AtLUI({
				[1] = Row(-297.5, 50, 1), [6] = Row(-297.5, 100, 1), [5] = Row(-297.5, 150, 1),
				PetBar = Block(-472.5, 70, 1, 2), StanceBar = Block(302.5, 70, 1, 2),
			}, {13, 3, 4}),
			compact = AtCompact({
				[1] = Row(-223.125, 38.75, COMPACT_SIZE), [6] = Row(-223.125, 76.25, COMPACT_SIZE), [5] = Block(-73.125, 189.75, COMPACT_SIZE, 3),
				PetBar = Block(-354.375, 53.75, COMPACT_SIZE, 2), StanceBar = Block(226.875, 53.75, COMPACT_SIZE, 2),
			}, {13, 3, 4}),
		},
	},
	{
		-- The places of the owner in "Compact", kept as they are: on a screen that is 1080 units high the columns reach over the minimap, and the auras of the
		-- target over the rows. The page says it before.
		id = "full", title = L["Three full rows"], desc = L["Three rows in their full size in the middle and three columns at the right edge. Made for a large screen with the layout \"Compact\"."],
		places = {
			lui = AtLUI({[1] = Row(-297.5, 50, 1), [6] = Row(-297.5, 100, 1), [5] = Row(-297.5, 150, 1)}, {13, 3, 4}),
			compact = {
				[1] = Row(-297, 48.5, 1), [6] = Row(-297, 98.5, 1), [5] = Row(-297, 148.5, 1),
				[13] = Column(-139, 259), [3] = Column(-92, 259), [4] = Column(-45, 259),
			},
		},
	},
	{
		id = "blocks", title = L["Blocks"], desc = L["Three bars in the middle, a block of twelve on each side and one column. Keeps almost everything close together, for the mouse."],
		places = {
			lui = AtLUI({
				[1] = Row(-282.625, 47.75, 0.95), [6] = Row(-282.625, 95.25, 0.95), [5] = Row(-282.625, 142.75, 0.95),
				[13] = Block(-472.625, 142.75, 0.95, 3), [3] = Block(287.375, 142.75, 0.95, 3),
				PetBar = Block(-472.625, 213, 1, 2), StanceBar = Block(302.625, 213, 1, 2),
			}, {4}),
			compact = AtCompact({
				[1] = Row(-223.125, 38.75, COMPACT_SIZE), [6] = Row(-223.125, 76.25, COMPACT_SIZE), [5] = Block(-73.125, 189.75, COMPACT_SIZE, 3),
				[13] = Block(-373.125, 113.75, COMPACT_SIZE, 3), [3] = Block(365, 113.75, COMPACT_SIZE, 3), -- beside the auras of the target
				PetBar = Row(-373.125, 141.5, COMPACT_SIZE), StanceBar = Row(365, 141.5, COMPACT_SIZE),
			}, {4}),
		},
	},
}

local function GetArrangement(id)
	for _, arrangement in ipairs(ARRANGEMENTS) do
		if arrangement.id == id then return arrangement end
	end
end

-- What was installed in a profile of Bartender4, see LUIm.defaults.global.barArrangements.
local function GetInstalled(profile) return profile and LUIm.db.global.barArrangements[profile] or nil end

-- The places of an arrangement with a layout of LUIm, or nil for one that has none.
local function GetPlaces(id, layout)
	local places = id and GetArrangement(id) and GetArrangement(id).places
	return places and (places[layout] or places[LUIm.layouts[1].id])
end

-- Those of the bars as they were installed, whatever layout LUIm has now.
local function GetInstalledPlaces(profile)
	local installed = GetInstalled(profile)
	return installed and GetPlaces(installed.id, installed.layout)
end

local function GetInstalledLayout() return LUIm:GetLayout(LUIm.db.profile.layout) and LUIm.db.profile.layout or LUIm.layouts[1].id end

-- ####################################################################################################################
-- ##### Places in the Settings of Bartender4 #########################################################################
-- ####################################################################################################################

-- A bar of Bartender4 is a point of one unit, scaled with the bar. The buttons begin a little beside its corner.
local BESIDE, OPPOSITE = 5, 3

-- Everything a place depends on, whatever the bar had before.
local function WritePlace(bar, place)
	local fromLeft, fromBottom = GetFractions(place.point)
	local size = place.size
	bar.position = bar.position or {}
	local position = bar.position
	position.scale, position.point, position.relPoint = size, place.point, nil
	position.x = place.x + (fromLeft - BESIDE) * size
	position.y = place.y + (fromBottom - 1 + OPPOSITE) * size
	position.growHorizontal, position.growVertical = "RIGHT", "DOWN"
	bar.rows, bar.scale = place.rows, nil
	-- Otherwise Bartender4 takes this for a place from an old version and converts it.
	bar.version = _G.Bartender4.CONFIG_VERSION
end

local function WriteActionBar(bar, place)
	WritePlace(bar, place)
	bar.enabled, bar.WoW10Layout = true, true
	bar.visibility = bar.visibility or {}
	bar.visibility.always = false -- it is called "always hide"
	bar.flyoutDirection = place.column and "LEFT" or "UP"
end

-- The rectangle of the buttons in units of UIParent. nil: Bartender4 has not placed the bar yet.
local function GetRect(bar, count, button)
	local position, space = bar.position, bar.padding
	local size = position.scale
	if not position.x or not position.y or count < 1 then return end
	local fromLeft, fromBottom = GetFractions(position.point or "CENTER")
	local perRow = ceil(count / min(bar.rows, count))
	local rows = ceil(count / perRow)
	local width, height = ((button + space) * perRow - space) * size, ((button + space) * rows - space) * size
	local left = fromLeft * UIParent:GetWidth() + position.x - fromLeft * size
	local bottom = fromBottom * UIParent:GetHeight() + position.y - fromBottom * size
	if position.growHorizontal == "LEFT" then
		left = left + (1 - OPPOSITE) * size - width
	elseif position.growHorizontal == "BOTH" then
		left = left + (size - width) / 2
	else
		left = left + BESIDE * size
	end
	if position.growVertical == "UP" then bottom = bottom + BESIDE * size else bottom = bottom + (1 - OPPOSITE) * size - height end
	return {left = left, bottom = bottom, right = left + width, top = bottom + height, count = count, perRow = perRow, step = (button + space) * size, button = button * size}
end

local AT_EDGE = 10 -- a bar this close to an edge of the screen stands at it

-- Where one side of a bar has to begin after a change of its length: as far from its middle as the other one, or from the edge it stands at.
local function GetStart(from, to, length, screen)
	local growth = length - (to - from)
	local reach = max(growth / 2, AT_EDGE) -- the middle would push it over the edge
	local first, last = from <= reach, screen - to <= reach
	if first and not last then return from end
	if last and not first then return to - length end
	return from - growth / 2
end

-- How far a bar has to move when its space becomes SPACE. Bartender4 would leave its first button where it is.
local function GetShift(bar, count, button)
	if bar.padding == SPACE then return 0, 0 end
	local before = GetRect(bar, count, button)
	if not before then return 0, 0 end
	local after = GetRect({padding = SPACE, rows = bar.rows, position = bar.position}, count, button)
	return GetStart(before.left, before.right, after.right - after.left, UIParent:GetWidth()) - after.left,
		GetStart(before.bottom, before.top, after.top - after.bottom, UIParent:GetHeight()) - after.bottom
end

-- ####################################################################################################################
-- ##### Changes in the Copy ##########################################################################################
-- ####################################################################################################################

-- Everything WritePlace and WriteActionBar change, the fading, and the space, which a place depends on.
local PLACED = {"padding", "position", "rows", "scale", "version", "WoW10Layout", "enabled", "visibility", "flyoutDirection", "fadeout"}

local function CopyPlace(to, from)
	for _, key in ipairs(PLACED) do to[key] = type(from[key]) == "table" and LUIm.Copy(from[key]) or from[key] end
end

-- The saved settings of a profile that is only read, so nothing is made there.
local function Read(profile, namespace)
	local saved = Installer.FindDatabase(SAVED).sv.namespaces
	local profiles = saved and saved[namespace] and saved[namespace].profiles
	return profiles and profiles[profile] or {}
end

-- The copy is used again with an arrangement from before, while the player looks at bars that stand elsewhere. "Current" means those.
local function BringPlaces(get, profile, places)
	local actionbars, from = get("ActionBars").actionbars or {}, Read(profile, "ActionBars").actionbars or {}
	for bar in pairs(places) do
		if type(bar) == "string" then
			CopyPlace(get(bar), Read(profile, bar))
		elseif actionbars[bar] then
			CopyPlace(actionbars[bar], from[bar] or {})
		end
	end
end

-- The columns of some arrangements do not fade. With the others they do again if they did before.
local function UpdateFading(bar, id, visible, faded)
	if visible then
		if bar.fadeout then faded[id] = true end
		bar.fadeout = false
	elseif faded[id] then
		bar.fadeout, faded[id] = true, nil
	end
end

-- A saved bar lacks everything that has its default.
local function GetDefaults(namespace)
	local found = Installer.FindDatabase(SAVED):GetNamespace(namespace, true)
	local defaults = found and found.defaults and found.defaults.profile
	return defaults and defaults.actionbars and defaults.actionbars["**"] or defaults
end

-- Give a bar the space without a place of its own: its middle stays. Places from old versions mean something else, and a bar without one gets it later.
local function WriteSpace(bar, defaults, count, button)
	local position = bar.position
	if defaults and position and position.x and position.y and bar.version == _G.Bartender4.CONFIG_VERSION then
		local x, y = GetShift({
			padding = bar.padding or defaults.padding, rows = bar.rows or defaults.rows, position = setmetatable(LUIm.Copy(position), {__index = defaults.position}),
		}, count or min(bar.buttons or defaults.buttons, ROW), button)
		position.x, position.y = position.x + x, position.y + y
	end
	bar.padding = SPACE
end

local function CountSmallButtons(name)
	if name == "PetBar" then return PET_BUTTONS end
	if name == "StanceBar" then return GetNumShapeshiftForms() end
	local module = _G.Bartender4:GetModule(name, true)
	return module and module.button_count or 0
end

local function Change(get, exists, id)
	local settings = get("ActionBars")
	settings.actionbars = settings.actionbars or {}
	local layout = GetInstalledLayout()
	local places = GetPlaces(id, layout)
	local arrangements, copy = LUIm.db.global.barArrangements, Installer.GetCopyName(SAVED)
	if not exists then arrangements[copy] = nil end -- a copy that was deleted in Bartender4 may have had this name
	local current = Installer.FindDatabase(SAVED):GetCurrentProfile()
	if not places and arrangements[copy] and current ~= copy then
		BringPlaces(get, current, GetInstalledPlaces(copy))
		arrangements[copy] = nil
	end
	local faded = arrangements[copy] and arrangements[copy].faded or {}
	local defaults = GetDefaults("ActionBars")
	-- A bar can be missing in the settings, because everything in it has its default.
	for _, bar in ipairs(_G.Bartender4:GetModule("ActionBars").LIST_ACTIONBARS) do
		settings.actionbars[bar] = settings.actionbars[bar] or {}
		local saved = settings.actionbars[bar]
		if places and places[bar] then
			saved.padding = SPACE
			WriteActionBar(saved, places[bar])
			UpdateFading(saved, bar, places[bar].column and GetArrangement(id).visible, faded)
		else
			WriteSpace(saved, defaults, nil, BUTTON)
		end
	end
	for _, name in ipairs(SINGLE_BARS) do
		if places and places[name] then
			get(name).padding = SPACE
			WritePlace(get(name), places[name])
		else
			WriteSpace(get(name), GetDefaults(name), CountSmallButtons(name), SMALL_BUTTON)
		end
	end
	if places then arrangements[copy] = {id = id, layout = layout, faded = faded} end
end

-- ####################################################################################################################
-- ##### Frames That Move Aside #######################################################################################
-- ####################################################################################################################

local ASIDE = {"boss", "arena"}

local function Overlap(a, b)
	return min(a.right, b.right) - TOUCHING >= max(a.left, b.left) and min(a.top, b.top) - TOUCHING >= max(a.bottom, b.bottom)
end

-- The columns of an arrangement and how much of the screen they take from the right.
local function GetColumns(places)
	local columns, reach = {}, 0
	for _, place in pairs(places or {}) do
		if place.column then
			local bar = {padding = SPACE}
			WritePlace(bar, place)
			local rect = GetRect(bar, ROW, BUTTON)
			columns[#columns + 1] = rect
			reach = max(reach, ceil(UIParent:GetWidth() - rect.left + SPACE))
		end
	end
	return columns, reach
end

-- Move the frames that the columns would cover, as far from them as they were from the edge. Returns what is needed to undo it.
local function MoveAside(units, places)
	local moved, UnitFrames = {}, LUIm:GetModule("UnitFrames")
	local columns, reach = GetColumns(places)
	for _, key in ipairs(ASIDE) do
		local settings = units[key]
		if UnitFrames:IsAvailable(key) and not UnitFrames.IsTied(units, key) then
			local area = UnitFrames.GetUnitArea(units, key)
			for _, column in ipairs(columns) do
				if Overlap(area, column) then
					moved[key] = {from = settings.x, x = settings.x - reach, y = settings.y, point = settings.point, anchor = settings.anchor}
					settings.x = settings.x - reach
					break
				end
			end
		end
	end
	return moved
end

-- A frame that is not where it was put has been moved by the player since, and stays there.
local function MoveBack(units, moved)
	for key, place in pairs(moved) do
		local settings = units[key]
		if settings and settings.x == place.x and settings.y == place.y and settings.point == place.point and settings.anchor == place.anchor then settings.x = place.from end
	end
end

-- In a text for somebody else the frames are where they were without the bars, which are not in it.
LUIm.Sharing.BeforeExport(function(core, modules)
	if core.movedForBars then MoveBack(modules.UnitFrames.units, core.movedForBars.units) end
end)

local function UpdateFrames(keys)
	local UnitFrames = LUIm:GetModule("UnitFrames")
	if not UnitFrames.enabled then return end
	for key in pairs(keys) do UnitFrames:Update(key) end
end

-- Bring the frames in line with the bars that Bartender4 shows now.
local function FitFrames()
	local profile, units = LUIm.db.profile, LUIm:GetModule("UnitFrames").db.profile.units
	local moved = profile.movedForBars
	if moved then
		MoveBack(units, moved.units)
		UpdateFrames(moved.units)
	end
	profile.movedForBars = false
	local db = Installer.FindDatabase(SAVED)
	local current = db and db:GetCurrentProfile()
	local places = GetInstalledPlaces(current)
	if not places then return end
	moved = {bars = current, id = GetInstalled(current).id, units = MoveAside(units, places)}
	profile.movedForBars = moved
	UpdateFrames(moved.units)
end

local watched -- the database of Bartender4
local watcher = {}

-- The same, but only when Bartender4 or LUIm has another profile than before: what the player moved meanwhile stays.
local function FollowProfiles()
	local moved = LUIm.db.profile.movedForBars
	if not moved and not next(LUIm.db.global.barArrangements) then return end
	local db = Installer.FindDatabase(SAVED)
	if db and db ~= watched then
		watched = db
		db.RegisterCallback(watcher, "OnProfileChanged", function() LUIm.Call(FollowProfiles) end)
		-- The profile has other bars from now on.
		local function Forget()
			LUIm.db.global.barArrangements[db:GetCurrentProfile()] = nil
			LUIm.Call(FollowProfiles)
		end
		db.RegisterCallback(watcher, "OnProfileReset", Forget)
		db.RegisterCallback(watcher, "OnProfileCopied", Forget)
	end
	local current = db and db:GetCurrentProfile()
	local installed = GetInstalled(current)
	if moved and installed and moved.bars == current and moved.id == installed.id then return end
	if moved or installed then FitFrames() end
end

-- After the login, and whenever LUIm changes its profile.
LUIm.RegisterCallback(watcher, "ModulesChanged", FollowProfiles)

-- ####################################################################################################################
-- ##### Before the Installation ######################################################################################
-- ####################################################################################################################

local chosen = {spaced = false, id = ARRANGEMENTS[1].id}

local function IsMoving() return GetArrangement(chosen.id).places ~= nil end

local function GetSettings(namespace)
	local db = Installer.FindDatabase(SAVED)
	local found = db and db:GetNamespace(namespace, true)
	return found and found.profile
end

-- The bars that can be seen, as they would be with an arrangement. {title, left, bottom, right, top, count, perRow, step, button}
local function GetBars(id, layout, spaced)
	local bars, places = {}, GetPlaces(id, layout) or {}
	local function Add(settings, title, place, count, button)
		local bar = {position = settings.position, rows = settings.rows, padding = settings.padding}
		local x, y = 0, 0
		if place then
			bar.position, bar.padding = nil, SPACE
			WritePlace(bar, place)
		elseif spaced or next(places) then
			x, y = GetShift(bar, count, button)
			bar.padding = SPACE
		end
		local rect = GetRect(bar, count, button)
		if not rect then return end
		rect.title = title
		rect.left, rect.right, rect.bottom, rect.top = rect.left + x, rect.right + x, rect.bottom + y, rect.top + y
		bars[#bars + 1] = rect
	end
	local actionbars, module = GetSettings("ActionBars"), _G.Bartender4:GetModule("ActionBars")
	for _, bar in ipairs(actionbars and module.LIST_ACTIONBARS or {}) do
		local settings = actionbars.actionbars[bar]
		if places[bar] or settings.enabled and not (settings.visibility and settings.visibility.always) then
			Add(settings, module.GetBarName and module:GetBarName(bar) or L["Bar %s"]:format(bar), places[bar], min(settings.buttons, ROW), BUTTON)
		end
	end
	local pet, stances = GetSettings("PetBar"), GetSettings("StanceBar")
	if pet and pet.enabled then Add(pet, L["the pet bar"], places.PetBar, PET_BUTTONS, SMALL_BUTTON) end
	if stances and stances.enabled then Add(stances, L["the stance bar"], places.StanceBar, GetNumShapeshiftForms(), SMALL_BUTTON) end
	return bars
end

-- What would overlap, as a list of texts. fresh: with the layout and the choices of the player, as after "Install", in place of the present settings.
local function FindProblems(id, layout, spaced, fresh)
	local problems, bars = {}, GetBars(id, layout, spaced)
	local places = GetPlaces(id, layout)
	local areas = LUIm:GetAreas(fresh and Installer.IsModuleChosen or function(module) return module.enabled end, function(module)
		local settings = fresh and Installer.GetChosenSettings(module) or module.db.profile
		if module.name ~= "UnitFrames" then return settings end
		if not fresh then settings = {units = LUIm.Copy(settings.units)} end
		local moved = not fresh and LUIm.db.profile.movedForBars
		if moved and places then MoveBack(settings.units, moved.units) end
		-- A new layout puts the frames back, and they move aside again for the arrangement that is there.
		local db = Installer.FindDatabase(SAVED)
		MoveAside(settings.units, places or fresh and GetInstalledPlaces(db:GetCurrentProfile()))
		return settings
	end)
	-- The list of quests of the game is below its minimap, where the columns are. With the one of LUIm, which is among the areas, it is only there now and then.
	local own = LUIm:GetModule("Quests")
	local quests = not (fresh and Installer.IsModuleChosen(own) or not fresh and own.enabled) and _G.ObjectiveTrackerFrame
	local left, bottom, right, top
	if quests and quests:IsShown() then left, bottom, right, top = LUIm.GetArea(quests) end
	if left then areas[#areas + 1] = {title = L["the list of quests"], left = left, bottom = bottom, right = right, top = top} end
	local width, height = UIParent:GetWidth(), UIParent:GetHeight()
	for i, bar in ipairs(bars) do
		local function Add(other) problems[#problems + 1] = L["%s and %s"]:format(bar.title, other) end
		if bar.left < -TOUCHING or bar.bottom < -TOUCHING or bar.right > width + TOUCHING or bar.top > height + TOUCHING then Add(L["the edge of the screen"]) end
		for other = i + 1, #bars do
			if Overlap(bar, bars[other]) then Add(bars[other].title) end
		end
		for _, area in ipairs(areas) do
			if Overlap(bar, area) then Add(area.title) end
		end
	end
	return problems
end

local SHOWN = 6

local function DescribeProblems(problems)
	if #problems == 0 then return L["everything fits."] end
	local count = min(#problems, SHOWN)
	local text = concat(problems, ", ", 1, count)
	if #problems > count then text = text .. " " .. L["and %d more"]:format(#problems - count) end
	return L["these overlap: %s."]:format(text)
end

-- "Install" replaces the settings of LUIm, the other button does not. The player can have moved frames, so both are looked at.
local function DescribeFit()
	local layout, installed = Installer.GetChosenLayout(), GetInstalledLayout()
	local after = DescribeProblems(FindProblems(chosen.id, layout, chosen.spaced, true))
	local now = DescribeProblems(FindProblems(chosen.id, installed, chosen.spaced, false))
	local text = L["On your screen with the layout \"%s\": %s"]:format(LUIm:GetLayout(layout).title, after)
	if now ~= after or layout ~= installed then text = text .. "\n" .. L["With \"Set up only these addons\", which keeps LUIm as it is: %s"]:format(now) end
	return text
end

local function DescribeChoice()
	local db = Installer.FindDatabase(SAVED)
	local copy = db:GetCurrentProfile()
	local source = LUIm.db.global.profileCopies[SAVED][copy]
	local installed = GetInstalled(copy)
	if IsMoving() then
		return L["Spells and keys stay on their bars. Bars without a place in the picture, the bags and the menu of Bartender4 stay where they are. Frames of bosses and arena enemies that the columns would cover move to the left of them. The chat and the damage meter belong to the game: its Edit Mode moves them. So does the game's own list of quests, which you see when it has something that the one of LUIm does not show. To go back, choose your old profile in Bartender4."]
	elseif installed then
		return L["\"Current\" leaves the bars where they are now; \"%s\" was installed last. Choose that again after a change of the layout. To get your own places back, choose the profile \"%s\" in Bartender4."]:format(GetArrangement(installed.id).title, source or "?")
	end
	return L["\"Current\" leaves the bars where they are. The space makes them longer to both sides, so they could reach their neighbors: it is only added if you turn it on above."]
end

-- ####################################################################################################################
-- ##### Pictures #####################################################################################################
-- ####################################################################################################################

local LEVEL = 6 -- above the frames of the modules

local function DrawBars(canvas, bars)
	local scale = canvas.scale
	local r, g, b = LUIm:GetAccent()
	for _, bar in ipairs(bars) do
		local size = min(bar.button, bar.step - 4) * scale -- buttons that touch would become one area
		for i = 0, bar.count - 1 do
			local button = canvas:Box(LEVEL, r, g, b, 0.85)
			button:SetSize(size, size)
			button:SetPoint("TOPLEFT", canvas, "BOTTOMLEFT",
				(bar.left + i % bar.perRow * bar.step) * scale, (bar.top - math.floor(i / bar.perRow) * bar.step) * scale)
		end
	end
end

local function CreateCards(parent)
	return Installer.CreateCards(parent, {
		items = ARRANGEMENTS,
		isChosen = function(arrangement) return chosen.id == arrangement.id end,
		choose = function(arrangement)
			chosen.id = arrangement.id
			Installer.window:RefreshPage()
		end,
		draw = function(canvas, width, arrangement)
			local layout = Installer.GetChosenLayout()
			canvas:DrawChosen(width, function()
				if Installer.FindDatabase(SAVED) then DrawBars(canvas, GetBars(arrangement.id, layout, chosen.spaced)) end
			end)
		end,
	})
end

-- ####################################################################################################################
-- ##### Entry of the Page ############################################################################################
-- ####################################################################################################################

--- See ADDONS in addons.lua.
Installer.Bartender = {
	name = "Bartender4", saved = SAVED, folder = "Bartender4", address = "bartender4",
	adds = L["Action bars that you can place, size and fade as you like. LUIm has no action bars of its own, and can arrange those of Bartender4 around its layouts."],
	text = L["Action bars. LUIm can give the buttons a space of 5, like its other icons have it, and choose places for the bars. Both are separate."],
	toggle = L["Space of 5 between the buttons"], toggleDesc = L["Twelve buttons get longer by up to 55, to both sides of their middle. An arrangement other than \"Current\" always has it."],
	onToggle = function(wanted) chosen.spaced = wanted end,
	isChosen = IsMoving,
	rows = function()
		return {
			{kind = "text", text = L["Places"], font = "Label"},
			{kind = "custom", flush = true, create = CreateCards},
			{kind = "text", text = DescribeChoice},
			{kind = "text", text = DescribeFit},
		}
	end,
	take = function()
		local id = chosen.id
		chosen.spaced, chosen.id = false, ARRANGEMENTS[1].id
		return id
	end,
	change = Change,
	refresh = function() _G.Bartender4:UpdateModuleConfigs() end,
	finish = function(id)
		if GetArrangement(id).places then FitFrames() end
		FollowProfiles()
	end,
}
