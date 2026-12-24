--- Rows and sections for the pages of the settings window, so that the same thing has the same name, range and step on every page, and every section
--- can be set back by itself. The rules of names and order are in docs/dev/plans/settings-rounds.md.
---
---   local rows = LUIm.CreateRows({module = Bags, update = function() Bags:Update() end})
---   LUIm.CreateSection(L["Window"], {rows.Scale("scale"), rows.FontSize("fontSize"), rows.Toggle(L["Item level"], "itemLevel", {desc = ...})})
---   rows.CreatePositionSection({lock = "locked", desc = L["..."]})
---
--- Every function takes the name of the setting and, at the end, a table with more fields of the row, see ui/README.md.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local ipairs, pairs, type = ipairs, pairs, type

--- The corners and sides of something, for a dropdown.
LUIm.POINTS = {
	{value = "TOPLEFT", text = L["Top left"]}, {value = "TOP", text = L["Top"]}, {value = "TOPRIGHT", text = L["Top right"]},
	{value = "LEFT", text = L["Left"]}, {value = "CENTER", text = L["Center"]}, {value = "RIGHT", text = L["Right"]},
	{value = "BOTTOMLEFT", text = L["Bottom left"]}, {value = "BOTTOM", text = L["Bottom"]}, {value = "BOTTOMRIGHT", text = L["Bottom right"]},
}
--- How much of an outline letters have.
LUIm.OUTLINES = {{value = "", text = L["None"]}, {value = "OUTLINE", text = L["Thin"]}, {value = "THICKOUTLINE", text = L["Thick"]}}

-- ####################################################################################################################
-- ##### Going Back ###################################################################################################
-- ####################################################################################################################

local installed = setmetatable({}, {__mode = "k"}) -- by module: {layout, settings}

--- What a module has in the layout that was installed last, or else by default. Not a copy: it must not be changed.
---@param module LUImModule|LUIm
---@return table
function LUIm.GetInstalledSettings(module)
	local layout, known = LUIm.db.profile.layout or "", installed[module]
	if not known or known.layout ~= layout then
		known = {layout = layout, settings = LUIm:GetLayoutSettings(module, layout)}
		installed[module] = known
	end
	return known.settings
end

