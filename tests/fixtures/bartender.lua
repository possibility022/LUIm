-- A small stand-in for Bartender4: its database with the defaults that matter, kept by the real AceDB, and bars with buttons that stand where
-- the ones of Bartender4 would. Not a test itself:
--   local bartender = dofile("tests/fixtures/bartender.lua")(game, saved)     before the addon is loaded
--   bartender.updates, bartender.news   how often it applied its settings, and made a profile from nothing
--   bartender.GetArea(id)               left, bottom, right, top of the buttons of a bar on the screen, or nil if it is off
--   game.stances                        how many stances the character has
local BARS = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 13, 14, 15}
local SMALL = {PetBar = true, StanceBar = true}

local function Bar(changes)
	local bar = {padding = 2, rows = 1, enabled = true, fadeout = false, visibility = {vehicleui = true, stance = {}}, position = {scale = 1, growVertical = "DOWN", growHorizontal = "RIGHT"}}
	for key, value in pairs(changes or {}) do bar[key] = value end
	return bar
end

return function(game, saved)
	local env = game.env
	local bartender = {updates = 0, news = 0, CONFIG_VERSION = 3, bars = {}}
	env.Bartender4DB, env.Bartender4 = saved, bartender
	env.GetNumShapeshiftForms = function() return game.stances or 0 end
	bartender.db = env.LibStub("AceDB-3.0"):New("Bartender4DB", {profile = {outofrange = "button"}})
	local defaults = {["**"] = Bar({buttons = 12, flyoutDirection = "UP"})}
	for _, id in ipairs({7, 8, 9, 10, 13, 14, 15}) do defaults[id] = {enabled = false} end
	bartender.db:RegisterNamespace("ActionBars", {profile = {actionbars = defaults}})
	for _, name in ipairs({"PetBar", "StanceBar", "BagBar", "MicroMenu"}) do bartender.db:RegisterNamespace(name, {profile = Bar()}) end

	-- A frame of one unit with the scale of the bar; the first button is at its corner, the others follow.
	local function Place(id, config, count, size)
		local bar = bartender.bars[id] or {frame = env.CreateFrame("Frame", nil, env.UIParent), buttons = {}}
		bartender.bars[id] = bar
		bar.shown = config.enabled and not config.visibility.always and count > 0
		local position = config.position
		if not position.x or not bar.shown then bar.shown = false return end
		assert(config.version == 3, "Bartender4 would convert the place of an old version: " .. id)
		assert(type(id) == "string" or game.forever or config.WoW10Layout, "Bartender4 would shrink a bar from before WoW 10: " .. id)
		local frame, scale = bar.frame, position.scale
		frame:SetScale(scale)
		frame:SetSize(1, 1)
		frame:ClearAllPoints()
		frame:SetPoint(position.point, env.UIParent, position.point, position.x / scale, position.y / scale)
		local down, right = position.growVertical == "DOWN", position.growHorizontal == "RIGHT"
		local corner = (down and "TOP" or "BOTTOM") .. (right and "LEFT" or "RIGHT")
		local perRow = math.ceil(count / config.rows)
		local step = size + config.padding
		bar.count = count
		for i = 1, count do
			local button = bar.buttons[i] or env.CreateFrame("Button", nil, frame)
			bar.buttons[i] = button
			button:SetSize(size, size)
			button:ClearAllPoints()
			local x, y = (i - 1) % perRow * step, math.floor((i - 1) / perRow) * step
			button:SetPoint(corner, frame, corner, right and 5 + x or -3 - x, down and -3 - y or 5 + y)
		end
	end

	function bartender.GetArea(id)
		local bar = bartender.bars[id]
		if not bar or not bar.shown then return end
		local left, bottom, right, top = math.huge, math.huge, -math.huge, -math.huge
		for i = 1, bar.count do
			local button, scale = bar.buttons[i], bar.frame:GetScale()
			left, right = math.min(left, button:GetLeft() * scale), math.max(right, button:GetRight() * scale)
			bottom, top = math.min(bottom, button:GetBottom() * scale), math.max(top, button:GetTop() * scale)
		end
		return left, bottom, right, top
	end

	function bartender:GetModule(name) return name == "BagBar" and {button_count = 7} or {LIST_ACTIONBARS = BARS} end
	function bartender:UpdateModuleConfigs()
		assert(not game.ui.combat, "action bars are protected in combat")
		self.updates = self.updates + 1
		local actionbars = self.db:GetNamespace("ActionBars").profile.actionbars
		self.seen = actionbars[1].padding
		if not self.placing then return end
		for _, id in ipairs(BARS) do Place(id, actionbars[id], actionbars[id].buttons, 45) end
		for name in pairs(SMALL) do Place(name, self.db:GetNamespace(name).profile, name == "PetBar" and 10 or game.stances or 0, 30) end
	end
	bartender.db.RegisterCallback(bartender, "OnNewProfile", function() bartender.news = bartender.news + 1 end)
	bartender.db.RegisterCallback(bartender, "OnProfileChanged", "UpdateModuleConfigs")
	return bartender
end
