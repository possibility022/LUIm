--- The page of the installer for settings of the game itself: how things to use are marked, see modules/extras/glow.lua. Nothing is chosen at first, because
--- these settings belong to the player and not to a profile of LUIm.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Installer = LUIm.Installer ---@type LUImInstaller
local Extras = LUIm:GetModule("Extras") ---@type LUImExtras

-- What LUIm suggests for each kind.
local SUGGESTED = {glow = "sparkles", icon = "far"}

local chosen = {}

local function Row(kind, name, desc)
	local function IsSet() return Extras:GetMark(kind) == SUGGESTED[kind] end
	return {
		kind = "toggle", name = name, desc = desc, wide = true,
		hidden = function() return not Extras:HasMarks(kind) end,
		-- On, and nothing to do, while the game is set like this.
		disabled = IsSet, get = function() return IsSet() or chosen[kind] == true end, set = function(wanted) chosen[kind] = wanted or nil end,
	}
end

local function InstallMarks()
	for kind in pairs(chosen) do Extras:SetMark(kind, SUGGESTED[kind]) end
	chosen = {}
end

Installer:AddPage({
	id = "game", title = L["Things to Use"], desc = L["How the game marks what you can use, such as chests, herbs and what quests need."],
	sections = {{rows = {
		{kind = "text", text = L["These are settings of the game, for all profiles of LUIm. They are only changed for what you turn on here. The page \"Extras\" in the settings has more to choose from, and brings back what was there before."]},
		{kind = "text", hidden = function() return Extras:HasMarks("glow") or Extras:HasMarks("icon") end, text = L["This client does not have these settings."]},
		Row("glow", L["Sparkles in place of outlines"], L["Turns off \"Outline Mode\" in the graphics options of the game. Things to use sparkle like loot instead."]),
		Row("icon", L["An icon above the nearest thing"], L["Always and also from afar, and not only with a gamepad. It is above what the key for interacting would use."]),
	}}},
	forget = function() chosen = {} end,
	summary = function()
		if chosen.glow and chosen.icon then return L["Sparkles in place of outlines, and an icon above the nearest thing."] end
		return chosen.glow and L["Sparkles in place of outlines"] or chosen.icon and L["An icon above the nearest thing"] or nil
	end,
	install = InstallMarks,
})
