-- Run from the repository root with Lua 5.1: the dock in the shape of an arrow.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Load = dofile("tests/fixtures/addon.lua")

local function Near(a, b) return math.abs(a - b) < 0.01 end

local function Start(options)
	options = options or {}
	local game = Load(options)
	local env = game.env
	env.UnitXP, env.UnitXPMax, env.GetXPExhaustion = function() return 30 end, function() return 100 end, function() end
	env.UnitLevel, env.GetMaxLevelForPlayerExpansion = function() return 10 end, function() return 60 end
	-- What the entries of the second bar show.
	env.GetMoney, env.GetFramerate, env.GetNetStats = function() return 1234567 end, function() return 60 end, function() return 1, 1, 20, 40 end
	env.RequestRaidInfo, env.GetNumSavedInstances, env.GetTime = function() end, function() return 0 end, function() return 0 end
	-- A menu of the game with a few buttons, and what is needed to click them.
	local container = env.CreateFrame("Frame", "MicroMenuContainer", env.UIParent)
	for i, name in ipairs({"Character", "Profession", "QuestLog", "Guild", "LFD"}) do
		local button = env.CreateFrame("Button", name .. "MicroButton", container)
		button.layoutIndex, button.tooltipText = i, name
	end
	-- The addon takes the objectives of the game.
	local objectives = env.CreateFrame("Frame", "UIWidgetTopCenterContainerFrame", env.UIParent)
	objectives:SetSize(10, 10)
	objectives:SetPoint("TOP", env.UIParent, "TOP", 0, -15)
	objectives.IsForbidden = function() return false end
	game.objectives = objectives
	game.Login()
	game.ui.Update(0)
	return game, game.LUIm:GetModule("Dock")
end
local function StartCombat(game)
	game.ui.Fire("PLAYER_REGEN_DISABLED")
	game.ui.combat = true
end
local function EndCombat(game)
	game.EndCombat()
	game.ui.Update(0)
end
local function SetShape(game, dock, shape)
	dock.db.profile.shape = shape
	dock:Update()
	game.ui.Update(0)
end
-- In units of UIParent.
local function Edges(region)
	local scale = region:GetEffectiveScale() / region.env_scale
	return region:GetLeft() * scale, region:GetBottom() * scale, region:GetRight() * scale, region:GetTop() * scale
end

