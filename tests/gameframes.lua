-- Run from the repository root with Lua 5.1: the small frames of the game. The game around them is made of stand-ins that behave like the client: its own
-- functions must only be called by the game itself, because LUIm would taint what they write.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Addon = dofile("tests/fixtures/addon.lua")

local function Near(a, b) return a and math.abs(a - b) < 0.01 end
local function Is(region, left, bottom, width, height)
	return Near(region:GetLeft(), left) and Near(region:GetBottom(), bottom) and Near(region:GetWidth(), width) and Near(region:GetHeight(), height)
end

-- options.system: the Edit Mode has the eye, as in both clients now; options.xloot; options.profile: settings of the module.
local function Start(options, prepare)
	options = options or {}
	local game = Addon({files = false, forever = options.forever, savedVariables = {profileKeys = {["Player - Realm"] = "Default"}, profiles = {Default = {layout = "lui", modules = options.modules}},
		namespaces = {GameFrames = {profiles = {Default = options.profile}}}}})
	local env, ui = game.env, game.ui
	local Hook = env.hooksecurefunc
	local byGame = false
	-- Everything the game does goes through here.
	function game.Do(func, ...)
		local before = byGame
		byGame = true
		func(...)
		byGame = before
	end
	local function OnlyGame(what) assert(byGame, "LUIm calls a function of the game: " .. what) end
	env.hooksecurefunc = function(owner, name, handler)
		if type(owner) == "string" then return Hook(owner, name) end
		Hook(owner, name, function(...)
			local before = byGame
			byGame = false
			handler(...)
			byGame = before
		end)
	end
	local function Guard(frame)
		for _, name in ipairs({"SetParent", "SetPoint", "ClearAllPoints", "SetSize", "SetScale"}) do
			local original = frame[name]
			frame[name] = function(...)
				assert(byGame or not ui.combat, "changed in a fight: " .. name)
				return original(...)
			end
		end
	end
	env.C_AddOns.IsAddOnLoaded = function(name) return name == "XLoot_Group" and game.xloot == true end
	game.xloot = options.xloot

	-- ##### Timers
	env.MirrorTimerAtlas = {EXHAUSTION = "game-fatigue", BREATH = "game-breath", FEIGNDEATH = "game-feign"}
	local container = env.CreateFrame("Frame", "MirrorTimerContainer", env.UIParent)
	container:SetPoint("TOP", env.UIParent, "TOP", 0, -100)
	container:SetSize(206, 96)
	container.system, container.mirrorTimers = 21, {}
	function container:Layout()
		OnlyGame("Layout of the timers")
		local width, height = 1, 0
		for _, timer in ipairs(self.mirrorTimers) do
			if timer:IsShown() then
				timer:ClearAllPoints()
				timer:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -height)
				width, height = math.max(width, timer:GetWidth()), height + timer:GetHeight()
			end
		end
		self:SetSize(width, math.max(1, height))
	end
	for i = 1, 3 do
		local timer = env.CreateFrame("Frame", nil, container)
		timer:SetSize(206, 32)
		timer:Hide()
		timer:SetFrameLevel(3)
		local bar = env.CreateFrame("StatusBar", nil, timer)
		bar:SetFrameLevel(3)
		bar:SetSize(195, 13)
		bar:SetPoint("TOP", timer, "TOP", 0, -2)
		function bar:SetValue(value)
			local changed = self.value ~= value
			self.value = value
			if changed and self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end
		end
		function bar:GetValue() return self.value or 0 end
		timer.StatusBar, timer.TextBorder, timer.Background, timer.Border = bar, timer:CreateTexture(), timer:CreateTexture(), timer:CreateTexture()
		timer.Text = timer:CreateFontString()
		timer.Text:SetFontObject(env.GameFontNormal)
		timer.Text:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, 0)
		timer.Text:SetPoint("BOTTOMRIGHT", timer.TextBorder, "BOTTOMRIGHT", 0, 2)
		function timer:Setup(kind, value, highest, label)
			self.timer = kind
			bar:SetStatusBarTexture(env.MirrorTimerAtlas[kind])
			bar:SetMinMaxValues(0, highest)
			bar:SetValue(value)
			self.Text:SetText(label)
			self:Show()
			container:Layout()
		end
		Guard(timer)
		container.mirrorTimers[i] = timer
	end
	game.timers = container.mirrorTimers

	-- ##### The eye
	local button = env.CreateFrame("Button", "QueueStatusButton", env.UIParent)
	button:SetSize(45, 45)
	button:SetFrameLevel(5)
	button:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	button.system = 25
	button.Eye = env.CreateFrame("Frame", nil, button)
	button.Eye:SetFrameLevel(4)
	button.Eye:SetSize(30, 30)
	button.Eye:SetPoint("CENTER", button, "CENTER", 0, 0)
	Guard(button)

	-- ##### Places
	local function CreateContainer(name, point, x, y)
		local frame = env.CreateFrame("Frame", name, env.UIParent)
		frame:SetPoint(point, env.UIParent, point, x, y)
		frame:SetSize(300, 400)
		frame.showing = {}
		function frame:Layout()
			OnlyGame("Layout")
			self.row = {}
			for _, child in ipairs({self:GetChildren()}) do
				if child.layoutIndex and child:IsShown() then
					child:ClearAllPoints()
					child:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, -50 * #self.row)
					self.row[#self.row + 1] = child
				end
			end
		end
		function frame:UpdateFrame(child)
			OnlyGame("UpdateFrame")
			child:ClearAllPoints()
			child:SetParent(self)
			self:Layout()
		end
		function frame:Add(child)
			OnlyGame("AddManagedFrame")
			self.showing[child] = true
			self:UpdateFrame(child)
		end
		function frame:Remove(child)
			OnlyGame("RemoveManagedFrame")
			self.showing[child] = nil
			child:ClearAllPoints()
			self:Layout()
		end
		return frame
	end
	local function CreateManaged(name, layoutParent)
		local frame = env.CreateFrame("Frame", name, env.UIParent)
		frame:SetSize(10, 10)
		frame.layoutParent, frame.layoutIndex = layoutParent, 1
		frame:SetScript("OnShow", function() layoutParent:Add(frame) end)
		frame:SetScript("OnHide", function() layoutParent:Remove(frame) end)
		Guard(frame)
		return frame
	end
	game.right, game.bottom = CreateContainer("RightManagedFrameContainer", "TOPRIGHT", -5, -260), CreateContainer("BottomManagedFrameContainer", "BOTTOM", 0, 100)
	game.capture, game.loot = CreateManaged("UIWidgetBelowMinimapContainerFrame", game.right), CreateManaged("GroupLootContainer", game.bottom)
	game.loot:SetSize(256, 100)
	game.loot.shown = false
	game.Do(game.right.Add, game.right, game.capture)
	game.objectives = env.CreateFrame("Frame", "UIWidgetTopCenterContainerFrame", env.UIParent)
	game.objectives:SetSize(10, 10)
	game.objectives:SetPoint("TOP", env.UIParent, "TOP", 0, -15)
	Guard(game.objectives)
	if prepare then prepare(game) end

	game.LoadAddon()
	game.Login()
	ui.Update(1)
	game.module = game.LUIm:GetModule("GameFrames")
	game.settings = function() return game.module.db.profile end
	assert(#ui.errors == 0, tostring(ui.errors[1]))
	return game
end

local function NoErrors(game) Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1])) end

