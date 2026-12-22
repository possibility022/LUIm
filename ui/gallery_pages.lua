--- Gallery pages for what a page of settings can do: depend, refuse, ask, hide, nest, and grow very long.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Gallery = UI.Gallery
local Bind = Gallery.Bind

local format, ipairs = string.format, ipairs

-- ####################################################################################################################
-- ##### Settings That Depend on Each Other ###########################################################################
-- ####################################################################################################################

do
	local values = {enabled = true, advanced = false, border = true, size = 12, name = "Main", lock = false, reset = 0, color = {0.3, 0.6, 1}}
	local function Off() return not values.enabled end
	local function Row(kind, name, key, row)
		row.kind, row.name = kind, name
		row.get, row.set = Bind(values, key)
		return row
	end
	local locked = Row("toggle", "Refused in combat", "lock", {desc = "This one always says no, so the switch goes back."})
	locked.set = function() return false end
	local careful = Row("toggle", "Asks when switched off", "border", {confirm = function(value)
		return not value and "The border holds the resize handle. Switch it off anyway?"
	end})
	local even = Row("slider", "Even numbers only", "size", {min = 2, max = 40, step = 1, desc = "Odd numbers are refused.", disabled = Off})
	even.set = function(value)
		if value % 2 == 1 then return false end
		values.size = value
	end

	Gallery:AddPage("Pages", {
		id = "dependent", title = "Dependent settings", desc = "Rows that switch each other off, appear, refuse a value or ask first.",
		sections = {
			{title = "Frame", rows = {
				Row("toggle", "Enable the frame", "enabled", {desc = "Everything below needs this."}),
				Row("toggle", "Show advanced settings", "advanced", {disabled = Off}),
				even,
				{kind = "color", name = "Color", disabled = Off, get = function() return values.color end,
					set = function(r, g, b) values.color = {r, g, b} end},
			}},
			{title = "Advanced", note = "shown when it is wanted", hidden = function() return not values.advanced or Off() end, rows = {
				Row("input", "Name of the frame", "name", {maxLetters = 20}),
				{kind = "text", text = function() return format("The frame is called \"%s\" and has a size of %d. This line follows both of them.", values.name, values.size) end},
				Row("toggle", "A setting with a name so long that it has to go on in a second line beside its switch", "lock", {}),
			}},
			{title = "Careful", rows = {
				locked, careful,
				{kind = "buttons", name = function() return format("Reset %d times", values.reset) end, buttons = {
					{text = "Reset", style = "Danger", confirm = "This sets the size back to 12.", onClick = function()
						values.size, values.reset = 12, values.reset + 1
					end},
				}},
			}},
		},
	})
end

-- ####################################################################################################################
-- ##### Texts, Buttons and Areas #####################################################################################
-- ####################################################################################################################

do
	local values = {notes = "", profile = "Default", profiles = {"Default", "Raid"}}
	Gallery:AddPage("Pages", {
		id = "texts", title = "Texts and buttons", desc = "Rows that take the whole width.",
		sections = {
			{title = "About", rows = {
				{kind = "text", text = "A profile holds every setting of the addon. Each character can use its own, or several can share one. "
					.. "Changing the profile takes effect at once; nothing has to be loaded again."},
				{kind = "buttons", buttons = {
					{text = "Copy", tooltip = "Copy another profile into this one."}, {text = "Export"}, {text = "Import"},
					{text = "Read more", style = "Link"},
				}},
			}},
			{title = "Profile", rows = {
				{kind = "dropdown", name = "Current profile", items = function() return values.profiles end, get = function() return values.profile end,
					set = function(value) values.profile = value end},
				{kind = "buttons", name = "New profile", buttons = {{text = "Create", style = "Primary", onClick = function()
					local name = format("Profile %d", #values.profiles + 1)
					values.profiles[#values.profiles + 1] = name
					values.profile = name
				end}}},
			}},
			{title = "Notes", rows = {
				{kind = "textarea", name = "Kept with the profile", help = "Write something", height = 130, get = function() return values.notes end,
					set = function(value) values.notes = value end},
			}},
		},
	})
end

-- ####################################################################################################################
-- ##### A Very Long Page #############################################################################################
-- ####################################################################################################################

Gallery:AddPage("Pages", {
	id = "stress", title = "Hundreds of settings", desc = "320 rows, to see that opening and scrolling stay smooth.",
	sections = function()
		local sections = {}
		local choices = {{value = 1, text = "First"}, {value = 2, text = "Second"}, {value = 3, text = "Third"}}
		for i = 1, 20 do
			local rows, values = {}, {}
			for j = 1, 16 do
				local row = {name = format("Setting %d.%d", i, j)}
				row.get, row.set = Bind(values, j)
				local kind = j % 8
				if kind == 1 then
					row.kind, row.items, values[j] = "dropdown", choices, 1 + i % 3
				elseif kind == 2 then
					row.kind, row.min, row.max, row.step, values[j] = "slider", 0, 100, 1, i * 4
				elseif kind == 3 then
					row.kind, values[j] = "input", format("Text %d", i)
				elseif kind == 4 then
					row.kind, values[j] = "color", {i / 20, j / 16, 0.8}
					row.set = function(r, g, b) values[j] = {r, g, b} end
				else
					row.kind, values[j] = "toggle", (i + j) % 3 == 0
				end
				rows[j] = row
			end
			sections[i] = {title = format("Section %d", i), rows = rows}
		end
		return sections
	end,
})

-- ####################################################################################################################
-- ##### Pages Under a Page ###########################################################################################
-- ####################################################################################################################

local function UnitPage(id, title, children)
	local values = {width = 220, height = 40, portrait = true, name = true, health = "percent", power = "none"}
	local function Row(kind, name, key, row)
		row.kind, row.name = kind, name
		row.get, row.set = Bind(values, key)
		return row
	end
	local formats = {{value = "percent", text = "Percent"}, {value = "value", text = "Value"}, {value = "none", text = "Hidden"}}
	return {
		id = id, title = title, desc = "A page with tabs, one level below the main list.", children = children,
		tabs = {
			{id = "size", text = "Size", sections = {{title = "Frame", rows = {
				Row("slider", "Width", "width", {min = 60, max = 400, step = 1, desc = "The width of the frame."}),
				Row("slider", "Height", "height", {min = 10, max = 120, step = 1, desc = "The height of the frame."}),
				Row("toggle", "Portrait", "portrait", {keywords = "model face picture"}),
			}}}},
			{id = "texts", text = "Texts", sections = {{title = "Texts", rows = {
				Row("toggle", "Name", "name", {}),
				Row("dropdown", "Health", "health", {items = formats}),
				Row("dropdown", "Power", "power", {items = formats}),
			}}}},
		},
	}
end

do
	local values = {class = true, smooth = true}
	local function Row(name, key)
		local get, set = Bind(values, key)
		return {kind = "toggle", name = name, get = get, set = set}
	end
	local units = {}
	for i, title in ipairs({"Player", "Target", "Focus", "Pet"}) do units[i] = UnitPage("unit" .. i, title) end
	Gallery:AddPage("Pages", {
		id = "units", title = "Pages under a page", desc = "The sidebar shows the pages below this one, with a way back.",
		sections = {{title = "All frames", rows = {Row("Color by class", "class"), Row("Smooth bars", "smooth")}}},
		children = {
			{title = "Single frames", pages = units},
			{title = "Groups", pages = {UnitPage("party", "Party"), UnitPage("raid", "Raid", {UnitPage("raid10", "10 players"), UnitPage("raid40", "40 players")})}},
		},
	})
end
