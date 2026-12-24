--- The page "Information" below the one of the dock: what is shown, on which bar, and how the bars look. Everything that arranging with the
--- mouse can do can be done here too.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Dock = LUIm:GetModule("Dock") ---@type LUImDock

local floor, format, ipairs, max = math.floor, string.format, ipairs, math.max

local DIRECTIONS = {
	{value = "auto", text = L["Automatic"]}, {value = "row", text = L["Row"]}, {value = "column", text = L["Column"]},
}

-- The arrangements of a bar that are ready made, and a place of its own.
local PLACES = {
	{value = "below", text = L["Below the minimap"]}, {value = "above", text = L["Above the minimap"]}, {value = "top", text = L["Line at the top of the screen"]},
	{value = "dock", text = L["Below the dock"]}, {value = "free", text = L["Own place"]}, {value = "off", text = L["Off"]},
}

-- What the last sections are about.
local chosenBar, chosenEntry = 2, nil

-- The bar of the number, or the last one there is.
local function GetChosenBar()
	local bars = Dock:GetArrangement().bars
	if not bars[chosenBar] then chosenBar = #bars end
	return bars[chosenBar], chosenBar
end

local function GetBarName(index)
	if index == 1 then return L["Dock"] end
	local bar = Dock:GetArrangement().bars[index]
	return format(bar.follow and bar.to == "off" and L["Bar %d (off)"] or L["Bar %d"], index - 1)
end

local function GetBars()
	local items = {}
	for i in ipairs(Dock:GetArrangement().bars) do items[i] = {value = i, text = GetBarName(i)} end
	return items
end

