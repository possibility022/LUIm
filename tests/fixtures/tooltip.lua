-- The tooltips of the game, as far as the module touches them: the order in which the game fills one from its data, asks other addons about the
-- lines, and shows it. Not a test itself, tests/fixtures/addon.lua loads it.
--   game.ShowUnit(unit, data?)   the game shows the tooltip of a unit at the default place, as for one in the world
--   tooltip.lines                the texts in it, one for each line
return function(game)
	local env, ui = game.env, game.ui

	env.hooksecurefunc = function(object, name, hook)
		if type(object) == "string" then object, name, hook = env, object, name end
		local original = object[name]
		object[name] = function(...)
			local result = original(...)
			hook(...)
			return result
		end
	end
	env.canaccesstable = function() return true end

	env.Enum.TooltipDataType = {Item = 0, Spell = 1, Unit = 2, PetAction = 11, Macro = 25}
	env.Enum.TooltipDataLineType = {None = 0, UnitName = 2, UnitOwner = 16, UnitLevel = 47, UnitType = 48, UnitDead = 49}
	local calls = {tooltip = {}, line = {}, after = {}}
	game.tooltipCalls = calls
	local function Adder(list)
		return function(kind, func)
			assert(kind and func)
			list[kind] = list[kind] or {}
			table.insert(list[kind], func)
		end
	end
	env.TooltipDataProcessor = {
		AddTooltipPreCall = Adder(calls.tooltip), AddTooltipPostCall = Adder(calls.after), AddLinePreCall = Adder(calls.line),
	}
	local function Ask(list, kind, ...)
		for _, func in ipairs(list[kind] or {}) do
			local ok, result = pcall(func, ...)
			if not ok then ui.errors[#ui.errors + 1] = result end
			if ok and result then return true end
		end
	end

	local function Script(frame, event, ...)
		if frame.scripts[event] then frame.scripts[event](frame, ...) end
	end

	local function CreateTooltip(name, forbidden)
		local tooltip = env.CreateFrame("GameTooltip", name, env.UIParent)
		tooltip.shown, tooltip.lines, tooltip.padding, tooltip.minimum = false, {}, {0, 0, 0, 0}, 0
		tooltip:SetFrameStrata("TOOLTIP")
		tooltip.NineSlice = env.CreateFrame("Frame", nil, tooltip)
		tooltip.StatusBar = env.CreateFrame("StatusBar", nil, tooltip)
		tooltip.StatusBar.shown = false
		function tooltip:IsForbidden() return forbidden == true end

		-- As wide and as high as its text, like the one of the client: 10 around it, and 16 for a line.
		local function Resize(self)
			local width = self.minimum
			for _, line in ipairs(self.lines) do width = math.max(width, #tostring(line) * 7) end
			self.width, self.height = width + 20 + self.padding[1] + self.padding[3], 20 + #self.lines * 16 + self.padding[2] + self.padding[4]
		end
		function tooltip:SetPadding(right, bottom, left, top) self.padding = {right, bottom, left, top} Resize(self) end
		function tooltip:SetMinimumWidth(width) self.minimum = width Resize(self) end
		function tooltip:ClearLines()
			self.lines, self.minimum = {}, 0
			Script(self, "OnTooltipCleared")
		end
		function tooltip:SetOwner(owner, anchor)
			self:Hide()
			self:ClearLines()
			self:ClearAllPoints()
			self.owner, self.anchor = owner, anchor
		end
		function tooltip:GetOwner() return self.owner end
		function tooltip:IsOwned(owner) return self.owner == owner end
		function tooltip:SetText(text)
			self:ClearLines()
			self:AddLine(text)
		end
		function tooltip:AddLine(text) self.lines[#self.lines + 1] = text Resize(self) end
		function tooltip:AddDoubleLine(left, right) self:AddLine(left .. " | " .. right) end
		local show = tooltip.Show
		function tooltip:Show()
			if #self.lines == 0 then return self:Hide() end
			show(self)
		end
		tooltip:SetScript("OnShow", function(self) self:SetPadding(0, 0, 0, 0) end)
		tooltip:SetScript("OnHide", function(self)
			self.owner, self.info = nil, nil
			self:SetPadding(0, 0, 0, 0)
			self.StatusBar:Hide()
			self.NineSlice:Show()
		end)

		function tooltip:GetProcessingTooltipInfo() return self.info end
		function tooltip:ProcessInfo(info)
			local data = info.tooltipData
			if not info.append then self:ClearLines() end
			self.info = info
			if Ask(calls.tooltip, data.type, self, data) then return false end
			for _, line in ipairs(data.lines) do
				if not Ask(calls.line, line.type, self, line) then self:AddLine(line.leftText) end
			end
			if data.type == env.Enum.TooltipDataType.Unit then
				self.StatusBar:Show()
				Script(self.StatusBar, "OnValueChanged", 1)
			end
			Ask(calls.after, data.type, self, data)
			self:Show()
			return true
		end
		function tooltip:SetUnit(unit) return self:ProcessInfo({tooltipData = game.GetUnitData(unit)}) end
		return tooltip
	end
	game.CreateTooltip = CreateTooltip

	--- {name, owner?, guild?, level, kind?, dead?} are texts of the lines; a line without a type is one like that of a zone.
	function game.GetUnitData(unit)
		local kinds = env.Enum.TooltipDataLineType
		local lines = {{type = kinds.UnitName, leftText = "name of " .. unit, unitToken = unit}}
		local texts = (game.units[unit] or {}).lines or {}
		lines[#lines + 1] = texts.guild and {type = kinds.None, leftText = texts.guild}
		lines[#lines + 1] = {type = kinds.UnitLevel, leftText = "Level 60 Human (Player)"}
		-- Whether the class of a player has this type in the client is not known; Forever does not give it any.
		lines[#lines + 1] = {type = kinds.UnitType, leftText = (game.units[unit] or {}).player and "Class" or "Beast"}
		lines[#lines + 1] = texts.dead and {type = kinds.UnitDead, leftText = "Corpse"}
		for _, text in ipairs(texts) do lines[#lines + 1] = {type = kinds.None, leftText = text} end
		return {type = env.Enum.TooltipDataType.Unit, guid = "guid-" .. unit, lines = lines}
	end
	env.SecureButton_GetUnit = function(frame) return frame.attributes and frame.attributes.unit end
	env.UnitTokenFromGUID = function(guid) return guid:match("^guid%-(.+)") end

	env.GameTooltip = CreateTooltip("GameTooltip")
	for _, name in ipairs({"ShoppingTooltip1", "ShoppingTooltip2", "ItemRefTooltip"}) do CreateTooltip(name) end
	env.GameTooltipDefaultContainer = env.CreateFrame("Frame", nil, env.UIParent)
	env.GameTooltipDefaultContainer:SetPoint("BOTTOMRIGHT", env.UIParent, "BOTTOMRIGHT", -9, 85)
	env.GameTooltip_SetDefaultAnchor = function(tooltip, owner)
		tooltip:SetOwner(owner, "ANCHOR_NONE")
		tooltip:SetPoint("BOTTOMRIGHT", env.GameTooltipDefaultContainer, "BOTTOMRIGHT", 0, 0)
	end
	function game.ShowUnit(unit, data)
		env.GameTooltip_SetDefaultAnchor(env.GameTooltip, env.UIParent)
		return env.GameTooltip:ProcessInfo({tooltipData = data or game.GetUnitData(unit)})
	end

	local function Field(field)
		return function(unit)
			assert(type(unit) == "string", "the game takes no secret as a unit")
			return (game.units[unit] or {})[field]
		end
	end
	env.UnitName, env.GetGuildInfo, env.UnitIsInMyGuild = Field("name"), Field("guild"), Field("myGuild")
	-- `faction = false` is a player without one.
	local GetFaction = Field("faction")
	env.UnitFactionGroup = function(unit)
		local faction = GetFaction(unit)
		if faction == nil then return "Alliance", "Alliance" end
		return faction or nil, faction or nil
	end
end
