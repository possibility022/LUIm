--- Gallery pages for the controls: every one in every state, with a line that tells what the last change reported.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Gallery = UI.Gallery

local concat, format, ipairs, pairs, select, tostring, type = table.concat, string.format, ipairs, pairs, select, tostring, type

-- Lists from the host: {fonts = function() -> items, textures = function() -> items}.
local media = {}

--- Give the gallery fonts and textures to list. Both are functions returning menu entries.
---@param lists table @ {fonts?, textures?}
function Gallery:SetMedia(lists)
	for key, list in pairs(lists) do media[key] = list end
end

local function Describe(value)
	if type(value) == "string" then return format("%q", value) end
	if type(value) == "number" then return UI:FormatNumber(value) end
	return tostring(value)
end

local function Always() return true end

local function Copy(source, changes)
	local copy = {}
	for key, value in pairs(source) do copy[key] = value end
	for key, value in pairs(changes) do copy[key] = value end
	return copy
end

-- A page of settings with a readout. `fill(Add, Report)` adds them: Add(row, value) keeps the value of the row here, with
-- `twin` a second, disabled one follows. Report(name, values...) writes the readout.
local function AddPage(page, fill)
	page.sections = function()
		local last = "Nothing changed yet"
		local rows = {}
		local function Report(name, ...)
			local texts = {...}
			for i = 1, select("#", ...) do texts[i] = Describe(texts[i]) end
			last = name .. ": " .. concat(texts, ", ")
		end
		local function Add(row, value, twin)
			local set = row.set
			row.get = row.get or function() return value end
			row.set = function(new, ...)
				value = new
				Report(row.name, new, ...)
				if set then set(new, ...) end
			end
			rows[#rows + 1] = row
			if twin then rows[#rows + 1] = Copy(row, {name = "Disabled", desc = false, disabled = Always}) end
		end
		fill(Add, Report, rows)
		return {
			{title = "Last change", rows = {{kind = "text", text = function() return last end}}},
			{title = page.title, rows = rows},
		}
	end
	Gallery:AddPage("Controls", page)
end

-- ####################################################################################################################
-- ##### Simple Controls ##############################################################################################
-- ####################################################################################################################

AddPage({id = "buttons", title = "Buttons", desc = "Every style, enabled and disabled."}, function(_, Report, rows)
	for _, style in ipairs({"Plain", "Primary", "Danger", "Link"}) do
		local function Clicked() Report("Clicked", style) end
		rows[#rows + 1] = {kind = "buttons", name = style, wide = true, buttons = {
			{text = style, style = style, onClick = Clicked, tooltip = "A tooltip for this button."},
			{text = "With a longer text", style = style, onClick = Clicked},
			{text = "A fixed width cuts the text", width = 120, style = style, onClick = Clicked},
			{text = "Disabled", style = style, onClick = Clicked, disabled = true, tooltip = "Disabled buttons have tooltips too."},
		}}
	end
end)

AddPage({id = "toggles", title = "Switches", desc = "On, off and disabled. The second one follows the first."}, function(Add)
	local on = true
	Add({kind = "toggle", name = "Switch", desc = "Drives the one beside it.", get = function() return on end, set = function(value) on = value end})
	Add({kind = "toggle", name = "Set from outside", get = function() return on end, set = function(value) on = value end})
	Add({kind = "toggle", name = "Off and disabled", disabled = true}, false)
	Add({kind = "toggle", name = "On and disabled", disabled = true}, true)
end)

AddPage({id = "inputs", title = "Text fields", desc = "Enter keeps what was typed, Escape brings the old text back."}, function(Add, _, rows)
	Add({kind = "input", name = "Text"}, "Some text", true)
	Add({kind = "input", name = "With a hint", help = "Type something"}, "", true)
	Add({kind = "input", name = "Number, 0 to 100", numeric = true, min = 0, max = 100, width = 80}, 42)
	Add({kind = "input", name = "At most 8 letters", maxLetters = 8, width = 100}, "")
	local text = {}
	for i = 1, 14 do text[i] = format("Line %d of a longer text that can be scrolled and edited.", i) end
	Add({kind = "textarea", name = "Several lines"}, concat(text, "\n"))
	rows[#rows + 1] = {kind = "textarea", name = "Read only", readOnly = true, height = 60, set = function() end,
		get = function() return "This can be selected and copied, but not changed." end}
end)

AddPage({id = "sliders", title = "Sliders", desc = "Drag the thumb, click the track or type a number."}, function(Add)
	Add({kind = "slider", name = "Whole numbers", min = 0, max = 100, step = 1}, 40, true)
	Add({kind = "slider", name = "Steps of 0.05", min = 0.5, max = 2, step = 0.05}, 1)
	Add({kind = "slider", name = "Percent", min = 0, max = 1, step = 0.01, percent = true}, 0.75)
	Add({kind = "slider", name = "With a unit", min = 0, max = 10, step = 0.5, format = "%.1f s"}, 2.5)
	Add({kind = "slider", name = "Type up to 1000", min = -100, max = 100, step = 1, bigMin = -1000, bigMax = 1000}, 0)
	Add({kind = "slider", name = "Set when released", desc = "For changes that take a while to apply.", min = 0, max = 100, step = 1, setOnRelease = true}, 25)
	Add({kind = "slider", name = "A longer track", min = 0, max = 500, step = 5, width = 420, wide = true}, 125)
end)

AddPage({id = "swatches", title = "Color fields", desc = "A click opens the game's color picker."}, function(Add)
	local function Color(name, color, hasAlpha)
		return {kind = "color", name = name, hasAlpha = hasAlpha, get = function() return color[1], color[2], color[3], color[4] end,
			set = function(...) color = {...} end}
	end
	Add(Color("Color", {0.9, 0.45, 0.15}), nil, true)
	Add(Color("With transparency", {0.2, 0.55, 0.95, 0.5}, true))
end)

-- ####################################################################################################################
-- ##### Lists ########################################################################################################
-- ####################################################################################################################

AddPage({id = "dropdowns", title = "Dropdowns", desc = "One choice, several choices and what a list can show."}, function(Add, Report, rows)
	local simple = {{value = "both", text = "Open and Close"}, {value = "open", text = "Open Only"}, {value = "none", text = "Leave Alone"}}
	Add({kind = "dropdown", name = "One of three", items = simple}, "both", true)
	Add({kind = "dropdown", name = "Nothing chosen", items = simple, placeholder = "Choose one"})
	Add({kind = "dropdown", name = "A value not in the list", items = simple}, "removed")
	local chosen = {uncommon = true, rare = true}
	rows[#rows + 1] = {kind = "dropdown", name = "Several choices", multi = true, items = {
		{value = "common", text = "Common", color = {1, 1, 1}}, {value = "uncommon", text = "Uncommon", color = {0.12, 1, 0}},
		{value = "rare", text = "Rare", color = {0, 0.44, 0.87}}, {value = "epic", text = "Epic", color = {0.64, 0.21, 0.93}},
	}, get = function(key) return chosen[key] end, set = function(key, checked)
		chosen[key] = checked
		Report("Several choices", key, checked)
	end}
	Add({kind = "dropdown", name = "Headers, disabled entries", items = {
		{header = true, text = "Vertical"}, {value = "top", text = "Top"}, {value = "bottom", text = "Bottom"},
		{header = true, text = "Horizontal"}, {value = "left", text = "Left"}, {value = "right", text = "Right (taken)", disabled = true},
	}}, "top")
end)