local function IsSame(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for key, value in pairs(a) do if not IsSame(value, b[key]) then return false end end
	for key in pairs(b) do if a[key] == nil then return false end end
	return true
end

-- What a row changes: a list of {source, key}. More than one for a place, which has a corner too.
local function ForEachSetting(rows, func)
	for _, row in ipairs(rows) do
		for _, key in ipairs(row.keys or {}) do func(row.source, key) end
	end
end

local function IsChanged(rows)
	local changed = false
	ForEachSetting(rows, function(source, key)
		changed = changed or not IsSame(source.find()[key], source.findInstalled()[key])
	end)
	return changed
end

local function Reset(rows)
	local updates = {}
	ForEachSetting(rows, function(source, key)
		local value = source.findInstalled()[key]
		source.find()[key] = type(value) == "table" and LUIm.Copy(value) or value
		updates[source.update] = true
	end)
	for update in pairs(updates) do LUIm.Call(update) end
end

--- A section of a settings page. While something in it is not as in the installed layout, its heading has a link that sets it back. Rows that were
--- written by hand are left out of that, unless they have `source` and `keys` too.
---@param title string
---@param rows table[]
---@param info table? @ more fields of the section: note, fold, hidden
---@return table
function LUIm.CreateSection(title, rows, info)
	local section = info or {}
	section.title, section.rows = title, rows
	section.action = {
		text = L["Reset"], style = "Danger", confirm = L["Set this section back to what it is in the installed layout?"],
		hidden = function() return not IsChanged(rows) end, onClick = function() Reset(rows) end,
	}
	return section
end

-- ####################################################################################################################
-- ##### Rows #########################################################################################################
-- ####################################################################################################################

--- Makes rows for a table of settings.
---@param info table @ {module? = LUIm itself without it, update = function(), find? = function(profile) returning the table with the settings, by default the profile itself}. `find` is asked every time, because the profile can be another one
---@return LUImRows
function LUIm.CreateRows(info)
	local module, find = info.module or LUIm, info.find or function(profile) return profile end
	local source = {
		update = info.update,
		find = function() return find(module.db.profile) end,
		findInstalled = function() return find(LUIm.GetInstalledSettings(module)) end,
	}
	local Find = source.find

	---@class LUImRows
	local rows = {Find = Find}

	local function Row(kind, name, key, row)
		row = row or {}
		row.kind, row.name, row.source, row.keys = kind, name, source, row.keys or {key}
		row.get = row.get or function() return Find()[key] end
		row.set = row.set or function(value)
			Find()[key] = value
			info.update()
		end
		return row
	end

	function rows.Toggle(name, key, row) return Row("toggle", name, key, row) end
	--- Steps of 1 without another one in the row.
	function rows.Slider(name, key, low, high, row)
		row = row or {}
		row.min, row.max, row.step = low, high, row.step or 1
		return Row("slider", name, key, row)
	end
	--- A share, shown in percent.
	function rows.Percent(name, key, low, high, row)
		row = row or {}
		row.percent, row.step = true, row.step or 0.05
		return rows.Slider(name, key, low, high, row)
	end
	function rows.Dropdown(name, key, items, row)
		row = row or {}
		row.items = items
		return Row("dropdown", name, key, row)
	end
	--- kind: see LUIm:GetMediaItems
	function rows.Media(name, key, kind, row) return rows.Dropdown(name, key, function() return LUIm:GetMediaItems(kind) end, row) end
	--- A field to type into.
	function rows.Input(name, key, row) return Row("input", name, key, row) end
	function rows.Color(name, key, row)
		row = row or {}
		row.set = row.set or function(r, g, b, a)
			local color = Find()[key]
			color.r, color.g, color.b = r, g, b
			if row.hasAlpha or color.a then color.a = a or 1 end -- or one without it would differ from the installed one for ever
			info.update()
		end
		return Row("color", name, key, row)
	end

	-- What many pages have.
	function rows.Enabled(row) return rows.Toggle(L["Enabled"], "enabled", row) end
	function rows.Scale(key, row) return rows.Percent(L["Scale"], key, 0.5, 2, row) end
	--- How dark the panel behind something is.
	function rows.Background(key, row) return rows.Percent(L["Background"], key, 0, 1, row) end
	function rows.NeonLine(key, row) return rows.Dropdown(L["Neon line"], key, LUIm.GetNeonItems(), row) end
	function rows.Texture(key, row) return rows.Media(L["Texture"], key, "statusbar", row) end
	function rows.Font(key, row) return rows.Media(L["Font"], key, "font", row) end
	function rows.FontSize(key, low, high, row) return rows.Slider(L["Font size"], key, low, high, row) end
	function rows.Outline(key, row) return rows.Dropdown(L["Outline"], key, LUIm.OUTLINES, row) end
	--- How far something is moved: on the screen, or `range` to each side of where it belongs. Returns a break, so that both stand side by side, and two rows.
	function rows.Offsets(range, x, y)
		return {kind = "break"}, rows.Slider(L["Horizontal"], x or "x", -(range or 2500), range or 2500), rows.Slider(L["Vertical"], y or "y", -(range or 1500), range or 1500)
	end

	--- Rows of a part that can be turned off: the first one is its switch, the others are disabled while it is off.
	---@param list table[]
	---@param isOff (fun(): boolean)? @ whether what the part belongs to is turned off itself
	function rows.Part(list, isOff)
		local key = list[1].keys[1]
		local function IsPartOff() return isOff ~= nil and isOff() or not Find()[key] end
		for i, row in ipairs(list) do
			local own, first = row.disabled, i == 1 and (isOff or function() return false end) or IsPartOff
			row.disabled = own and function() return first() or own() end or first
		end
		return list
	end

	--- A section for such a part. It starts folded while the part is off, and says so.
	---@param title string
	---@param list table[]
	---@param more table? @ note; fold = true to start folded in any case; isOff, see rows.Part
	function rows.CreatePart(title, list, more)
		more = more or {}
		local key, note, isOff = list[1].keys[1], more.note, more.isOff
		local function IsOff() return isOff ~= nil and isOff() or not Find()[key] end
		return LUIm.CreateSection(title, rows.Part(list, isOff), {
			note = function() return IsOff() and L["off"] or note end, fold = function() return more.fold == true or IsOff() end,
		})
	end

	--- The section "Position" of something that stands on the screen and can be dragged. The link of the section also brings its corner back.
	---@param more table @ {desc = how it is dragged, lock? = name of the setting that is true while it is locked, or unlock? = of one that is true while it is not, isOff? = function, note?, rows? = more of them for the end}
	function rows.CreatePositionSection(more)
		local lock = more.lock or more.unlock
		local line, x, y = rows.Offsets()
		x.keys = {"x", "point"}
		-- A module can have a place that is not in its settings.
		local place = {update = source.update, find = Find, findInstalled = function()
			return module.GetDefaultPlace and module:GetDefaultPlace() or source.findInstalled()
		end}
		x.source, y.source = place, place
		local list = {
			rows.Toggle(L["Lock position"], lock, {
				desc = more.desc,
				get = function() if more.lock then return Find()[lock] and true or false end return not Find()[lock] end,
				set = function(locked)
					Find()[lock] = locked == (more.lock ~= nil)
					info.update()
				end,
			}), line, x, y,
		}
		for _, row in ipairs(more.rows or {}) do list[#list + 1] = row end
		if more.isOff then
			for _, row in ipairs(list) do row.disabled = row.disabled or more.isOff end
		end
		return LUIm.CreateSection(L["Position"], list, {note = more.note})
	end

	return rows
end
