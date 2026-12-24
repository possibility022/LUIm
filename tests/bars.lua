-- Run from the repository root with Lua 5.1: the arrangements of the bars of Bartender4 in the installer. Bartender4 is a stand-in that puts
-- buttons on the screen; where they are is compared with the real frames of LUIm.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Addon = dofile("tests/fixtures/addon.lua")
local AddBartender = dofile("tests/fixtures/bartender.lua")

local function Copy(source)
	if type(source) ~= "table" then return source end
	local copy = {}
	for key, value in pairs(source) do copy[key] = Copy(value) end
	return copy
end
-- AceDB can leave an empty table where everything was a default.
local function Same(a, b)
	if a == nil and type(b) == "table" then a = {} elseif b == nil and type(a) == "table" then b = {} end
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for key, value in pairs(a) do if not Same(value, b[key]) then return false end end
	for key, value in pairs(b) do if a[key] == nil and not Same(nil, value) then return false end end
	return true
end
local function Near(a, b) return math.abs(a - b) < 0.01 end

-- A player with three rows, three columns over the frames of the bosses, and buttons that touch.
local function At(point, x, y, more)
	local bar = {padding = 0, version = 3, WoW10Layout = true, position = {point = point, x = x, y = y}}
	for key, value in pairs(more or {}) do bar[key] = value end
	return bar
end
local SAVED = {
	profileKeys = {["Player - Realm"] = "Mine", ["Other - Realm"] = "Theirs"},
	profiles = {Mine = {outofrange = "hotkey"}, Theirs = {}},
	namespaces = {
		ActionBars = {profiles = {
			Mine = {actionbars = {
				[1] = At("BOTTOM", -273.5, 68), [6] = At("BOTTOM", -273.5, 114), [5] = At("BOTTOM", -273.5, 160),
				[2] = {enabled = false, padding = 0},
				[3] = At("RIGHT", -96, 261.5, {rows = 12, fadeout = true, visibility = {always = true}}),
				[4] = At("RIGHT", -49, 261.5, {rows = 12}), [13] = At("RIGHT", -143, 261.5, {rows = 12, enabled = true}),
			}},
			Theirs = {actionbars = {[1] = At("CENTER", 0, 0)}},
		}},
		PetBar = {profiles = {Mine = {version = 3, position = {point = "BOTTOM", x = -653, y = 34}}}},
		StanceBar = {profiles = {Mine = {version = 3, position = {point = "CENTER", x = -82.5, y = -15}}}},
	},
}

