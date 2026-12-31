-- Run from the repository root with Lua 5.1: the buttons of other addons in a panel of the dock, together with the minimap of LUIm.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Load = dofile("tests/fixtures/addon.lua")

local function Near(a, b) return math.abs(a - b) < 0.01 end
local ANGLE = math.rad(215)

-- The minimap of the game, a library in place of LibDBIcon that places its buttons like the real one, and addons with buttons of their own.
local function Client(game, options)
	local env = game.env
	local client = {clicks = {}, dragged = 0, objects = {}}
	local cluster = env.CreateFrame("Frame", "MinimapCluster", env.UIParent)
	cluster:SetSize(235, 256)
	cluster:SetPoint("TOPRIGHT", env.UIParent, "TOPRIGHT", 0, 0)
	cluster:SetFrameStrata("LOW")
	cluster.MinimapContainer = env.CreateFrame("Frame", nil, cluster)
	cluster.MinimapContainer:SetAllPoints(cluster)
	cluster.IndicatorFrame = env.CreateFrame("Frame", nil, cluster)
	local map = env.CreateFrame("Minimap", "Minimap", cluster.MinimapContainer)
	map:SetSize(198, 198)
	map:SetPoint("CENTER", cluster.MinimapContainer, "CENTER", 0, 0)
	map.SetMaskTexture = function() end
	env.GetMinimapZoneText = function() return "" end

	function client.Library()
		local broker = env.LibStub:NewLibrary("LibDataBroker-1.1", 1)
		broker.callbacks = env.LibStub("CallbackHandler-1.0"):New(broker)
		local dataObjects = {}
		function broker.NewDataObject(_, name, object)
			dataObjects[name] = object
			broker.callbacks:Fire("LibDataBroker_DataObjectCreated", name, object)
			return object
		end
		function broker.DataObjectIterator() return pairs(dataObjects) end
		local icons = env.LibStub:NewLibrary("LibDBIcon-1.0", 1)
		icons.callbacks, icons.radius = env.LibStub("CallbackHandler-1.0"):New(icons), 5
		local buttons = {}
		local function Place(button)
			local angle, distance = math.rad(button.db.minimapPos or 225), map:GetWidth() / 2 + icons.radius
			button:SetPoint("CENTER", map, "CENTER", math.cos(angle) * distance, math.sin(angle) * distance)
		end
		function icons.GetButtonList()
			local names = {}
			for name in pairs(buttons) do names[#names + 1] = name end
			return names
		end
		function icons.GetMinimapButton(_, name) return buttons[name] end
		function icons.SetButtonRadius(_, radius)
			icons.radius = radius
			for _, button in pairs(buttons) do Place(button) end
		end
		function icons.Hide(_, name) buttons[name]:Hide() end
		function icons.Show(_, name) buttons[name]:Show() Place(buttons[name]) end
		function icons.Register(_, name, object, db)
			-- "MinimapButton" in the name: it is still only one button.
			local button = env.CreateFrame("Button", "LibDBIcon10_" .. name .. "MinimapButton", map)
			button:SetSize(31, 31)
			button:SetFrameStrata("MEDIUM")
			button:SetFrameLevel(8)
			button.dataObject, button.db = object, db
			button.icon = button:CreateTexture(nil, "ARTWORK")
			button.icon:SetTexture(object.icon)
			button:SetShown(not db.hide)
			buttons[name] = button
			Place(button)
			icons.callbacks:Fire("LibDBIcon_IconCreated", button, name)
			return button
		end
		client.icons, client.broker = icons, broker
		return icons
	end
	-- What an addon tells the library that is only for its look and its click.
	function client.Launcher(name, more)
		local object = {type = "launcher", icon = name .. ".tga", OnClick = function(frame, mouse) client.clicks[#client.clicks + 1] = {name, frame, mouse} end}
		for key, value in pairs(more or {}) do object[key] = value or nil end
		return client.broker:NewDataObject(name, object)
	end
	function client.Add(name, db, more)
		local object = {icon = name .. ".tga", OnClick = function(frame, mouse) client.clicks[#client.clicks + 1] = {name, frame, mouse} end,
			OnTooltipShow = function(tooltip) tooltip:AddLine(name .. " tip") end}
		for key, value in pairs(more or {}) do object[key] = value or nil end
		client.objects[name] = object
		return client.icons:Register(name, object, db or {})
	end

	-- As the addons do it: around the map, drawn like the buttons of the game, dragged along its edge.
	function client.Own(name, parent)
		local button = env.CreateFrame("Button", name, parent or map)
		button:SetSize(32, 32)
		button:SetFrameStrata("MEDIUM")
		button:SetFrameLevel(8)
		local function Texture(layer, file, size)
			local texture = button:CreateTexture(nil, layer)
			texture:SetTexture(file)
			texture:SetSize(size, size)
			texture:SetPoint("TOPLEFT", button, "TOPLEFT", 7, -6)
			return texture
		end
		button.back = Texture("BACKGROUND", 136467, 20)
		button.picture = Texture("ARTWORK", (name or "") .. ".tga", 17)
		button.ring = Texture("OVERLAY", "Interface\\Minimap\\MiniMap-TrackingBorder", 53)
		function button.Place()
			local distance = map:GetWidth() / 2 + 5
			button:ClearAllPoints()
			button:SetPoint("CENTER", map, "CENTER", math.cos(ANGLE) * distance, math.sin(ANGLE) * distance)
		end
		button:SetScript("OnDragStart", function() client.dragged = client.dragged + 1 end)
		button:SetScript("OnDragStop", function() end)
		button:SetScript("OnEnter", function() button.entered = true end)
		button:SetScript("OnClick", function(_, mouse) client.clicks[#client.clicks + 1] = {name, button, mouse} end)
		button.Place()
		return button
	end
	return client
end

local function Start(options)
	options = options or {}
	local modules = options.modules or {}
	local game = Load({files = false, forever = options.forever, width = options.width,
		savedVariables = {profileKeys = {["Player - Realm"] = "Default"}, profiles = {Default = {modules = modules}}}})
	local client = Client(game, options)
	game.LoadAddon()
	if options.prepare then options.prepare(client, game) end
	game.Login()
	game.ui.Update(0)
	return game, game.LUIm:GetModule("Dock"), client
end

-- Where a button stands and how it looks, to compare before and after.
local function State(button, map)
	local parts = {tostring(button.parent == map), button.scale, button.level, button:GetFrameStrata(), tostring(button.shown)}
	for _, region in ipairs({button, unpack(button.regions)}) do
		parts[#parts + 1] = ("%s %s %s"):format(region.alpha, region.width, region.height)
		for _, point in ipairs(region.points) do
			parts[#parts + 1] = ("%s %s %s %.3f %.3f"):format(point[1], tostring(point[2]), point[3], point[4], point[5])
		end
	end
	return table.concat(parts, ";")
end

-- At the edge of the map as it is now: as far from its middle as the addon wants it.
local function AtEdge(button, map)
	local point = button.points[1]
	return #button.points == 1 and point[2] == map and Near(math.sqrt(point[4] ^ 2 + point[5] ^ 2), map:GetWidth() / 2 + 5)
end

-- The button of the menu that opens the panel, on the dock or on the bar of the menu.
local function Cell(game)
	for _, cell in ipairs(game.LUIm:GetModule("Menu"):GetCells()) do
		if cell.entry.id == "addons" then return cell end
	end
end

local function Slots(game)
	local list = {}
	for _, frame in ipairs(game.env.LUImDockButtons.children) do
		if frame.item and frame:IsVisible() then list[#list + 1] = frame end
	end
	table.sort(list, function(a, b)
		if not Near(a:GetTop(), b:GetTop()) then return a:GetTop() > b:GetTop() end
		return a:GetLeft() < b:GetLeft()
	end)
	return list
end
local function Names(game)
	local names = {}
	for i, slot in ipairs(Slots(game)) do names[i] = slot.item.title end
	return table.concat(names, ",")
end
local function CheckOnScreen(game, why)
	local panel, screen = game.env.LUImDockButtons, game.env.UIParent
	local scale = panel:GetScale()
	-- It is put on whole pixels, which can be half of one too far.
	Check(panel:GetLeft() * scale >= -0.51 and panel:GetRight() * scale <= screen:GetWidth() + 0.51 and panel:GetBottom() * scale >= -0.51
		and panel:GetTop() * scale <= screen:GetHeight() + 0.51, why .. ": on the screen")
	for _, slot in ipairs(Slots(game)) do
		Check(slot:GetLeft() > panel:GetLeft() and slot:GetRight() < panel:GetRight() and slot:GetBottom() > panel:GetBottom() and slot:GetTop() < panel:GetTop(), why .. ": inside")
	end
end

-- ##### Panel ########################################################################################################
for _, forever in ipairs({false, true}) do
	local hiddenSettings, settings = {hide = true}, {minimapPos = 100}
	local before = {}
	local game, dock, client = Start({forever = forever, prepare = function(client, game)
		client.Library()
		client.Add("Spoken", settings)
		client.Add("Hidden", hiddenSettings)
		client.Add("bartender", nil, {OnTooltipShow = false, OnEnter = function(frame) client.entered = frame end, OnLeave = function(frame) client.left = frame end,
			iconCoords = {0, 0.5, 0, 0.5}, iconR = 0.3})
		client.own = client.Own("KuiMinimapButton")
		client.pin = client.Own("HerbPin12")
		client.guarded = client.Own("GuardedMinimapButton")
		client.guarded.protected = true
		client.Own("ExpansionLandingPageMinimapButton")
		client.nameless = client.Own(nil)
		for _, button in ipairs({client.own, client.pin}) do before[button] = State(button, game.env.Minimap) end
	end, modules = {Minimap = false}})
	local ui, env, map = game.ui, game.env, game.env.Minimap
	local cell = Cell(game)
	dock.db.profile.buttonsHidden = false -- there is a part of its own for the others below
	local spoken, hidden = client.icons:GetMinimapButton("Spoken"), client.icons:GetMinimapButton("Hidden")
	Check(cell:IsVisible() and cell:GetRight() < dock.clock:GetLeft() + 0.001 and not dock.entriesById.buttons, "a button of the menu, and no entry of the dock")
	Check(not env.LUImDockButtons, "no panel in advance")
	Check(not spoken:IsVisible() and spoken:IsShown() and not client.own:IsVisible() and client.own:IsShown(), "the buttons left the map, and their addons still show them")
	Check(client.pin:IsVisible() and State(client.pin, map) == before[client.pin] and client.nameless:IsVisible() and client.guarded:IsVisible()
		and env.ExpansionLandingPageMinimapButton:IsVisible(), "pins, a protected button, one without a name and the one of the game stay")
	Check(next(hiddenSettings) == "hide" and next(hiddenSettings, "hide") == nil and settings.minimapPos == 100 and settings.hide == nil, "nothing is written to the settings of addons")

	ui.Enter(cell)
	local panel = env.LUImDockButtons
	Check(panel:IsVisible() and Names(game) == "bartender,Kui,Spoken", "it opens under the mouse, sorted, without the hidden one if that is not wanted: " .. Names(game))
	CheckOnScreen(game, "three")
	local slots = Slots(game)
	Check(Near(slots[1]:GetTop(), slots[2]:GetTop()) and slots[3]:GetTop() < slots[1]:GetBottom() and Near(slots[3]:GetLeft(), slots[1]:GetLeft()), "two rows")
	Check(slots[1].icon.texture == "bartender.tga" and Near(slots[1].icon.coord[2], 0.46) and slots[1].icon.color[1] == 0.3, "with the picture of the addon")

	-- The real button of an addon, dressed.
	local own = client.own
	Check(own:IsVisible() and own.level > slots[2].level and own:GetFrameStrata() == panel:GetFrameStrata() and not slots[2].icon:IsShown(), "the button of the addon itself")
	local scale = own:GetScale()
	Check(Near(own:GetWidth() * scale, 28) and Near(own:GetLeft() * scale, slots[2]:GetLeft()) and Near(own.picture:GetLeft() * scale, slots[2]:GetLeft() + 2)
		and Near(own.picture:GetWidth() * scale, 24), "as large as the others, its picture inside of the edge")
	Check(own.ring.alpha == 0 and own.back.alpha == 0 and own.picture.alpha == 1, "without the round frame")
	Check(not own:GetScript("OnDragStart"), "it cannot be dragged")
	ui.Enter(own)
	Check(own.entered and slots[2].edge:IsShown(), "it lights up, and its addon still hears of the mouse")
	ui.Leave(own)
	ui.Leave(cell)
	Check(not slots[2].edge:IsShown() and panel.timer, "leaving it closes the panel soon")
	ui.Enter(own)
	ui.Click(own)
	Check(client.clicks[1][1] == "KuiMinimapButton" and client.clicks[1][2] == own, "its click is its own")
	ui.Update(0.4)
	Check(panel:IsVisible(), "the mouse is still there")

	-- The stand-ins.
	ui.Leave(own)
	ui.Enter(slots[3])
	Check(env.GameTooltip:IsOwned(slots[3]) and env.GameTooltip.lines[1] == "Spoken tip" and slots[3].edge:IsShown(), "the tooltip of the addon")
	Check(env.GameTooltip:GetTop() < panel:GetBottom(), "below the panel")
	ui.Run(slots[3], "OnClick", "RightButton")
	Check(client.clicks[2][1] == "Spoken" and client.clicks[2][2] == slots[3] and client.clicks[2][3] == "RightButton", "the click goes to the addon")
	Check(Near(spoken:GetLeft() + spoken:GetWidth() / 2, slots[3]:GetLeft() + 14), "the original is there, for a menu that opens at it")
	ui.Leave(slots[3])
	Check(not env.GameTooltip.shown, "no tooltip any more")
	ui.Enter(slots[1])
	Check(client.entered == slots[1], "an addon that makes its own tooltip")
	client.broker.callbacks:Fire("LibDataBroker_AttributeChanged__icon", "bartender", "icon", "x")
	client.objects.bartender.icon = "new.tga"
	client.icons:GetMinimapButton("bartender").icon:SetAlpha(0.45)
	ui.Update(0)
	Check(slots[1].icon.texture == "new.tga" and slots[1].icon.alpha == 0.45, "another picture shows at once")

	-- A menu that was opened in the panel would close with it.
	local open = true
	env.Menu = {GetManager = function() return {IsAnyMenuOpen = function() return open end} end}
	ui.Leave(slots[1])
	Check(client.left == slots[1], "and hears when the mouse leaves")
	ui.Update(0.4)
	Check(panel:IsVisible(), "it stays for a menu")
	open = false
	ui.Update(0.4)
	Check(not panel:IsVisible() and not own:IsVisible(), "and goes after it")

	-- An addon that was made late, one that shows and one that hides its button, one that places it anew.
	client.Add("Late")
	Check(client.icons:GetMinimapButton("Late"):IsVisible(), "not in the middle of the work of its addon")
	ui.Update(0)
	Check(not client.icons:GetMinimapButton("Late"):IsVisible(), "a new one follows")
	local late = client.Own("AaaMinimapButton")
	hiddenSettings.hide = nil
	client.icons:Show("Hidden")
	Check(not hidden:IsVisible(), "one that is shown again does not appear at the map")
	client.icons:Hide("Spoken")
	own.Place()
	Check(not own:IsVisible(), "nor one that is placed there")
	ui.combat = true
	ui.Enter(cell)
	Check(Names(game) == "Aaa,bartender,Hidden,Kui,Late" and late:IsVisible(), "all of that is noticed when it opens, also in combat: " .. Names(game))
	Check(Near(own:GetLeft() * own:GetScale(), Slots(game)[4]:GetLeft()), "and the one that was placed is in the panel again")
	ui.combat = false
	-- While it is open: one is hidden, another one shown, and the icon under the mouse goes to another place.
	ui.Enter(Slots(game)[2])
	client.left = nil
	late:Hide()
	ui.Update(0)
	Check(Names(game) == "bartender,Hidden,Kui,Late" and client.left and env.GameTooltip.lines[1] == "Hidden tip", "a hidden one leaves no gap, and its neighbor hears of it")
	ui.Leave(Slots(game)[2])
	late:Show()
	Check(not late:IsVisible(), "one that is shown now does not lie above another one")
	-- An addon that insists.
	own:SetParent(map)
	own.Place()
	ui.Leave(cell)
	ui.Update(0.4)
	Check(not panel:IsVisible(), "closed")
	ui.Enter(cell)
	Check(Names(game) == "Aaa,bartender,Hidden,Late" and own:IsVisible() and State(own, map) == before[own], "an addon that takes its button back keeps it")
	ui.Leave(cell)
	ui.Update(0.4)

	-- Off and on.
	client.icons:Show("Spoken")
	dock:SetEnabled(false)
	Check(spoken:IsVisible() and spoken.parent == map and AtEdge(spoken, map) and spoken.level == 8 and spoken.strata == "MEDIUM", "with the dock off they are back")
	Check(own:IsVisible() and State(own, map) == before[own] and own:GetScript("OnDragStart") and late:IsVisible() and AtEdge(late, map), "as they were")
	client.Add("Later")
	ui.Update(0)
	Check(client.icons:GetMinimapButton("Later"):IsVisible(), "and nobody waits for new ones")
	dock:SetEnabled(true)
	ui.Update(0)
	Check(not spoken:IsVisible() and not own:IsVisible() and not client.icons:GetMinimapButton("Later"):IsVisible(), "on again, also for the one that was taken back")

	-- Settings.
	local rows = {}
	local section = dock:CreateButtonsSection()
	for _, row in ipairs(section.rows) do rows[row.name] = row end
	Check(not section.hidden() and rows["Enabled"].get(), "it is on")
	local which = rows["Addons in the panel"]
	local texts = {}
	for i, item in ipairs(which.items()) do texts[i] = item.text end
	Check(table.concat(texts, ",") == "Aaa,bartender,Guarded,Hidden,Kui,Late,Later,Spoken", "the addons: " .. table.concat(texts, ","))
	Check(which.get("KuiMinimapButton") and which.set("KuiMinimapButton", false) == nil and not which.get("KuiMinimapButton"), "one is taken out")
	which.set("Spoken", false)
	ui.Update(0)
	Check(own:IsVisible() and State(own, map) == before[own] and spoken:IsVisible() and AtEdge(spoken, map), "they go back to the map")
	which.set("Spoken", true)
	ui.Update(0)
	Check(not spoken:IsVisible() and next(dock.db.profile.buttonsOut, next(dock.db.profile.buttonsOut)) == nil, "and return")
	game.LUIm.db:SetProfile("Other")
	dock.db.profile.buttonsHidden = false
	ui.Update(0)
	Check(not own:IsVisible(), "another profile")
	rows["Open by a click"].set(true)
	ui.Enter(cell)
	Check(not panel:IsVisible() and env.GameTooltip:IsOwned(cell), "with the option a tooltip")
	ui.Click(cell)
	Check(panel:IsVisible(), "and a click")
	rows["Enabled"].set(false)
	Check(not panel:IsVisible() and not cell:IsVisible() and spoken:IsVisible() and own:IsVisible() and AtEdge(own, map), "without the panel all are at the map")
	Check(which.disabled() and #which.items() == 8 and section.fold() and section.note():find("off", 1, true), "the list is still known")
	Check(not rows["Enabled"].disabled, "it can be turned on again")
	rows["Enabled"].set(true)
	ui.Update(0)
	Check(cell:IsVisible() and not spoken:IsVisible() and #ui.errors == 0, "and back: " .. tostring(ui.errors[1]))
	Check(client.dragged == 0 and settings.minimapPos == 100, "no place was ever written")
end

-- ##### With the Minimap of LUIm #####################################################################################
-- Every order of turning both on and off: the buttons are in the panel exactly while the dock is on, and otherwise at the edge of the map there is.
for first = 0, 3 do
	local dockOn, mapOn = first % 2 == 1, first >= 2
	local game, dock, client = Start({modules = {Dock = dockOn, Minimap = mapOn}, prepare = function(client)
		client.Library()
		client.Add("Spoken")
		client.own = client.Own("KuiMinimapButton")
	end})
	local ui, map, minimap = game.ui, game.env.Minimap, game.LUIm:GetModule("Minimap")
	local own, spoken = client.own, client.icons:GetMinimapButton("Spoken")
	local function CheckAll(why)
		ui.Update(0)
		Check(map:GetWidth() == (mapOn and 250 or 198), why .. ": the map")
		for _, button in ipairs({own, spoken}) do
			Check(button:IsVisible() == not dockOn, why .. ": in the panel or at the map")
			if not dockOn then
				Check(AtEdge(button, map) and button.parent == map and button.scale == 1 and button.strata == "MEDIUM", why .. ": at the edge of the map")
			end
		end
	end
	CheckAll("start " .. first)
	for step, name in ipairs({"dock", "map", "dock", "map", "map", "dock", "place", "map", "dock", "dock"}) do
		if name == "place" then
			own.Place() -- by its addon, wherever it is
			if first % 2 == 0 and dockOn then
				ui.Enter(Cell(game))
				ui.Leave(Cell(game))
				ui.Update(0.4)
			end
		elseif name == "dock" then dockOn = not dockOn dock:SetEnabled(dockOn) else mapOn = not mapOn minimap:SetEnabled(mapOn) end
		CheckAll(("start %d, step %d"):format(first, step))
	end
	Check(#ui.errors == 0, ui.errors[1])
end

-- ##### Hidden at the map #############################################################################################
for _, forever in ipairs({false, true}) do
	local hiddenSettings = {hide = true, minimapPos = 10}
	local game, dock, client = Start({forever = forever, modules = {Minimap = false}, prepare = function(client)
		client.Library()
		client.hidden = client.Add("Spoken", hiddenSettings)
		client.Launcher("Prat")
		client.Launcher("Memory", {type = "data source"})
		client.Launcher("NoClick", {OnClick = false})
		client.Launcher("NoIcon", {icon = false})
		-- Both a launcher and a button of the library, with the same table and with another one.
		local both = client.Launcher("Both")
		client.icons:Register("Both", both, {hide = true})
		client.icons:Register("BothButton", client.Launcher("BothOther"), {})
		client.Launcher("Twice")
		client.icons:Register("Twice", {icon = "x"}, {hide = true})
		-- A button of its own beside the launcher, once shown and once turned off by the addon; and one that is turned off without a launcher.
		client.Launcher("OpenMap")
		client.map = client.Own("OpenMapMinimapButton")
		client.map:Hide()
		client.Launcher("Kui")
		client.own = client.Own("KuiMinimapButton")
		client.bug = client.Own("BugMinimapButton")
		client.bug:Hide()
	end})
	local ui, env, map = game.ui, game.env, game.env.Minimap
	local cell = Cell(game)
	ui.Enter(cell)
	local panel = env.LUImDockButtons
	local ALL = "Both,BothButton,Kui,OpenMap,Prat,Spoken,Twice"
	Check(Names(game) == ALL, "hidden buttons and launchers, each addon once: " .. Names(game))
	CheckOnScreen(game, "hidden")
	Check(hiddenSettings.hide and next(hiddenSettings, next(hiddenSettings, next(hiddenSettings))) == nil and not client.hidden:IsShown() and not client.map:IsShown()
		and not client.bug:IsShown(), "nothing of the addons was changed")
	local function Slot(name)
		for _, slot in ipairs(Slots(game)) do if slot.item.title == name then return slot end end
	end
	Check(Slot("Prat").icon:IsShown() and Slot("Prat").icon.texture == "Prat.tga" and Slot("Spoken").icon.texture == "Spoken.tga", "with their pictures")
	Check(client.own:IsVisible() and not Slot("Kui").icon:IsShown(), "the button of the addon is used where it is shown")

	-- Clicks, menu and tooltip.
	ui.Enter(Slot("Prat"))
	Check(env.GameTooltip.lines[1] == "Prat", "a tooltip with the name if the addon has none")
	ui.Run(Slot("Prat"), "OnClick", "RightButton")
	Check(client.clicks[1][1] == "Prat" and client.clicks[1][3] == "RightButton", "a launcher is clicked")
	ui.Leave(Slot("Prat"))
	ui.Enter(Slot("Spoken"))
	Check(env.GameTooltip.lines[1] == "Spoken tip", "the tooltip of the addon")
	ui.Run(Slot("Spoken"), "OnClick", "LeftButton")
	Check(client.clicks[2][1] == "Spoken", "a hidden button is clicked")
	-- Spoken opens its menu a moment later at the original.
	ui.Update(0.05)
	local slot, scale = Slot("Spoken"), panel:GetScale()
	Check(Near(client.hidden:GetLeft() + client.hidden:GetWidth() / 2, (slot:GetLeft() + 14) * scale) and Near(client.hidden:GetTop() - client.hidden:GetHeight() / 2, (slot:GetTop() - 14) * scale)
		and not client.hidden:IsShown(), "the original is at its stand-in, and still hidden")

	-- While the panel is open: the addon shows and hides its buttons, and a launcher comes.
	client.icons:Show("Spoken")
	client.map:Show()
	client.Launcher("Late")
	Check(not client.hidden:IsVisible() and not client.map:IsVisible(), "nothing appears at the map")
	ui.Update(0)
	Check(Names(game) == "Both,BothButton,Kui,Late,OpenMap,Prat,Spoken,Twice" and Slot("OpenMap").item.own and client.map:IsVisible(), "still each addon once, now with its own button: " .. Names(game))
	client.icons:Hide("Spoken")
	client.map:Hide()
	ui.Update(0)
	Check(Slot("Spoken") and Slot("OpenMap") and Slot("OpenMap").item.launcher and #Slots(game) == 8, "and the launcher again")

	-- The setting, and the list of addons.
	local rows = {}
	for _, row in ipairs(dock:CreateButtonsSection().rows) do rows[row.name] = row end
	local hiddenToo, which = rows["Also buttons that are hidden at the minimap"], rows["Addons in the panel"]
	local function Listed()
		local texts = {}
		for i, item in ipairs(which.items()) do texts[i] = item.text end
		return table.concat(texts, ",")
	end
	Check(hiddenToo.get() and Listed() == "Both,BothButton,Kui,Late,OpenMap,Prat,Spoken,Twice", "all are in the list: " .. Listed())
	which.set("Prat", false)
	which.set("Spoken", false)
	ui.Update(0)
	Check(Names(game) == "Both,BothButton,Kui,Late,OpenMap,Twice" and not client.hidden:IsVisible() and client.hidden.parent == map, "each one can be taken out")
	which.set("Prat", true)
	which.set("Spoken", true)
	hiddenToo.set(false)
	ui.Update(0)
	Check(Names(game) == "BothButton,Kui" and Listed():find("Prat") and Listed():find("Spoken"), "without the hidden ones, but they are in the list: " .. Names(game))

	-- Nothing is left: the text says why.
	which.set("BothButton", false)
	which.set("KuiMinimapButton", false)
	ui.Update(0)
	local function Empty() return panel.empty:IsVisible() and panel.empty:GetText() or "" end
	Check(#Slots(game) == 0 and Empty():find("hidden at the minimap"), "they are hidden: " .. Empty())
	Check(panel:GetHeight() >= panel.empty:GetStringHeight() + 20 and panel.empty:GetRight() < panel:GetRight(), "there is room for the text")
	CheckOnScreen(game, "text")
	hiddenToo.set(true)
	for _, key in ipairs({"Both", "Late", "OpenMap", "Prat", "Spoken", "Twice"}) do which.set(key, false) end
	ui.Update(0)
	Check(Empty():find("taken out"), "they are taken out: " .. Empty())
	for _, item in ipairs(which.items()) do which.set(item.value, true) end
	ui.Update(0)
	Check(Names(game) == "Both,BothButton,Kui,Late,OpenMap,Prat,Spoken,Twice", "all of them are back")

	-- The map stays as clean as it was.
	dock:SetEnabled(false)
	Check(not client.hidden:IsVisible() and client.hidden.parent == map and AtEdge(client.hidden, map) and not client.map:IsVisible() and not client.bug:IsVisible()
		and client.own:IsVisible() and client.icons:GetMinimapButton("BothButton"):IsVisible() and not client.icons:GetMinimapButton("Both"):IsVisible(),
		"without the dock the map has what it had before")
	client.Launcher("Unheard")
	dock:SetEnabled(true)
	ui.Update(0)
	ui.Enter(cell)
	Check(Slot("Unheard") and not client.hidden:IsVisible(), "and with it again")
	Check(#ui.errors == 0, ui.errors[1])
end

-- Only the library for launchers is there.
do
	local game, dock, client = Start({prepare = function(client, game)
		client.Library()
		game.env.LibStub.libs["LibDBIcon-1.0"] = nil
		client.Launcher("Prat")
	end})
	game.ui.Enter(Cell(game))
	Check(Names(game) == "Prat", "without LibDBIcon")
	client.Launcher("Late")
	game.ui.Update(0)
	Check(Names(game) == "Late,Prat", "and a later one")
	Check(#game.ui.errors == 0, game.ui.errors[1])
end

-- ##### Special Cases ################################################################################################
-- Without the library, and without any button.
local game, dock, client = Start()
game.ui.Enter(Cell(game))
Check(game.env.LUImDockButtons.empty:IsVisible() and #Slots(game) == 0, "it says that there are none")
CheckOnScreen(game, "empty")
-- An addon brings the library later.
client.Library()
client.Add("Late")
game.ui.Fire("ADDON_LOADED", "Late")
game.ui.Update(0)
Check(Names(game) == "Late", "the library came later")
client.Add("Later")
game.ui.Update(0)
Check(Names(game) == "Late,Later" and #game.ui.errors == 0, "and tells about new ones: " .. tostring(game.ui.errors[1]))
local slots = Slots(game)
Check(slots[2]:GetTop() < slots[1]:GetBottom(), "two buttons are two rows as well")

-- More than the screen is wide, and a dock at the bottom.
game, dock, client = Start({width = 1280, prepare = function(client)
	client.Library()
	for i = 1, 90 do client.Add(("Addon%02d"):format(i)) end
end})
dock.db.profile.scale = 1.5
dock.db.profile.y = -1000
dock:Update()
game.ui.Enter(Cell(game))
Check(#Slots(game) == 90 and game.env.LUImDockButtons:GetBottom() * 1.5 > dock.frame:GetTop() * 1.5, "above the dock")
CheckOnScreen(game, "many")

-- The largest icons at the largest scale, from the dock and from a bar of the menu of its own, as a row and as a column.
local function Place(y)
	local menu = game.LUIm:GetModule("Menu")
	menu.db.profile.detached, menu.db.profile.direction = y ~= 0, y ~= 0 and "column" or "auto"
	menu:Apply()
end
for _, scale in ipairs({0.5, 1, 2}) do
	for _, size in ipairs({16, 48}) do
		for _, rows in ipairs({1, 8}) do
			for _, y in ipairs({0, -1000}) do
				local settings = dock.db.profile
				settings.scale, settings.buttonsSize, settings.buttonsRows, settings.y = scale, size, rows, y
				dock:SetBar(2, "size", 2)
				Place(y)
				game.ui.Update(0)
				game.ui.Leave(Cell(game))
				game.ui.Update(1)
				game.ui.Enter(Cell(game))
				local why = ("scale %.1f, icons %d, rows %d, y %d"):format(scale, size, rows, y)
				Check(#Slots(game) == 90, why .. ": all of them")
				CheckOnScreen(game, why)
			end
		end
	end
end
Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))

-- The list at its largest: more than the screen is high goes on in more columns.
for _, scale in ipairs({0.5, 1, 2}) do
	for _, size in ipairs({16, 48}) do
		for _, y in ipairs({0, -1000}) do
			local settings = dock.db.profile
			settings.scale, settings.buttonsSize, settings.y, settings.buttonsStyle = scale, size, y, "list"
			settings.buttonsSpace, settings.buttonsPadding, settings.buttonsFontSize = 30, 30, 18
			dock:SetBar(2, "size", 2)
			Place(y)
			game.ui.Update(0)
			game.ui.Leave(Cell(game))
			game.ui.Update(1)
			game.ui.Enter(Cell(game))
			local why = ("list at scale %.1f, icons %d, y %d"):format(scale, size, y)
			Check(#Slots(game) == 90, why .. ": all of them")
			CheckOnScreen(game, why)
		end
	end
end
Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))

-- ##### List with Names ##############################################################################################
for _, forever in ipairs({false, true}) do
	local game, dock, client = Start({forever = forever, prepare = function(client)
		client.Library()
		client.Add("Spoken")
		client.Add("Atlas")
		client.own = client.Own("KuiMinimapButton")
	end})
	local ui, env = game.ui, game.env
	local rows = {}
	for _, row in ipairs(dock:CreateButtonsSection().rows) do rows[row.name] = row end
	local cell = Cell(game)
	Check(rows["View"].get() == "icons" and rows["Font size"].disabled() and not rows["Rows"].disabled(), "icons by default")
	rows["View"].set("list")
	Check(rows["Rows"].disabled() and not rows["Font size"].disabled(), "rows are for the icons, the font for the list")
	ui.Update(0)
	ui.Enter(cell)
	local panel, slots = env.LUImDockButtons, Slots(game)
	Check(Names(game) == "Atlas,Kui,Spoken", "the same addons: " .. Names(game))
	Check(Near(slots[1]:GetLeft(), slots[2]:GetLeft()) and Near(slots[1]:GetLeft(), slots[3]:GetLeft()) and slots[2]:GetTop() < slots[1]:GetBottom(), "one below the other")
	for _, slot in ipairs(slots) do
		Check(slot.name:IsVisible() and slot.name:GetText() == slot.item.title and slot.name:GetLeft() > slot.box:GetRight()
			and slot.name:GetRight() <= slot:GetRight() + 0.01 and Near(slot.box:GetWidth(), 28), "the name beside the icon")
	end
	CheckOnScreen(game, "list")

	-- The distances.
	rows["Spacing"].set(12)
	rows["Padding"].set(20)
	ui.Update(0)
	slots = Slots(game)
	Check(Near(slots[1]:GetBottom() - slots[2]:GetTop(), 12) and Near(slots[1]:GetLeft() - panel:GetLeft(), 20) and Near(panel:GetTop() - slots[1]:GetTop(), 20)
		and Near(slots[3]:GetBottom() - panel:GetBottom(), 20), "spacing and padding as set")

	-- The name is as good as the icon, also for a button that its addon made itself.
	local own = client.own
	Check(own:IsVisible() and Near(own:GetLeft() * own:GetScale(), slots[2]:GetLeft()), "the button of the addon at the start of its row")
	ui.Enter(slots[2])
	Check(own.entered and slots[2].hover:IsShown(), "its addon hears of the mouse on the name")
	ui.Run(slots[2], "OnClick", "RightButton")
	Check(client.clicks[1][1] == "KuiMinimapButton" and client.clicks[1][2] == own and client.clicks[1][3] == "RightButton", "and of a click on it")
	ui.Leave(slots[2])
	Check(not slots[2].hover:IsShown(), "no light without the mouse")
	ui.Run(slots[3], "OnClick", "LeftButton")
	Check(client.clicks[2][1] == "Spoken", "a stand-in is clicked")

	-- Back to the icons.
	rows["View"].set("icons")
	ui.Update(0)
	slots = Slots(game)
	Check(not slots[1].name:IsShown() and Near(slots[1]:GetWidth(), 28) and Near(slots[1]:GetTop(), slots[2]:GetTop())
		and Near(slots[2]:GetLeft() - slots[1]:GetRight(), 12), "icons again, with the spacing")
	Check(#ui.errors == 0, ui.errors[1])
end

-- ##### A Menu of its Own ##############################################################################################
do
	local game, dock, client = Start({prepare = function(client)
		client.Library()
		client.Add("Spoken")
	end})
	local ui, menu = game.ui, game.LUIm:GetModule("Menu")
	local spoken = client.icons:GetMinimapButton("Spoken")
	ui.Enter(Cell(game))
	Check(game.env.LUImDockButtons:IsVisible(), "open at the dock")
	menu.db.profile.detached = true
	menu:Apply()
	ui.Update(0)
	Check(not game.env.LUImDockButtons:IsVisible(), "it does not stay at a button that moved away")
	dock:SetEnabled(false)
	ui.Update(0)
	Check(not spoken:IsVisible(), "a menu of its own keeps them without the dock")
	ui.Enter(Cell(game))
	local panel = game.env.LUImDockButtons
	Check(panel:IsVisible() and Names(game) == "Spoken" and panel:GetTop() < Cell(game):GetBottom(), "and opens its panel below itself")
	ui.Leave(Cell(game))
	ui.Update(0.4)
	Check(not panel:IsVisible(), "which closes")
	menu.db.profile.buttonsByClick = nil
	dock.db.profile.buttonsByClick = true
	ui.Enter(Cell(game))
	Check(not panel:IsVisible() and game.env.GameTooltip:IsOwned(Cell(game)), "by a click: a tooltip first")
	ui.Click(Cell(game))
	Check(panel:IsVisible(), "and the panel")
	menu:SetEnabled(false)
	ui.Update(0)
	Check(not panel:IsVisible() and spoken:IsVisible(), "without the menu they are at the map")
	Check(#ui.errors == 0, ui.errors[1])
end

-- A saved arrangement of the time when it was an entry of the dock.
for _, off in ipairs({false, true}) do
	local arrangement = {bars = {{entries = {}}, {entries = {"buttons"}, follow = true, to = "below"}}, off = {}}
	if off then arrangement = {bars = {{entries = {}}}, off = {buttons = true}} end
	local game, dock, client = Start({modules = {}, prepare = function(client, game)
		client.Library()
		client.Add("Spoken")
		game.env.LUImDB.namespaces = {Dock = {profiles = {Default = {arrangement = arrangement}}}}
	end})
	local saved = dock.db.profile.arrangement
	for _, bar in ipairs(saved.bars) do
		for _, id in ipairs(bar.entries) do Check(id ~= "buttons", "no entry any more") end
	end
	Check(not saved.off.buttons and dock.db.profile.buttonsCollect == not off and (Cell(game) ~= nil) == not off, "what was off stays off")
	Check(client.icons:GetMinimapButton("Spoken"):IsVisible() == off and #game.ui.errors == 0, "and its buttons are where they were")
end

-- An error in an addon stays there.
game, dock, client = Start({prepare = function(client)
	client.Library()
	client.Add("Broken", nil, {OnClick = function() error("broken click") end, OnTooltipShow = function() error("broken tip") end})
	client.Add("Good")
end})
game.ui.Enter(Cell(game))
slots = Slots(game)
game.ui.Enter(slots[1])
game.ui.Run(slots[1], "OnClick", "LeftButton")
game.ui.Leave(slots[1])
game.ui.Enter(slots[2])
Check(#game.ui.errors == 2 and game.env.GameTooltip.lines[1] == "Good tip", "an addon with errors harms no other")

-- Something protected was tied to a button in the meantime.
game, dock, client = Start({prepare = function(client) client.own = client.Own("KuiMinimapButton") end})
client.own.protected, game.ui.combat = true, true
for _, name in ipairs({"SetParent", "SetPoint", "ClearAllPoints", "SetFrameLevel", "SetFrameStrata", "SetScale"}) do
	local original = client.own[name]
	client.own[name] = function(...)
		assert(not game.ui.combat, "blocked: " .. name)
		return original(...)
	end
end
game.ui.Enter(Cell(game))
Check(#Slots(game) == 0 and #game.ui.errors == 0, "it is not touched in a fight: " .. tostring(game.ui.errors[1]))
dock:SetEnabled(false)
Check(client.own.parent ~= game.env.Minimap, "it waits")
client.own.protected = true
game.EndCombat()
Check(client.own:IsVisible() and AtEdge(client.own, game.env.Minimap) and #game.ui.errors == 0, "for the end of the fight: " .. tostring(game.ui.errors[1]))

-- An addon that places its button again when the size of the map changes: it is not moved twice.
game, dock, client = Start({modules = {Dock = false}, prepare = function(client, game)
	client.own, client.fixed = client.Own("KuiMinimapButton"), client.Own("CornerMinimapButton")
	client.fixed:ClearAllPoints()
	client.fixed:SetPoint("TOPLEFT", game.env.Minimap, "TOPLEFT", 0, 0)
	game.env.Minimap:SetScript("OnSizeChanged", client.own.Place)
end})
Check(game.env.Minimap:GetWidth() == 250 and AtEdge(client.own, game.env.Minimap) and client.fixed.points[1][1] == "TOPLEFT", "only those that need it are moved")

-- ##### Size and Rows ################################################################################################
game, dock, client = Start({prepare = function(client)
	client.Library()
	for i = 1, 5 do client.Add("Addon" .. i) end
	client.own = client.Own("KuiMinimapButton")
end})
do
	local ui, env = game.ui, game.env
	local rows = {}
	for _, row in ipairs(dock:CreateButtonsSection().rows) do rows[row.name] = row end
	local cell = Cell(game)
	local function Open()
		ui.Update(0)
		ui.Leave(cell)
		ui.Update(1)
		ui.Enter(cell)
		return Slots(game)
	end
	-- How the panel looks: columns, rows, and whether icons and the button of the addon are as large as they should be.
	local function CheckPanel(size, columns, count, why)
		slots = Open()
		local panel = slots[1]:GetParent()
		Check(#slots == 6 and Near(slots[1]:GetWidth(), size) and Near(slots[1]:GetHeight(), size), why .. ": the size of an icon")
		Check(Near(panel:GetWidth(), columns * (size + 5) + 15) and Near(panel:GetHeight(), count * (size + 5) + 15), why .. ": " .. panel:GetWidth() .. " " .. panel:GetHeight())
		Check(client.own:IsVisible() and Near(client.own:GetWidth() * client.own:GetScale(), size), why .. ": the button of an addon")
	end
	CheckPanel(28, 3, 2, "by default")
	rows["Size"].set(48)
	CheckPanel(48, 3, 2, "the largest")
	rows["Rows"].set(1)
	CheckPanel(48, 6, 1, "one row")
	rows["Size"].set(16)
	rows["Rows"].set(8)
	CheckPanel(16, 1, 6, "the smallest, below each other")
	game.LUIm.db:SetProfile("Other")
	CheckPanel(28, 3, 2, "another profile")
	rows["Size"].set(40)
	dock:SetEnabled(false)
	ui.Update(0)
	Check(client.own.parent == env.Minimap and AtEdge(client.own, env.Minimap) and client.own:GetScale() == 1, "back at the map in its own size")
	rows["Rows"].set(3)
	dock:SetEnabled(true)
	ui.Update(0)
	cell = Cell(game)
	CheckPanel(40, 2, 3, "and on again")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

print("Dock button checks passed: " .. passed)
