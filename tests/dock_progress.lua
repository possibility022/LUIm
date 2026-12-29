-- Run from the repository root with Lua 5.1: the bars for experience, reputation and honor of the dock.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Load = dofile("tests/fixtures/addon.lua")

local function Near(a, b) return math.abs(a - b) < 0.001 end
local function Is(region, left, bottom, width, height)
	return Near(region:GetLeft(), left) and Near(region:GetBottom(), bottom) and Near(region:GetWidth(), width) and Near(region:GetHeight(), height)
end

-- What the client knows about the character. Tests change it and fire the event the game would.
local function Client(game)
	local env = game.env
	local client = {level = 30, xp = 620, xpMax = 1000, rested = 200, honor = 450, honorMax = 1000, unknown = {},
		faction = {factionID = 72, name = "Stormwind", reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000, currentStanding = 5700}}
	env.UnitLevel = function() return client.level end
	env.UnitXP = function() return client.xp end
	env.UnitXPMax = function() return client.xpMax end
	env.GetXPExhaustion = function() return client.rested end
	env.IsXPUserDisabled = function() return client.xpOff == true end
	env.GameRulesUtil = {CanShowExperienceBar = function() return client.level < 60 and not client.xpOff end}
	env.UnitHonor = function() return client.honor end
	env.UnitHonorMax = function() return client.honorMax end
	env.UnitHonorLevel = function() return 12 end
	env.IsWatchingHonorAsXP = function() return client.watchHonor == true end
	env.C_PvP = {IsActiveBattlefield = function() return client.battleground == true end}
	env.IsInActiveWorldPVP = function() return client.worldPvP == true end
	env.C_Reputation = {
		GetWatchedFactionData = function() return client.faction end,
		IsFactionParagonForCurrentPlayer = function() return client.paragon ~= nil end,
		GetFactionParagonInfo = function() return client.paragon.value, client.paragon.threshold, 1, client.paragon.pending end,
		IsMajorFaction = function() return client.renown ~= nil end,
	}
	env.C_MajorFactions = {GetMajorFactionData = function() return client.renown end}
	env.C_GossipInfo = {GetFriendshipReputation = function() return client.friend or {friendshipFactionID = 0} end}
	env.C_EventUtils = {IsEventValid = function(event) return not client.unknown[event] end}
	env.FACTION_STANDING_LABEL5, env.FACTION_STANDING_LABEL8 = "Friendly", "Exalted"
	local manager = env.CreateFrame("Frame", "StatusTrackingBarManager", env.UIParent)
	manager:SetPoint("BOTTOM", env.UIParent, "BOTTOM", 0, 0)
	manager:SetSize(500, 20)
	return client
end

local function Start(options)
	local game = Load(options)
	local client = Client(game)
	client.unknown.UPDATE_BATTLEFIELD_STATUS = options.unknown
	game.Login()
	game.ui.Update(0)
	return game, game.LUIm:GetModule("Dock"), client
end

local function Segments(dock) return dock.progress.segments[1], dock.progress.segments[2] end
local function Shown(dock)
	if not dock.progress or not dock.progress:IsVisible() then return 0 end
	local one, two = Segments(dock)
	return (one:IsShown() and 1 or 0) + (two:IsShown() and 1 or 0)
