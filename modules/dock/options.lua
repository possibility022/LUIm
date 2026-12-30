--- The page "Information" below the one of the dock. Its tab "Places" says which entry is on which bar, and how the bars look; everything that arranging
--- with the mouse can do can be done there too. The tab "Contents" has what the entries show and how they react.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Dock = LUIm:GetModule("Dock") ---@type LUImDock

local CreateSection = LUIm.CreateSection

local floor, format, ipairs, max, pairs, select = math.floor, string.format, ipairs, math.max, pairs, select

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
	if frame and frame:GetScale() < Dock.db.profile.scale - 0.001 then -- the client does not keep a scale exactly
		return L["The dock would be wider than the screen, so it is smaller than its scale says. Move some of its entries to another bar."]
	end
	if Dock.enabled and Dock:IsArrow() then
		return L["The head of the arrow stays in the middle and both sides of the dock are equally wide, so each entry on the dock makes it wider by up to twice its own width."]
	end
	return L["The clock stays in the middle and both sides of the dock are equally wide, so each entry on the dock makes it wider by up to twice its own width."]
end

local function CreateArrangeSection()
	return {
		title = L["Arrange"], rows = {
			{kind = "toggle", name = L["Arrange with the mouse"],
				desc = L["Drag an entry to another place, to another bar, or to a free place on the screen where it gets a bar of its own. Drag a bar by its handle; at the left and right edge of the screen it becomes a column. A fight ends it."],
				disabled = function() return not Dock.enabled end,
				get = function() return Dock.arranging == true end, set = function(on) return Dock:SetArranging(on) end},
			{kind = "text", text = GetNote},
		},
		-- Entries and bars are one setting, so this link is for all of them.
		action = {
			text = L["Reset"], style = "Danger", confirm = L["Put all entries and bars back to where they were at first? The look of the bars is lost too."],
			hidden = function() return not Dock.db.profile.arrangement end, onClick = function() Dock:ResetArrangement() end,
		},
	}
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

local function IsDock() return select(2, GetChosenBar()) == 1 end

-- Whether the chosen bar is one of these ready made places.
local function IsAt(place)
	local bar = GetChosenBar()
	return bar.follow and bar.to == place or false
end

local function IsBarOff() return IsAt("off") end

-- Which bar this section and the next one are about, and how it looks. The dock itself has only the order of its entries here.
local function CreateBarSection(rows, SetBar)
	local function Shift(step)
		return function()
			local id = GetChosenEntry()
			if not id then return end
			chosenEntry = id
			Dock:ShiftEntry(id, step)
		end
	end
	local function HasNoOrder() return #GetEntries() < 2 end
	return CreateSection(L["Bars"], {
		{kind = "dropdown", name = L["Bar"], items = GetBars, desc = L["What follows here and in the next section is about this one."],
			get = function() return (select(2, GetChosenBar())) end,
			set = function(index) chosenBar = index Refresh() end},
		{kind = "dropdown", name = L["Order"], items = GetEntries, desc = L["Choose an entry of this bar and move it."], get = GetChosenEntry, set = function(id) chosenEntry = id end},
		{kind = "buttons", buttons = {
			{text = L["Earlier"], onClick = Shift(-1), disabled = HasNoOrder}, {text = L["Later"], onClick = Shift(1), disabled = HasNoOrder},
		}},
		rows.Dropdown(L["Direction"], "direction", DIRECTIONS, SetBar("direction", {
			desc = L["Automatic: a column at the left and right edge of the screen, elsewhere a row."], disabled = function() return IsBarOff() or IsAt("top") end,
		})),
		rows.Scale("size", SetBar("size", {desc = L["Next to the scale of the dock."]})),
		rows.Slider(L["Spacing"], "space", 0, 40, SetBar("space")),
		rows.Toggle(L["Background"], "background", SetBar("background", {desc = L["How dark it is can be set on the page \"General\" of the dock."]})),
		rows.Toggle(L["Only under the mouse"], "hover", SetBar("hover", {desc = L["The bar is invisible until the mouse is there."]})),
		{kind = "buttons", hidden = IsDock, buttons = {{text = L["Remove Bar"], tooltip = L["Its entries go back to the dock."],
			onClick = function() Dock:RemoveBar(select(2, GetChosenBar())) end}}},
	})
end

local function CreateBarPositionSection(rows, SetBar)
	-- Where the bar really is while it follows something.
	local function GetPlace(axis)
		local bar, index = GetChosenBar()
		if not bar.follow then return bar[axis] end
		local frame = Dock.bars and Dock.bars[index]
		return frame and frame[axis] or 0
	end
	local line, x, y = rows.Offsets()
	for axis, row in pairs({x = x, y = y}) do
		-- A number gives the bar its own place. That is what the link of the section looks at, so these need no keys.
		row.keys, row.hidden = {}, IsDock
		row.get = function() return GetPlace(axis) end
		row.set = function(value) Dock:SetBarPlace(select(2, GetChosenBar()), axis, value) end
	end
	return CreateSection(L["Position of the bar"], {
		rows.Dropdown(L["Place"], "to", PLACES, {
			keys = {"follow", "to"}, hidden = IsDock,
			desc = L["At the minimap the bar is as wide as the map and goes with it; without the minimap of LUIm it is at the dock. If there is no room on one side, it is on the other. \"Own place\" is where it is now, and can also be reached by dragging the bar while you arrange."],
			get = function()
				local bar = GetChosenBar()
				return bar.follow and bar.to or "free"
			end,
			set = function(place)
				local bar, index = GetChosenBar()
				-- For a place of its own it stays where it is.
				if place ~= "free" then Dock:SetBarTo(index, place) elseif bar.follow then Dock:SetBarPlace(index, "x", floor(GetPlace("x") + 0.5)) end
				Refresh()
			end,
		}),
		rows.Toggle(L["Lock position"], "locked", SetBar("locked", {desc = L["The bar has no handle while you arrange with the mouse. Its entries can still be moved."]})),
		line, x, y,
	})
