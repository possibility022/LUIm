--- What the addon Prat takes care of. Two addons must not style the same thing, so LUIm leaves these parts alone and says so on its
--- settings page. The player turns them off in Prat, or lets the installer do it.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Chat = LUIm:GetModule("Chat") ---@type LUImChat

local C_Timer, hooksecurefunc, ipairs, type = C_Timer, hooksecurefunc, ipairs, type

-- modules: the ones of Prat that do it when they are on. setting: only when this one of theirs is set too.
local PARTS = {
	{id = "background", title = L["the background"], modules = {"Frames"}, setting = "framealphastatic"},
	{id = "tabs", title = L["the tabs"], modules = {"ChatTabs", "SideTabs"}},
	{id = "box", title = L["the box to type into"], modules = {"Editbox"}},
	{id = "buttons", title = L["the buttons beside the chat"], modules = {"Buttons", "OriginalButtons"}},
	{id = "font", title = L["the font"], modules = {"Font"}, setting = "fontface"},
	{id = "fading", modules = {"Fading"}}, -- on in Prat by default. The setting itself says so, this is nothing the page has to begin with
}

local function FindModule(name)
	local prat = _G.Prat
	local addon = type(prat) == "table" and prat.Addon
	return type(addon) == "table" and type(addon.GetModule) == "function" and addon:GetModule(name, true) or nil
end

local function IsBusy(part)
	for _, name in ipairs(part.modules) do
		local module = FindModule(name)
		if module and module:IsEnabled() then
			if not part.setting then return true end
			local value = module.db and module.db.profile[part.setting]
			if value and value ~= "" then return true end
		end
	end
	return false
end

---@param id string @ "background", "tabs", "box", "buttons", "font" or "fading"
---@return boolean
function Chat:IsLeftToPrat(id)
	for _, part in ipairs(PARTS) do
		if part.id == id then return IsBusy(part) end
	end
	return false
end

--- What Prat takes care of right now, for the settings page.
---@return string? list @ nil when it is nothing
function Chat:DescribePrat()
	local list
	for _, part in ipairs(PARTS) do
		if part.title and IsBusy(part) then list = list and list .. ", " .. part.title or part.title end
	end
	return list
end

--- Whether Prat sets the font and the size of the text in speech bubbles. LUIm does not touch them.
---@return boolean
function Chat:HasPratBubbles()
	local module = FindModule("Bubbles")
	return module ~= nil and module:IsEnabled() and module.db ~= nil and module.db.profile.font == true
end

--- Whether Prat sets the size of the text in the windows. It does so at every login, from settings of its own; without any it is 12.
---@return boolean
function Chat:HasPratSize()
	local module = FindModule("Font")
	return module ~= nil and module:IsEnabled()
end

local waiting = false

local function Update()
	waiting = false
	if Chat.enabled then
		Chat:Update()
		LUIm.callbacks:Fire("OptionsChanged")
	end
end

-- Another profile turns many of them off and on at once.
local function UpdateSoon()
	if waiting then return end
	waiting = true
	C_Timer.After(0, Update)
end

--- Follow the modules of Prat that are turned on and off while playing, which another profile does too, and the settings that matter here.
function Chat:WatchPrat()
	if type(_G.Prat) ~= "table" then return end
	UpdateSoon() -- Prat starts at the login too, maybe later, and drops a font it was not told to remember
	for _, part in ipairs(PARTS) do
		for _, name in ipairs(part.modules) do
			local module = FindModule(name)
			if module and type(module.SetEnabledState) == "function" then
				-- It is called first. So what Prat is about to take has the look of the game again before it does, and what it gives back, or shows
				-- of the game, is taken after that.
				hooksecurefunc(module, "SetEnabledState", function(_, enabled)
					if enabled then Update() end
					UpdateSoon()
				end)
			end
			if module and part.setting and type(module.OnValueChanged) == "function" then
				hooksecurefunc(module, "OnValueChanged", UpdateSoon)
			end
		end
	end
end