for _, forever in ipairs({false, true}) do
	local game, dock = Start({forever = forever})
	local LUIm, ui, env = game.LUIm, game.ui, game.env
	local screen, height = env.UIParent:GetWidth(), env.UIParent:GetHeight()
	local function Area(region)
		region.env_scale = env.UIParent:GetEffectiveScale()
		return Edges(region)
	end
	local settings, frame, clock = dock.db.profile, dock.frame, dock.clock

	-- ##### Off by default ###########################################################################################
	Check(settings.shape == "bar" and not dock:IsArrow() and not dock.arrow and not dock.head, "by default the dock is a bar, and nothing of the arrow is made")
	Check(dock:GetClearance(0, 100) == nil, "and nobody has to give way")
	local barWidth, objectivesTop = frame:GetWidth(), game.objectives:GetTop()

	-- ##### Geometry #################################################################################################
	settings.x, settings.y, settings.unlocked = 120, -200, true
	SetShape(game, dock, "arrow")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	local arrow, head = dock.arrow, dock.head
	local function CheckArrow(why)
		local scale = frame:GetScale()
		local left, bottom, right, top = Area(frame)
		Check(Near((left + right) / 2, screen / 2) and Near(top, height - 5 * scale), why .. ": the row is in the middle, right below the upper edge")
		Check(Near(frame:GetHeight(), 26) and bottom > 0, why .. ": as high as with the other shape")
		left, _, right, top = Area(arrow)
		Check(Near(left, 0) and Near(right, screen) and Near(top, height), why .. ": the strip is as wide as the screen")
		local _, _, _, headTop = Area(head)
		local headLeft, _, headRight = Area(head)
		Check(Near(headTop, height) and Near((headLeft + headRight) / 2, screen / 2), why .. ": the head begins at the edge of the screen")
		-- The four pieces of each side meet, and the last one ends at the edge of the screen.
		for _, side in ipairs(arrow.sides) do
			for _, name in ipairs({"fill", "line"}) do
				local x = screen / 2
				for _, piece in ipairs({"tip", "middle", "rise", "strip"}) do
					local from, _, to, upper = Area(side[name][piece])
					if side.side < 0 then from, to = screen - to, screen - from end
					Check(Near(from, x) and to > from and Near(upper, height), why .. ": no gap before " .. piece .. ": " .. from .. " " .. x)
					x = to
				end
				Check(Near(x, screen), why .. ": up to the edge")
			end
			local start, _, stop = Area(side.fill.rise)
			local _, _, rowRight = Area(frame)
			if side.side < 0 then start = screen - stop end
			Check(start <= rowRight and start + 7 * scale >= rowRight, why .. ": the bar ends where the buttons do")
		end
		-- The buttons that are protected lie on their icons.
		for _, cell in ipairs(dock.menu) do
			if cell.entry.native then
				local a, b, c, d = Area(cell)
				local e, f, g, h = Area(dock.menuButtons[cell.entry.id])
				Check(Near(a, e) and Near(b, f) and Near(c, g) and Near(d, h), why .. ": a button above its icon")
			end
		end
	end
	CheckArrow("arrow")
	Check(Near(clock:GetWidth(), 76) and Near(frame:GetWidth(), barWidth + 10), "there is room for the head")
	Check(not frame.backdrop:IsShown() and not frame.light:IsShown() and not frame.outline[1]:IsShown() and not clock.tint:IsShown(), "no surface behind the buttons")
	Check(settings.x == 120 and settings.y == -200 and not (dock.overlay and dock.overlay:IsShown()), "the saved place stays, and the arrow cannot be dragged")
	for i, switch in ipairs(dock.shown) do
		Check(not switch.separator:IsShown() and switch.state:GetWidth() <= 44, "no lines between the switches, and short marks: " .. i)
	end
	for _, cell in ipairs(frame.cells) do Check(not cell.separator:IsShown(), "nor between the entries") end
	Check(not frame.protected and not arrow.protected and not head.protected, "nothing of it is protected")

	-- ##### The head #################################################################################################
	Check(clock.hitRect[1] == clock.hitRect[2] and clock.hitRect[3] == -5 and 5 + 26 - clock.hitRect[4] == 64, "the mouse finds the whole head")
	-- Half of the width of the head by the height above its tip, as tools/textures.lua draws it.
	local SIDE = {{0, 0}, {12, 7}, {23, 16}, {32, 23}, {40, 15}, {50, 7}, {58, 0}}
	local function GetHalf(above)
		for i = 2, #SIDE do
			local from, to = SIDE[i - 1], SIDE[i]
			if above <= to[1] then return from[2] + (to[2] - from[2]) * (above - from[1]) / (to[1] - from[1]) end
		end
		return 0
	end
	local group = head.flame[1].group
	local offsets, small = {}, 0
	for i, ember in ipairs(head.flame) do
		local list, x, y = ember.group.list, ember.points[1][4], ember.points[1][5]
		Check(ember.group.playing and ember.group.looping == "REPEAT" and ember.blend == "ADD", "the fire burns: " .. i)
		local time, orders, fades, length = 0, 0, {}, 0
		for _, animation in ipairs(list) do
			if animation.kind == "Translation" then
				orders, time, length = orders + 1, time + animation.duration, length + math.sqrt(animation.x ^ 2 + animation.y ^ 2)
				Check(animation.order == orders and animation.y > 0, "one piece of the way after the other, upwards")
				x, y = x + animation.x, y + animation.y
				Check(math.abs(x) <= GetHalf(y + 62) + 0.5 and y < -4, "no part of the fire leaves the head: " .. i .. " " .. x .. " " .. y)
			else
				fades[#fades + 1] = animation
			end
		end
		Check(time >= 11 and length / time < 9, "it moves slowly: " .. length / time)
		Check(#fades == 2 and fades[1].order == 1 and fades[1].fromAlpha == 0 and fades[2].order == orders and fades[2].toAlpha == 0, "it is dark where it begins again")
		Check(ember.group.offset < time, "it begins somewhere on its way")
		offsets[ember.group.offset] = true
		if ember:GetWidth() <= 9 then small = small + 1 end
	end
	local different = 0
	for _ in pairs(offsets) do different = different + 1 end
	Check(small >= 50 and different == #head.flame, "it is made of many small parts, each at another place")
	local r, g, b = LUIm:GetAccent()
	Check(head.line.color[1] == r and head.line.color[2] == g and head.line.color[3] == b, "in the accent")
	local on = {}
	for _, switch in ipairs(dock.shown) do on[switch.feature.id] = switch.feature.isOn() end
	local calm = head.glow.color[4]
	ui.Enter(clock)
	Check(head.glow.color[4] > calm and env.GameTooltip:IsOwned(head), "it lights up under the mouse, and the tooltip is below it")
	ui.Leave(clock)
	Check(head.glow.color[4] == calm and not env.GameTooltip:IsShown(), "and calms down")
	if #dock.shown > 0 then
		ui.Click(clock)
		for _, switch in ipairs(dock.shown) do Check(not switch.on, "a click hides everything") end
		Check(head.line.color[4] < 1 and head.flame[1].color[4] < 0.2, "the head is dark then")
		ui.Click(clock)
		Check(head.line.color[4] == 1, "and lit again")
	end

	-- ##### The time #################################################################################################
	local _, _, timeRight, timeTop = Area(clock.time)
	Check(timeTop <= height and timeTop > height - 17, "the time is on the strip")
	Check(Near(timeRight, screen - 12), "at its right end: " .. timeRight)
	local Map, map = LUIm:GetModule("Minimap"), nil
	local getArea = Map.GetArea
	function Map.GetArea() if map then return unpack(map) end end
	for _, case in ipairs({
		{"in the upper right corner", {screen - 258, height - 258, screen - 8, height - 8}, screen - 258},
		{"below the strip", {screen - 258, height - 280, screen - 8, height - 30}, screen},
		{"in another corner", {8, height - 258, 258, height - 8}, screen},
		{"away", nil, screen},
	}) do
		map = case[2]
		LUIm.callbacks:Fire("MinimapChanged")
		_, _, timeRight = Area(clock.time)
		Check(Near(timeRight, case[3] - 12), "the time gives way to the map " .. case[1] .. " only where it has to")
	end
	Map.GetArea = getArea
	Check(select(2, clock.time:GetFont()) == 11, "in small letters")

	-- The line of the experience, with its edge, once covered the upper part of the digits.
	local function GetMiddle(region)
		local _, bottom, _, top = Area(region)
		return height - (bottom + top) / 2
	end
	local function CheckTime(why)
		local _, lineBottom = Area(dock.progress)
		Check(GetMiddle(clock.time) - 11 / 2 >= height - lineBottom + 1, why .. ": the time is below the line of the experience")
		Check(GetMiddle(clock.time) + 11 / 2 <= 17 + 0.01, why .. ": and above the lower edge of the strip")
	end
	CheckTime("closed")
	local canGain = env.GetMaxLevelForPlayerExpansion
	env.GetMaxLevelForPlayerExpansion = function() return 10 end
	dock:RefreshProgress()
	Check(Near(GetMiddle(clock.time), 17 / 2), "without the line the time is in the middle of the strip")
	env.GetMaxLevelForPlayerExpansion = canGain
	dock:RefreshProgress()
	CheckTime("back again")
	settings.progressStyle = "off"
	dock:UpdateProgress()
	Check(Near(GetMiddle(clock.time), 17 / 2), "also when it is turned off")
	settings.progressStyle = "below"
	dock:UpdateProgress()
	CheckTime("turned on")
	Check(clock.time:GetParent() == head and head:GetFrameLevel() > dock.progress.segments[1].marks:GetFrameLevel(), "an open line is behind the time")

	-- ##### Around it ################################################################################################
	local progress = dock.progress
	local first = progress.segments[1]
	local stripLeft, stripBottom, stripRight, stripTop
	local function CheckLine(why)
		stripLeft, stripBottom, stripRight, stripTop = Area(progress)
		local _, _, _, rowTop = Area(frame)
		Check(progress:IsShown() and Near(stripTop, height) and Near(stripLeft, 0) and Near(stripRight, screen), why .. ": the experience is in the edge of the screen, as wide as it")
		Check(stripBottom >= rowTop and height - rowTop < 6 and not first.text:IsShown(), why .. ": it is a thin line, and the buttons are right below it")
		local _, mouseBottom = Area(first)
		Check(mouseBottom < stripBottom and mouseBottom >= rowTop - 0.01, why .. ": the mouse finds it above the buttons")
	end
	CheckLine("below the dock")
	Check(progress:GetFrameLevel() < head:GetFrameLevel(), "and behind the head")
	for _, wanted in ipairs({4, 9, 24}) do
		settings.progressHeight = wanted
		dock:UpdateProgress()
		CheckLine("closed " .. wanted)
		ui.Enter(first)
		local _, openBottom = Area(first)
		Check(height - openBottom >= 7 and height - openBottom <= 11 and first.text:IsShown(), "under the mouse it grows and has a text, but does not reach the icons: " .. wanted)
		Check(env.GameTooltip:IsOwned(head), "the numbers are in the tooltip, below the head")
		Check(first.text:GetRight() < clock:GetLeft() + 38 and first.text:GetLeft() > clock:GetLeft() - 200, "the text is beside the head")
		ui.Leave(first)
		ui.Update(0)
		CheckLine("closed again " .. wanted)
		Check(not env.GameTooltip:IsShown(), "without the tooltip")
		ui.Enter(clock)
		dock:RefreshProgress()
		Check(env.GameTooltip:IsOwned(head) and env.GameTooltip:IsShown(), "new experience leaves the tooltip of the head alone")
		ui.Leave(clock)
	end
	settings.progressHeight = 9
	settings.progressStyle = "inside"
	dock:UpdateProgress()
	CheckLine("in the dock")
	settings.progressStyle = "off"
	dock:UpdateProgress()
	Check(not progress:IsShown(), "it can be turned off")
	settings.progressStyle = "below"
	dock:UpdateProgress()
	local experience = env.GetMaxLevelForPlayerExpansion
	local rowBefore = select(4, Area(frame))
	env.GetMaxLevelForPlayerExpansion = function() return 10 end
	dock:RefreshProgress()
	Check(not progress:IsShown() and Near(select(4, Area(frame)), rowBefore), "at the highest level there is none, and nothing moves")
	env.GetMaxLevelForPlayerExpansion = experience
	dock:RefreshProgress()
	CheckLine("after that")

	dock:SetBarTo(2, "dock")
	local bar = dock.bars[2]
	local _, _, _, barTop = Area(bar)
	Check(bar:IsShown() and barTop <= height - 64, "a bar that follows the dock is below the head")
	local _, _, _, top = Area(game.objectives)
	local _, barBottom = Area(bar)
	Check(top <= barBottom, "and the objectives of the game below that: " .. top .. " " .. barBottom)
	dock:SetBarTo(2, "top")
	Check(not bar.backdrop:IsShown(), "a line at the top is the strip itself")
	local rowLeft, _, rowRight = Area(frame)
	for _, cell in ipairs(bar.cells) do
		local _, _, _, cellTop = Area(cell)
		Check(height - cellTop >= 3 - 0.01, "its entries leave the line of the experience free")
		local from, _, to = Area(cell)
		Check(to <= rowLeft or from >= rowRight, "its entries are beside the bar")
		Check(to <= rowLeft or to <= clock.time:GetLeft(), "and beside the time")
	end
	dock:SetBarTo(2, "below")
	_, _, _, top = Area(game.objectives)
	Check(top <= height - 64 and top < objectivesTop, "the objectives of the game are below the head")

	-- ##### Corners ##################################################################################################
	local corners = arrow.corners
	Check(corners and corners:IsShown() and #corners.sides == 4, "lines in the corners")
	for _, scale in ipairs({1, 0.5, 2, 1.2}) do
		settings.scale = scale
		dock:Update()
		CheckArrow("scale " .. scale)
		local _, _, right = Area(arrow.sides[1].fill.rise)
		Check(right <= screen + 0.01, "it fits on the screen")
		-- The line begins with a whole pixel, so everything can be moved by half of one.
		local pixel = env.UIParent:GetHeight() / select(2, env.GetPhysicalScreenSize())
		local hookLeft, hookBottom = Area(corners.sides[1].hook)
		local uprightLeft, uprightBottom, _, uprightTop = Area(corners.sides[1].upright)
		local _, _, _, bendTop = Area(corners.sides[1].bend)
		Check(math.abs(hookLeft) <= pixel / 2 + 0.01 and Near(uprightLeft, hookLeft) and Near(hookBottom, uprightTop) and Near(uprightBottom, bendTop) and math.abs(hookBottom - 192) <= pixel / 2 + 0.01,
			"the lines have one size and no gaps")
		local start = (hookLeft + 17.25) / pixel
		Check(Near(start, math.floor(start + 0.5)), "and are sharp: " .. start)
		Check(corners.sides[1].hook.snap == false and arrow.sides[1].line.tip.snap == false, "the client does not move the pieces one by one")
		local _, _, tail = Area(corners.sides[1].tail)
		local other = Area(corners.sides[3].tail)
		Check(tail <= other + 0.01, "and do not meet")
	end
	settings.scale = 1
	settings.corners = false
	dock:Update()
	Check(not corners:IsShown() and arrow:IsShown(), "without them")
	settings.corners = true
	dock:Update()

	-- ##### Settings #################################################################################################
	settings.opacity = 0
	dock:Update()
	Check(arrow.sides[1].fill.tip.color[4] == 0 and arrow.sides[1].line.tip.color[4] == 1, "without a background only the line is left")
	settings.opacity = 0.92
	local areas = 0
	dock.info.getAreas(function(_, left, bottom, right, areaTop)
		areas = areas + 1
		Check(left < right and bottom < areaTop and left >= -0.01 and right <= screen + 0.01, "what it needs on the screen")
	end, settings)
	Check(areas >= 2, "the bar and the head")

	-- ##### Changing the shape #######################################################################################
	StartCombat(game)
	SetShape(game, dock, "bar")
	Check(dock:IsArrow() and arrow:IsShown(), "in a fight it keeps its shape")
	EndCombat(game)
	Check(not dock:IsArrow() and not arrow:IsShown() and not head:IsShown() and not group.playing, "until the end of it; the flame is out")
	Check(frame.backdrop:IsShown() and clock.tint:IsShown() and Near(frame:GetWidth(), barWidth) and Near(clock:GetWidth(), 66), "it is a bar again")
	Check(Near((clock.time:GetLeft() + clock.time:GetRight()) / 2, clock:GetLeft() + 33) and select(2, clock.time:GetFont()) > 11, "with its clock")
	Check(clock.time:GetParent() == clock, "which has its time back")
	Check(clock.hitRect[3] == 0 and clock.hitRect[4] == 0, "that is as large as it looks")
	_, _, _, stripTop = Area(progress)
	local _, rowBottom = Area(frame)
	Check(stripTop < rowBottom, "and the experience below it")
	Check(Near(game.objectives:GetTop(), objectivesTop), "the objectives are where they were")
	Check(Near(select(4, Area(frame)), height - 200) and dock.overlay:IsShown(), "at its saved place, and it can be dragged")

	SetShape(game, dock, "arrow")
	Check(group.playing and arrow == dock.arrow, "and back, with the same frames")
	dock:SetEnabled(false)
	ui.Update(0)
	Check(not arrow:IsVisible() and not corners:IsVisible() and not group.playing, "the module off: nothing is left")
	Check(Near(game.objectives:GetTop(), objectivesTop), "and nobody has to give way")
	dock:SetEnabled(true)
	ui.Update(0)
	Check(arrow:IsVisible() and corners:IsVisible() and group.playing, "and on again")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

-- ##### A login in a fight ###########################################################################################
do
	local saved = {profileKeys = {}, profiles = {Default = {}}, namespaces = {Dock = {profiles = {Default = {shape = "arrow"}}}}}
	local game = Load({forever = true, savedVariables = saved})
	game.ui.combat = true
	game.Login()
	game.ui.Update(0)
	local dock = game.LUIm:GetModule("Dock")
	Check(dock:IsArrow() and dock.arrow:IsVisible() and dock.clock.time:GetText(), "the arrow is there at once")
	EndCombat(game)
	Check(#game.ui.errors == 0, "and after the fight: " .. tostring(game.ui.errors[1]))
end

-- ##### Textures #####################################################################################################
for name, size in pairs({tipfill = 128, tipline = 256, endfill = 64, endline = 128, headfill = 128, headline = 256, headglow = 128, spark = 32, wisp = 64, cornerfill = 512, cornerline = 512}) do
	local file = assert(io.open("media/dock/" .. name .. ".tga", "rb"), name)
	local data = file:read("*a")
	file:close()
	Check(data:byte(3) == 2 and data:byte(17) == 32 and #data == 18 + size * size * 4, name .. " is an uncompressed TGA with alpha and has its size")
end

print("Dock arrow checks passed: " .. passed)
