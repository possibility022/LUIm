-- Run from the repository root with Lua 5.1: the minimap.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Load = dofile("tests/fixtures/addon.lua")

local function Near(a, b) return math.abs(a - b) < 0.001 end
local function Is(region, left, bottom, width, height)
	return Near(region:GetLeft(), left) and Near(region:GetBottom(), bottom) and Near(region:GetWidth(), width) and Near(region:GetHeight(), height)
end

-- The minimap of the game, as far as the module touches it. It complains like the client about changes in combat.
local function Client(game, options)
	local env, ui = game.env, game.ui
	local client = {clicks = 0, menus = {}, position = {0.4567, 0.1234}, zone = "Goldshire"}
	local function Frame(kind, name, parent, width, height, point, to, toPoint, x, y)
		local frame = env.CreateFrame(kind, name, parent)
		frame:SetSize(width, height)
		frame:SetPoint(point, to or parent, toPoint or point, x or 0, y or 0)
		return frame
	end
	local cluster = Frame("Frame", "MinimapCluster", env.UIParent, 235, 256, "TOPRIGHT")
	cluster:SetFrameStrata("LOW")
	cluster.MinimapContainer = Frame("Frame", nil, cluster, 215, 226, "TOP", cluster, "TOP", 10, -30)
	local map = Frame("Minimap", "Minimap", cluster.MinimapContainer, 198, 198, "CENTER")
	function map:SetMaskTexture(mask) self.mask = mask end
	map.mask = "round"
	for _, name in ipairs({"SetParent", "SetSize", "SetPoint", "ClearAllPoints"}) do
		local original = map[name]
		map[name] = function(...)
			assert(not ui.combat, "the map was changed in combat: " .. name)
			return original(...)
		end
	end
	map:SetScript("OnMouseUp", function() client.clicks = client.clicks + 1 end)
	map:SetScript("OnEnter", function() map.ZoomIn:Show() map.ZoomOut:Show() end)
	map:SetScript("OnLeave", function() map.ZoomIn:Hide() map.ZoomOut:Hide() end)
	map.ZoomHitArea = Frame("Frame", nil, map, 40, 40, "BOTTOMRIGHT")
	map.ZoomIn = Frame("Button", nil, map, 17, 17, "CENTER", map, "CENTER", 88, -68)
	map.ZoomOut = Frame("Button", nil, map, 17, 17, "CENTER", map, "CENTER", 68, -88)
	map.ZoomIn:Hide()
	map.ZoomOut:Hide()
	local backdrop = Frame("Frame", "MinimapBackdrop", map, 215, 226, "CENTER")
	env.MinimapCompassTexture = backdrop:CreateTexture()

	local indicator = Frame("Frame", nil, cluster, 32, 24, "TOPLEFT")
	cluster.IndicatorFrame = indicator
	indicator.MailFrame = Frame("Frame", nil, indicator, 32, 24, "TOPLEFT")
	local mail = indicator.MailFrame
	mail.MailIcon = mail:CreateTexture()
	mail:SetScript("OnHide", function() mail.MailIcon:Hide() end)
	env.HasNewMail = function() return client.mail ~= false end
	-- As in the game, this one leaves the other anchors.
	env.MiniMapIndicatorFrame_UpdatePosition = function() indicator:SetPoint("TOPRIGHT", cluster, "TOPRIGHT", -5, -1) end
	cluster.SetHeaderUnderneath = function(_, underneath)
		indicator:ClearAllPoints()
		indicator:SetPoint(underneath and "BOTTOMLEFT" or "TOPLEFT", cluster, underneath and "BOTTOMLEFT" or "TOPLEFT", 0, 0)
	end

	local expansion = Frame("Button", "ExpansionLandingPageMinimapButton", backdrop, 53, 53, "TOPLEFT", backdrop, "TOPLEFT", -3, -150)
	expansion.UpdateIcon = function(self)
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT", backdrop, "TOPLEFT", 8, -156)
	end

	cluster.Tracking = Frame("Frame", nil, cluster, 17, 17, "TOPLEFT")
	cluster.Tracking.Button = Frame("Button", nil, cluster.Tracking, 17, 17, "TOPLEFT")
	cluster.Tracking.Button.menuGenerator = function() end
	env.MenuUtil = {CreateContextMenu = function(owner, generator)
		local menu = {owner = owner, generator = generator, built = 1}
		function menu:SetClosedCallback(callback) self.Close = callback end
		function menu:ReinitializeAll() self.built = self.built + 1 end
		client.menus[#client.menus + 1] = menu
		return menu
	end}

	if options.forever then
		env.C_Texture = {GetAtlasInfo = function(name) return name == "ui-hud-minimap-frame-generic-mask" and {} or nil end}
		cluster.UpdateMinimapConfig = function() map:SetMaskTexture("ui-hud-minimap-frame-generic-mask") end
	else
		cluster.InstanceDifficulty = Frame("Frame", nil, cluster, 38, 46, "TOPRIGHT")
	end
	env.GetMinimapZoneText = function() return client.zone end
	env.C_Map = {
		GetBestMapForUnit = function() return client.position and 37 or nil end,
		GetPlayerMapPosition = function()
			client.asked = (client.asked or 0) + 1
			return {GetXY = function() return client.position[1], client.position[2] end}
		end,
	}
	return client
end

local function Start(options)
	options = options or {}
	local game = Load({files = false, forever = options.forever, savedVariables = options.savedVariables})
	local client = Client(game, options)
	if options.before then options.before(game, client) end
	game.LoadAddon()
	game.Login()
	game.ui.Update(0)
	return game, game.LUIm:GetModule("Minimap"), client
end

-- Everything about the frames of the game that has to be the same after the module was on and off.
local function Snapshot(env)
	local cluster, map = env.MinimapCluster, env.Minimap
	local list = {}
	for _, frame in ipairs({cluster, map, map.ZoomIn, map.ZoomOut, map.ZoomHitArea, cluster.IndicatorFrame, env.ExpansionLandingPageMinimapButton,
		cluster.InstanceDifficulty}) do
		local parts = {tostring(frame.parent), tostring(frame.shown), frame.scale, frame.level, frame:GetFrameStrata(), frame.width, frame.height}
		for _, point in ipairs(frame.points) do
			parts[#parts + 1] = point[1] .. tostring(point[2]) .. point[3] .. point[4] .. "," .. point[5]
		end
		list[#list + 1] = table.concat(parts, " ")
	end
	list[#list + 1] = env.MinimapCompassTexture.alpha
	return table.concat(list, "\n")
end

-- The bar with information of the dock is at the map, from the login on, and goes with it.
do
	local game, module = Start({before = function(game) game.env.GetMoney = function() return 12345 end end})
	local dock, map = game.LUIm:GetModule("Dock"), game.env.Minimap
	local bar = dock.bars[2]
	local function AtMap() return math.abs(bar:GetTop() - (map:GetBottom() - 12)) < 0.51 and math.abs(bar:GetLeft() - map:GetLeft()) < 0.51 and Near(bar:GetWidth(), map:GetWidth()) end
	Check(bar:IsVisible() and AtMap(), "below the map")
	module.db.profile.size, module.db.profile.x = 200, -300
	module:Update()
	Check(AtMap() and map:GetWidth() == 200, "with its size and place")
	module.db.profile.unlocked = true
	module:Update()
	game.ui.cursor = {500, 500}
	game.ui.Run(module.mover, "OnDragStart")
	game.ui.cursor = {400, 450}
	game.ui.Update(0.01)
	Check(AtMap() and module.db.profile.x == -400, "while it is dragged")
	game.ui.Run(module.mover, "OnDragStop")
	module:SetEnabled(false)
	Check(Near(bar:GetTop(), dock.frame:GetBottom() - 6), "at the dock when the map belongs to the game again")
	module:SetEnabled(true)
	game.ui.Update(0)
	Check(AtMap() and #game.ui.errors == 0, "and back")
end

for _, forever in ipairs({false, true}) do
	local before
	local game, module, client = Start({forever = forever, before = function(game) before = Snapshot(game.env) end})
	local ui, env, LUIm = game.ui, game.env, game.LUIm
	local map, cluster = env.Minimap, env.MinimapCluster
	local width, height = env.UIParent:GetWidth(), env.UIParent:GetHeight()

	-- ##### The Map ##################################################################################################
	Check(Is(map, width - 258, height - 258, 250, 250), "the map has its size and place")
	Check(map.mask == "Interface\\Buttons\\WHITE8X8" and env.GetMinimapShape == nil, "it is square, and nobody else is told")
	Check(not cluster:IsShown() and map:IsVisible(), "the rest of the game's minimap is hidden")
	Check(env.MinimapCompassTexture.alpha == 0, "without the ring")
	ui.Enter(map)
	Check(not map.ZoomIn:IsVisible(), "the buttons of the zoom stay away")
	ui.Leave(map)
	Check(module.art:GetFrameLevel() < map:GetFrameLevel() and module.art.shadow:GetFrameLevel() < map:GetFrameLevel()
		and module.art.corners:GetFrameLevel() < map:GetFrameLevel(), "what is drawn around it lies below")
	Check(client.clicks == 0, "the map was never clicked")

	-- ##### Neon #####################################################################################################
	local corners = module.art.corners
	Check(corners:IsShown() and #corners.pieces == 4, "four corners")
	-- 6 outside of the map, and 8 more for the glow.
	Check(Is(corners.pieces[1], width - 258 - 14, height - 8 + 14 - 64, 64, 64), "at the top left")
	Check(Is(corners.pieces[4], width - 8 + 14 - 64, height - 258 - 14, 64, 64), "at the bottom right")
	LUIm:SetAccentCustom(true)
	LUIm:SetAccentColor(1, 0.5, 0)
	ui.Update(0)
	local r, g, b = LUIm:GetAccent()
	Check(corners.pieces[1].color[1] == r and corners.pieces[4].color[2] == g and corners.pieces[2].color[3] == b, "they follow the accent")

	-- ##### Signs ####################################################################################################
	local indicator, mail = cluster.IndicatorFrame, cluster.IndicatorFrame.MailFrame
	Check(indicator:IsVisible() and Near(indicator:GetLeft(), map:GetLeft() + 4) and Near(indicator:GetBottom(), map:GetBottom() + 4), "mail at the bottom left")
	Check(mail.MailIcon:IsShown(), "with its letter")
	map:Hide()
	map:Show()
	Check(mail.MailIcon:IsShown(), "also after the map was hidden")
	local expansion = env.ExpansionLandingPageMinimapButton
	Check(Near(expansion:GetRight() * expansion:GetEffectiveScale(), map:GetRight() * map:GetEffectiveScale()), "the button of the expansion at the top right")
	if not forever then
		Check(Near(cluster.InstanceDifficulty:GetLeft(), map:GetLeft() + 4) and cluster.InstanceDifficulty:IsVisible(), "the difficulty at the top left")
	end
	local function OnMap(sign) return #sign.points == 1 and sign.points[1][2] == map end
	ui.combat = true
	cluster:SetHeaderUnderneath(false)
	expansion:UpdateIcon()
	Check(OnMap(indicator) and OnMap(expansion), "when the game puts them elsewhere they return, also in combat")
	env.MiniMapIndicatorFrame_UpdatePosition()
	Check(OnMap(indicator), "also when it only adds an anchor")
	indicator.protected = true
	cluster:SetHeaderUnderneath(false)
	cluster:SetHeaderUnderneath(false)
	Check(not OnMap(indicator), "one that is protected has to wait")
	game.EndCombat()
	indicator.protected = nil
	Check(OnMap(indicator), "for the end of the fight")
	expansion:ClearAllPoints()
	expansion:SetPoint("TOPLEFT", env.MinimapBackdrop, "TOPLEFT", -3, -150)
	env.MiniMapIndicatorFrame_UpdatePosition()
	cluster:SetHeaderUnderneath(false)
	if forever then
		cluster:UpdateMinimapConfig()
		Check(map.mask == "Interface\\Buttons\\WHITE8X8", "the map stays square when the game changes its shape")
	end
	env.HybridMinimap = env.CreateFrame("Frame", "HybridMinimap", map)
	env.HybridMinimap:SetAllPoints(map)
	env.HybridMinimap.CircleMask = env.HybridMinimap:CreateTexture()
	ui.Fire("ADDON_LOADED", "Blizzard_HybridMinimap")
	Check(env.HybridMinimap.CircleMask.texture == "Interface\\Buttons\\WHITE8X8", "so does the map for some places indoors")

	-- ##### Tracking #################################################################################################
	local area = module.trackingArea
	Check(area.passThrough[1] == "LeftButton" and #area.passThrough == 4 and area.mouseMotion == false and not area.wheel, "only right clicks are taken")
	Check(area:GetFrameLevel() > map:GetFrameLevel() and area:GetFrameLevel() < indicator:GetFrameLevel(), "between the map and the signs")
	ui.Run(area, "OnClick", "RightButton")
	Check(#client.menus == 1 and client.menus[1].generator == cluster.Tracking.Button.menuGenerator, "the menu of the game opens")
	ui.Fire("MINIMAP_UPDATE_TRACKING")
	ui.Update(0)
	Check(client.menus[1].built == 2, "it is renewed after a change")
	client.menus[1].Close()
	ui.Fire("MINIMAP_UPDATE_TRACKING")
	ui.Update(0)
	Check(client.menus[1].built == 2 and client.clicks == 0, "but not once it is closed")

	-- ##### Texts ####################################################################################################
	local texts = module.texts
	client.asked = 0
	ui.Update(1)
	Check(not texts:IsShown() and client.asked == 0, "no texts without the mouse")
	ui.Enter(map)
	Check(texts:IsVisible() and texts.zone:GetText() == "Goldshire" and texts.coordinates:GetText() == "45.7, 12.3", "both appear: " .. texts.coordinates:GetText())
	client.position, client.zone = {0.5, 0.5}, "Elwynn Forest"
	ui.Fire("ZONE_CHANGED")
	ui.Update(1)
	Check(texts.zone:GetText() == "Elwynn Forest" and texts.coordinates:GetText() == "50.0, 50.0", "and stay up to date")
	client.position = nil
	ui.Update(1)
	Check(texts.coordinates:GetText() == "", "nothing in an instance")
	client.position = {game.SECRET, game.SECRET}
	ui.Update(1)
	Check(texts.coordinates:GetText() == "", "nor when they are secret")
	client.position = {0.5, 0.5}
	ui.Leave(map)
	local asked = client.asked
	ui.Update(1)
	ui.Update(1)
	Check(not texts:IsShown() and client.asked == asked and not texts.ticker, "without the mouse nothing runs")
	ui.Enter(map)
	map:Hide()
	Check(not texts:IsShown() and not texts.ticker, "also when the map disappears under it")
	map:Show()
	Check(not texts:IsShown(), "then they do not come back alone")

	-- ##### Settings #################################################################################################
	local rows = {}
	for _, section in ipairs(module:CreateSections()) do
		for _, row in ipairs(section.rows) do if row.name then rows[row.name] = row end end
		if section.title == "Position" then rows.reset = section.action end
	end
	rows["Size"].set(300)
	Check(Is(map, width - 308, height - 308, 300, 300), "another size")
	rows["Neon corners"].set(false)
	Check(not corners:IsShown() and module.art:IsShown(), "without corners")
	rows["Coordinates"].set(false)
	asked = client.asked
	ui.Enter(map)
	Check(texts.zone:IsVisible() and not texts.coordinates:IsShown() and client.asked == asked, "coordinates that are off are not read")
	ui.Leave(map)
	rows["Horizontal"].set(500)
	Check(Near(map:GetRight(), width) and module.db.profile.x == 500, "it stays on the screen")
	Check(not rows.reset.hidden(), "it can be set back")
	rows.reset.onClick()
	Check(rows.reset.hidden() and module.db.profile.size == 300 and module.db.profile.x == -8 and Near(map:GetRight(), width - 8), "back to its place")

	rows["Lock position"].set(false)
	local mover = module.mover
	Check(mover:IsVisible() and Is(mover, map:GetLeft(), map:GetBottom(), 300, 300), "unlocked it can be dragged")
	ui.cursor = {100, 100}
	ui.Run(mover, "OnDragStart")
	ui.cursor = {100 - 50 * env.UIParent:GetEffectiveScale(), 100}
	ui.Update(0)
	Check(module.db.profile.x == -58 and Near(map:GetRight(), width - 58), "it follows the mouse")
	ui.Fire("PLAYER_REGEN_DISABLED")
	ui.combat = true
	Check(not mover:IsShown() and not mover:GetScript("OnUpdate"), "a fight ends that")
	rows["Size"].set(200)
	rows["Lock position"].set(true)
	Check(map:GetWidth() == 300, "in combat nothing changes")
	game.EndCombat()
	Check(map:GetWidth() == 200 and not mover:IsShown(), "but after it")

	-- ##### Off and On ###############################################################################################
	ui.combat = true
	module:SetEnabled(false)
	Check(map.parent == module.frame, "turned off in combat it waits")
	game.EndCombat()
	Check(Snapshot(env) == before, "turned off, everything of the game is as it was:\n" .. Snapshot(env) .. "\n\n" .. before)
	Check(map.mask == (forever and "ui-hud-minimap-frame-generic-mask" or "Textures\\MinimapMask"), "and the map is round")
	Check(env.HybridMinimap.CircleMask.texture ~= "Interface\\Buttons\\WHITE8X8", "also the one for indoors")
	Check(not module.art:IsVisible() and not area:IsShown() and not module.frame:IsShown() and mail.MailIcon:IsShown(), "nothing of LUIm is left")
	ui.Enter(map)
	Check(not texts:IsShown() and map.ZoomIn:IsVisible(), "the mouse finds the map of the game")
	ui.Leave(map)
	cluster:SetHeaderUnderneath(false)
	Check(indicator.points[1][2] == cluster, "the game places its signs itself")
	rows["Size"].set(260)
	Check(map:GetWidth() == 198, "settings wait for the module")
	module:SetEnabled(true)
	ui.Update(0)
	Check(map:GetWidth() == 260 and not cluster:IsShown() and module.art:IsVisible(), "and on again")
	cluster:SetHeaderUnderneath(true)
	env.MiniMapIndicatorFrame_UpdatePosition()
	Check(OnMap(indicator), "another setting in Edit Mode does not move the signs")
	module:SetEnabled(false)
	Check(#indicator.points == 2 and indicator.points[1][1] == "TOPRIGHT" and indicator.points[2][1] == "BOTTOMLEFT" and indicator.points[2][2] == cluster,
		"but counts when the module is turned off")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

-- ##### Settings of Texts and Signs ##################################################################################
do
	local game, module, client = Start({before = function(game) game.env.C_PvP = {} end})
	local env, ui, LUIm, texts = game.env, game.ui, game.LUIm, module.texts
	local map, cluster = env.Minimap, env.MinimapCluster
	local rows = {}
	for _, section in ipairs(module:CreateSections()) do
		for _, row in ipairs(section.rows) do if row.name then rows[row.name] = row end end
	end

	-- The name of the zone without the mouse.
	client.zone = "Goldshire"
	Check(not texts:IsShown(), "nothing without the mouse by default")
	client.asked = 0
	rows["Always show the zone"].set(true)
	Check(texts.zone:IsVisible() and texts.zone:GetText() == "Goldshire" and not texts.coordinates:IsVisible(), "the zone alone")
	client.zone = "Elwynn Forest"
	ui.Fire("ZONE_CHANGED_NEW_AREA")
	ui.Update(1)
	Check(texts.zone:GetText() == "Elwynn Forest" and client.asked == 0 and not texts.ticker, "it follows the events, and nothing is asked again and again")
	ui.Enter(map)
	Check(texts.zone:IsVisible() and texts.coordinates:IsVisible() and texts.ticker ~= nil, "the coordinates come with the mouse")
	ui.Leave(map)
	Check(texts.zone:IsVisible() and not texts.coordinates:IsVisible() and not texts.ticker, "and go with it")
	ui.Enter(map)
	map:Hide()
	Check(not texts.ticker, "nothing runs while the map is hidden")
	map:Show()
	Check(texts.zone:IsVisible() and not texts.coordinates:IsVisible() and not texts.ticker, "then the zone is there again")
	rows["Name of the zone"].set(false)
	Check(not texts:IsShown() and rows["Always show the zone"].disabled() and rows["Color by the kind of area"].disabled(), "not without its name")
	rows["Name of the zone"].set(true)

	-- Its color.
	local kind = "contested"
	env.C_PvP.GetZonePVPInfo = function() return kind end
	local function HasColor(r, g, b) local color = texts.zone.textColor return color[1] == r and color[2] == g and color[3] == b end
	ui.Fire("ZONE_CHANGED")
	Check(HasColor(1, 1, 1), "white by default")
	rows["Color by the kind of area"].set(true)
	Check(HasColor(LUIm:GetColor("Neutral")), "contested")
	for area, key in pairs({sanctuary = "Sanctuary", friendly = "Good", hostile = "Bad", arena = "Bad", combat = "Bad"}) do
		kind = area
		ui.Fire("ZONE_CHANGED")
		Check(HasColor(LUIm:GetColor(key)), area)
	end
	LUIm:SetColor("Bad", 0.3, 0.2, 0.1)
	kind = "hostile"
	ui.Fire("ZONE_CHANGED")
	Check(HasColor(0.3, 0.2, 0.1), "in the colors of the player")
	LUIm:SetColor("Bad", 0.4, 0.2, 0.1)
	Check(HasColor(0.4, 0.2, 0.1), "at once")
	for _, unknown in ipairs({"something", game.SECRET}) do
		kind = unknown
		ui.Fire("ZONE_CHANGED")
		Check(HasColor(1, 1, 1), "white for what is not known")
	end
	kind = nil
	ui.Fire("ZONE_CHANGED")
	Check(HasColor(1, 1, 1), "or is nothing special")
	env.C_PvP.GetZonePVPInfo = nil
	ui.Fire("ZONE_CHANGED")
	Check(HasColor(1, 1, 1) and #ui.errors == 0, "or cannot be asked")

	-- How exact the coordinates are.
	client.position = {0.4567, 0.1234}
	ui.Enter(map)
	Check(texts.coordinates:GetText() == "45.7, 12.3", "one decimal by default")
	rows["Decimals"].set(0)
	ui.Enter(map)
	Check(texts.coordinates:GetText() == "46, 12", "none: " .. texts.coordinates:GetText())
	rows["Decimals"].set(2)
	ui.Enter(map)
	Check(texts.coordinates:GetText() == "45.67, 12.34", "two")
	ui.Leave(map)

	-- The signs.
	local indicator, difficulty, expansion = cluster.IndicatorFrame, cluster.InstanceDifficulty, env.ExpansionLandingPageMinimapButton
	local function CheckSigns(share, why)
		local place = indicator.points[1]
		Check(Near(indicator:GetScale(), share) and place[2] == map and Near(place[4] * share, 4) and Near(place[5] * share, 4), why .. ": the letter")
		if difficulty then
			place = difficulty.points[1]
			Check(Near(difficulty:GetScale(), share) and Near(place[4] * share, 4) and Near(place[5] * share, -4), why .. ": the difficulty")
		end
		if expansion then Check(Near(expansion:GetScale(), 0.75 * share), why .. ": the button of the expansion") end
	end
	CheckSigns(1, "by default")
	rows["Scale of the signs"].set(2)
	CheckSigns(2, "the largest")
	env.MiniMapIndicatorFrame_UpdatePosition()
	CheckSigns(2, "placed by the game")
	rows["Scale of the signs"].set(0.5)
	CheckSigns(0.5, "the smallest")

	-- Another profile, and the module off.
	LUIm.db:SetProfile("Other")
	ui.Update(0)
	CheckSigns(1, "another profile")
	Check(not texts:IsShown(), "without the zone")
	LUIm.db:SetProfile("Default")
	ui.Update(0)
	CheckSigns(0.5, "the first one again")
	Check(texts.zone:IsVisible(), "with the zone")
	module:SetEnabled(false)
	Check(not texts:IsShown() and indicator:GetScale() == 1 and (not expansion or expansion:GetScale() == 1), "turned off, no text and signs in their own size")
	rows["Scale of the signs"].set(1.5)
	rows["Always show the zone"].set(true)
	Check(not texts:IsShown() and indicator:GetScale() == 1, "settings wait")
	module:SetEnabled(true)
	ui.Update(0)
	CheckSigns(1.5, "on again")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

-- ##### Values Nobody Planned For ####################################################################################
for _, forever in ipairs({false, true}) do
	local game, module, client = Start({forever = forever})
	local env, ui, texts, db = game.env, game.ui, module.texts, module.db.profile
	local map, cluster = env.Minimap, env.MinimapCluster
	local letter, difficulty, expansion = cluster.IndicatorFrame, cluster.InstanceDifficulty, env.ExpansionLandingPageMinimapButton
	client.position = {0.9444, 0.9444}
	local function Edges(region)
		local scale = region:GetEffectiveScale()
		return region:GetLeft() * scale, region:GetBottom() * scale, region:GetRight() * scale, region:GetTop() * scale
	end
	local function Apart(a, b)
		local left, bottom, right, top = Edges(a)
		local left2, bottom2, right2, top2 = Edges(b)
		return right <= left2 + 0.001 or right2 <= left + 0.001 or top <= bottom2 + 0.001 or top2 <= bottom + 0.001
	end
	local function CheckMap(why)
		ui.Enter(map)
		local signs = {letter, expansion, difficulty}
		for i, sign in ipairs(signs) do
			for k = i + 1, #signs do Check(Apart(sign, signs[k]), why .. ": no sign lies on another") end
			if db.coordinates then Check(sign == expansion or Apart(sign, texts.coordinates), why .. ": the coordinates have their place") end
		end
		if db.coordinates then Check(texts.coordinates:GetLeft() >= map:GetLeft(), why .. ": the coordinates are on the map") end
		if db.zone then Check(texts.zone:GetWidth() >= 7.5 * texts.zone.font.size - 0.001 and texts.zone:GetLeft() >= map:GetLeft() + 6, why .. ": there is room for a name: " .. texts.zone:GetWidth()) end
		ui.Leave(map)
	end
	CheckMap("by default")
	Check(Near(texts.zone:GetWidth(), 250 - 84) and texts.coordinates.font.size == 12 and Near(letter:GetScale(), 1), "as it always was")
	dofile("tests/fixtures/sweep.lua")(ui, Check, module:CreateSections(), function() return {map = module.frame} end, CheckMap)
	db.zone, db.coordinates = true, true
	for _, size in ipairs({120, 170, 250, 400}) do
		for _, scale in ipairs({0.5, 1, 2}) do
			for _, font in ipairs({8, 12, 24}) do
				for decimals = 0, 2 do
					db.size, db.signScale, db.fontSize, db.decimals = size, scale, font, decimals
					module:Update()
					CheckMap(("%d, signs %.1f, font %d, %d decimals"):format(size, scale, font, decimals))
				end
			end
		end
	end
	Check(Near(letter:GetScale(), 2), "as large as the player wants where there is room")
	local rule = module.info.sharing.size
	Check(rule(120) == 120 and rule(400) == 400 and rule(6) ~= 6, "a text of somebody else cannot make the map too small for them")
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

-- ##### Special Cases ################################################################################################
-- A reload in combat.
local game, module = Start({before = function(game) game.ui.combat = true end})
Check(game.env.MinimapCluster:IsShown() and not module.taken, "in combat the map of the game stays")
game.EndCombat()
Check(module.taken and not game.env.MinimapCluster:IsShown() and #game.ui.errors == 0, "until the fight is over: " .. tostring(game.ui.errors[1]))

-- Another addon was faster.
game, module = Start({before = function(game) game.env.Minimap:SetParent(game.env.UIParent) end})
Check(not module.taken and game.env.MinimapCluster:IsShown() and #game.printed > 0, "the map of another addon is left alone")
module:SetEnabled(false)
Check(game.env.Minimap.parent == game.env.UIParent and #game.ui.errors == 0, "also when the module is turned off")

-- Turned off before the login was over.
game, module = Start({savedVariables = {profileKeys = {["Player - Realm"] = "Default"}, profiles = {Default = {modules = {Minimap = false}}}}})
Check(not module.enabled and not module.frame and game.env.MinimapCluster:IsShown(), "a module that is off makes nothing")

-- Buttons that use LibDBIcon move with the edge of the map.
local radius
game = Start({before = function(game)
	local env = game.env
	env.LibDBIconTest = function(LibStub)
		local icons = LibStub:NewLibrary("LibDBIcon-1.0", 1)
		icons.radius = 5
		function icons.SetButtonRadius(_, value) radius = {value, env.Minimap:GetWidth()} end
	end
end})
game.env.LibDBIconTest(game.env.LibStub)
module = game.LUIm:GetModule("Minimap")
module.db.profile.size = 220
module:Update()
Check(radius and radius[1] == 5 and radius[2] == 220, "the buttons of addons are placed again")
module:SetEnabled(false)
Check(radius[2] == 198 and #game.ui.errors == 0, "and once more for the map of the game: " .. tostring(game.ui.errors[1]))

print("Minimap checks passed: " .. passed)
