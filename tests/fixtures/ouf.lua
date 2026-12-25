-- A small stand-in for oUF and the parts of the client that only unit frames use, for tests/fixtures/addon.lua. The real oUF needs
-- too much of the game to run here; tools/preview.ps1 loads it. This one keeps what the addon asked for:
--   frame.elements[name]   an element is on, and for which unit   frame.tags[fontString]   the tag string
--   header.attributes, header.visibility           oUF.objects, oUF.headers
--   game.hasOwnCastbar     the cast bar of the game is there; nil until something was changed about it
return function(game)
	local env = game.env
	local oUF = {objects = {}, headers = {}, colors = {class = {}, power = {}, reaction = {}, dispel = {}, threat = {}}, Tags = {Methods = {}, Events = {}}}
	local style, callbacks = nil, {}

	local Color = {}
	Color.__index = Color
	function Color:SetRGB(r, g, b) self.r, self.g, self.b = r, g, b end
	function Color:GetRGB() return self.r, self.g, self.b end
	function Color:GenerateHexColorMarkup() return ("|cff%02x%02x%02x"):format(self.r * 255, self.g * 255, self.b * 255) end
	function oUF:CreateColor(r, g, b) return setmetatable({r = r, g = g, b = b}, Color) end
	for _, class in ipairs({"MAGE", "WARRIOR"}) do oUF.colors.class[class] = oUF:CreateColor(1, 1, 1) end
	for _, power in ipairs({"MANA", "RAGE"}) do oUF.colors.power[power] = oUF:CreateColor(1, 1, 1) end
	for i = 1, 3 do oUF.colors.threat[i] = oUF:CreateColor(1, i / 4, 0) end
	for i = 1, 8 do oUF.colors.reaction[i] = oUF:CreateColor(1, 1, 1) end

	-- ##### Frames ####################################################################################################
	-- Frames that the game protects may not be changed in combat. Neither may their parents and what they are anchored to.
	local function Guard(frame)
		if not frame or frame == env.UIParent or frame.protected then return end
		frame.protected = true
		for _, name in ipairs({"Show", "Hide", "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize", "SetWidth", "SetHeight", "SetScale", "SetParent"}) do
			local original = frame[name]
			frame[name] = function(self, ...)
				assert(not game.ui.combat, "a protected frame was changed in combat: " .. name)
				if name == "SetPoint" then Guard((select(2, ...))) end
				return original(self, ...)
			end
		end
		Guard(frame.parent)
		for _, point in ipairs(frame.points) do Guard(point[2]) end
	end
	local function Protect(frame)
		Guard(frame)
		frame.attributes = {}
		function frame:SetAttribute(name, value)
			assert(not game.ui.combat, "an attribute was changed in combat: " .. name)
			self.attributes[name] = value
			if self.OnAttribute then self:OnAttribute(name) end
		end
		function frame:GetAttribute(name) return self.attributes[name] end
		-- The type "click" of SecureActionButtonTemplate, for a button that hears only the release while the player's setting is to act on
		-- the press.
		frame:SetScript("OnClick", function(self, button)
			local kind = self.attributes[button == "LeftButton" and "*type1" or "*type2"] or self.attributes.type
			local target = kind == "click" and self.attributes.useOnKeyDown == false and self.attributes.clickbutton
			if target and target.enabled then target.scripts.OnClick(target, button) end
		end)
		return frame
	end

	-- As in the real one, the game loses its cast bar to a frame of the player that has no others in it, and gets it back from that.
	local function GiveCastbar(frame, name, unit, given)
		if name == "Castbar" and (unit or frame.__unit) == "player" and not frame.hasChildren and not frame.isChild then game.hasOwnCastbar = given end
	end

	local Methods = {}
	function Methods:EnableElement(name, unit)
		if self.elements[name] then return end
		assert(self[name] or name == "Auras", "there is nothing for the element " .. name)
		self.elements[name] = unit or self.__unit
		GiveCastbar(self, name, unit, false)
		-- As in the real one, which makes the text of the time when a cast bar is turned on.
		if name == "Castbar" and not self.Castbar.Time.binding then
			self.Castbar.Time.binding = {SetTextFormat = function(binding, text, parts) binding.text, binding.parts = text, parts end}
		end
		if type(self[name]) == "table" then self[name].__owner = self end
	end
	function Methods:DisableElement(name, unit)
		if not self.elements[name] then return end
		self.elements[name] = nil
		GiveCastbar(self, name, unit, true)
	end
	function Methods:IsElementEnabled(name) return self.elements[name] end
	function Methods:Tag(text, tag) self.tags[text] = tag end
	function Methods:Untag(text) self.tags[text] = nil end
	function Methods:UpdateAllElements() self.updates = (self.updates or 0) + 1 end
	function Methods:Enable() self.watched = true end
	function Methods:Disable() self.watched = false self:Hide() end
	function Methods:RegisterForClicks() end
	function Methods:CreateAurasElement()
		local container = env.CreateFrame("AuraContainer", nil, self)
		container.calls = {}
		container.groups = {}
		function container:AddGroup(filter, options)
			self.groups[#self.groups + 1] = {filter = filter, options = options, calls = {}, second = {}}
			return #self.groups
		end
		for _, name in ipairs({"SetAuraGroupEnabled", "SetFlowLayoutAnchorPoint", "SetFlowLayoutGrowthDirection", "SetFlowLayoutMaximumLineSize",
			"SetAuraGroupLayout", "SetAuraGroupMaxFrameCount", "SetAuraGroupFilterString", "SetAuraGroupSortMethod"}) do
			container[name] = function(self, group, ...)
				if name:find("Group") then self.groups[group].calls[name], self.groups[group].second[name] = ... else self.calls[name] = {group, ...} end
			end
		end
		return container
	end

	local function Init(frame, unit)
		frame.elements, frame.tags, frame.__unit = {}, {}, unit
		for name, method in pairs(Methods) do frame[name] = method end
		oUF.objects[#oUF.objects + 1] = frame
		-- A frame keeps the last unit it had while there is nobody for the new one.
		function frame:OnAttribute(name)
			local new = name == "unit" and self.attributes.unit
			if new and game.units[new] then self.__unit = new end
		end
		style(frame, unit)
		for _, name in ipairs({"Health", "Power", "Castbar", "ClassPower", "Runes", "AdditionalPower", "Range", "Totems", "AlternativePower", "ThreatIndicator"}) do
			if frame[name] then frame:EnableElement(name) end
		end
		for _, func in ipairs(callbacks) do func(frame) end
	end

	function oUF:RegisterStyle(_, func) style = func end
	function oUF:SetActiveStyle() end
	function oUF:HandleEventlessUnit(frame) frame.polled = true end
	function oUF:RegisterInitCallback(func) callbacks[#callbacks + 1] = func end
	function oUF:Spawn(unit, name)
		local frame = Protect(env.CreateFrame("Button", name, env.UIParent))
		Init(frame, unit)
		frame.attributes.unit = unit -- last, as in the real one: an error before this leaves a frame that cannot be clicked
		return frame
	end

	-- Makes and shows its children like SecureGroupHeader_Update, for a player without a group.
	local function UpdateHeader(header)
		if not header:IsVisible() then return end
		local count = 1 - (header.attributes.startingIndex or 1)
		for i = 1, math.max(1, count) do
			if not header.attributes["child" .. i] then
				header.attributes["child" .. i] = Protect(env.CreateFrame("Button", header.name .. "UnitButton" .. i, header))
			end
			local child = header.attributes["child" .. i]
			child.attributes.unit = nil
			child:SetShown(i <= count)
		end
	end
	function oUF:SpawnHeader(name, _, attributes)
		local header = Protect(env.CreateFrame("Frame", name, env.UIParent))
		header.shown = false
		for key, value in pairs(attributes) do header.attributes[key] = value end
		header.attributes.initialConfigFunction = "restricted code"
		header.OnAttribute = UpdateHeader
		header:SetScript("OnShow", UpdateHeader)
		function header:SetVisibility(text)
			self.visibility = text:gsub("^custom ", "")
			env.RegisterAttributeDriver(self, "state-visibility", self.visibility)
		end
		function header:styleFunction(child)
			child = env[child]
			local family = {child}
			for _, grandchild in ipairs(child.children) do if grandchild.attributes then family[#family + 1] = grandchild end end
			for i, frame in ipairs(family) do
				if #family > 1 then frame.hasChildren, frame.isChild = i == 1, i > 1 end
				Init(frame, frame.attributes["oUF-guessUnit"])
			end
		end
		oUF.headers[#oUF.headers + 1] = header
		return header
	end

	-- ##### Client ####################################################################################################
	local createFrame = env.CreateFrame
	env.CreateFrame = function(kind, name, parent, template)
		local frame = createFrame(kind, name, parent, template)
		return (template or ""):find("^Secure") and Protect(frame) or frame
	end
	env.RegisterAttributeDriver = function(frame, _, condition) frame.driver = condition end
	env.UnregisterAttributeDriver = function(frame) frame.driver = nil end
	env.RegisterUnitWatch = function(frame) frame.watched = true end
	local colorCurve = {AddPoint = function() end}
	env.C_CurveUtil = {
		CreateCurve = function() return {SetType = function() end, AddPoint = function() end} end,
		CreateColorCurve = function() return colorCurve end,
	}
	env.CurveConstants = {ScaleTo100 = {}}
	env.Enum = {
		LuaCurveType = {Step = 1}, StatusBarInterpolation = {Immediate = 0, ExponentialEaseOut = 1}, PowerType = {ComboPoints = 4, Mana = 0, Alternate = 10},
		CustomAuraButtonDispelTypeTextureStyle = {PreserveAsset = 1},
	}
	env.Enum.SecondsFormatterAbbreviation, env.Enum.SecondsFormatterInterval = {OneLetter = 1}, {Seconds = 0}
	env.Enum.DurationTextBindingProperty = {RemainingDuration = 0, TotalDuration = 4}
	env.AuraContainerSortMethod, env.AuraContainerSortDirection = {ExpirationOnly = 5, AuraInstanceIDOnly = 8}, {Normal = 0, Reverse = 1}
	env.UnitIsUnit = function(a, b)
		local target = b == "target" and game.target or b
		return target == game.SECRET and target or a == target
	end
	env.C_ClassColor = {GetClassColor = function() return oUF:CreateColor(0.5, 0.5, 0.5) end}
	env.AbbreviateNumbers = function(value) return value == game.SECRET and value or ("%dK"):format(value / 1000) end
	env.CompactArenaFrame = not game.forever and {} or nil
	env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
	-- game.units[unit] = {player, class, reaction, level, dead, ghost, offline}
	game.units = {player = {player = true, class = "MAGE", level = 60}}
	local function Ask(field, fallback)
		return function(unit)
			local value = (game.units[unit] or {})[field]
			if value == nil then return fallback end
			return value
		end
	end
	env.UnitIsPlayer, env.UnitReaction, env.UnitEffectiveLevel = Ask("player", false), Ask("reaction"), Ask("level", 1)
	env.UnitIsDead, env.UnitIsGhost = Ask("dead", false), Ask("ghost", false)
	env.UnitIsConnected = function(unit) return not Ask("offline", false)(unit) end
	env.UnitPowerType = function(unit) return 0, Ask("resource", "MANA")(unit) end
	env.UnitClass = function(unit) return "Class", Ask("class", "WARRIOR")(unit) end
	env.UnitHealth, env.UnitHealthMax, env.UnitPower, env.UnitPowerMax = Ask("health", 5000), Ask("maxHealth", 10000), Ask("power", 3), Ask("maxPower", 5)
	env.UnitPowerPercent = function(unit)
		assert(type(unit) == "string", "the game takes no secret as a unit")
		return Ask("percent", 50)(unit)
	end
	env.UnitHealthPercent = function(unit, _, curve)
		return curve == colorCurve and oUF:CreateColor(1, 0.25, 0) or Ask("percent", 50)(unit)
	end
	env.GetComboPoints = function() return 2 end
	env.UnitExists = function(unit) return game.units[unit] ~= nil end
	env.UnitThreatSituation, env.UnitIsPVP, env.UnitGetTotalAbsorbs = Ask("threat"), Ask("pvp", false), Ask("absorb", 0)
	env.UnitRace, env.UnitCreatureType, env.UnitClassification = Ask("race", "Human"), Ask("creature", "Beast"), Ask("classification", "normal")
	env.UnitHealthMissing, env.UnitPowerMissing, env.UnitIsAFK = Ask("missing", 0), Ask("missingPower", 0), Ask("away", false)
	env.GROUP = "Group"
	env.GetPVPTimer = function() return game.pvpTimer or 301000 end
	env.GetNumGroupMembers = function() return game.members or 0 end
	env.C_StringUtil = {
		TruncateWhenZero = function(value) return value ~= 0 and value or "" end,
		CreateSecondsFormatter = function()
			return {SetDefaultAbbreviation = function() end, SetMinInterval = function() end, SetMillisecondsThreshold = function() end}
		end,
	}
	env.C_ActionBar = {HasVehicleActionBar = function() return game.vehicle == true end, IsPossessBarVisible = function() return game.possessing == true end}
	env.STANDARD_TOTEM_PRIORITIES, env.SHAMAN_TOTEM_PRIORITIES = {1, 2, 3, 4}, {2, 1, 3, 4}
	return oUF
end
