--- What the switches of the dock do. A switch is only there while `available` says that the client and LUIm have its
--- feature. What is hidden here is hidden for the session; `restore` brings it back when the dock is turned off.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Dock = LUIm:GetModule("Dock") ---@type LUImDock

local ipairs, pairs, type = ipairs, pairs, type

-- ####################################################################################################################
-- ##### Chat #########################################################################################################
-- ####################################################################################################################

-- The frames of the game are only hidden and shown. All that is known about them is kept here, not on them. The box to type
-- into belongs to the screen and stays.
local hidden = false
local taken = {} -- what was hidden here and has to come back
local windows = {} -- which of the regions are chat windows
local hooked = {}
local watching = false

local function Take(region)
	taken[region] = true
	region:Hide()
	-- The game remembers a window that was hidden as closed, and after a reload it would close a window of the player's own for
	-- good. Tell it that the window is still shown.
	if windows[region] and type(_G.SetChatWindowShown) == "function" then _G.SetChatWindowShown(region:GetID(), true) end
end

-- The game shows them again by itself now and then, when another tab is chosen for example.
local function OnShow(region)
	if hidden then Take(region) end
end

local function Include(region, isWindow)
	if not region then return end
	windows[region] = isWindow or nil
	if not hooked[region] then
		hooked[region] = true
		region:HookScript("OnShow", OnShow)
	end
	if region:IsShown() then Take(region) end
end

local function HideAll()
	for _, name in ipairs(_G.CHAT_FRAMES) do
		Include(_G[name], true)
		Include(_G[name .. "Tab"])
		Include(_G[name .. "Minimized"])
	end
	Include(_G.GeneralDockManager)
end

local function SetChatShown(shown)
	if shown ~= hidden then return end -- it is so already
	hidden = not shown
	if hidden then
		-- A whisper can open a new window at any time.
		if not watching and type(_G.FCF_OpenTemporaryWindow) == "function" then
			watching = true
			hooksecurefunc("FCF_OpenTemporaryWindow", function()
				if hidden then HideAll() end
			end)
		end
		HideAll()
		return
	end
	-- Of the docked windows only the chosen one is seen, which may be another one by now.
	local selected = _G.GENERAL_CHAT_DOCK and _G.FCFDock_GetSelectedWindow and _G.FCFDock_GetSelectedWindow(_G.GENERAL_CHAT_DOCK)
	local back = taken
	taken = {}
	for region in pairs(back) do
		if not (windows[region] and selected and region.isDocked and region ~= selected) then region:Show() end
	end
	if selected then selected:Show() end
end

Dock.features[#Dock.features + 1] = {
	id = "chat", title = L["Chat"], icon = "chat",
	desc = L["Shows or hides the chat windows. The box to type into stays."],
	available = function() return type(_G.CHAT_FRAMES) == "table" end,
	isOn = function() return not hidden end,
	set = SetChatShown,
	restore = function() SetChatShown(true) end,
}

-- ####################################################################################################################
-- ##### Damage Meter #################################################################################################
-- ####################################################################################################################

-- The switch of the game's own settings. It is the player's setting, so it stays as it is when the dock is turned off.
local CVAR = "damageMeterEnabled"

Dock.features[#Dock.features + 1] = {
	id = "damage", title = L["Damage"], icon = "damage",
	desc = L["Turns the damage meter of the game on or off."],
	available = function()
		local meter, cvars = _G.C_DamageMeter, _G.C_CVar
		if not (meter and type(meter.IsDamageMeterAvailable) == "function" and cvars and cvars.GetCVar(CVAR) ~= nil) then return false end
		return (meter.IsDamageMeterAvailable()) == true
	end,
	isOn = function() return _G.C_CVar.GetCVar(CVAR) == "1" end,
	set = function(shown) _G.C_CVar.SetCVar(CVAR, shown and "1" or "0") end,
}

-- ####################################################################################################################
-- ##### Group Frames #################################################################################################
-- ####################################################################################################################

local function GetUnitFrames()
	local module = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames?
	return module and module.enabled and module or nil
end

local function SetGroupsShown(shown)
	local unitFrames = GetUnitFrames()
	if unitFrames then unitFrames:SetGroupsHidden(not shown) end
end

