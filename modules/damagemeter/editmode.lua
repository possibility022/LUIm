--- Height, space and numbers of the entries belong to a layout of the Edit Mode. On a click of the player LUIm writes them there: into a layout of its
--- own, a copy of the one in use, which then becomes the active one. This is the only place that calls `SaveLayouts` and `SetActiveLayout`.
---
--- Why the interface is reloaded: the game answers `SetActiveLayout` at once with an event, and everything the Edit Mode arranges then would be done in
--- the name of LUIm. After that the meter could not calculate with secret values any more, and more could be blocked. A reload ends that before
--- anything comes of it. So both calls and the reload are in one click, with nothing in between that waits.
---
--- How the game counts: the active layout is a place in a list with its presets in front (three in Forever, two on Retail) and the saved layouts behind
--- them, those of the account first, then those of the character. `C_EditMode.GetLayouts` returns only the saved ones, but this place. Other characters
--- remember such a place too. So the layout of LUIm is one of the character and stands at the end: no other one gets another place.
---
--- The layouts of the player are only ever copied. Anything here that is not as expected ends it before the first call.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Meter = LUIm:GetModule("DamageMeter") ---@type LUImDamageMeter
local UI = LUIm.UI

local abs, C_Timer, InCombatLockdown, ipairs, pairs, type = math.abs, C_Timer, InCombatLockdown, ipairs, pairs, type

-- What the look was drawn for. The game has a name for the numbers, see Enum.DamageMeterNumbers: this is the total and the value per second.
local HEIGHT, SPACE, NUMBERS = 23, 6, "Compact"
Meter.HEIGHT, Meter.SPACE = HEIGHT, SPACE

local NAME = "LUIm"
local ROUNDED = 0.06 -- the game saves places with one decimal

---@class LUImMeterPlan
---@field before table @ what the game has saved now
---@field after table @ the same with the layout of LUIm
---@field place number @ of the layout of LUIm among the saved ones
---@field index number @ of it for the game, which counts its presets too
---@field active number @ the one in use now, counted that way
---@field name string @ of the layout of LUIm
---@field source table @ the layout it is a copy of
---@field new boolean @ there was none yet

-- ####################################################################################################################
-- ##### Reading ######################################################################################################
-- ####################################################################################################################

local function IsList(list)
	if type(list) ~= "table" then return false end
	local count = 0
	for _ in pairs(list) do count = count + 1 end
	return count == #list
end

local function IsLayout(layout)
	if type(layout) ~= "table" or type(layout.layoutName) ~= "string" or type(layout.layoutType) ~= "number" or not IsList(layout.systems) then return false end
	for _, system in ipairs(layout.systems) do
		if type(system) ~= "table" or type(system.system) ~= "number" or type(system.anchorInfo) ~= "table" or not IsList(system.settings) then return false end
		for _, entry in ipairs(system.settings) do
			if type(entry) ~= "table" or type(entry.setting) ~= "number" or type(entry.value) ~= "number" then return false end
		end
	end
	return #layout.systems > 0
end

local function HasAll()
	local api, enum = _G.C_EditMode, _G.Enum
	for _, name in ipairs({"GetLayouts", "SaveLayouts", "SetActiveLayout"}) do
		if type(api) ~= "table" or type(api[name]) ~= "function" then return false end
	end
	return type(_G.C_UI) == "table" and type(_G.C_UI.Reload) == "function" and _G.EditModeManagerFrame ~= nil and _G.EditModePresetLayoutManager ~= nil
		and _G.EditModeSettingDisplayInfoManager ~= nil and type(enum.EditModeLayoutType) == "table" and type(enum.EditModeDamageMeterSetting) == "table"
		and type(enum.EditModePresetLayoutsMeta) == "table" and type(enum.EditModeSystem) == "table" and enum.EditModeSystem.DamageMeter ~= nil
end