AddPage({id = "lists", title = "Long lists", desc = "Type to filter. The arrow keys and Enter choose."}, function(Add)
	local numbers = {}
	for i = 1, 1000 do numbers[i] = {value = i, text = format("Entry %d of 1000", i)} end
	Add({kind = "dropdown", name = "A thousand entries", items = numbers}, 500)
	local function First(items)
		local item = UI:ResolveItems(items)[1]
		return item and item.value
	end
	if media.fonts then Add({kind = "dropdown", name = "Fonts", items = media.fonts}, First(media.fonts)) end
	if media.textures then Add({kind = "dropdown", name = "Bar textures", items = media.textures}, First(media.textures)) end
end)

-- ####################################################################################################################
-- ##### Tabs and Dialogs #############################################################################################
-- ####################################################################################################################

local function TabsRow(name, count, disabled)
	local list = {}
	for i, text in ipairs({"Player", "Target", "Target of Target", "Focus", "Party", "Raid", "A tab with a very long name"}) do
		if i <= count then list[i] = {id = i, text = text} end
	end
	return {kind = "custom", name = name, wide = true, disabled = disabled, create = function(parent)
		local tabs = UI:CreateTabs(parent, {tabs = list})
		tabs.frame:SetWidth(440)
		return tabs
	end}
end

Gallery:AddPage("Controls", {
	id = "tabs", title = "Tabs", desc = "Under the header of a window, or anywhere on a page. Each keeps its position.",
	tabs = {
		{id = "page", text = "On a page", sections = {{title = "Tabs as a control", rows = {
			TabsRow("Enough room", 3), TabsRow("Less room", 7), TabsRow("Disabled", 2, true),
		}}}},
		{id = "long", text = "A long tab", sections = function()
			local rows = {}
			for i = 1, 60 do rows[i] = {kind = "text", text = format("Line %d of 60", i), wide = false} end
			return {{title = "Scroll, change the tab and come back", rows = rows}}
		end},
		{id = "empty", text = "An empty tab", sections = {}},
	},
})

AddPage({id = "dialogs", title = "Dialogs", desc = "Questions over the window. Escape cancels."}, function(_, Report, rows)
	local function Add(name, options)
		options.onCancel = function()
			Report(name, "cancelled")
			Gallery.window:RefreshPage()
		end
		for _, button in ipairs(options.buttons or {}) do
			local onClick = button.onClick
			button.onClick = function(text)
				if onClick and onClick(text) == false then return false end
				Report(name, button.text, text)
				Gallery.window:RefreshPage()
			end
		end
		rows[#rows + 1] = {kind = "buttons", name = name, buttons = {{text = "Open", onClick = function() UI:ShowDialog(Gallery.window, options) end}}}
	end
	Add("A message", {title = "Done", text = "Everything was saved."})
	Add("A question", {title = "Reload the UI?", text = "This change takes effect after the interface is loaded again. Unsaved chat history is lost.",
		buttons = {{text = "Later"}, {text = "Reload", style = "Primary"}}})
	Add("Something dangerous", {title = "Delete the profile?", text = "This cannot be undone.",
		buttons = {{text = "Cancel"}, {text = "Delete", style = "Danger"}}})
	Add("With a text", {title = "New profile", text = "An empty name keeps the dialog open.", input = {help = "Name"},
		buttons = {{text = "Cancel"}, {text = "Create", style = "Primary", onClick = function(text) return text ~= "" end}}})
end)