end

local function CreatePlaceSections()
	-- The settings of the chosen bar. They are written with Dock:SetBar, because by default nothing is saved.
	local rows = Dock:CreateRows(nil, function(settings)
		local bar, index = GetChosenBar()
		return settings == Dock.db.profile and bar or Dock:GetInstalledBar(index)
	end)
	local function SetBar(key, row)
		row = row or {}
		row.disabled = row.disabled or IsBarOff
		row.hidden, row.set = IsDock, function(value) Dock:SetBar(select(2, GetChosenBar()), key, value) end
		return row
	end
	return {CreateArrangeSection(), CreateEntrySection(), CreateBarSection(rows, SetBar), CreateBarPositionSection(rows, SetBar)}
end

--- A section about entries. While none of them is on a bar it is folded and locked, and says where they are turned on.
---@param title string
---@param ids string[] @ of the entries
---@param list table[] @ rows; one with `disabled` decides for itself
---@param isHidden function?
function Dock:CreateContentSection(title, ids, list, isHidden)
	local function IsOff()
		for _, id in ipairs(ids) do
			if not self:IsEntryOff(id) then return false end
		end
		return true
	end
	for _, row in ipairs(list) do row.disabled = row.disabled or IsOff end
	return CreateSection(title, list, {fold = IsOff, hidden = isHidden, note = function() return IsOff() and L["off, see the tab \"Places\""] or nil end})
end

local function CreateContentSections()
	local rows = Dock:CreateRows()
	local function IsOff(id)
		return function() return Dock:IsEntryOff(id) end
	end
	local sections = {
		CreateSection(L["Values"], {
			rows.Dropdown(L["Color"], "valueColor", {{value = "accent", text = L["Accent"]}, {value = "white", text = L["White"]}}, {desc = L["A value that warns of something keeps its color."]}),
			rows.Dropdown(L["Frames and latency"], "performanceShows",
				{{value = "both", text = L["Both"]}, {value = "frames", text = L["Only the frames"]}, {value = "latency", text = L["Only the latency"]}}, {disabled = IsOff("performance")}),
			rows.Toggle(L["Gold with silver and copper"], "goldWhole", {desc = L["Otherwise only the gold, as long as there is some. The tooltip always has all of it."], disabled = IsOff("gold")}),
		}),
		Dock:CreateDurabilitySection(), Dock:CreatePeopleSection(), Dock:CreateButtonsSection(),
	}
	if LUIm.Currencies.IsAvailable() then sections[#sections + 1] = LUIm.Currencies.CreateSection() end
	return sections
end

--- The pages below the one of the dock.
function Dock:CreatePages()
	return {{
		id = "dock:information", title = L["Information"], desc = L["What the dock and the other bars show, and where."],
		tabs = {
			{id = "places", text = L["Places"], sections = CreatePlaceSections},
			{id = "content", text = L["Contents"], sections = CreateContentSections},
		},
	}}
end

-- What the installer asks for, and its picture, see installer/steps.lua.
Dock.info.choices = {
	{kind = "dropdown", key = "shape", name = L["Shape"],
		desc = L["A slim bar with the clock in the middle, or an arrow that hangs from a strip along the top of the screen, with a flame in its head."], items = Dock.SHAPES},
	{kind = "slider", key = "scale", name = L["Scale"], min = 0.5, max = 2, step = 0.05, percent = true},
	{kind = "dropdown", key = "progressStyle", name = L["Place of the progress bars"],
		desc = L["Bars for experience, reputation and honor: a strip with text below the dock, or a thin line at its bottom, which grows into a strip under the mouse."], items = Dock.PROGRESS_STYLES},
}
local WIDTH, HEIGHT = 830, 26 -- about, for a dock that was not made yet because the module is off
function Dock.info.drawPreview(canvas, settings, getSettings)
	local scale, isFirst = canvas.scale, true
	local function Draw(_, left, bottom, right, top)
		if not left then return end
		local bar = canvas:Box(1, 0.04, 0.04, 0.04)
		bar:SetSize((right - left) * scale, (top - bottom) * scale)
		bar:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", left * scale, bottom * scale)
		if isFirst and settings.shape ~= "arrow" and settings.progressStyle ~= "off" then
			local line = canvas:Box(2, Dock.GetExperienceColor(settings))
			line:SetSize((right - left) * 0.6 * scale, settings.progressStyle == "below" and max(1, settings.progressHeight * scale) or 1)
			line:SetPoint(settings.progressStyle == "below" and "TOPLEFT" or "BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
		end
		isFirst = false
	end
	if Dock.frame then return Dock.info.getAreas(Draw, settings, getSettings) end
	local fitting = Dock.FitScale(settings.scale, WIDTH, HEIGHT)
	local width, height = WIDTH * fitting, HEIGHT * fitting
	local x, y = LUIm.KeepOnScreen("TOP", settings.x, settings.y, width, height)
	local left, top = (UIParent:GetWidth() - width) / 2 + x, UIParent:GetHeight() + y
	Draw(nil, left, top - height, left + width, top)
end