local function GetPlaces()
	local items = GetBars()
	items[#items + 1] = {value = "new", text = L["New bar"]}
	items[#items + 1] = {value = "off", text = L["Off"]}
	return items
end

-- The entries that can be seen on the chosen bar.
local function GetEntries()
	local items = {}
	for _, id in ipairs(GetChosenBar().entries) do
		local entry = Dock.entriesById[id]
		if Dock:IsEntryAvailable(entry) then items[#items + 1] = {value = id, text = entry.title} end
	end
	return items
end

local function GetChosenEntry()
	local items = GetEntries()
	for _, item in ipairs(items) do
		if item.value == chosenEntry then return chosenEntry end
	end
	return items[1] and items[1].value
end

local function Refresh() LUIm.callbacks:Fire("OptionsChanged") end

-- ####################################################################################################################
-- ##### Sections #####################################################################################################
-- ####################################################################################################################

local function GetNote()
	local frame = Dock.enabled and Dock.frame
	if frame and frame:GetWidth() * frame:GetScale() > UIParent:GetWidth() then
		return L["The dock is wider than the screen. Move some of its entries to another bar, or make it smaller."]
	end
	return L["The clock stays in the middle and both sides of the dock are equally wide, so each entry on the dock makes it wider by up to twice its own width."]
end

local function CreateArrangeSection()
	return {title = L["Arrange"], rows = {
		{kind = "toggle", name = L["Arrange with the mouse"],
			desc = L["Drag an entry to another place, to another bar, or to a free place on the screen where it gets a bar of its own. Drag a bar by its handle; at the left and right edge of the screen it becomes a column. A fight ends it."],
			disabled = function() return not Dock.enabled end,
			get = function() return Dock.arranging == true end, set = function(on) return Dock:SetArranging(on) end},
		{kind = "buttons", buttons = {{text = L["Reset"], confirm = L["Put all entries and bars back to where they were at first?"],
			onClick = function() Dock:ResetArrangement() end}}},
		{kind = "text", text = GetNote},
	}}
end

local function CreateEntrySection()
	local rows = {}
	for i, entry in ipairs(Dock.entries) do
		rows[i] = {kind = "dropdown", name = entry.title, desc = entry.desc, items = GetPlaces,
			hidden = function() return not Dock:IsEntryAvailable(entry) end,
			get = function() return (Dock:FindEntry(entry.id)) end,
			set = function(place)
				if place == Dock:FindEntry(entry.id) then return end
				Dock:MoveEntry(entry.id, place)
			end}
	end
	return {title = L["Entries"], rows = rows}
end

local function CreateBarSections()
	local function IsDock() return select(2, GetChosenBar()) == 1 end
	local function Get(key) return function() return GetChosenBar()[key] end end
	local function Set(key) return function(value) Dock:SetBar(select(2, GetChosenBar()), key, value) end end
	-- Where the bar really is while it follows something.
	local function GetPlace(axis)
		return function()
			local bar, index = GetChosenBar()
			if not bar.follow then return bar[axis] end
			local frame = Dock.bars and Dock.bars[index]
			return frame and frame[axis] or 0
		end
	end
	local function SetPlace(axis) return function(value) Dock:SetBarPlace(select(2, GetChosenBar()), axis, value) end end
	local function Shift(step)
		return function()
			local id = GetChosenEntry()
			if not id then return end
			chosenEntry = id
			Dock:ShiftEntry(id, step)
		end
	end
	local function Row(kind, name, fields)
		fields.kind, fields.name, fields.hidden = kind, name, fields.hidden or IsDock
		return fields
	end
	local function Shown() return false end

	return {title = L["Bars"], rows = {
		Row("dropdown", L["Bar"], {items = GetBars, hidden = Shown,
			get = function() return (select(2, GetChosenBar())) end,
			set = function(index) chosenBar = index Refresh() end}),
		Row("dropdown", L["Place"], {items = PLACES,
			desc = L["At the minimap the bar is as wide as the map and goes with it; without the minimap of LUIm it is at the dock. If there is no room on one side, it is on the other. \"Own place\" is where it is now, and can also be reached by dragging the bar while you arrange."],
			get = function()
				local bar = GetChosenBar()
				return bar.follow and bar.to or "free"
			end,
			set = function(place)
				local bar, index = GetChosenBar()
				-- For a place of its own it stays where it is.
				if place ~= "free" then Dock:SetBarTo(index, place) elseif bar.follow then Dock:SetBarPlace(index, "x", floor(GetPlace("x")() + 0.5)) end
				Refresh()
			end}),
		Row("dropdown", L["Order"], {items = GetEntries, hidden = Shown, desc = L["Choose an entry of this bar and move it."],
			get = GetChosenEntry, set = function(id) chosenEntry = id end}),
		{kind = "buttons", buttons = {
			{text = L["Earlier"], onClick = Shift(-1), disabled = function() return #GetEntries() < 2 end},
			{text = L["Later"], onClick = Shift(1), disabled = function() return #GetEntries() < 2 end},
		}},
		Row("dropdown", L["Direction"], {items = DIRECTIONS, desc = L["Automatic: a column at the left and right edge of the screen, elsewhere a row."],
			get = Get("direction"), set = Set("direction")}),
		Row("slider", L["Size"], {min = 0.5, max = 2, step = 0.05, percent = true, desc = L["Next to the scale of the dock."], get = Get("size"), set = Set("size")}),
		Row("slider", L["Space between the entries"], {min = 0, max = 40, step = 1, get = Get("space"), set = Set("space")}),
		Row("toggle", L["Background"], {get = Get("background"), set = Set("background")}),
		Row("toggle", L["Only under the mouse"], {desc = L["The bar is invisible until the mouse is there."], get = Get("hover"), set = Set("hover")}),
		Row("toggle", L["Lock position"], {desc = L["The bar has no handle while you arrange with the mouse. Its entries can still be moved."],
			get = Get("locked"), set = Set("locked")}),
		Row("slider", L["Horizontal"], {min = -2500, max = 2500, step = 1, get = GetPlace("x"), set = SetPlace("x")}),
		Row("slider", L["Vertical"], {min = -1500, max = 1500, step = 1, get = GetPlace("y"), set = SetPlace("y")}),
		{kind = "buttons", hidden = IsDock, buttons = {{text = L["Remove Bar"], tooltip = L["Its entries go back to the dock."],
			onClick = function() Dock:RemoveBar(select(2, GetChosenBar())) end}}},
	}}
end

-- How the entries write what they show.
local function CreateContentSection()
	local function Row(key, row)
		row.get = function() return Dock.db.profile[key] end
		row.set = function(value)
			Dock.db.profile[key] = value
			if Dock.enabled then Dock:Update() end
		end
		return row
	end
	return {title = L["Content"], rows = {
		Row("valueColor", {kind = "dropdown", name = L["Color of the values"], desc = L["A value that warns of something keeps its color."],
			items = {{value = "accent", text = L["Accent"]}, {value = "white", text = L["White"]}}}),
		Row("performanceShows", {kind = "dropdown", name = L["Frames and latency"],
			items = {{value = "both", text = L["Both"]}, {value = "frames", text = L["Only the frames"]}, {value = "latency", text = L["Only the latency"]}}}),
		Row("goldWhole", {kind = "toggle", name = L["Gold with silver and copper"], desc = L["Otherwise only the gold, as long as there is some. The tooltip always has all of it."]}),
	}}
end

--- The pages below the one of the dock.
function Dock:CreatePages()
	return {{
		id = "dock:information", title = L["Information"], desc = L["What the dock and the other bars show, and where."],
		sections = function() return {CreateArrangeSection(), CreateEntrySection(), CreateBarSections(), CreateContentSection()} end,
	}}
end

-- What the installer asks for, and its picture, see installer/steps.lua.
Dock.info.choices = {
	{kind = "slider", key = "scale", name = L["Scale"], min = 0.5, max = 2, step = 0.05, percent = true},
	{kind = "dropdown", key = "progressStyle", name = L["Experience and reputation"],
		desc = L["Bars for experience, reputation and honor: a strip with text below the dock, or a thin line at its bottom."],
		items = {{value = "below", text = L["Below the dock"]}, {value = "inside", text = L["In the dock"]}, {value = "off", text = L["Off"]}}},
}
local WIDTH, HEIGHT = 830, 26 -- about, for a dock that was not made yet because the module is off
function Dock.info.drawPreview(canvas, settings, getSettings)
	local scale, isFirst = canvas.scale, true
	local function Draw(_, left, bottom, right, top)
		if not left then return end
		local bar = canvas:Box(1, 0.04, 0.04, 0.04)
		bar:SetSize((right - left) * scale, (top - bottom) * scale)
		bar:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", left * scale, bottom * scale)
		if isFirst and settings.progressStyle ~= "off" then
			local line = canvas:Box(2, Dock.GetExperienceColor(settings))
			line:SetSize((right - left) * 0.6 * scale, settings.progressStyle == "below" and max(1, settings.progressHeight * scale) or 1)
			line:SetPoint(settings.progressStyle == "below" and "TOPLEFT" or "BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
		end
		isFirst = false
	end
	if Dock.frame then return Dock.info.getAreas(Draw, settings, getSettings) end
	local width, height = WIDTH * settings.scale, HEIGHT * settings.scale
	local x, y = LUIm.KeepOnScreen("TOP", settings.x, settings.y, width, height)
	local left, top = (UIParent:GetWidth() - width) / 2 + x, UIParent:GetHeight() + y
	Draw(nil, left, top - height, left + width, top)
end