Dock.features[#Dock.features + 1] = {
	id = "group", title = L["Group"], icon = "raid",
	desc = L["Shows or hides the party and raid frames of LUIm. In combat they follow when it ends."],
	available = function() return GetUnitFrames() ~= nil end,
	isOn = function()
		local unitFrames = GetUnitFrames()
		return unitFrames ~= nil and not unitFrames.groupsHidden
	end,
	set = SetGroupsShown,
	restore = function()
		local unitFrames = GetUnitFrames()
		if unitFrames and unitFrames.groupsHidden then SetGroupsShown(true) end
	end,
}

-- ####################################################################################################################
-- ##### Threat Meter #################################################################################################
-- ####################################################################################################################

-- LUIm measures no threat: the switch shows and hides the window of an addon, only through what that addon offers itself.

--- The addons that are known, the preferred one first. `window` gives the one of a loaded addon, `set` shows or hides it.
local METERS = {
	{id = "omen", title = "Omen",
		window = function()
			local omen = _G.Omen
			return type(omen) == "table" and type(omen.Toggle) == "function" and _G.OmenAnchor or nil
		end,
		-- As with /omen toggle. Omen itself keeps the window away while it is set to show in groups only.
		set = function(shown) _G.Omen:Toggle(shown) end},
	-- Damage, healing and threat in one; its function toggles all of its windows, as its key binding does.
	{id = "forevermeter", title = "Forever Meter",
		window = function() return type(_G.ForeverMeter_Toggle) == "function" and _G.ForeverMeterFrame or nil end,
		set = function(shown, window)
			if window:IsShown() ~= shown then _G.ForeverMeter_Toggle() end
		end},
}

local hiddenByDock = {} -- the ids of the meters the dock has hidden
local followed = {} -- the windows whose OnShow and OnHide are hooked

-- The window of a meter, or nil.
local function Find(meter)
	local window = meter.window()
	-- A protected window could not follow the switch in combat.
	if not window or window:IsProtected() then return end
	if not followed[window] then
		followed[window] = true
		-- The addon shows and hides it by itself too; the switch follows.
		local function Follow()
			if window:IsShown() then hiddenByDock[meter.id] = nil end -- it is back, so nothing is left to restore
			if Dock.enabled and Dock.shown then Dock:Paint() end
		end
		window:HookScript("OnShow", Follow)
		window:HookScript("OnHide", Follow)
	end
	return window
end

local function GetThereMeters()
	local there = {}
	for _, meter in ipairs(METERS) do
		if Find(meter) then there[#there + 1] = {value = meter.id, text = meter.title} end
	end
	return there
end

-- The one of the switch and its window: the chosen one, or else the first that is there.
local function GetChosen()
	local chosen, meter, window = Dock.db.profile.threatMeter, nil, nil
	for _, known in ipairs(METERS) do
		local found = Find(known)
		if found and (not meter or known.id == chosen) then meter, window = known, found end
	end
	return meter, window
end

local function SetThreatShown(shown)
	local meter, window = GetChosen()
	if not meter then return end
	LUIm.Call(meter.set, shown, window)
	hiddenByDock[meter.id] = not window:IsShown() and not shown or nil
end

--- The choice on the settings page, only while there is something to choose.
function Dock:CreateThreatSection()
	if #GetThereMeters() < 2 then return end
	return {title = L["Threat Meter"], rows = {
		{kind = "dropdown", name = L["Switch \"Threat\""], desc = L["The addon whose window the switch shows and hides."], items = GetThereMeters,
			get = function()
				local meter = GetChosen()
				return meter and meter.id
			end,
			set = function(id)
				self.db.profile.threatMeter = id
				if self.enabled then self:Update() end
			end},
	}}
end

Dock.features[#Dock.features + 1] = {
	id = "threat", title = L["Threat"], icon = "threat",
	desc = L["Shows or hides the window of your threat meter."],
	available = function() return GetChosen() ~= nil end,
	isOn = function()
		local _, window = GetChosen()
		return window ~= nil and window:IsShown() and true or false
	end,
	set = SetThreatShown,
	restore = function()
		for _, meter in ipairs(METERS) do
			local window = Find(meter)
			if window and hiddenByDock[meter.id] then LUIm.Call(meter.set, true, window) end
		end
		hiddenByDock = {}
	end,
}