end
local function Titles(dock)
	local list = {}
	for _, segment in ipairs(dock.progress.segments) do
		if segment:IsShown() and dock.progress:IsShown() then list[#list + 1] = segment.info.title end
	end
	return table.concat(list, "+")
end
-- Whether 19 marks divide a bar into 20 equal parts, over its whole height.
local function HasMarks(segment)
	local marks, track = segment.marks, segment.track
	if not marks:IsVisible() or #marks ~= 19 then return false end
	for i, mark in ipairs(marks) do
		local x = track:GetLeft() + track:GetWidth() * i / 20
		if math.abs(mark.dark:GetLeft() - x) > 1 or not Near(mark.dark:GetTop(), track:GetTop()) or not Near(mark.dark:GetBottom(), track:GetBottom()) then return false end
	end
	return marks:GetFrameLevel() > segment.fill:GetFrameLevel() and marks:GetFrameLevel() < segment.text:GetParent():GetFrameLevel()
end
local function Value(bar) return bar.value, bar.low, bar.high end

-- The strip and its bars where the style says: `count` bars, the split at the middle.
local function CheckGeometry(dock, style, count, why)
	local frame, strip, scale = dock.frame, dock.progress, dock.frame:GetScale()
	local left, width, bottom = frame:GetLeft(), frame:GetWidth(), frame:GetBottom()
	local middle = left + width / 2
	local inside = style == "inside"
	local height, top = inside and 4 or 9, inside and bottom or bottom - 4
	Check(Shown(dock) == count, why .. ": as many bars: " .. Shown(dock))
	Check(Is(strip, left, top - height, width, height), why .. ": the strip is as wide as the dock and where it belongs")
	Check(strip:GetEffectiveScale() == frame:GetEffectiveScale() and scale == frame:GetScale(), why .. ": it follows the scale")
	local one, two = Segments(dock)
	local line, fillTop = inside and 3 or 9, inside and top - 1 or top
	for i = 1, count do
		local segment = i == 1 and one or two
		local from = count == 1 and left or i == 1 and left or middle + 1
		local length = count == 1 and width or width / 2 - 1
		for _, part in ipairs({segment.track, segment.fill}) do
			Check(Is(part, from, fillTop - line, length, line), why .. ": bar " .. i .. " in its half, " .. part:GetLeft() .. " " .. part:GetWidth())
		end
		Check(segment.fill.reverseFill == (count == 2 and i == 1), why .. ": the left of two grows to the left")
		Check(segment.rested.reverseFill == segment.fill.reverseFill, why .. ": and so does its rested part")
		Check(segment.text:IsShown() == not inside, why .. ": text only below")
		Check(segment.marks:IsShown() == not inside and (inside or HasMarks(segment)), why .. ": divided into parts only below")
		if inside then
			Check(Near(segment:GetTop(), fillTop) and Near(segment:GetHeight(), 7), why .. ": the mouse finds it a bit below the line")
			Check(segment:GetTop() <= bottom, why .. ": and not above, where the buttons are")
		end
	end
end

for _, forever in ipairs({false, true}) do
	local game, dock, client = Start({forever = forever})
	local LUIm, ui, env = game.LUIm, game.ui, game.env
	local manager = env.StatusTrackingBarManager
	local function Fire(event, ...)
		ui.Fire(event, ...)
		ui.Update(0)
	end

	-- ##### Below the dock ###########################################################################################
	Check(dock.db.profile.progressStyle == "below" and dock.db.profile.hideGameBars, "the defaults")
	Check(env.LUImDockProgress == dock.progress and dock.progress:GetParent() == dock.frame, "an own child of the bar")
	CheckGeometry(dock, "below", 2, "experience and reputation")
	Check(Titles(dock) == "Experience+Stormwind", "experience on the left")
	local one, two = Segments(dock)
	Check(one.text:GetText() == "XP 62%" and two.text:GetText() == "Stormwind 45%", "short texts: " .. one.text:GetText() .. " " .. two.text:GetText())
	local _, size, flags = one.text:GetFont()
	Check(size >= 8 and size <= 9 and flags == "OUTLINE", "small, with an outline")
	local r, g, b = LUIm:GetColor("Experience")
	Check(one.fill.barColor[1] == r and one.fill.barColor[2] == g and one.fill.barColor[3] == b, "the color of experience")
	Check(two.fill.barColor[2] == select(2, LUIm:GetColor("Standing5")), "and the one of the standing")
	Check(Value(one.fill) == 620 and select(3, Value(one.fill)) == 1000, "the values of experience")
	Check(two.fill.value == 5700 and two.fill.low == 3000 and two.fill.high == 9000, "and of the standing")
	Check(one.rested:IsShown() and one.rested.value == 820 and one.rested.barColor[4] < 0.5, "rested, dimmed")
	Check(one.rested:GetFrameLevel() < one.fill:GetFrameLevel(), "behind the fill")
	Check(not two.rested:IsShown(), "only experience has it")
	client.rested = 5000
	Fire("UPDATE_EXHAUSTION")
	Check(one.rested.value == 1000, "which ends with the bar")
	client.rested = nil
	Fire("UPDATE_EXHAUSTION")
	Check(not one.rested:IsShown(), "none without rest")
	client.rested = 200
	Fire("UPDATE_EXHAUSTION")

	-- Colors can be changed.
	LUIm:SetColor("Experience", 0.1, 0.2, 0.3)
	Check(one.fill.barColor[1] == 0.1 and one.rested.barColor[2] == 0.2, "a new color at once")
	LUIm:SetColor("Honor", 0.4, 0.5, 0.6)

	-- Tooltips.
	ui.Enter(one)
	local lines = env.GameTooltip.lines
	Check(lines[1] == "Experience" and lines[2] == "Level 30" and lines[3] == "620 / 1000 (62%)" and lines[4] == "Rested: 200 (20%)",
		"all about experience: " .. table.concat(lines, ", "))
	client.xp = 700
	Fire("PLAYER_XP_UPDATE", "player")
	Check(env.GameTooltip.lines[3] == "700 / 1000 (70%)" and #env.GameTooltip.lines == 4, "kept up to date")
	ui.Leave(one)
	Check(not env.GameTooltip.shown, "gone with the mouse")
	ui.Enter(two)
	lines = env.GameTooltip.lines
	Check(lines[1] == "Stormwind" and lines[2] == "Friendly" and lines[3] == "2700 / 6000 (45%)" and not lines[4], "all about the faction")
	ui.Leave(two)
	client.xp = 620

	-- ##### Priority #################################################################################################
	client.faction = nil
	Fire("UPDATE_FACTION")
	CheckGeometry(dock, "below", 1, "no watched faction")
	Check(Titles(dock) == "Experience" and dock.progress.segments[1].text:GetText() == "XP 62%", "experience alone")
	client.faction = {factionID = 0, name = ""}
	Fire("UPDATE_FACTION")
	Check(Shown(dock) == 1, "an empty one is none")
	client.faction = {factionID = 72, name = "Stormwind", reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000, currentStanding = 5700}
	client.battleground = true
	Fire("ZONE_CHANGED_NEW_AREA")
	Check(Titles(dock) == "Experience+Honor", "on a battleground honor goes before reputation: " .. Titles(dock))
	Check(two.text:GetText() == "Honor 45%" and two.fill.barColor[1] == 0.4 and two.fill.value == 450, "with its color")
	ui.Enter(two)
	Check(env.GameTooltip.lines[2] == "Honor level 12", "and its level")
	ui.Leave(two)
	client.level = 60
	Fire("PLAYER_LEVEL_CHANGED")
	Check(Titles(dock) == "Honor+Stormwind", "at the highest level honor is on the left")
	CheckGeometry(dock, "below", 2, "honor and reputation")
	client.battleground = false
	Fire("UPDATE_BATTLEFIELD_STATUS", 1)
	Check(Titles(dock) == "Stormwind", "reputation returns after the battleground")
	CheckGeometry(dock, "below", 1, "reputation alone")
	client.worldPvP = true
	Fire("ZONE_CHANGED")
	Check(Titles(dock) == "Honor+Stormwind", "open PvP")
	client.worldPvP = false
	client.watchHonor = true
	Fire("CVAR_UPDATE", "showHonorAsExperience", "1")
	Check(Titles(dock) == "Honor+Stormwind", "honor the player watches")
	client.honorMax = 0
	Fire("HONOR_XP_UPDATE", "player")
	Check(Titles(dock) == "Stormwind", "not without a positive maximum")
	client.honorMax, client.watchHonor = 1000, false
	Fire("CVAR_UPDATE", "showHonorAsExperience", "0")

	client.faction = nil
	Fire("UPDATE_FACTION")
	Check(Shown(dock) == 0 and not dock.progress:IsShown(), "nothing to show: no bar at all")
	client.level = 30
	client.xpOff = true
	Fire("DISABLE_XP_GAIN")
	Check(Shown(dock) == 0, "none with experience turned off")
	client.xpOff = false
	Fire("ENABLE_XP_GAIN")
	Check(Titles(dock) == "Experience", "and back")
	local can = env.GameRulesUtil
	env.GameRulesUtil = nil
	client.level = 60
	Fire("PLAYER_MAX_LEVEL_UPDATE")
	Check(Shown(dock) == 0, "without the game's check the level decides")
	env.GameRulesUtil = can

	-- ##### Standings ################################################################################################
	local function Faction(data)
		data.factionID, data.name = data.factionID or 72, data.name or "Stormwind"
		data.reaction = data.reaction or 5
		data.currentReactionThreshold = data.currentReactionThreshold or 3000
		data.nextReactionThreshold = data.nextReactionThreshold or 9000
		data.currentStanding = data.currentStanding or 5700
		client.faction = data
		Fire("UPDATE_FACTION")
		return dock.progress.segments[1]
	end
	local function Tooltip(segment)
		ui.Enter(segment)
		local text = table.concat(env.GameTooltip.lines, ", ")
		ui.Leave(segment)
		return text
	end
	local segment = Faction({reaction = 8, currentReactionThreshold = 42000, nextReactionThreshold = 42000, currentStanding = 42000})
	Check(segment.fill.value == 1 and segment.fill.high == 1 and segment.text:GetText() == "Stormwind 100%", "the highest standing is full")
	Check(Tooltip(segment) == "Stormwind, Exalted, 100%", Tooltip(segment))
	client.friend = {friendshipFactionID = 5, reaction = "Buddy", standing = 150, reactionThreshold = 100, nextThreshold = 300}
	segment = Faction({reaction = 4})
	Check(segment.text:GetText() == "Stormwind 25%" and Tooltip(segment) == "Stormwind, Buddy, 50 / 200 (25%)", "a friendship")
	Check(segment.fill.barColor[2] == select(2, LUIm:GetColor("Standing5")), "friendly, as in the game")
	client.friend.nextThreshold = nil
	segment = Faction({})
	Check(segment.text:GetText() == "Stormwind 100%", "the best friend")
	client.friend = nil
	client.renown = {renownLevel = 5, maxLevel = 20, renownReputationEarned = 500, renownLevelThreshold = 2500}
	segment = Faction({})
	Check(Tooltip(segment) == "Stormwind, Renown 5, 500 / 2500 (20%)", "renown: " .. Tooltip(segment))
	client.renown.renownLevel = 20
	segment = Faction({})
	Check(Tooltip(segment) == "Stormwind, Renown 20, 100%", "the last renown")
	client.paragon = {value = 23000, threshold = 10000}
	segment = Faction({})
	Check(Tooltip(segment) == "Stormwind, Paragon, 3000 / 10000 (30%)", "paragon counts on: " .. Tooltip(segment))
	client.paragon.pending = true
	segment = Faction({})
	Check(segment.fill.value == 10000 and segment.text:GetText() == "Stormwind 100%", "a waiting reward keeps it full")
	Check(Tooltip(segment):find("reward"), "and says so")
	client.paragon, client.renown = nil, nil

	-- A client without the newer kinds of reputation.
	local reputation, gossip, majors = env.C_Reputation, env.C_GossipInfo, env.C_MajorFactions
	env.C_Reputation = {GetWatchedFactionData = reputation.GetWatchedFactionData}
	env.C_GossipInfo, env.C_MajorFactions = nil, nil
	segment = Faction({})
	Check(segment.text:GetText() == "Stormwind 45%", "plain standings need nothing else")
	env.C_Reputation, env.C_GossipInfo, env.C_MajorFactions = reputation, gossip, majors

	-- A long name stays on its bar.
	client.level = 30
	segment = Faction({name = string.rep("A very long name ", 10)})
	local _, right = Segments(dock)
	Check(right.text:GetLeft() >= right:GetLeft() and right.text:GetRight() <= right:GetRight(), "cut off at the bar")
	Faction({})

	-- ##### Secret values ############################################################################################
	local secret = game.SECRET
	client.xp, client.xpMax, client.rested = secret, secret, secret
	client.honor, client.honorMax, client.battleground = secret, secret, true
	Fire("PLAYER_XP_UPDATE", "player")
	one, two = Segments(dock)
	Check(Shown(dock) == 2 and one.fill.value == secret and one.fill.high == secret and two.fill.value == secret, "secrets are passed on")
	Check(one.text:GetText() == "XP" and two.text:GetText() == "Honor" and not one.rested:IsShown(), "without percent and rested")
	Check(Tooltip(one) == "Experience, Level 30", "nor numbers: " .. Tooltip(one))
	client.battleground = false
	Faction({factionID = secret, reaction = secret, currentStanding = secret, currentReactionThreshold = secret, nextReactionThreshold = secret})
	one, two = Segments(dock)
	Check(two.fill.value == secret and two.text:GetText() == "Stormwind", "a secret faction too")
	client.level, client.xp, client.xpMax, client.rested, client.honor, client.honorMax = 30, 620, 1000, 200, 450, 1000
	Faction({})
	Check(#ui.errors == 0, "no errors with secrets: " .. tostring(ui.errors[1]))

	-- ##### In the dock ##############################################################################################
	local section = dock:CreateSections()[3]
	local row = section.rows[1]
	Check(section.title == "Progress bars" and row.name == "Place" and not section.fold() and section.note() == nil, "the section is open")
	Check(row.kind == "dropdown" and row.items[1].text == "Below the dock" and row.items[2].text == "In the dock" and row.items[3].text == "Off", "the names")
	row.set("inside")
	ui.Update(0)
	CheckGeometry(dock, "inside", 2, "inside, two")
	one = Segments(dock)
	ui.Enter(one)
	Check(env.GameTooltip.lines[1] == "Experience", "a tooltip inside too")
	-- Under the mouse the line is as high as a strip.
	local function IsOpen(height, why)
		local strip, first, second = dock.progress, Segments(dock)
		Check(Near(strip:GetHeight(), height + 1), why .. ": open, " .. strip:GetHeight())
		for _, bar in ipairs({first, second}) do
			Check(Near(bar:GetHeight(), height) and Near(bar.fill:GetHeight(), height) and Near(bar.track:GetHeight(), height), why .. ": both bars are higher")
			Check(bar.text:IsShown() and HasMarks(bar), why .. ": with text and parts")
		end
	end
	local below = dock.bars[2]:GetTop()
	IsOpen(9, "under the mouse")
	Check(Near(dock.progress:GetTop(), dock.frame:GetBottom()), "it grows downwards")
	ui.Leave(one)
	ui.Enter(dock.progress) -- the gap between the two
	ui.Leave(dock.progress)
	ui.Enter(select(2, Segments(dock)))
	ui.Update(0)
	IsOpen(9, "from one bar to the other")
	Fire("PLAYER_XP_UPDATE", "player")
	IsOpen(9, "after an event")
	dock:Update()
	ui.Update(0)
	IsOpen(9, "after an update")
	Check(Near(dock.bars[2]:GetTop(), below), "the bar below stays where it is")
	ui.Leave(select(2, Segments(dock)))
	ui.Update(0)
	CheckGeometry(dock, "inside", 2, "closed without the mouse")
	dock.db.profile.progressHeight = 4
	ui.Enter(one)
	IsOpen(7, "never lower than what the mouse finds")
	-- At the bottom of the screen there is no room below.
	dock.db.profile.progressHeight, dock.db.profile.y = 20, -5000
	dock:Update()
	ui.Update(0)
	IsOpen(20, "at the bottom")
	Check(Near(dock.progress:GetBottom(), 0), "it stays on the screen: " .. dock.progress:GetBottom())
	ui.Leave(one)
	ui.Update(0)
	Check(Near(dock.progress:GetTop(), dock.frame:GetBottom()), "and goes back below the cells")
	dock.db.profile.progressHeight, dock.db.profile.y = 9, -6
	dock:Update()
	-- In combat too.
	ui.combat = true
	ui.Enter(one)
	IsOpen(9, "in combat")
	-- Turned off under the mouse, it is closed when it comes back.
	row.set("off")
	row.set("inside")
	ui.combat = false
	game.EndCombat()
	ui.Update(0)
	CheckGeometry(dock, "inside", 2, "back from off")
	ui.Leave(one)
	client.faction = nil
	Fire("UPDATE_FACTION")
	CheckGeometry(dock, "inside", 1, "inside, one")
	Faction({})
	-- The buttons of the dock keep working.
	for _, switch in ipairs(dock.shown) do
		Check(one:GetFrameLevel() > switch.glow:GetFrameLevel(), "above the glow of the switches")
	end
	Check(#dock.shown > 0 and not dock.progress.outline[1]:IsShown(), "and no line of its own covers theirs")
	local clock = dock.clock
	Check(one:GetTop() <= clock:GetBottom(), "the bars are below the cells")

	-- Scale and place.
	dock.db.profile.scale = 1.5
	dock:Update()
	ui.Update(0)
	CheckGeometry(dock, "inside", 2, "scaled")
	dock.db.profile.y = -5000
	dock:Update()
	Check(Near(dock.progress:GetBottom(), 0), "the line stays on the screen: " .. dock.progress:GetBottom())
	row.set("below")
	Check(Near(dock.progress:GetBottom(), 0), "the strip too: " .. dock.progress:GetBottom())
	dock.db.profile.scale, dock.db.profile.y = 1, -6
	dock:Update()

	-- In combat the bars keep up.
	ui.Fire("PLAYER_REGEN_DISABLED")
	ui.combat = true
	client.xp = 900
	Fire("PLAYER_XP_UPDATE", "player")
	one = Segments(dock)
	Check(one.fill.value == 900, "updated in combat")
	client.xp = 620
	game.EndCombat()
	ui.Update(0)

	-- ##### Off ######################################################################################################
	Check(not manager:IsShown(), "the bars of the game are hidden")
	row.set("off")
	ui.Update(0)
	Check(Shown(dock) == 0 and not dock.progress.events, "off: nothing shown, nothing listened to")
	Check(manager:IsShown(), "the game's bars are back")
	Fire("PLAYER_XP_UPDATE", "player")
	Check(Shown(dock) == 0, "and stays off")
	dock:Update()
	ui.Update(0)
	Check(not dock.progress.events and manager:IsShown(), "also after an update")
	row.set("below")
	ui.Update(0)
	CheckGeometry(dock, "below", 2, "on again")
	Check(not manager:IsShown() and dock.progress.events.PLAYER_XP_UPDATE, "with events")

	-- ##### The bars of the game #####################################################################################
	local hide
	for _, other in ipairs(section.rows) do if other.name == "Hide the game's bars" then hide = other end end
	hide.set(false)
	ui.Update(0)
	Check(manager:IsShown(), "the option brings them back")
	ui.combat = true
	hide.set(true)
	ui.Update(0)
	Check(manager:IsShown(), "not in combat")
	game.EndCombat()
	ui.Update(0)
	Check(not manager:IsShown(), "but afterwards")
	manager:Show() -- by another addon
	Fire("PLAYER_ENTERING_WORLD")
	Check(not manager:IsShown(), "hidden again after a loading screen")
	ui.combat = true
	row.set("off")
	ui.Update(0)
	Check(not manager:IsShown(), "back only after the fight")
	game.EndCombat()
	ui.Update(0)
	Check(manager:IsShown(), "there")
	manager:Hide()
	row.set("below")
	ui.Update(0)
	row.set("off")
	ui.Update(0)
	Check(not manager:IsShown(), "what somebody else hid stays hidden")
	manager:Show()
	row.set("below")
	ui.Update(0)

	-- ##### Module and profiles ######################################################################################
	dock:SetEnabled(false)
	ui.Update(0)
	Check(not dock.progress:IsVisible() and not dock.progress.events and manager:IsShown(), "without the dock nothing is left")
	Fire("PLAYER_XP_UPDATE", "player")
	dock:SetEnabled(true)
	ui.Update(0)
	CheckGeometry(dock, "below", 2, "the dock again")
	Check(not manager:IsShown(), "and the game's bars go")

	dock.db.profile.progressStyle = "inside"
	dock:Update()
	LUIm.db:SetProfile("Other")
	ui.Update(0)
	CheckGeometry(dock, "below", 2, "a new profile has the defaults")
	LUIm.db:SetProfile("Default")
	ui.Update(0)
	CheckGeometry(dock, "inside", 2, "and the old one its style")
	LUIm.db:SetProfile("Other")
	dock.db.profile.progressStyle, dock.db.profile.hideGameBars = "off", true
	dock:Update()
	LUIm.db:SetProfile("Default")
	ui.Update(0)
	Check(dock.progress.events and not manager:IsShown(), "from off to on by the profile")
	LUIm.db:SetProfile("Other")
	ui.Update(0)
	Check(not dock.progress.events and manager:IsShown(), "and back")

	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

-- ##### What is shown, and how #######################################################################################
do
	local game, dock, client = Start({})
	local ui, LUIm = game.ui, game.LUIm
	local rows = {}
	for _, section in ipairs(dock:CreateSections()) do
		if section.title == "Progress bars" then
			for _, row in ipairs(section.rows) do rows[row.name] = row end
		end
	end
	local one, two = Segments(dock)
	local function HasColor(segment, r, g, b) local color = segment.fill.barColor return Near(color[1], r) and Near(color[2], g) and Near(color[3], b) end

	-- The color of experience.
	Check(HasColor(one, LUIm:GetColor("Experience")), "its own color by default")
	rows["Color of experience"].set("accent")
	Check(HasColor(one, LUIm:GetAccent()) and HasColor(two, LUIm:GetColor("Standing5")), "or the accent, and only for experience")
	LUIm:SetAccentCustom(true)
	LUIm:SetAccentColor(0.9, 0.1, 0.2)
	Check(HasColor(one, 0.9, 0.1, 0.2) and Near(one.rested.barColor[1], 0.9), "which it follows, with the rested part")
	LUIm:SetColor("Experience", 0.1, 0.2, 0.3)
	Check(HasColor(one, 0.9, 0.1, 0.2), "its own color does not matter then")
	rows["Color of experience"].set("own")
	Check(HasColor(one, 0.1, 0.2, 0.3), "but again afterwards")

	-- Which bars.
	client.battleground = true
	ui.Fire("UPDATE_BATTLEFIELD_STATUS")
	ui.Update(0)
	Check(Titles(dock) == "Experience+Honor", "two of three: " .. Titles(dock))
	rows["Honor"].set(false)
	ui.Update(0)
	Check(Titles(dock) == "Experience+Stormwind", "without honor there is room for the reputation: " .. Titles(dock))
	rows["Experience"].set(false)
	ui.Update(0)
	Check(Titles(dock) == "Stormwind" and Shown(dock) == 1 and rows["Color of experience"].disabled(), "one alone: " .. Titles(dock))
	rows["Reputation"].set(false)
	ui.Update(0)
	Check(Shown(dock) == 0 and #ui.errors == 0, "or none")
	for _, name in ipairs({"Height", "Text", "Font size", "Hide the game's bars"}) do Check(rows[name].disabled(), "then this does nothing: " .. name) end
	Check(game.env.StatusTrackingBarManager:IsShown(), "then the game shows its own")
	for _, name in ipairs({"Honor", "Experience", "Reputation"}) do rows[name].set(true) end
	client.battleground = nil
	ui.Fire("UPDATE_BATTLEFIELD_STATUS")
	ui.Update(0)
	Check(Titles(dock) == "Experience+Stormwind" and not game.env.StatusTrackingBarManager:IsShown(), "all again")
	for _, name in ipairs({"Height", "Text", "Font size", "Hide the game's bars"}) do Check(not rows[name].disabled(), "and it can be changed: " .. name) end

	-- Height and text.
	local function Size(segment) return select(2, segment.text:GetFont()) end
	Check(rows["Height"].get() == 9 and Size(one) == 8, "as before by default")
	rows["Height"].set(24)
	rows["Font size"].set(16)
	Check(Near(dock.progress:GetHeight(), 24) and Near(one.fill:GetHeight(), 24) and Near(two.track:GetHeight(), 24) and Size(one) == 16, "the largest")
	Check(dock:GetProgressDepth() == 28, "the dock keeps the room for it")
	rows["Height"].set(10)
	Check(Size(one) == 10, "a text is never higher than its bar")
	rows["Height"].set(4)
	Check(Near(dock.progress:GetHeight(), 4) and not one.text:IsShown() and rows["Font size"].disabled(), "the lowest has no text")
	rows["Height"].set(9)
	rows["Text"].set("numbers")
	Check(one.text:GetText():find("^XP 620 / 1.?000$") and two.text:GetText():find("^Stormwind 2.?700 / 6.?000$"), "numbers: " .. one.text:GetText() .. ", " .. two.text:GetText())
	rows["Text"].set("none")
	Check(not one.text:IsShown() and rows["Font size"].disabled(), "no text")
	rows["Text"].set("percent")
	Check(one.text:IsShown() and one.text:GetText() == "XP 62%", "percent again")
	rows["Place"].set("inside")
	rows["Height"].set(20)
	Check(Near(dock.progress:GetHeight(), 4) and not rows["Height"].disabled() and not rows["Text"].disabled(), "the line on the dock has its own height until the mouse is on it")

	ui.Enter(one)
	Check(Near(one.fill:GetHeight(), 20), "then the one of the settings")
	rows["Height"].set(24)
	Check(Near(one.fill:GetHeight(), 24), "which follows them at once")
	rows["Height"].set(20)
	ui.Leave(one)
	ui.Update(0)

	-- The marks follow the width of the dock.
	rows["Place"].set("below")
	local width = one:GetWidth()
	dock.db.profile.switchNames = false
	dock:Update()
	Check(one:GetWidth() < width and HasMarks(one) and HasMarks(two), "the parts of a narrower dock")
	dock.db.profile.switchNames = true
	dock:Update()
	Check(Near(one:GetWidth(), width) and HasMarks(one), "and of a wide one")
	rows["Place"].set("inside")

	-- Another profile, and the module off.
	LUIm.db:SetProfile("Other")
	ui.Update(0)
	CheckGeometry(dock, "below", 2, "another profile")
	LUIm.db:SetProfile("Default")
	rows["Place"].set("below")
	ui.Update(0)
	Check(Near(dock.progress:GetHeight(), 20), "the first one kept its height")
	dock:SetEnabled(false)
	for name, value in pairs({["Height"] = 12, ["Text"] = "numbers", ["Honor"] = false, ["Color of experience"] = "accent"}) do rows[name].set(value) end
	Check(not dock.progress:IsVisible(), "the settings do not bring it back")
	dock:SetEnabled(true)
	ui.Update(0)
	Check(Near(dock.progress:GetHeight(), 12) and HasColor(one, 0.9, 0.1, 0.2) and #ui.errors == 0, "they count later: " .. tostring(ui.errors[1]))
end

-- An event the client does not know is left out.
local _, dock = Start({unknown = true})
Check(dock.progress.events.PLAYER_XP_UPDATE and not dock.progress.events.UPDATE_BATTLEFIELD_STATUS, "unknown events are not registered")

print("Dock progress checks passed: " .. passed)