-- ##### Timers #######################################################################################################
do
	local game = Start()
	local timer, second = game.timers[1], game.timers[2]
	local bar, text = timer.StatusBar, timer.Text
	Check(timer:GetWidth() == 250 and timer:GetHeight() == 28 and bar:GetWidth() == 250 and bar:GetHeight() == 20, "the size of LUIm, with space below")
	Check(timer.TextBorder:GetAlpha() == 0 and timer.Background:GetAlpha() == 0 and timer.Border:GetAlpha() == 0, "nothing of the look of the game is left")
	game.Do(timer.Setup, timer, "BREATH", 65.4, 180, "Breath")
	Check(bar.barTexture:find("gradient") and bar.barColor[1] == 0 and bar.barColor[2] == 0.6 and bar.barColor[3] == 1, "the game sets its texture, LUIm its own after it")
	local time
	for _, region in ipairs({timer:GetRegions()}) do if region.kind == "FontString" and region ~= text then time = region end end
	Check(time:GetText() == "1:06" and text:GetText() == "Breath" and text.justify == "LEFT", "name at the left, time at the right")
	Check(text:GetLeft() > bar:GetLeft() and time:GetRight() < bar:GetRight() and text:GetRight() <= time:GetLeft(), "both are on the bar")
	bar:SetValue(59.2)
	Check(time:GetText() == "1:00", "a second that has begun counts: " .. time:GetText())
	local SetText, written = time.SetText, 0
	time.SetText = function(...) written = written + 1 return SetText(...) end
	for i = 1, 50 do bar:SetValue(58.9 - i / 100) end
	Check(written == 1 and time:GetText() == "59", "it is only written when it changes")
	bar:SetValue(-0.2)
	Check(time:GetText() == "0", "never below zero")
	bar:SetValue(game.SECRET)
	Check(time:GetText() == "0", "a secret number is left alone")
	bar:SetValue(12)
	game.ui.combat = true
	game.Do(second.Setup, second, "FEIGNDEATH", 300, 360, "Feign Death")
	Check(second.StatusBar.barColor[1] == 0.92 and Near(second:GetTop(), timer:GetBottom()), "one that begins in a fight looks like it too, below the first")
	game.LUIm:SetColor("Breath", 1, 0, 1)
	Check(bar.barColor[1] == 1 and bar.barColor[2] == 0, "a new color shows at once, in a fight too")
	game.settings().width = 300
	game.module:Update()
	Check(timer:GetWidth() == 250, "sizes wait for the end of the fight")
	game.EndCombat()
	Check(timer:GetWidth() == 300 and bar:GetWidth() == 300, "and follow then")
	game.settings().texture = "LUIm Flat"
	game.module:Update()
	Check(bar.barTexture == game.LUIm:GetMedia("statusbar", "LUIm Flat") and bar.barColor[1] == 1, "another texture, with the color")
	NoErrors(game)

	game.settings().timers = false
	game.module:Update()
	Check(timer:GetWidth() == 206 and timer:GetHeight() == 32 and bar:GetWidth() == 195 and bar:GetHeight() == 13 and Near(bar:GetTop(), timer:GetTop() - 2), "turned off, the sizes of the game are back")
	Check(bar.barTexture == "game-breath" and bar.barColor[2] == 1 and timer.Border:GetAlpha() == 1 and not time:IsShown() and text:GetFontObject() == game.env.GameFontNormal
		and text.justify == "CENTER" and #text.points == 2, "and its look")
	game.Do(timer.Setup, timer, "EXHAUSTION", 30, 60, "Fatigue")
	Check(bar.barTexture == "game-fatigue", "LUIm keeps out of new ones")
	game.settings().timers = true
	game.module:Update()
	Check(bar.barColor[3] == 0.5 and time:GetText() == "30" and time:IsShown(), "turned on while one runs")
	game.module:SetEnabled(false)
	Check(bar.barTexture == "game-fatigue" and timer:GetWidth() == 206, "the module turned off")
	NoErrors(game)
end

-- ##### The Eye ######################################################################################################
do
	local game = Start()
	local button = game.env.QueueStatusButton
	local plate = button.Eye:GetChildren()
	Check(plate and plate:IsShown() and plate:GetFrameLevel() == button.Eye:GetFrameLevel(), "a square behind the eye")
	Check(Near(plate:GetLeft() + plate:GetWidth() / 2, button:GetLeft() + button:GetWidth() / 2) and plate:GetWidth() <= button:GetWidth(), "in the middle of the button")
	Check(#button.points == 1 and button.points[1][1] == "CENTER" and button.points[1][4] == 0 and button:GetParent() == game.env.UIParent, "the Edit Mode moves the button, so LUIm does not")
	local r = game.LUIm:GetAccent()
	Check(plate.edge.color[1] == r, "its edge has the accent")
	game.LUIm:SetAccentCustom(true)
	game.LUIm:SetAccentColor(1, 0, 0)
	Check(plate.edge.color[1] == 1 and plate.edge.color[2] == 0, "also a new one")
	game.settings().eye = false
	game.module:Update()
	Check(not plate:IsShown(), "turned off")
	NoErrors(game)
end

-- ##### Places #######################################################################################################
do
	local game = Start({modules = {}})
	local env, module, settings = game.env, game.module, game.settings()
	local top, screen = env.UIParent:GetHeight(), env.UIParent:GetWidth()
	local Dock = game.LUIm:GetModule("Dock")
	Check(Near(game.objectives:GetTop(), top - 82) and Near(game.objectives:GetLeft() + 5, screen / 2), "the objectives are below the dock")
	for i = 2, #Dock.bars do
		if Dock.bars[i]:IsShown() then Check(Dock.bars[i]:GetBottom() >= game.objectives:GetTop(), "and below its second bar, which ends at " .. top - Dock.bars[i]:GetBottom()) end
	end
	Check(#Dock.bars >= 2 and Dock.frame:GetBottom() > game.objectives:GetTop(), "there is a dock")
	Check(game.capture:GetParent() == game.right and game.capture.points[1][2] == game.right, "the others stay where the game has them")
	game.Do(game.loot.Show, game.loot)
	Check(game.loot:GetParent() == game.bottom and #game.bottom.row == 1, "rolls too")
	game.Do(game.loot.Hide, game.loot)

	settings.places.capture.own = true
	module:Update()
	Check(game.capture:GetParent() == env.UIParent and Near(game.capture:GetRight(), screen - 8) and Near(game.capture:GetTop(), top - 312), "a place of its own")
	game.Do(game.right.Layout, game.right)
	Check(#game.right.row == 0 and Near(game.capture:GetTop(), top - 312), "the game arranges the others without it")
	Check(game.capture.ignoreFramePositionManager == nil and game.right.showing[game.capture], "and still knows it")
	-- The interface is hidden and shown again, or the game adds it for another reason.
	game.Do(game.right.UpdateFrame, game.right, game.capture)
	Check(game.capture:GetParent() == env.UIParent and Near(game.capture:GetTop(), top - 312), "put back by the game, it comes to its place at once")
	game.ui.combat = true
	game.Do(game.right.UpdateFrame, game.right, game.capture)
	Check(game.capture:GetParent() == game.right, "but not in a fight")
	game.EndCombat()
	Check(game.capture:GetParent() == env.UIParent and Near(game.capture:GetTop(), top - 312), "then after it")
	-- While its container is hidden, another parent would make the frame appear, and the game would do its work in the name of LUIm.
	game.Do(game.right.UpdateFrame, game.right, game.capture)
	settings.places.capture.own = false
	module:Update()
	Check(game.capture:GetParent() == game.right and game.capture.points[1][2] == game.right, "turned off, it goes back into the row")
	game.capture.scripts.OnHide, game.capture.scripts.OnShow = nil, nil
	game.right:Hide()
	settings.places.capture.own = true
	module:Update()
	Check(game.capture:GetParent() == game.right, "a container that is hidden keeps it")
	game.right:Show()
	Check(game.capture:GetParent() == env.UIParent, "until it can be seen")
	game.right:Hide()
	settings.places.capture.own = false
	module:Update()
	Check(game.capture:GetParent() == env.UIParent, "nor can it be given back to one that is hidden")
	game.right:Show()
	Check(game.capture:GetParent() == game.right, "only when it can be seen again")
	settings.places.capture.own = true
	module:Update()
	NoErrors(game)

	settings.places.loot.own = true
	module:Update()
	Check(game.loot:GetParent() == game.bottom, "no roll, nothing to move")
	game.Do(game.loot.Show, game.loot)
	Check(game.loot:GetParent() == env.UIParent and Near(game.loot:GetBottom(), 300) and Near(game.loot:GetLeft() + 128, screen / 2), "a roll appears at its place")
	game.Do(game.loot.Hide, game.loot)
	game.ui.combat = true
	game.Do(game.loot.Show, game.loot)
	game.EndCombat()
	module:Update()
	Check(game.loot:GetParent() == game.bottom, "one from a fight does not jump away under the mouse")
	game.Do(game.loot.Hide, game.loot)
	game.Do(game.loot.Show, game.loot)
	Check(game.loot:GetParent() == env.UIParent, "the next one is at its place")

	module:SetEnabled(false)
	Check(game.loot:GetParent() == game.bottom and game.capture:GetParent() == game.right and Near(game.objectives:GetTop(), top - 15), "the module turned off, all of it is back")
	game.Do(game.right.UpdateFrame, game.right, game.capture)
	game.Do(game.loot.Hide, game.loot)
	game.Do(game.loot.Show, game.loot)
	Check(game.loot:GetParent() == game.bottom and game.capture:GetParent() == game.right, "and stays with the game")
	module:SetEnabled(true)
	Check(Near(game.objectives:GetTop(), top - 82) and game.capture:GetParent() == env.UIParent, "and on again")
	game.ui.combat = true
	module:SetEnabled(false)
	Check(Near(game.objectives:GetTop(), top - 82), "nothing moves in a fight")
	game.EndCombat()
	Check(Near(game.objectives:GetTop(), top - 15), "but after it")
	NoErrors(game)
end

-- ##### Dragging #####################################################################################################
do
	local game = Start()
	local module, settings, ui = game.module, game.settings(), game.ui
	local top = game.env.UIParent:GetHeight()
	local objectives, capture = module.places[1], module.places[2]
	Check(not objectives.mover, "nothing to drag at first")
	settings.unlocked = true
	module:Update()
	Check(objectives.mover:IsVisible() and objectives.mover.text:GetText() == "Objectives" and not capture.mover, "only what has a place of its own can be dragged")
	ui.cursor = {500, 500}
	objectives.mover:GetScript("OnDragStart")(objectives.mover)
	ui.cursor = {460, 470}
	objectives.mover:GetScript("OnUpdate")(objectives.mover)
	objectives.mover:GetScript("OnDragStop")(objectives.mover)
	Check(settings.places.objectives.x == -40 and settings.places.objectives.y == -112 and Near(game.objectives:GetTop(), top - 112), "the frame follows the mouse")
	ui.combat = true
	ui.Fire("PLAYER_REGEN_DISABLED")
	Check(not objectives.mover:IsShown(), "not in a fight")
	game.EndCombat()
	Check(objectives.mover:IsShown(), "again after it")
	settings.places.objectives.x = 5000
	module:Update()
	Check(objectives.holder:GetRight() <= game.env.UIParent:GetWidth() + 0.01 and settings.places.objectives.x == 5000, "never off the screen, and what is saved stays")
	-- The sections of the frames are behind that of their lock.
	local function Section(i)
		local sections = module:CreateSections()
		return sections[#sections - 3 + i]
	end
	Check(Section(1).title == "Objectives" and not Section(1).action.hidden() and Section(1).fold(), "the page knows that it was moved")
	Section(1).action.onClick()
	Check(settings.places.objectives.x == 0 and settings.places.objectives.y == -82 and Near(game.objectives:GetTop(), top - 82), "back to the first place")
	game.LUIm.db.profile.layout = "compact"
	settings.places.capture.own = true
	Section(2).action.onClick()
	Check(settings.places.capture.point == "BOTTOMRIGHT" and not settings.places.capture.own, "or to the one of the layout")
	settings.unlocked = false
	module:Update()
	Check(not objectives.mover:IsShown(), "locked")
	NoErrors(game)
end

-- ##### Others #######################################################################################################
do
	local game = Start({xloot = true, profile = {places = {loot = {own = true}}}})
	local module = game.module
	game.Do(game.loot.Show, game.loot)
	Check(game.loot:GetParent() == game.bottom, "XLoot has the rolls")
	local available, other = module.IsPlaceAvailable(module.places[3])
	Check(not available and other == "XLoot_Group", "and the settings can say so")
	local sections = module:CreateSections()
	Check(sections[#sections].note():find("off, the addon XLoot_Group", 1, true) and sections[#sections].rows[1].disabled(), "and do so")
	local areas = game.LUIm:GetAreas(function(other) return other == module end, function(other) return other.db.profile end)
	Check(#areas == 2 and areas[1].title == "Timers" and areas[2].title == "Objectives", "what is needed on the screen, without what others have: " .. #areas)
	Check(Near(areas[1].right - areas[1].left, 250) and Near(areas[1].top - areas[1].bottom, 20) and Near(areas[2].top, game.env.UIParent:GetHeight() - 82), "with their sizes")
	Check(module.enabled and #game.ui.errors == 0, "no errors")

	-- LUI holds on to the objectives, unless its player turned that off.
	local lui = {ZoneObjectives = {ManagePosition = true}, CaptureBar = {ManagePosition = false}}
	local on = true
	game = Start({profile = {places = {capture = {own = true}}}}, function(other)
		other.env.LUI = {GetModule = function(_, name) return name == "UI Elements" and {IsEnabled = function() return on end, db = {profile = lui}} end}
	end)
	available, other = game.module.IsPlaceAvailable(game.module.places[1])
	Check(not available and other == "LUI" and Near(game.objectives:GetTop(), game.env.UIParent:GetHeight() - 15), "what LUI moves is left to it")
	Check(game.capture:GetParent() == game.env.UIParent, "and only that")
	on = false
	game.module:Update()
	Check(Near(game.objectives:GetTop(), game.env.UIParent:GetHeight() - 82), "with its module turned off LUIm moves it")
	NoErrors(game)

	-- A later client may give these frames to its Edit Mode, or manage them in another way.
	game = Start({profile = {places = {capture = {own = true}, loot = {own = true}}}}, function(other)
		other.objectives.system = 30
		other.right.UpdateFrame = nil
	end)
	Check(Near(game.objectives:GetTop(), game.env.UIParent:GetHeight() - 15) and game.capture:GetParent() == game.right, "what LUIm does not know it leaves alone")
	NoErrors(game)
	for _, forever in ipairs({true, false}) do
		game = Addon({forever = forever})
		game.Login()
		game.ui.Update(1)
		game.LUIm:GetModule("GameFrames"):Update()
		Check(#game.ui.errors == 0, "a client without any of these frames: " .. tostring(game.ui.errors[1]))
	end
end

-- ##### Time Below the Buffs #########################################################################################
do
	local times
	local function AddBuffs(game)
		local env = game.env
		times = {}
		local function CreateAuras(name, count)
			local frame = env.CreateFrame("Frame", name, env.UIParent)
			frame.system, frame.auraFrames = 6, {}
			frame:SetPoint("TOPRIGHT", env.UIParent, "TOPRIGHT", -200, 0)
			for i = 1, count do
				local button = env.CreateFrame("Button", nil, frame)
				button.Duration = button:CreateFontString()
				button.Duration:SetFontObject("GameFontNormalSmall")
				frame.auraFrames[i], times[#times + 1] = button, button.Duration
			end
			return frame
		end
		local buffs = CreateAuras("BuffFrame", 3)
		buffs.ConsolidatedBuffs = {Tooltip = {Auras = CreateAuras(nil, 2)}}
		local debuffs = CreateAuras("DebuffFrame", 2)
		-- What the client draws by itself has a frame in place of the text.
		debuffs.auraFrames[3] = {isAuraAnchor = true, Duration = {SetFont = function() error("not a text") end}}
	end
	local function Have(size, file)
		for _, time in ipairs(times) do
			local now, points = time:GetFont()
			if points ~= size or not now:find(file, 1, true) then return false end
		end
		return #times == 7
	end
	local function AreOfGame()
		for _, time in ipairs(times) do if time:GetFontObject() ~= "GameFontNormalSmall" then return false end end
		return true
	end
	local game = Start(nil, AddBuffs)
	Check(Have(12, "Prototype"), "all of them have the font of the numbers of LUIm")
	Check(#game.env.BuffFrame.points == 1 and game.env.BuffFrame.points[1][4] == -200, "the Edit Mode has their place")
	game.settings().buffFont, game.settings().buffFontSize = "LUIm Noto Sans", 14
	game.ui.combat = true
	game.module:Update()
	Check(Have(12, "Prototype"), "a change waits for the end of a fight")
	game.EndCombat()
	Check(Have(14, "Noto"), "another font and size")
	local function Outline() return select(3, times[1]:GetFont()) end
	Check(Outline() == "", "without an outline")
	game.settings().buffOutline = "THICKOUTLINE"
	game.module:Update()
	Check(Outline() == "THICKOUTLINE", "with one")
	game.settings().buffOutline = ""
	game.module:Update()
	Check(Outline() == "", "and without it again")
	local media = game.env.LibStub("LibSharedMedia-3.0")
	game.settings().buffFont = "Late"
	game.module:Update()
	Check(not Have(14, "Late"), "a font that is not there yet")
	media:Register("font", "Late", "Interface\\Late.ttf")
	Check(Have(14, "Late"), "is used as soon as another addon brings it")
	game.settings().buffFont = "LUIm Noto Sans"
	game.settings().buffTimes = false
	game.module:Update()
	Check(AreOfGame(), "turned off, the font of the game is back")
	game.settings().buffTimes = true
	game.module:Update()
	Check(Have(14, "Noto"), "and on again")
	game.module:SetEnabled(false)
	Check(AreOfGame(), "the module turned off")
	NoErrors(game)

	game = Start({profile = {buffTimes = false}}, AddBuffs)
	Check(AreOfGame(), "nothing is touched while it is off")
	-- Where the game changes the font all the time, LUIm would lose every time.
	game = Start(nil, function(other)
		AddBuffs(other)
		other.env.SMALLER_AURA_DURATION_FONT_MIN_THRESHOLD = 3600
	end)
	Check(AreOfGame() and not game.module.HasBuffTimes(), "it is left to the game there")
	NoErrors(game)
end

-- ##### Size of the places ###########################################################################################
do
	local calls = 0
	local function Count(other)
		for _, frame in ipairs({other.capture, other.loot}) do
			local SetScale = frame.SetScale
			frame.SetScale = function(...) calls = calls + 1 return SetScale(...) end
		end
	end
	local game = Start({profile = {places = {capture = {own = true}}}}, Count)
	local settings = game.settings().places.capture
	local capture = game.capture
	local place
	for _, one in ipairs(game.module.places) do if one.id == "capture" then place = one end end
	local function Set(scale) settings.scale = scale game.module:Update() end
	Check(capture:GetParent() == game.env.UIParent and calls == 0, "at its usual size nothing changes the scale of a frame of the game")
	Check(Near(place.holder:GetWidth(), 200) and Near(place.holder:GetHeight(), 40), "the place is as large as the frame")
	Set(2)
	Check(capture:GetScale() == 2 and Near(place.holder:GetWidth(), 400) and Near(place.holder:GetHeight(), 80), "twice as large, with its place")
	Check(Near(capture:GetTop() * 2, place.holder:GetTop()), "and it stays in it")
	Set(0.5)
	Check(capture:GetScale() == 0.5 and Near(place.holder:GetWidth(), 100), "half as large")
	game.ui.combat = true
	Set(1.5)
	Check(capture:GetScale() == 0.5, "not in a fight")
	game.EndCombat()
	Check(capture:GetScale() == 1.5, "but after it")
	local area
	for _, one in ipairs(game.LUIm:GetAreas(function(module) return module == game.module end, function(module) return module.db.profile end)) do if one.title == place.title then area = one end end
	Check(area and Near(area.right - area.left, 300) and Near(area.top - area.bottom, 60), "the installer knows how much room it needs")
	settings.own = false
	game.module:Update()
	Check(capture:GetScale() == 1 and capture:GetParent() ~= game.env.UIParent, "given back it has the size of the game")
	settings.own = true
	game.module:Update()
	Check(capture:GetScale() == 1.5, "and on again")
	game.module:SetEnabled(false)
	Check(capture:GetScale() == 1, "the module turned off")
	game.module:SetEnabled(true)
	game.LUIm.db:SetProfile("Other")
	Check(capture:GetScale() == 1, "another profile, where it is not moved")
	NoErrors(game)
end

-- ##### Values nobody planned for ####################################################################################
do
	local game = Start({profile = {places = {capture = {own = true}, loot = {own = true}}}})
	local env, module, settings = game.env, game.module, game.settings
	local timer = game.timers[1]
	game.Do(timer.Setup, timer, "BREATH", 119, 180, "Breath")
	local function CheckTimer(why)
		if not settings().timers then return end
		local bar, look = timer.StatusBar, timer.Text
		Check(Near(bar:GetWidth(), settings().width) and Near(bar:GetHeight(), settings().height), why .. ": the bar is as large as it was set")
		Check(look:GetHeight() <= bar:GetHeight() + 0.01, why .. ": the text is not higher than its bar")
		Check(look:GetWidth() > 0 and look:GetRight() <= bar:GetRight(), why .. ": and ends on it")
	end
	local function CheckAll(why)
		CheckTimer(why)
		for _, place in ipairs(module.places) do
			if settings().places[place.id].own then
				local holder = place.holder
				Check(holder:GetLeft() >= -0.01 and holder:GetRight() <= env.UIParent:GetWidth() + 0.01 and holder:GetBottom() >= -0.01 and holder:GetTop() <= env.UIParent:GetHeight() + 0.01,
					why .. ": the place is on the screen: " .. place.id)
			end
		end
	end
	CheckAll("by default")
	dofile("tests/fixtures/sweep.lua")(game.ui, Check, module:CreateSections(), function() return {timer = timer} end, CheckAll)
	for _, width in ipairs({100, 500}) do
		for _, height in ipairs({10, 20, 50}) do
			for _, font in ipairs({8, 24}) do
				local db = settings()
				db.timers, db.width, db.height, db.fontSize = true, width, height, font
				module:Update()
				CheckTimer(("%d x %d, font %d"):format(width, height, font))
			end
		end
	end
	-- Without a place of its own there is nothing to drag.
	local lock
	for _, section in ipairs(module:CreateSections()) do if section.title == "Places" then lock = section.rows[1] end end
	for _, place in ipairs(module.places) do settings().places[place.id].own = false end
	Check(lock.disabled(), "nothing has a place, so there is nothing to unlock")
	settings().places.capture.own = true
	Check(not lock.disabled(), "now there is")
	NoErrors(game)
end

print("Game frame checks passed: " .. passed)
