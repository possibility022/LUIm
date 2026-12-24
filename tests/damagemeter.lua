-- Run from the repository root with Lua 5.1: the look of the damage meter. The meter is a small stand-in that arranges, fills and colors its
-- entries like the one of the game. Values and sizes of the entries are poison, because in a fight LUIm may not even look at them.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Load = dofile("tests/fixtures/addon.lua")

local function Near(a, b) return math.abs(a - b) < 0.001 end
local function Is(region, left, bottom, width, height)
	return Near(region:GetLeft(), left) and Near(region:GetBottom(), bottom) and Near(region:GetWidth(), width) and Near(region:GetHeight(), height)
end
local function CheckErrors(game, when) Check(#game.ui.errors == 0, when .. ": " .. tostring(game.ui.errors[1])) end

-- ##### Stand-ins ####################################################################################################
local function Color(r, g, b) return {GetRGB = function() return r, g, b end} end
local MAGE, WARRIOR, CREATURE = Color(0.25, 0.78, 0.92), Color(0.78, 0.61, 0.43), Color(0.5, 0.1, 0.1)

local function Client(game)
	local env = game.env
	env.RAID_CLASS_COLORS = {MAGE = MAGE, WARRIOR = WARRIOR}
	local function Texture(owner, layer)
		local texture = owner:CreateTexture(nil, layer)
		texture.SetAtlas = function(self, atlas) self.atlas, self.texture = atlas, nil end
		texture.GetAtlas = function(self) return self.atlas end
		return texture
	end
	local function Text(owner)
		local text = owner:CreateFontString()
		text:SetFont("Fonts\\ARIALN.TTF", 12, "OUTLINE")
		text:SetTextColor(1, 0.82, 0)
		return text
	end

	local function CreateEntry(window, parent)
		local entry = env.CreateFrame("Button", nil, parent)
		entry:SetSize(300, window.barHeight)
		for _, method in ipairs({"GetHeight", "GetWidth", "GetSize"}) do
			entry[method] = function() error("LUIm looked at the size of an entry") end
		end
		entry.Icon = env.CreateFrame("Frame", nil, entry)
		entry.Icon:SetSize(24, 24)
		entry.Icon:SetPoint("LEFT", entry, "LEFT", 0, 0)
		local bar = env.CreateFrame("StatusBar", nil, entry)
		entry.StatusBar = bar
		bar.barRegion = Texture(bar, "ARTWORK")
		bar.barRegion:SetAtlas("bar of the game")
		bar.barRegion:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
		bar.barRegion:SetSize(100, 3)
		bar.Background, bar.BackgroundEdge, bar.Name, bar.Value = Texture(bar), Texture(bar), Text(bar), Text(bar)
		function entry:UpdateStyle()
			bar:ClearAllPoints()
			bar:SetPoint("TOPLEFT", self, "TOPLEFT", self.showBarIcons and 24 or 0, -1)
			bar:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -4, 1)
			bar.BackgroundEdge:Show()
			self.Icon:SetShown(self.showBarIcons and not self.suppressIcon)
		end
		function entry:SetStatusBarColor(color)
			if color ~= self.statusBarColor then
				self.statusBarColor = color
				bar:GetStatusBarTexture():SetVertexColor(color:GetRGB())
			end
		end
		return entry
	end

	local function CreateList(window, parent)
		local list = env.CreateFrame("Frame", nil, parent)
		local view = {frames = {}}
		list.GetView = function() return view end
		function view:ForEachFrame(func) for _, frame in ipairs(self.frames) do func(frame) end end
		function view:InvokeInitializer(frame, initializer) initializer(frame) end
		function list.Add(color, suppressIcon)
			local entry = CreateEntry(window, list)
			entry:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -#view.frames * (window.barHeight + 2))
			view.frames[#view.frames + 1] = entry
			entry.showBarIcons = true
			entry:UpdateStyle()
			view:InvokeInitializer(entry, function(frame)
				frame.value, frame.suppressIcon = game.SECRET, suppressIcon
				frame:UpdateStyle()
				frame:SetStatusBarColor(color)
			end)
			return entry
		end
		return list
	end

	local meter = env.CreateFrame("Frame", "DamageMeter", env.UIParent)
	meter:SetPoint("BOTTOMRIGHT", env.UIParent, "BOTTOMRIGHT", -251, 9)
	meter:SetSize(310, 200)
	meter.windows, meter.barHeight, meter.textScale = {}, 23, 1
	meter.GetRect = function(self) return self:GetLeft(), self:GetBottom(), self:GetWidth(), self:GetHeight() end
	function meter:GetMaxSessionWindowCount() return 3 end
	function meter:GetSessionWindow(index) return self.windows[index] end
	function meter:GetBarHeight() return self.barHeight end
	function meter:GetBarSpacing() return 2 end
	function meter:OnBarHeightChanged(height) for _, window in pairs(self.windows) do window.barHeight = height end end
	function meter:OnTextScaleChanged(scale) for _, window in pairs(self.windows) do window.textScale = scale end end
	for _, method in ipairs({"SetBarHeight", "SetBarSpacing", "SetTextScale", "SetStyle", "SetShowBarIcons", "SetNumberDisplayType", "SetBackgroundAlpha"}) do
		meter[method] = function() error("LUIm changed a setting of the game") end
	end

	function meter:SetupSessionWindow(index)
		local window = env.CreateFrame("Frame", nil, self)
		window:SetFrameLevel(index)
		window:SetAllPoints(self)
		window.barHeight, window.textScale = self.barHeight, self.textScale
		function window:GetBarHeight() return self.barHeight end
		function window:GetTextScale() return self.textScale end
		window.Header = Texture(window)
		window.Header:SetPoint("TOPLEFT", window, "TOPLEFT", 0, 0)
		window.Header:SetPoint("TOPRIGHT", window, "TOPRIGHT", 0, 0)
		window.Header:SetHeight(32)
		window.SessionTimer = Text(window)
		for _, name in ipairs({"MinimizeButton", "SettingsDropdown", "SessionDropdown", "DamageMeterTypeDropdown"}) do
			local button = env.CreateFrame("Button", nil, window)
			button:SetSize(20, 20)
			button:SetPoint("TOPRIGHT", window, "TOPRIGHT", 0, 0)
			button.IsMenuOpen = function(self) return self.open == true end
			button.OnMenuClosed = function(self) self.open = false end
			window[name] = button
		end
		window.DamageMeterTypeDropdown.TypeName, window.SessionDropdown.SessionName = Text(window.DamageMeterTypeDropdown), Text(window.SessionDropdown)
		local content = env.CreateFrame("Frame", nil, window)
		content:SetAllPoints(window)
		content:SetFrameLevel(index)
		window.MinimizeContainer = content
		content.Background, content.NotActive = Texture(content), Text(content)
		content.ScrollBox = CreateList(window, content)
		content.ScrollBox:SetPoint("TOPLEFT", window, "TOPLEFT", 5, -34)
		content.ScrollBox:SetSize(304, 160)
		content.LocalPlayerEntry = CreateEntry(window, content)
		content.LocalPlayerEntry:SetPoint("BOTTOMLEFT", content.ScrollBox, "BOTTOMLEFT", 0, -4)
		function window:ShowLocalPlayerEntry(atTop)
			local entry, edge, y = content.LocalPlayerEntry, atTop and "TOP" or "BOTTOM", atTop and 4 or -4
			entry:SetHeight(self.barHeight)
			entry:UpdateStyle()
			entry:ClearAllPoints()
			entry:SetPoint(edge .. "LEFT", content.ScrollBox, edge .. "LEFT", 0, y)
			entry:SetPoint(edge .. "RIGHT", content.ScrollBox, edge .. "RIGHT", 0, y)
			entry:Show()
		end
		local source = env.CreateFrame("Frame", nil, content)
		source:SetPoint("TOPRIGHT", window, "TOPLEFT", 0, 0)
		source:SetSize(310, 200)
		source.Background = Texture(source)
		source.ScrollBox = CreateList(window, source)
		source.ScrollBox:SetPoint("TOPLEFT", source, "TOPLEFT", 20, -15)
		source.ScrollBox:SetSize(260, 160)
		content.SourceWindow = source
		function window:SetMinimized(minimized) content:SetShown(not minimized) end
		function window:SetOnUpdateReason() end
		function window:SetNonInteractive(on) self.nonInteractive = on end
		function window:IsNonInteractive() return self.nonInteractive end
		self.windows[index] = window
		return window
	end
	return meter, meter:SetupSessionWindow(1)
end

local function Find(module, frame) for _, window in pairs(module.windows) do if window.frame == frame then return window end end end
local function Bottom(entry) return entry.StatusBar:GetBottom() - entry:GetBottom() end

for _, forever in ipairs({true, false}) do
	-- ##### Turned on ################################################################################################
	local game = Load({forever = forever})
	local ui, env = game.ui, game.env
	local meter, frame = Client(game)
	local content = frame.MinimizeContainer
	local before = content.ScrollBox.Add(MAGE) -- there already after a reload
	game.Login()
	CheckErrors(game, "after the login")
	local LUIm = game.LUIm
	local module = LUIm:GetModule("DamageMeter")
	local settings = module.db.profile
	local window = Find(module, frame)
	Check(window and window.taken, "the window is taken")
	Check(not frame.Header:IsShown() and not content.Background:IsShown(), "without the background of the game")

	local left, bottom = frame:GetLeft(), frame:GetBottom()
	Check(Is(window.surface.body, left, bottom, 310, 168), "the panel is behind the list")
	Check(Is(window.whole, left, bottom, 310, 200), "and one is behind the title too")
	Check(window.surface.body:GetFrameLevel() < content:GetFrameLevel(), "below everything of the window")
	Check(Near(window.surface.body.backdrop.fill.color[4], 0.3), "30 % black")
	Check(window.surface.top:IsShown() and not window.surface.bottom:IsShown(), "one line at the top")
	Check(Near(window.surface.top:GetTop(), bottom + 168) and Near(window.surface.top:GetWidth(), 310), "above the list")
	local r, g, b = LUIm:GetAccent()
	local color = window.surface.top.pieces[1].color
	Check(color[1] == r and color[2] == g and color[3] == b, "in the accent")

	-- ##### Entries ##################################################################################################
	local later = content.ScrollBox.Add(WARRIOR)
	for _, entry in ipairs({before, later}) do
		local bar = entry.StatusBar
		Check(Near(bar:GetWidth(), 300) and Near(bar:GetHeight(), 3) and Near(Bottom(entry), 2), "a line of 3 over the whole width")
		Check(not entry.Icon:IsShown() and not bar.Background:IsShown() and not bar.BackgroundEdge:IsShown(), "without icon and shadow")
		Check(Near(bar.Name:GetTop(), entry:GetTop()) and Near(bar.Value:GetRight(), entry:GetRight() - 1), "the text is at the top")
		local _, size, flags = bar.Name:GetFont()
		Check(size == 16 and flags == "OUTLINE" and bar.Name:GetFont():find("Prototype") and select(2, bar.Value:GetFont()) == 16, "in Prototype 16")
	end
	local name, line = before.StatusBar.Name, before.StatusBar.barRegion
	local mage, warrior = LUIm:GetColor("MAGE"), LUIm:GetColor("WARRIOR")
	Check(name.textColor[1] == mage and later.StatusBar.Name.textColor[1] == warrior, "names have the color LUIm has for the class")
	Check(line.color[1] == mage, "and so has the line")
	before:SetStatusBarColor(CREATURE)
	Check(name.textColor[1] == 0.5 and line.color[1] == 0.5, "an entry that is used again follows, and creatures keep their color")
	before:SetStatusBarColor(MAGE)
	LUIm:SetColor("MAGE", 1, 0, 1)
	Check(name.textColor[2] == 0 and line.color[2] == 0, "another color for the class shows at once")
	LUIm.db.profile.colors.MAGE = LUIm.Copy(LUIm.defaults.profile.colors.MAGE)
	LUIm.callbacks:Fire("ColorsChanged")
	Check(name.textColor[1] == mage, "and back")
	before.showBarIcons = true
	before:UpdateStyle()
	Check(Near(before.StatusBar:GetHeight(), 3) and not before.Icon:IsShown(), "after the game arranged it anew it is the same")
	Check(#content.LocalPlayerEntry.regions == 1 and #before.regions == 0, "only the player's own entry covers what is below")
	-- While the list is scrolled the game lays that entry over the first or the last one, a little beyond the edge. The line of the one below was seen there.
	local own, list = content.LocalPlayerEntry, content.ScrollBox
	Check(own.regions[1].color[4] == 1, "nothing shines through it")
	frame:ShowLocalPlayerEntry(true)
	before:SetHeight(frame.barHeight)
	Check(Near(own:GetTop(), before:GetTop()) and Near(own:GetBottom(), before:GetBottom()) and own:GetBottom() <= before.StatusBar:GetBottom(), "it covers the first entry with its line")
	Check(Near(own:GetLeft(), list:GetLeft()) and Near(own:GetRight(), list:GetRight()), "from side to side")
	frame:ShowLocalPlayerEntry(false)
	Check(Near(own:GetBottom(), list:GetBottom()) and Near(own:GetTop(), list:GetBottom() + 23), "and at the bottom it ends with the list")

	-- ##### Height and text of the Edit Mode #########################################################################
	meter:OnBarHeightChanged(16)
	Check(select(2, name:GetFont()) == 10, "in low entries the text is smaller")
	meter:OnTextScaleChanged(0.5)
	Check(select(2, name:GetFont()) == 16, "the scale of the game counts")
	meter:OnTextScaleChanged(1)
	meter:OnBarHeightChanged(23)
	Check(select(2, name:GetFont()) == 16, "and back")

	-- ##### Title ####################################################################################################
	local function Title() return frame.SessionTimer:GetAlpha(), frame.MinimizeButton:GetAlpha(), window.whole:GetAlpha(), 1 - window.surface.body:GetAlpha() end
	local function Shows(alpha) for _, value in ipairs({Title()}) do if value ~= alpha then return false end end return true end
	Check(Shows(0), "no title without the mouse")
	ui.Enter(before)
	Check(Shows(1), "it comes with the mouse over an entry")
	before.hovered = false
	ui.Enter(frame)
	ui.Leave(before)
	Check(Shows(1), "it stays while the mouse is over the window")
	ui.Leave(frame)
	Check(Shows(0), "and goes with it")
	ui.Enter(frame)
	frame.SettingsDropdown.open = true
	ui.Leave(frame)
	Check(Shows(1), "an open menu keeps it")
	frame.SettingsDropdown:OnMenuClosed()
	Check(Shows(0), "until it closes")
	ui.Enter(frame)
	frame.hovered = false
	frame:SetOnUpdateReason("SessionTimer", false)
	Check(Shows(1), "the clock says nothing about the mouse")
	frame:SetOnUpdateReason("MouseOver", false)
	Check(Shows(0), "the game says when the mouse has left")
	ui.Enter(frame)
	local IsMouseOver = frame.IsMouseOver
	frame.IsMouseOver = function() return game.SECRET end
	ui.Leave(frame)
	Check(Shows(0), "a secret place does not hurt")
	frame.IsMouseOver = IsMouseOver
	frame:SetMinimized(true)
	Check(frame.SessionTimer:GetAlpha() == 1 and window.head:IsShown(), "a minimized window has only its title, on a panel")
	frame:SetMinimized(false)
	Check(Shows(0) and not window.head:IsShown(), "and back")
	frame:SetNonInteractive(true)
	Check(Shows(1), "a window without the mouse keeps its title")
	frame:SetNonInteractive(false)
	Check(Shows(0), "and not longer")

	-- ##### Settings #################################################################################################
	local rows, dark = {}, nil
	for _, section in ipairs(module:CreateSections()) do
		for _, row in ipairs(section.rows) do
			if section.title == "Line of an entry" and row.name == "Background" then dark = row else rows[row.name or #rows + 1] = row end
		end
	end
	rows["Title"].set("always")
	Check(Shows(1) and Near(window.surface.top:GetTop(), frame:GetTop()), "a title that is always there is below the line")
	rows["Title"].set("mouse")
	Check(Shows(0) and Near(window.surface.top:GetTop(), bottom + 168), "and back")
	for value, shown in pairs({both = {true, true}, bottom = {false, true}, none = {false, false}, top = {true, false}}) do
		rows["Neon line"].set(value)
		Check(window.surface.top:IsShown() == shown[1] and window.surface.bottom:IsShown() == shown[2], "neon line: " .. value)
	end
	rows["Neon line"].set("top")
	rows["Background"].set(0.6)
	Check(Near(window.surface.body.backdrop.fill.color[4], 0.6) and Near(window.whole.backdrop.fill.color[4], 0.6), "the background follows")
	rows["Icons"].set(true)
	Check(before.Icon:IsShown() and Is(before.Icon, before:GetLeft(), before:GetBottom(), 23, 23), "an icon as high as the entry")
	Check(Near(before.StatusBar:GetLeft(), before:GetLeft() + 28) and Near(before.StatusBar:GetRight(), before:GetRight()), "and the line beside it")
	local enemy = content.ScrollBox.Add(WARRIOR, true)
	Check(not enemy.Icon:IsShown() and Near(enemy.StatusBar:GetWidth(), 300), "no icon where the game has none")
	rows["Icons"].set(false)
	rows["Font size"].set(12)
	Check(select(2, name:GetFont()) == 12, "the text follows")
	rows["Font size"].set(16)
	Check(Near(before.StatusBar:GetHeight(), 3), "the line is as thick as always")
	for _, case in ipairs({{12, 12, 8}, {1, 1, 16}, {5, 5, 15}}) do
		rows["Thickness"].set(case[1])
		Check(Near(before.StatusBar:GetHeight(), case[2]) and select(2, name:GetFont()) == case[3], "a line of " .. case[1] .. " leaves room for the text: " .. select(2, name:GetFont()))
	end
	rows["Thickness"].set(12)
	meter:OnBarHeightChanged(15)
	Check(Near(before.StatusBar:GetHeight(), 4) and select(2, name:GetFont()) == 8, "in the lowest entries it is cut down")
	meter:OnBarHeightChanged(23)
	rows["Thickness"].set(3)
	local plain = before.StatusBar.barTexture
	local textures = rows["Texture"].items()
	Check(textures[1].value == "" and #textures > 3 and rows["Texture"].get() == "", "plain, or one of the textures there are")
	rows["Texture"].set("LUIm Gradient")
	Check(before.StatusBar.barTexture:find("gradient") and later.StatusBar.barTexture == before.StatusBar.barTexture and line.color[1] == mage, "a texture, in the same color")
	rows["Texture"].set("Not There")
	Check(type(before.StatusBar.barTexture) == "string", "one that is not installed is replaced")
	rows["Texture"].set("")
	Check(before.StatusBar.barTexture == plain, "and plain again")
	-- The dark line lies on the bar at its background, the glow on its border.
	local function Part(entry, layer)
		for _, region in ipairs({entry.StatusBar:GetRegions()}) do if region.layer == layer and region ~= entry.StatusBar.barRegion then return region end end
	end
	Check(Near(Part(before, "BACKGROUND").color[4], 0.35) and Part(before, "BORDER"):IsShown(), "a dark line behind it, and a glow")
	rows["Glow"].set(false)
	dark.set(1)
	Check(not Part(before, "BORDER"):IsShown() and Part(before, "BACKGROUND").color[4] == 1, "both can be changed")
	before:UpdateStyle()
	Check(not Part(before, "BORDER"):IsShown(), "and stay so when the game arranges it anew")
	rows["Glow"].set(true)
	dark.set(0.35)
	rows["Names in the color of the class"].set(false)
	Check(name.textColor[1] == 1 and name.textColor[3] == 1 and line.color[1] == mage, "white names, and the line keeps its color")
	before:SetStatusBarColor(CREATURE)
	Check(name.textColor[1] == 1 and line.color[1] == 0.5, "also for the next one")
	before:SetStatusBarColor(MAGE)
	rows["Names in the color of the class"].set(true)
	Check(name.textColor[1] == mage, "and back")
	for _, size in ipairs({8, 18, 13}) do
		rows["Font size of the title"].set(size)
		Check(select(2, frame.SessionTimer:GetFont()) == size and select(2, frame.SessionDropdown.SessionName:GetFont()) == size, "the title has a size of its own: " .. size)
	end
	settings.line, settings.glow, settings.texture, settings.titleSize = 6, false, "LUIm Smooth", 10
	LUIm.db:SetProfile("Other")
	Check(Near(before.StatusBar:GetHeight(), 3) and Part(before, "BORDER"):IsShown() and before.StatusBar.barTexture == plain and select(2, frame.SessionTimer:GetFont()) == 13, "another profile has its own look")
	LUIm.db:SetProfile("Default")
	Check(Near(before.StatusBar:GetHeight(), 6) and not Part(before, "BORDER"):IsShown() and before.StatusBar.barTexture:find("smooth") and select(2, frame.SessionTimer:GetFont()) == 10, "and back")
	settings.line, settings.glow, settings.texture, settings.titleSize = 3, true, "", 13
	module:Update()
	CheckErrors(game, "with the settings of the line")
	local info
	for _, section in ipairs(module:CreateSections()) do if section.title == "Edit Mode" then info = section.rows[1].text() end end
	Check(info:find("23 high and 6 apart, now they are 23 and 2", 1, true), "the page says what the Edit Mode has: " .. info)

	-- ##### Other windows ############################################################################################
	local source = content.SourceWindow
	Check(not source.Background:IsShown() and window.sourceSurface.top:IsShown(), "the window for one player has the same look")
	Check(Is(window.sourceSurface.body, source:GetLeft() + 8, source:GetBottom() + 6, 294, 188) and Near(window.sourceSurface.body.backdrop.fill.color[4], 0.8), "on a darker panel")
	local spell = source.ScrollBox.Add(MAGE)
	Check(Near(spell.StatusBar:GetHeight(), 3) and spell.Icon:IsShown(), "its spells too, with the icon that has their tooltip")
	ui.Enter(spell)
	Check(Shows(0), "but they do not bring the title of the other window")
	local second = meter:SetupSessionWindow(2)
	Check(Find(module, second) and Find(module, second).taken, "a second window is taken at once")

	-- ##### Turned off ###############################################################################################
	module:SetEnabled(false)
	CheckErrors(game, "turned off")
	Check(frame.Header:IsShown() and content.Background:IsShown() and source.Background:IsShown(), "the backgrounds are back")
	Check(not window.surface.body:IsShown() and not window.surface.top:IsShown() and not window.whole:IsShown() and not window.sourceSurface.body:IsShown(), "those of LUIm are gone")
	Check(frame.SessionTimer:GetAlpha() == 1 and select(2, frame.SessionTimer:GetFont()) == 12 and frame.SessionTimer.textColor[2] == 0.82, "so is the title")
	Check(before.StatusBar.barRegion.atlas == "bar of the game" and before.StatusBar.barRegion.color[1] == (MAGE:GetRGB()), "the bar has its picture and its color")
	Check(before.Icon:IsShown() and before.Icon.width == 24 and Near(before.StatusBar:GetTop(), before:GetTop() - 1) and before.StatusBar.Background:IsShown(), "and its place")
	Check(name.textColor[2] == 0.82 and select(2, name:GetFont()) == 12, "and its text")
	Check(Near(own:GetBottom(), list:GetBottom() - 4), "the player's own entry is where the game had it")
	frame:ShowLocalPlayerEntry(true)
	Check(Near(own:GetTop(), list:GetTop() + 4) and not own.regions[1]:IsShown(), "and stays as the game places it")
	rows["Thickness"].set(9)
	rows["Texture"].set("LUIm Smooth")
	Check(before.StatusBar.barRegion.atlas == "bar of the game" and Near(before.StatusBar:GetTop(), before:GetTop() - 1), "a setting that is changed now touches nothing")
	rows["Thickness"].set(3)
	rows["Texture"].set("")
	before:SetStatusBarColor(WARRIOR)
	ui.Enter(frame)
	ui.Leave(frame)
	meter:SetupSessionWindow(3)
	local other = content.ScrollBox.Add(MAGE)
	Check(name.textColor[2] == 0.82 and frame.SessionTimer:GetAlpha() == 1 and other.StatusBar.Name:GetFont():find("ARIALN"), "nothing is changed any more")
	module:SetEnabled(true)
	Check(name.textColor[1] == warrior and Near(before.StatusBar:GetHeight(), 3) and before.StatusBar.barTexture ~= nil, "on again")
	Check(Near(other.StatusBar:GetHeight(), 3), "with the entries that came meanwhile")
	CheckErrors(game, "at the end")

	-- ##### Other times ##############################################################################################
	local late = Load({forever = forever})
	late.Login()
	CheckErrors(late, "without the meter")
	local _, lateFrame = Client(late)
	late.ui.Fire("ADDON_LOADED", "Blizzard_DamageMeter")
	Check(Find(late.LUIm:GetModule("DamageMeter"), lateFrame).taken, "a meter that is loaded later is taken too")
	CheckErrors(late, "with a late meter")

	local off = Load({forever = forever, savedVariables = {profiles = {Default = {modules = {DamageMeter = false}}}, profileKeys = {["Player - Realm"] = "Default"}}})
	local _, offFrame = Client(off)
	off.Login()
	Check(offFrame.Header:IsShown() and not next(off.LUIm:GetModule("DamageMeter").windows), "turned off, nothing is touched")
end

-- ####################################################################################################################
-- ##### Values Nobody Planned For ####################################################################################
-- ####################################################################################################################
for _, height in ipairs({15, 40}) do
	local game = Load({})
	local meter, frame = Client(game)
	meter:OnBarHeightChanged(height)
	frame.textScale = 1.5
	local content = frame.MinimizeContainer
	local entry, spell = content.ScrollBox.Add(MAGE), content.SourceWindow.ScrollBox.Add(CREATURE)
	game.Login()
	local module = game.LUIm:GetModule("DamageMeter")
	local window = Find(module, frame)
	local function CheckEntries(why)
		for _, each in ipairs({entry, spell, content.LocalPlayerEntry}) do
			local bar = each.StatusBar
			local size = select(2, bar.Name:GetFont())
			Check(size > 0 and bar:GetHeight() + 2 + size * frame.textScale <= height + 0.01, why .. ": text and line have room: " .. size)
			Check(bar:GetWidth() > 0, why .. ": there is a line")
		end
	end
	dofile("tests/fixtures/sweep.lua")(game.ui, Check, module:CreateSections(), function() return {body = window.surface.body, whole = window.whole} end, CheckEntries)
	module:SetEnabled(false)
	Check(frame.Header:IsShown() and entry.StatusBar.barRegion.atlas == "bar of the game", "turned off, the game has it back")
	-- The picture in the installer has the lines that are chosen.
	for neon, wanted in pairs({none = 0, top = 1, bottom = 1, both = 2}) do
		local lines = 0
		local canvas = {scale = 1, Box = function(_, _, r, g, b)
			local box = {}
			function box.SetSize() end
			function box.SetPoint() end
			function box.SetHeight() lines = lines + 1 end
			return box, r, g, b
		end}
		local settings = setmetatable({neon = neon}, {__index = module.db.profile})
		module.info.drawLayout(canvas, settings)
		Check(lines == wanted, "the picture with " .. neon .. ": " .. lines)
	end
	CheckErrors(game, "with extreme settings")
end

print("Damage meter checks passed: " .. passed)