--- What the game has saved, and all layouts in the order it counts them. Everything is compared with what the Edit Mode itself has.
---@return table? saved
---@return table[]? all
---@return number? presets
local function Read()
	local types = _G.Enum.EditModeLayoutType
	local saved, all = _G.C_EditMode.GetLayouts(), _G.EditModePresetLayoutManager:GetCopyOfPresetLayouts()
	if type(saved) ~= "table" or not IsList(saved.layouts) or not IsList(all) then return end
	local presets = #all
	if presets ~= _G.Enum.EditModePresetLayoutsMeta.NumValues then return end
	for _, layout in ipairs(all) do
		if not IsLayout(layout) or layout.layoutType ~= types.Preset then return end
	end
	for _, layout in ipairs(saved.layouts) do
		if not IsLayout(layout) or layout.layoutType ~= types.Account and layout.layoutType ~= types.Character then return end
		all[#all + 1] = layout
	end
	local shown = _G.EditModeManagerFrame.layoutInfo
	if type(shown) ~= "table" or not IsList(shown.layouts) or #shown.layouts ~= #all or shown.activeLayout ~= saved.activeLayout then return end
	for i, layout in ipairs(all) do
		if shown.layouts[i].layoutName ~= layout.layoutName or shown.layouts[i].layoutType ~= layout.layoutType then return end
	end
	if not all[saved.activeLayout] then return end
	return saved, all, presets
end

-- The game saves steps, not what it shows. Its own tables know how to get from one to the other.
local function GetValues()
	local settings = _G.Enum.EditModeDamageMeterSetting
	local infos = _G.EditModeSettingDisplayInfoManager:GetSystemSettingDisplayInfoMap(_G.Enum.EditModeSystem.DamageMeter)
	local values = {}
	local function Add(setting, shown)
		local info = setting and infos and infos[setting]
		local value = info and shown and info:ConvertValue(shown, false)
		if type(value) ~= "number" or info:ConvertValueForDisplay(value) ~= shown then return false end
		values[setting] = value
		return true
	end
	if Add(settings.BarHeight, HEIGHT) and Add(settings.Padding, SPACE) and Add(settings.Numbers, (_G.Enum.DamageMeterNumbers or {})[NUMBERS]) then return values end
end

--- Look at the settings of the meter in a layout.
---@param values table<number, number>
---@param write boolean?
---@return boolean complete @ each of them is there once
---@return boolean same @ and has the value already
local function Compare(layout, values, write)
	local meter
	for _, system in ipairs(layout.systems) do
		if system.system == _G.Enum.EditModeSystem.DamageMeter then
			if meter then return false, false end
			meter = system
		end
	end
	if not meter then return false, false end
	local wanted, found, same = 0, {}, true
	for _ in pairs(values) do wanted = wanted + 1 end
	for _, entry in ipairs(meter.settings) do
		local value = values[entry.setting]
		if value then
			if found[entry.setting] then return false, false end
			found[entry.setting], wanted = true, wanted - 1
			same = same and entry.value == value
			if write then entry.value = value end
		end
	end
	return wanted == 0, same and wanted == 0
end

-- ####################################################################################################################
-- ##### Planning #####################################################################################################
-- ####################################################################################################################

-- The layout LUIm has made for this character. One of the player with the same name is not touched: nothing was noted about it.
local function FindOwn(saved)
	local name, place = Meter.db.char.layout, nil
	for i, layout in ipairs(saved.layouts) do
		if name and layout.layoutName == name and layout.layoutType == _G.Enum.EditModeLayoutType.Character then
			if place then return end
			place = i
		end
	end
	return place
end

local function FindName(all)
	local taken = {}
	for _, layout in ipairs(all) do taken[layout.layoutName] = true end
	local name, number = NAME, 1
	while taken[name] do
		number = number + 1
		name = NAME .. number
	end
	local check = _G.C_EditMode.IsValidLayoutName
	if type(check) ~= "function" or check(name) then return name end
end

-- What speaks against touching the Edit Mode right now.
local function GetObstacle()
	if not HasAll() then return L["This game does not offer what is needed for that."] end
	if InCombatLockdown() then return L["Not in a fight. Try it again afterwards."] end
	local manager = _G.EditModeManagerFrame
	if manager:IsShown() or manager.editModeActive or manager.hasActiveChanges then return L["Close the Edit Mode first, and save or drop your changes there."] end
	if manager.overrideLayoutInfo or type(manager.CanEnterEditMode) == "function" and not manager:CanEnterEditMode() then return L["The game does not allow the Edit Mode now."] end
end

local UNKNOWN = L["The layouts of the Edit Mode look different from what LUIm knows. Nothing was changed."]

--- Work out what would be saved. Nothing is changed yet.
---@return LUImMeterPlan? plan
---@return string? reason @ why there is none
local function Plan()
	local reason = GetObstacle()
	if reason then return nil, reason end
	local saved, all, presets = Read()
	local values = GetValues()
	if not saved or not values then return nil, UNKNOWN end
	local source = all[saved.activeLayout]
	local complete, same = Compare(source, values)
	if not complete then return nil, UNKNOWN end
	if same then return nil, L["The layout \"%s\" has these values already."]:format(source.layoutName) end

	local layout, after, place = LUIm.Copy(source), LUIm.Copy(saved), FindOwn(saved)
	local new = place == nil
	if new then
		local count, character = 0, _G.Enum.EditModeLayoutType.Character
		for _, other in ipairs(saved.layouts) do
			if other.layoutType == character then count = count + 1 end
		end
		local constants = _G.Constants and _G.Constants.EditModeConsts
		local most = constants and constants.EditModeMaxLayoutsPerType
		if type(most) ~= "number" then return nil, UNKNOWN end
		if count >= most then return nil, L["There is no free place: this character has %d layouts of its own, and the game allows no more. Delete one in the Edit Mode first."]:format(count) end
		place = #saved.layouts + 1
		layout.layoutName = FindName(all)
		if not layout.layoutName then return nil, UNKNOWN end
	else
		layout.layoutName = saved.layouts[place].layoutName
	end
	layout.layoutType, layout.layoutIndex = _G.Enum.EditModeLayoutType.Character, nil -- only presets have the last one
	Compare(layout, values, true)
	after.layouts[place] = layout
	return {before = saved, after = after, place = place, index = presets + place, active = saved.activeLayout, name = layout.layoutName, source = source, new = new}
end

-- ####################################################################################################################
-- ##### Doing It #####################################################################################################
-- ####################################################################################################################

local function IsSame(a, b)
	if type(a) == "number" and type(b) == "number" then return abs(a - b) < ROUNDED end
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for key, value in pairs(a) do
		if not IsSame(value, b[key]) then return false end
	end
	for key in pairs(b) do
		if a[key] == nil then return false end
	end
	return true
end

-- Whether the game has taken exactly what it was given.
local function IsSaved(plan)
	local now = _G.C_EditMode.GetLayouts()
	return type(now) == "table" and now.activeLayout == plan.active and IsSame(now.layouts, plan.after.layouts)
end

-- What runs in the name of LUIm must not go on. The call comes from the click of the player.
local function Reload(name)
	Meter.db.char.check = name
	LUIm.Call(_G.C_UI.Reload)
	-- Only if the game did not do it.
	C_Timer.After(1, function() LUIm:Print(L["The interface was not reloaded. Please type /reload now."]) end)
end

--- Save the layout of LUIm and use it. Everything is looked up again: time has passed since the question.
---@return string? reason @ why nothing was done
function Meter:UseOwnLayout()
	local plan, reason = Plan()
	if not plan then return reason end
	local api, char = _G.C_EditMode, self.db.char
	LUIm.Call(api.SaveLayouts, plan.after)
	if not IsSaved(plan) then
		-- The one in use is still the one of the player. Put back what was there.
		LUIm.Call(api.SaveLayouts, plan.before)
		return Reload(plan.name)
	end
	-- Noted before the next step, so that the layout is known as the one of LUIm if that fails.
	char.layout = plan.name
	if plan.index ~= plan.active then
		char.before = {name = plan.source.layoutName, type = plan.source.layoutType, index = plan.active}
		LUIm.Call(api.SetActiveLayout, plan.index)
	end
	Reload(plan.name)
end

-- The layout that was in use before the one of LUIm, wherever it is now.
local function FindBefore(all)
	local before, index = Meter.db.char.before, nil
	if not before then return end
	local function Fits(layout) return layout and layout.layoutName == before.name and layout.layoutType == before.type end
	if Fits(all[before.index]) then return before.index end
	for i, layout in ipairs(all) do
		if Fits(layout) then
			if index then return end -- two with this name: it is not known which one
			index = i
		end
	end
	return index
end

--- Use the layout from before again. The one of LUIm stays.
---@return string? reason @ why nothing was done
function Meter:LeaveOwnLayout()
	local reason = GetObstacle()
	if reason then return reason end
	local saved, all = Read()
	if not saved then return UNKNOWN end
	local index = FindBefore(all)
	if not index then return L["The layout \"%s\" was not found. Choose another one in the Edit Mode."]:format((self.db.char.before or {}).name or "?") end
	if index ~= saved.activeLayout then LUIm.Call(_G.C_EditMode.SetActiveLayout, index) end
	Reload(all[index].layoutName)
end

-- The name of the layout in use, as the Edit Mode has it.
local function GetActiveName()
	local shown = _G.EditModeManagerFrame and _G.EditModeManagerFrame.layoutInfo
	local layout = shown and shown.layouts and shown.layouts[shown.activeLayout]
	return layout and layout.layoutName
end

--- Say after the reload what has become of it.
function Meter:CheckLayout()
	if not self.db.char.check then return end
	C_Timer.After(5, function()
		local char = self.db.char
		local wanted, active = char.check, GetActiveName()
		if not wanted then return end
		char.check = nil
		if active == wanted then
			LUIm:Print(L["The Edit Mode uses the layout \"%s\" now."]:format(active))
		else
			LUIm:Print(L["The game has not kept the layout \"%s\". It uses \"%s\"."]:format(wanted, active or "?"))
		end
	end)
end

-- ####################################################################################################################
-- ##### Questions ####################################################################################################
-- ####################################################################################################################

local function Ask(title, text, accept, onAccept)
	local buttons = {{text = _G.CANCEL or L["Cancel"]}, {text = accept, style = "Primary", onClick = function()
		local reason = onAccept()
		if reason then LUIm:Print(reason) end
	end}}
	UI:ShowDialog(LUIm.Options.window, {title = title, text = text, buttons = accept and buttons or {{text = L["OK"], style = "Primary"}}})
end

--- The player wants the values in the Edit Mode.
function Meter:AskForLayout()
	local title = L["Set up the Edit Mode"]
	local plan, reason = Plan()
	if not plan then return Ask(title, reason) end
	local text
	if plan.index == plan.active then
		text = L["The layout \"%s\" of LUIm gets the values of the meter."]:format(plan.name)
	elseif plan.new then
		text = L["LUIm makes a copy of your layout \"%s\" with the name \"%s\", sets the meter there and uses it. Your own layouts stay as they are."]:format(plan.source.layoutName, plan.name)
	else
		text = L["LUIm replaces its layout \"%s\" with a new copy of \"%s\", sets the meter there and uses it. What you have changed in \"%s\" is lost. Your own layouts stay as they are."]
			:format(plan.name, plan.source.layoutName, plan.name)
	end
	Ask(title, text .. "\n\n" .. L["The interface is reloaded right away."], L["Set and reload"], function() return self:UseOwnLayout() end)
end

--- The player wants the layout from before.
function Meter:AskForReturn()
	local before = self.db.char.before
	Ask(L["Back to your layout"], L["The Edit Mode uses \"%s\" again. The layout of LUIm stays there."]:format(before and before.name or "?") .. "\n\n" .. L["The interface is reloaded right away."],
		L["Back and reload"], function() return self:LeaveOwnLayout() end)
end

--- What the settings say about it.
---@return string
function Meter.DescribeLayout()
	local text = L["In use now: the layout \"%s\"."]:format(GetActiveName() or "?")
	if Meter:CanReturn() then text = text .. " " .. L["Before that it was \"%s\"."]:format(Meter.db.char.before.name) end
	return text
end

--- Whether the layout of LUIm is in use, and there was another one before.
---@return boolean
function Meter:CanReturn() return self.db.char.before ~= nil and self.db.char.layout ~= nil and GetActiveName() == self.db.char.layout end