local function Start(options)
	options = options or {}
	local game = Addon({files = false, forever = options.forever, height = options.height, width = options.width, scale = options.scale or (options.height or 1080) == 1080 and 768 / 1080 or 1,
		savedVariables = {profileKeys = {}, profiles = {Default = {installed = true}}}})
	for _, path in ipairs({"libs/LibStub/LibStub.lua", "libs/CallbackHandler-1.0/CallbackHandler-1.0.lua", "libs/AceDB-3.0/AceDB-3.0.lua"}) do
		local chunk = assert(loadfile(path))
		setfenv(chunk, game.env)
		chunk()
	end
	game.env.C_AddOns.IsAddOnLoaded = function() return false end
	game.env.LUImDB = options.luim or game.env.LUImDB
	game.stances = options.stances or 7
	game.bartender = AddBartender(game, Copy(options.saved or SAVED))
	game.bartender.placing = true
	game.LoadAddon()
	game.Login()
	game.ui.Update(1)
	Check(#game.ui.errors == 0, "it starts: " .. tostring(game.ui.errors[1]))
	local LUIm, installer = game.LUIm, game.LUIm.Installer
	installer:Show()
	installer.window:OpenPage("addons")
	game.ui.Update(1)
	local view = installer.window.pages.view
	function game.Row(i, k) return view.blocks[i].entries[k].row end
	function game.Button()
		for _, block in ipairs(view.blocks) do
			local spec = block.entries[1].row.spec
			if spec.kind == "buttons" and spec.buttons[1].text == "Set Up Only These Addons" then return spec.buttons[1] end
		end
	end
	function game.Cards()
		for _, object in pairs(view.customs) do if object.cards[1].item.places == nil and object.cards[1].item.id == "current" then return object.cards end end
		error("there are no arrangements")
	end
	function game.Choose(id)
		for _, card in ipairs(game.Cards()) do if card.item.id == id then game.ui.Click(card.frame) end end
		game.ui.Update(1)
	end
	function game.Fit() return game.Row(1, 7).label:GetText() end
	function game.SetUp(id)
		if id then game.Choose(id) end
		game.Button().onClick()
		game.ui.Update(1)
		Check(#game.ui.errors == 0, "without errors: " .. tostring(game.ui.errors[1]))
	end
	-- What the whole installer does, without the question about the settings that are there.
	function game.Install(layout, id)
		if layout then
			installer.window:OpenPage("layout")
			for _, object in pairs(view.customs) do
				for _, card in ipairs(object.cards) do if card.item.id == layout then game.ui.Click(card.frame) end end
			end
			installer.window:OpenPage("addons")
			game.ui.Update(1)
		end
		if id then game.Choose(id) end
		local text = game.Fit()
		installer:Install()
		game.ui.Update(1)
		installer:Show()
		installer.window:OpenPage("addons")
		game.ui.Update(1)
		Check(#game.ui.errors == 0, "without errors: " .. tostring(game.ui.errors[1]))
		return text
	end
	return game, LUIm, installer, LUIm:GetModule("UnitFrames")
end

local function CheckOriginal(game, why, before)
	game.ui.Fire("PLAYER_LOGOUT")
	local now = game.env.Bartender4DB
	before = before or SAVED
	for _, profile in ipairs({"Mine", "Theirs"}) do
		Check(Same(now.profiles[profile], before.profiles[profile]), why .. ": " .. profile .. " is unchanged")
		for name, namespace in pairs(before.namespaces) do
			Check(Same(now.namespaces[name].profiles[profile], namespace.profiles[profile]), why .. ": " .. name .. " of " .. profile .. " is unchanged")
		end
	end
end

-- ##### The page #####################################################################################################
local game, LUIm, installer, unitframes = Start()
local cards = game.Cards()
Check(#cards == 5 and cards[1].item.id == "current", "there are several arrangements, the present one first")
Check(cards[1].edge and installer.Bartender.isChosen() == false and game.Button().disabled(), "which is the default and nothing to set up")
for _, card in ipairs(cards) do
	Check(card.item.title and #card.item.desc > 10 and card.canvas.used > 90, "each has a sentence and a picture with bars: " .. card.item.id)
end
Check(math.abs(LUIm.UI and game.env.UIParent:GetWidth() - 1920) < 0.01 and Near(game.env.UIParent:GetHeight(), 1080), "the screen has the size of the plan")
installer:Install()
game.ui.Update(1)
Check(game.bartender.db:GetCurrentProfile() == "Mine" and game.bartender.updates == 0, "installing LUIm does not touch Bartender4")
Check(LUIm.db.profile.movedForBars == false and unitframes.db.profile.units.boss.x == -25, "nor moves a frame")
CheckOriginal(game, "without a choice")

-- With the space alone a bar keeps its middle. Here another bar begins where the first one ends.
local beside = Copy(SAVED)
beside.namespaces.ActionBars.profiles.Mine.actionbars[2] = At("BOTTOM", 266.5, 68)
game, LUIm, installer, unitframes = Start({saved = beside})
Check(not game.Fit():find("Bar 1 and Bar 2", 1, true), "bars that touch do not overlap: " .. game.Fit())
game.Row(1, 3).spec.set(true)
installer.window:RefreshPage()
Check(game.Fit():find("Bar 1 and Bar 2", 1, true), "but they would with the space, which is said: " .. game.Fit())
game.SetUp()
local actionbars = game.bartender.db:GetNamespace("ActionBars").profile.actionbars
Check(actionbars[1].padding == 5 and actionbars[1].position.x == -301 and actionbars[1].position.y == 68, "a row gets longer to both sides")
Check(actionbars[4].position.x == -49 and actionbars[4].position.y == 289, "and a column up and down")
Check(actionbars[3].visibility.always and unitframes.db.profile.units.boss.x == -25 and not LUIm.db.profile.movedForBars, "and so does everything else")
CheckOriginal(game, "with the space", beside)

-- ##### The middle of a bar ##########################################################################################
-- Two of the settings LUIm finds: what is not in them has its default in Bartender4, such as a space of 2.
local function SpaceOut(bar, x, y, more)
	local middle = Copy(SAVED)
	local config = {version = 3, WoW10Layout = true, position = {point = "CENTER", x = x, y = y}}
	for key, value in pairs(more or {}) do config[key] = value end
	if more and more.position then
		config.position = Copy(more.position)
		config.position.point, config.position.x, config.position.y = "CENTER", x, y
	end
	if type(bar) == "string" then middle.namespaces[bar] = {profiles = {Mine = config}} else middle.namespaces.ActionBars.profiles.Mine.actionbars[bar] = config end
	game, LUIm, installer, unitframes = Start({saved = middle})
	game.bartender:UpdateModuleConfigs()
	local before = {game.bartender.GetArea(bar)}
	game.Row(1, 3).spec.set(true)
	installer.window:RefreshPage()
	game.SetUp()
	return before, {game.bartender.GetArea(bar)}
end
for _, growth in ipairs({"RIGHT", "LEFT"}) do
	for _, vertical in ipairs({"DOWN", "UP"}) do
		local old, new = SpaceOut(1, 100, 50, {rows = 3, position = {scale = 0.8, growHorizontal = growth, growVertical = vertical}})
		local why = growth .. " " .. vertical
		Check(Near(new[3] - new[1] - (old[3] - old[1]), 3 * 3 * 0.8) and Near(new[4] - new[2] - (old[4] - old[2]), 2 * 3 * 0.8), "a block gets wider and higher: " .. why)
		Check(Near(new[1] + new[3], old[1] + old[3]) and Near(new[2] + new[4], old[2] + old[4]), "around its middle: " .. why)
	end
end
local old, new = SpaceOut(1, -960 + 4 - 5 + 1, 0, {padding = 0})
Check(Near(old[1], 4.5) and Near(new[1], old[1]) and Near(new[3] - old[3], 55), "a bar at the left edge keeps that: " .. old[1])
old, new = SpaceOut(1, 960 - 12 * 45 - 5, 0, {padding = 0})
Check(old[3] > 1910 and Near(new[3], old[3]) and Near(new[1], old[1] - 55), "one at the right edge gets longer to the left")
old, new = SpaceOut(1, 960 - 12 * 45 - 25, 0, {padding = 0})
Check(old[3] < 1900 and Near(new[3], old[3]), "also where only the longer one would not fit")
old, new = SpaceOut(1, 0, -540 + 12 * 45 + 5, {rows = 12, padding = 0})
Check(old[2] < 10 and Near(new[2], old[2]) and Near(new[4] - old[4], 55), "a column at the lower edge grows up")
old, new = SpaceOut(1, 0, 0, {padding = 5})
Check(Near(old[1], new[1]) and Near(old[2], new[2]), "a bar that has the space already does not move")
old, new = SpaceOut(1, 0, 0, {padding = 9})
Check(Near(new[1] + new[3], old[1] + old[3]) and new[1] > old[1], "nor does the middle when the space gets smaller")
old, new = SpaceOut("StanceBar", 0, 0)
Check(#old == 4 and Near(new[1] + new[3], old[1] + old[3]) and new[1] < old[1], "the small bars do the same")
SpaceOut("BagBar", 0, 0)
Check(Near(game.bartender.db:GetNamespace("BagBar").profile.position.x, -9) and game.bartender.db:GetNamespace("BagBar").profile.padding == 5, "and the seven bags")
local place = Copy(game.bartender.db:GetNamespace("BagBar").profile.position)
local first = Copy(game.bartender.db:GetNamespace("ActionBars").profile.actionbars)
game.Row(1, 3).spec.set(true)
game.SetUp()
Check(Same(place, game.bartender.db:GetNamespace("BagBar").profile.position) and Same(first, game.bartender.db:GetNamespace("ActionBars").profile.actionbars), "nothing moves the second time")
Check(first[2].position.x == nil and first[7].position.x == nil, "a bar without a place gets none")

-- ##### Every arrangement with every layout ##########################################################################
local text
local function Overlap(a, b)
	return math.min(a[3], b[3]) - math.max(a[1], b[1]) > 0.01 and math.min(a[4], b[4]) - math.max(a[2], b[2]) > 0.01
end
local BARS = {
	few = {1, 6, 5, 13, 3, 4}, rows = {1, 6, 5, 13, 3, 4}, blocks = {1, 6, 5, 13, 3, 4},
}
local function Rect(frame)
	local scale = frame:GetEffectiveScale() / game.env.UIParent:GetEffectiveScale()
	return {frame:GetLeft() * scale, frame:GetBottom() * scale, frame:GetRight() * scale, frame:GetTop() * scale}
end

-- The frames of LUIm as they really are. With the frames below others, and their cast bars.
local function GetFrames()
	local list = {}
	local function Add(name, rect) rect.name = name list[#list + 1] = rect end
	for _, info in ipairs(unitframes.units) do
		if unitframes:IsUnitWanted(info.key) and not info.group and (not info.parent or info.parent == "boss" or info.parent == "arena") then
			for i, frame in ipairs(unitframes.frames[info.key]) do
				Add(info.key .. i, Rect(frame))
				if frame.settings.castbar and frame.settings.castbar.enabled then
					Add(info.key .. " cast bar", Rect(frame.Castbar))
					if frame.settings.castbar.icon then Add(info.key .. " icon of the cast bar", Rect(frame.Castbar.iconHolder)) end
				end
			end
		end
	end
	if unitframes:IsUnitWanted("raid") then
		local raid = Rect(unitframes.raidHolder)
		raid[4] = raid[4] + 18 -- the numbers of the groups
		Add("raid", raid)
	end
	Add("dock", Rect(LUIm:GetModule("Dock").frame))
	for i, bar in ipairs(LUIm:GetModule("Dock").bars) do
		if i > 1 and bar:IsShown() then Add("bar of the dock", Rect(bar)) end
	end
	-- There is no map here, so its places are written down: 250 large with corners 6 outside of it.
	Add("minimap", LUIm.db.profile.layout == "compact" and {1629, 42, 1891, 304} or {1656, 816, 1918, 1078})
	return list
end

local function CheckPlaces(id, layout)
	local where = id .. " with " .. layout
	local bars, frames = {}, GetFrames()
	for _, bar in ipairs(BARS[id]) do
		local rect = {game.bartender.GetArea(bar)}
		Check(#rect == 4, where .. " shows bar " .. bar)
		rect.name = "bar " .. bar
		bars[#bars + 1] = rect
	end
	for _, bar in ipairs({"PetBar", "StanceBar"}) do
		local rect = {game.bartender.GetArea(bar)}
		Check(#rect == 4, where .. " shows " .. bar)
		rect.name = bar
		bars[#bars + 1] = rect
	end
	Check(#frames > 12, "there is something to compare with")
	for i, bar in ipairs(bars) do
		Check(bar[1] >= 4.99 and bar[2] >= 4.99 and bar[3] <= 1915.01 and bar[4] <= 1075.01, where .. ": " .. bar.name .. " is on the screen")
		for other = i + 1, #bars do Check(not Overlap(bar, bars[other]), where .. ": " .. bar.name .. " and " .. bars[other].name) end
		for _, frame in ipairs(frames) do
			Check(not Overlap(bar, frame), ("%s: %s (%.1f %.1f %.1f %.1f) and %s (%.1f %.1f %.1f %.1f)"):format(where, bar.name, bar[1], bar[2], bar[3], bar[4], frame.name, unpack(frame)))
		end
	end
	return bars
end

for _, forever in ipairs({false, true}) do
	for _, layout in ipairs({"lui", "compact"}) do
		for _, id in ipairs({"few", "rows", "blocks"}) do
			game, LUIm, installer, unitframes = Start({forever = forever})
			local text = game.Install(layout, id)
			Check(text:find("everything fits", 1, true) and not text:find("overlap", 1, true) or text:find("With \"Set up only", 1, true) and text:find("%w+\": everything fits"), id .. " is said to fit " .. layout .. ": " .. text)
			Check(LUIm.db.profile.layout == layout and game.bartender.db:GetCurrentProfile() == "LUIm Mine", "it is installed in the copy")
			local bars = CheckPlaces(id, layout)
			-- The bar with information goes to the map when that is there. The page knows it before, wherever the map is now.
			local map, dock = LUIm:GetModule("Minimap"), LUIm:GetModule("Dock")
			map.taken = true
			game.env.GetMoney = function() return 12345 end -- so that there is something on it
			dock:Update()
			Check(dock.bars[2]:IsShown() and dock.bars[2].settings.to == "below" and Near(dock.bars[2]:GetWidth() * dock.bars[2]:GetScale(), 250), "the bar is at the map")
			CheckPlaces(id, layout)
			installer.window:RefreshPage()
			Check(not game.Fit():find("Dock", 1, true), "and the page finds it free: " .. game.Fit())
			actionbars = game.bartender.db:GetNamespace("ActionBars").profile.actionbars
			for _, bar in ipairs({1, 3, 4, 5, 6, 13}) do Check(actionbars[bar].padding == 5 and actionbars[bar].WoW10Layout, "with the space") end
			Check(actionbars[3].fadeout == (id ~= "few") and actionbars[2].enabled == false, "columns that are always there, and no bar that was off")
			Check(game.bartender.updates == 1, "Bartender4 hears of it once")
			if layout == "lui" and id == "few" then
				Check(Near(bars[1][2], 5) and Near(bars[2][4], 100) and Near(bars[1][3] - bars[1][1], 595), "two rows of 595, from 5 to 100")
				Check(Near(bars[7][2], 107) and Near(bars[7][4], 137) and Near(bars[8][4], 137), "the line for pet and stances from 107 to 137")
				Check(Near(bars[6][3], 1915) and bars[3][1] < bars[4][1] and bars[4][1] < bars[5][1] and bars[5][1] < bars[6][1], "four columns up to the edge, in their order")
			end
			CheckOriginal(game, id .. " with " .. layout)
		end
	end
end

-- The places of the owner. On a screen of 1080 units they are over the minimap and below the auras of the target, and stay all the same.
for _, height in ipairs({1080, 1440}) do
	game, LUIm, installer, unitframes = Start({height = height, width = height / 9 * 16, scale = 768 / height})
	local text = game.Install("compact", "full")
	actionbars = game.bartender.db:GetNamespace("ActionBars").profile.actionbars
	for id, place in pairs({[1] = {-301.5, 50.5}, [6] = {-301.5, 100.5}, [5] = {-301.5, 150.5}, [13] = {-143, 261.5}, [3] = {-96, 261.5}, [4] = {-49, 261.5}}) do
		local bar = actionbars[id]
		Check(bar.position.x == place[1] and bar.position.y == place[2] and bar.position.point == (place[1] == -301.5 and "BOTTOM" or "RIGHT") and bar.position.scale == 1 and bar.padding == 5,
			"bar " .. id .. " has the place of the owner")
	end
	local found = {}
	for _, id in ipairs(BARS.rows) do
		local rect = {game.bartender.GetArea(id)}
		Check(rect[1] >= 0 and rect[2] >= 0 and rect[3] <= game.env.UIParent:GetWidth() + 0.01, "on the screen: " .. id)
		for _, other in ipairs(BARS.rows) do Check(other == id or not Overlap(rect, {game.bartender.GetArea(other)}), "full rows: " .. id .. " and " .. other) end
		for _, frame in ipairs(GetFrames()) do
			if frame.name == "minimap" then frame = {game.env.UIParent:GetWidth() - 291, 42, game.env.UIParent:GetWidth() - 29, 304, name = "minimap"} end
			if Overlap(rect, frame) then found[#found + 1] = id .. " " .. frame.name end
		end
	end
	Check(table.concat(found, ", ") == (height == 1080 and "13 minimap, 3 minimap, 4 minimap" or ""), "full rows in Compact at " .. height .. ": " .. table.concat(found, ", "))
	for _, name in ipairs({"Bar 13 and Minimap", "Bar 5 and Target", "Bar 6 and Target"}) do
		Check((text:find(name, 1, true) ~= nil) == (height == 1080), "the page says it before at " .. height .. ": " .. name .. ": " .. text)
	end
	Check(game.bartender.db:GetNamespace("PetBar").profile.position.x == -653 - 9 * 3 / 2, "the pet bar stays where it is")
	CheckOriginal(game, "full rows")
end
game, LUIm, installer, unitframes = Start()
text = game.Install("lui", "full")
Check(text:find("^On your screen with the layout \"LUI\": everything fits"), "with the layout LUI they fit: " .. text)

-- ##### Sizes that are worked out ####################################################################################
-- What the page compares is worked out from settings; here it is measured against the frames.
local function CheckArea(key, why)
	local area, castbar = unitframes.GetUnitArea(unitframes.db.profile.units, key)
	local left, bottom, right, top = math.huge, math.huge, -math.huge, -math.huge
	local function Join(rect) left, bottom, right, top = math.min(left, rect[1]), math.min(bottom, rect[2]), math.max(right, rect[3]), math.max(top, rect[4]) end
	for _, info in ipairs(unitframes.units) do
		if (info.key == key or info.parent == key) and unitframes:IsUnitWanted(info.key) then
			for _, frame in ipairs(unitframes.frames[info.key]) do
				Join(Rect(frame))
				local settings = frame.settings.castbar
				if settings and settings.enabled then
					local bar = Rect(frame.Castbar)
					if settings.icon then bar[1] = Rect(frame.Castbar.iconHolder)[1] end
					if settings.screen then
						Check(Near(castbar.left, bar[1]) and Near(castbar.bottom, bar[2]) and Near(castbar.right, bar[3]) and Near(castbar.top, bar[4]), key .. ": the cast bar is where it is " .. why)
					else
						Join(bar)
					end
				end
			end
		end
	end
	Check(Near(area.left, left) and Near(area.bottom, bottom) and Near(area.right, right) and Near(area.top, top),
		("%s %s: %.1f %.1f %.1f %.1f, but really %.1f %.1f %.1f %.1f"):format(key, why, area.left, area.bottom, area.right, area.top, left, bottom, right, top))
end
local units
for _, layout in ipairs({"lui", "compact"}) do
	game, LUIm, installer, unitframes = Start()
	game.Install(layout)
	units = unitframes.db.profile.units
	units.arena.enabled = true
	for _, unit in pairs(units) do
		if unit.buffs then unit.buffs.enabled, unit.debuffs.enabled = false, false end
	end
	units.boss.castbar.enabled, units.bosstarget.enabled = true, true
	unitframes:Update()
	game.ui.Update(1)
	for _, key in ipairs({"player", "target", "targettarget", "focus", "pet", "pettarget", "boss", "arena"}) do CheckArea(key, "with " .. layout) end
	units.player.scale, units.target.anchor, units.target.relativePoint, units.boss.scale, units.boss.grow, units.arena.grow, units.arena.scale = 1.5, "player", "RIGHT", 0.8, "LEFT", "UP", 1.2
	unitframes:Update()
	game.ui.Update(1)
	for _, key in ipairs({"player", "target", "boss", "arena"}) do CheckArea(key, "scaled, tied and turned with " .. layout) end
end
-- A frame that is off still has its place for those tied to it, whether it was ever made or not. A circle counts as the screen.
units = unitframes.db.profile.units
units.boss.scale, units.boss.grow, units.boss.anchor, units.boss.relativePoint = 1, "DOWN", "focustarget", "RIGHT"
units.raid.enabled, units.raid.anchor, units.raid.relativePoint, units.raid.point = true, "focus", "BOTTOMLEFT", "TOPLEFT"
unitframes:Update()
game.ui.Update(1)
Check(not unitframes.frames.focustarget and not unitframes.IsTied(units, "boss"), "a frame that is off does not take others along")
CheckArea("boss", "tied to a frame that is off")
local tied, holder = unitframes.GetUnitArea(units, "raid"), Rect(unitframes.raidHolder)
Check(unitframes.IsTied(units, "raid") and Near(tied.left, holder[1]) and Near(tied.bottom, holder[2]) and Near(tied.top, holder[4] + 18), "the raid can be tied too")
units.boss.anchor, units.focus.anchor, units.target.anchor = "focus", "target", "focus"
unitframes:Update()
game.ui.Update(1)
CheckArea("boss", "tied to a circle")
CheckArea("focus", "in a circle")
local raid = unitframes.GetUnitArea(LUIm:GetLayoutSettings(unitframes, "lui").units, "raid")
Check(Near(raid.right, 1891.5) and Near(raid.bottom, 40.5) and Near(raid.left, 1488) and Near(raid.top, 221.5 + 18), "the raid with its numbers")

-- ##### Frames that move aside #######################################################################################
game, LUIm, installer, unitframes = Start()
units = unitframes.db.profile.units
game.SetUp("few")
Check(units.boss.x == -209 and units.arena.x == -334 and unitframes.frames.boss[1]:GetRight() == 1920 - 209, "bosses and arena enemies stand left of the four columns")
Check(units.boss.y == -250 and units.player.x == -200 and units.raid.x == -28.5, "nothing else moves")
game.SetUp("blocks")
Check(units.boss.x == -76 and units.arena.x == -201, "with one column they move from their own place, not from the last one")
game.SetUp("few")
game.SetUp("few")
Check(units.boss.x == -209, "twice does not move them twice")

-- A place set by hand.
units.boss.x, units.boss.y = -500, -300
game.SetUp("rows")
Check(units.boss.x == -500 and units.boss.y == -300 and units.arena.x == -290, "a place that was set by hand meanwhile stays")
game, LUIm, installer, unitframes = Start()
units = unitframes.db.profile.units
units.boss.x, units.arena.point, units.arena.x = -30, "LEFT", 100
game.SetUp("few")
Check(units.boss.x == -214 and units.arena.x == 100, "only what the columns would cover moves")
local mine = game.bartender.db
do
	local tiedGame, _, _, tiedFrames = Start()
	local tiedUnits = tiedFrames.db.profile.units
	tiedFrames:SetAnchor("boss", "focustarget")
	local from = tiedUnits.boss.x
	tiedGame.SetUp("few")
	Check(not tiedUnits.focustarget.enabled and tiedUnits.boss.x == from - 184, "bosses tied to a frame that is off move by themselves: " .. tiedUnits.boss.x - from)
end
mine:SetProfile("Mine")
game.ui.Update(1)
Check(units.boss.x == -30 and LUIm.db.profile.movedForBars == false and unitframes.frames.boss[1]:GetRight() == 1890, "with the old profile in Bartender4 it is back where the player had it")
mine:SetProfile("LUIm Mine")
Check(units.boss.x == -214, "and moves again with the copy")
units.boss.y = -260
mine:SetProfile("Mine")
Check(units.boss.x == -214 and units.boss.y == -260, "but not when the player moved it since")

-- The layout replaces the settings of LUIm, while the bars stay.
game, LUIm, installer, unitframes = Start()
game.SetUp("few")
local before = Copy(game.bartender.db:GetNamespace("ActionBars").profile.actionbars)
local updates = game.bartender.updates
text = game.Install("compact")
units = unitframes.db.profile.units
Check(text:find("overlap", 1, true) and text:find("Minimap", 1, true), "that the columns do not fit the other layout is said before: " .. text)
Check(units.boss.x == -209 and units.player.x == -235, "another layout does not put the bosses below the columns")
Check(game.bartender.updates == updates and Same(before, game.bartender.db:GetNamespace("ActionBars").profile.actionbars), "\"Current\" moves no bar of the copy either")
Check(game.Row(1, 6).label:GetText():find("Few bars", 1, true) and game.Row(1, 6).label:GetText():find("\"Mine\"", 1, true), "the page says what is installed and how to go back")
game.SetUp("few")
CheckPlaces("few", "compact")
game.SetUp("rows")
CheckPlaces("rows", "compact")
CheckOriginal(game, "after several arrangements")

-- The next login: with the same profile nothing moves, with another one the frames go back.
local function Again(profile, change)
	local bars, luim = Copy(game.env.Bartender4DB), Copy(game.env.LUImDB)
	bars.profileKeys["Player - Realm"] = profile
	if change then change(luim) end
	game, LUIm, installer, unitframes = Start({saved = bars, luim = luim})
	return unitframes.db.profile.units
end
units = Again("LUIm Mine")
Check(units.boss.x == -173, "it is kept until the next login: " .. units.boss.x)
units.boss.x = -26
game.ui.Fire("PLAYER_LOGOUT")
units = Again("LUIm Mine")
Check(units.boss.x == -26, "and a place set by hand below the columns too")
game.SetUp("few")
game.ui.Fire("PLAYER_LOGOUT")
units = Again("Mine")
Check(units.boss.x == -26 and LUIm.db.profile.movedForBars == false, "the old profile was chosen meanwhile")

-- ##### Again ########################################################################################################
game, LUIm, installer, unitframes = Start()
game.SetUp("few")
game.bartender.db:SetProfile("Mine")
game.bartender.db:GetNamespace("ActionBars").profile.actionbars[1].position.y = 70
game.ui.Fire("PLAYER_LOGOUT")
before = Copy(game.env.Bartender4DB)
Again("Mine")
game.SetUp("blocks")
Check(game.bartender.db:GetCurrentProfile() == "LUIm Mine" and not game.env.Bartender4DB.profiles["LUIm Mine 2"], "the copy is used again")
CheckPlaces("blocks", "lui")
CheckOriginal(game, "the second time", before)

-- A copy that was deleted in Bartender4 and made again has no arrangement.
game, LUIm, installer, unitframes = Start()
game.SetUp("few")
game.bartender.db:SetProfile("Mine")
game.bartender.db:DeleteProfile("LUIm Mine")
game.Row(1, 3).spec.set(true)
game.SetUp()
Check(game.bartender.db:GetCurrentProfile() == "LUIm Mine" and unitframes.db.profile.units.boss.x == -25, "a new copy starts from the bars of the player")

-- "Current" means the bars the player sees, also when the copy still has an arrangement from before.
game, LUIm, installer, unitframes = Start()
game.SetUp("few")
game.bartender.db:SetProfile("Mine")
game.Row(1, 3).spec.set(true)
game.SetUp()
actionbars = game.bartender.db:GetNamespace("ActionBars").profile.actionbars
Check(game.bartender.db:GetCurrentProfile() == "LUIm Mine" and actionbars[1].padding == 5, "the space is added in the copy that is there")
Check(actionbars[1].position.x == -301 and actionbars[3].position.y == 289 and actionbars[3].position.point == "RIGHT" and actionbars[3].position.scale == 1 and actionbars[3].visibility.always and actionbars[3].fadeout, "without bringing the arrangement back")
Check(game.bartender.db:GetNamespace("PetBar").profile.position.x == -653 - 9 * 3 / 2 and unitframes.db.profile.units.boss.x == -25, "nor its other bars and frames")
CheckOriginal(game, "with \"Current\" after an arrangement")

-- Columns fade again with an arrangement that leaves that alone.
game, LUIm, installer, unitframes = Start()
game.SetUp("few")
game.SetUp("few")
game.SetUp("rows")
actionbars = game.bartender.db:GetNamespace("ActionBars").profile.actionbars
Check(actionbars[3].fadeout and not actionbars[4].fadeout, "a column that faded does so again with another arrangement")

-- The copy gets other bars in Bartender4.
for _, change in ipairs({function(db) db:ResetProfile() end, function(db) db:CopyProfile("Mine") end}) do
	game, LUIm, installer, unitframes = Start()
	game.SetUp("few")
	change(game.bartender.db)
	game.ui.Update(1)
	Check(unitframes.db.profile.units.boss.x == -25 and not next(LUIm.db.global.barArrangements), "bosses go back when the profile is reset or replaced in Bartender4")
end

-- The columns stay where they were installed, whatever layout comes later.
game, LUIm, installer, unitframes = Start({height = 1440, width = 2560, scale = 768 / 1440})
game.SetUp("few")
game.Install("compact")
Check(select(2, game.bartender.GetArea(5)) > 600 and unitframes.db.profile.units.boss.x == -209, "bosses are clear of the columns that are there, not of those of the new layout")

-- Another profile of LUIm, and another arrangement meanwhile.
game, LUIm, installer, unitframes = Start()
game.SetUp("few")
LUIm.db:SetProfile("Second")
game.ui.Update(1)
Check(unitframes.db.profile.units.boss.x == -209, "bosses move in every profile of LUIm")
game.SetUp("blocks")
LUIm.db:SetProfile("Default")
game.ui.Update(1)
Check(unitframes.db.profile.units.boss.x == -76, "for the arrangement that is there")

-- ##### What the player had ##########################################################################################
local saved = Copy(SAVED)
saved.namespaces.ActionBars.profiles.Mine.actionbars[1] = {scale = 0.7, rows = 3, position = {point = "TOPRIGHT", relPoint = "CENTER", x = 1, y = 2, scale = 2, growHorizontal = "LEFT", growVertical = "UP"}}
saved.namespaces.ActionBars.profiles.Mine.actionbars[14] = At("BOTTOM", 0, 60, {enabled = true, buttons = 2})
saved.namespaces.ActionBars.profiles.Mine.actionbars[4].buttons = 6
saved.namespaces.PetBar.profiles.Mine.enabled = false
game, LUIm, installer, unitframes = Start({saved = saved, stances = 0})
game.Choose("few")
text = game.Fit()
Check(text:find("Bar 1 and Bar 14", 1, true) and not text:find("pet", 1, true), "a bar without a place in the arrangement can be in the way: " .. text)
game.SetUp()
actionbars = game.bartender.db:GetNamespace("ActionBars").profile.actionbars
Check(actionbars[1].scale == nil and actionbars[1].position.relPoint == nil and Near(game.bartender.GetArea(1), 662.5), "an old kind of place leaves nothing behind")
Check(actionbars[14].position.x == -2.5 and actionbars[14].enabled and actionbars[4].buttons == 6, "other bars and the number of buttons stay")
Check(game.bartender.db:GetNamespace("PetBar").profile.enabled == false and not game.bartender.GetArea("PetBar"), "a bar that was off stays off")
CheckOriginal(game, "from an old version", saved)

-- The place of any bar is understood, whichever way it grows.
for _, h in ipairs({"LEFT", "RIGHT"}) do
	for _, v in ipairs({"UP", "DOWN"}) do
		saved = Copy(SAVED)
		saved.namespaces.ActionBars.profiles.Mine.actionbars = {
			[1] = {version = 3, WoW10Layout = true, rows = 2, buttons = 7, padding = 3, position = {point = "LEFT", x = 700, y = 11, scale = 0.8, growHorizontal = h, growVertical = v}},
			[3] = {enabled = false}, [4] = {enabled = false}, [5] = {enabled = false}, [6] = {enabled = false},
		}
		game = Start({saved = saved})
		game.bartender:UpdateModuleConfigs()
		local canvas = game.Cards()[1].canvas
		local left, bottom, right, top = game.bartender.GetArea(1)
		local first = canvas.boxes[canvas.used - 16] -- before it the picture has the modules, behind it 6 more buttons and the pet bar
		local last = canvas.boxes[canvas.used - 10 - 7]
		first = canvas.boxes[canvas.used - 10 - 7 - 6]
		Check(Near(first.points[1][4] / canvas.scale, left) and Near(first.points[1][5] / canvas.scale, top), h .. " " .. v .. ": the picture shows where the bar is")
		Check(Near(last.points[1][5] / canvas.scale - 36, bottom) and Near(first.points[1][4] / canvas.scale + 4 * 36 + 3 * 2.4, right), h .. " " .. v .. ": with its size")
	end
end

-- The list of quests of the game is where the columns go. The one of LUIm leaves room for them.
game, LUIm, installer, unitframes = Start()
local quests = game.env.CreateFrame("Frame", "ObjectiveTrackerFrame", game.env.UIParent)
quests:SetSize(260, 400)
quests:SetPoint("TOPRIGHT", game.env.UIParent, "TOPRIGHT", -5, -280)
game.Choose("few")
Check(game.Fit():find("everything fits", 1, true), "with the list of LUIm it is not used: " .. game.Fit())
LUIm.db.profile.modules.Quests = false
LUIm:UpdateModules()
installer.window:RefreshPage()
Check(game.Fit():find("Bar 5 and the list of quests", 1, true), "that the columns cover the list of quests is said before: " .. game.Fit())
quests:Hide()
installer.window:RefreshPage()
Check(game.Fit():find("everything fits", 1, true), "but not while there is none: " .. game.Fit())

-- ##### A small screen ###############################################################################################
game, LUIm, installer, unitframes = Start({width = 1366, height = 768})
for _, id in ipairs({"few", "rows", "blocks"}) do
	game.Choose(id)
	Check(game.Fit():find("overlap", 1, true) and game.Fit():find("edge of the screen", 1, true) or game.Fit():find("Raid", 1, true), "a screen that is too small is said before: " .. game.Fit())
end
Check(game.bartender.db:GetCurrentProfile() == "Mine", "before anything happens")

-- ##### Combat #######################################################################################################
game, LUIm, installer, unitframes = Start()
game.Choose("few")
game.ui.combat = true
installer:Install()
game.ui.Update(1)
Check(game.bartender.updates == 0 and unitframes.db.profile.units.boss.x == -25 and game.bartender.db:GetCurrentProfile() == "Mine", "nothing moves in combat")
game.EndCombat()
game.ui.Update(1)
Check(game.bartender.db:GetCurrentProfile() == "LUIm Mine" and unitframes.db.profile.units.boss.x == -209 and #game.ui.errors == 0, "but after it: " .. tostring(game.ui.errors[1]))
CheckPlaces("few", "lui")

-- ##### Modules that are off #########################################################################################
game, LUIm, installer, unitframes = Start()
LUIm.db.profile.modules.UnitFrames = false
LUIm:UpdateModules()
game.ui.Update(1)
game.SetUp("few")
Check(#game.ui.errors == 0 and game.bartender.db:GetCurrentProfile() == "LUIm Mine", "the bars go to their places without the unit frames")

-- ##### What was chosen for the modules counts too ###################################################################
do
	local game, LUIm, installer = Start()
	game.Choose("few")
	local before = game.Fit()
	installer:SetWay("steps")
	local map = LUIm:GetModule("Minimap")
	installer.ChooseSetting(map, map.info.choices[1], 400)
	installer.window:OpenPage("addons")
	game.ui.Update(1)
	local after, now = game.Fit():match("^(.-)\n(.*)$")
	Check(not before:find("Minimap", 1, true) and after and after:find("Minimap", 1, true), "a larger map is in the way of the columns: " .. game.Fit())
	Check(not now:find("Minimap", 1, true), "but not of the present settings")
	Check(#game.ui.errors == 0, "without errors: " .. tostring(game.ui.errors[1]))
end

print("Bar checks passed: " .. passed)
