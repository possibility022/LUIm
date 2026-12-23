--- The addon's own table, which every file gets as its second argument, and what all other files build on.

---@type string
local addonName, LUIm = ...

---@class LUIm
---@field UI UIToolkit
---@field db table @ the AceDB database, there from ADDON_LOADED on
_G.LUIm = LUIm

local geterrorhandler, pcall, print, select = geterrorhandler, pcall, print, select

LUIm.name = addonName

--- The version the packager has written into the TOC. A working tree still has the keyword there.
---@return string?
function LUIm.GetVersion()
	local version = C_AddOns.GetAddOnMetadata(addonName, "Version")
	if version and version:find("^@") then return "dev" end
	return version
end

-- ####################################################################################################################
-- ##### Client #######################################################################################################
-- ####################################################################################################################

local clientVersion = GetBuildInfo()
-- By version: early Forever builds reported the project id of Retail.
LUIm.IsForever = clientVersion ~= nil and clientVersion:match("^1%.60%.") ~= nil
LUIm.IsRetail = _G.WOW_PROJECT_ID == _G.WOW_PROJECT_MAINLINE and not LUIm.IsForever

LUIm.playerClass = select(2, UnitClass("player"))

-- ####################################################################################################################
-- ##### Texts ########################################################################################################
-- ####################################################################################################################

--- Texts for the player. The key is the English text; a translation is an entry in this table.
LUIm.L = setmetatable({}, {__index = function(_, key) return key end})

function LUIm:Print(text)
	print("|cff00d1ffLUIm:|r " .. text)
end

-- ####################################################################################################################
-- ##### Calls and Callbacks ##########################################################################################
-- ####################################################################################################################

--- Call a function. An error in it is reported and does not stop the caller.
---@param func function
---@return boolean ok
function LUIm.Call(func, ...)
	local ok, err = pcall(func, ...)
	if not ok then geterrorhandler()(err) end
	return ok
end

--- Reload the interface. Only from a click of the player.
function LUIm.Reload()
	LUIm.Call(_G.C_UI.Reload)
	-- Only if the game did not do it.
	C_Timer.After(1, function() LUIm:Print(LUIm.L["The interface was not reloaded. Please type /reload now."]) end)
end

--- Play a sound of the game, when the client has it.
---@param name string @ in SOUNDKIT
function LUIm.PlaySound(name)
	local sounds = _G.SOUNDKIT
	if sounds and sounds[name] then _G.PlaySound(sounds[name]) end
end

-- LUIm.RegisterCallback(owner, event, method or function), LUIm.UnregisterCallback(owner, event). Events:
--   ColorsChanged    a color of the table or the accent is another one now
--   ProfileChanged   another profile is in use, or the current one was replaced; modules are up to date already
--   OptionsChanged   a module changed something by itself that its options show
--   BagsChanged      the bags of LUIm took the place of the ones of the game, or gave it back
--   FavoritesChanged the player has marked an item of the bags or taken the mark away
--   StorageChanged   something else is saved about what the characters have, see modules/storage/storage.lua
--   ModulesChanged   modules were turned on or off, after all of them
LUIm.callbacks = LibStub("CallbackHandler-1.0"):New(LUIm)
