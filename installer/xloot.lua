--- XLoot for the page "Other Addons": its look, its places and what it tells about, as the owner of LUIm has them. What is looted by itself is a choice of the player and
--- stays, as decided by the owner.
---
--- XLoot saves the upper left corner of its anchors in units of the screen, from the lower left corner. The owner's screen is 3440 x 1440 pixels, 2866.7 x 1200 units.
--- The places are kept as shares of it, as the defaults of XLoot are, and only the space between the two lists is the same on every screen.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Installer = LUIm.Installer ---@type LUImInstaller

local min, pairs = math.min, pairs

local ROLLS_X, ROLLS_Y = 0.7166, 0.6206 -- right of the middle and a bit above it; the rolls grow upwards from there
local ROLL_WIDTH = 360 -- with its icon; on a narrow screen it has to fit too
local MONITOR_X, MONITOR_Y = -157.5, 4.7 -- from the rolls
local WINDOW_X, WINDOW_Y = 0.4953, 0.8965 -- only used when the player has turned off that the window opens at the mouse

-- What XLoot shows in its list of things you got.
local MONITOR = {show_crafted = true, show_xp = true, show_honor = true, show_reputation = true, show_skill = true, show_coin = true, threshold_own = 0}

-- The place is in units of the anchor, which can have a scale.
local function Place(settings, key, x, y)
	local anchor = settings[key] or {}
	settings[key] = anchor
	local scale = anchor.scale or 1
	anchor.x, anchor.y, anchor.visible = x / scale, y / scale, false
end

local function Change(get)
	local width, height = UIParent:GetWidth(), UIParent:GetHeight()
	get().skin = "modern"
	local x, y = min(ROLLS_X * width, width - ROLL_WIDTH), ROLLS_Y * height
	Place(get("Group"), "roll_anchor", x, y)
	local monitor = get("Monitor")
	Place(monitor, "anchor", x + MONITOR_X, y + MONITOR_Y)
	for key, value in pairs(MONITOR) do monitor[key] = value end
	local window = get("Frame")
	local scale = window.frame_scale or 1
	window.frame_position_x, window.frame_position_y = WINDOW_X * width / scale, WINDOW_Y * height / scale
end

--- For the list in addons.lua.
Installer.XLoot = {
	name = "XLoot", saved = "XLootADB", folder = "XLoot", address = "xloot",
	adds = L["Windows for loot, for rolls and for what you and your group get, in place of those of the game."],
	text = L["Windows for loot, for rolls and for what you and your group get, in place of those of the game. Here they get a modern look and a place right of the middle, and the list also tells about experience, reputation, honor, skills and money. What is looted by itself stays as you have it."],
	change = Change, refresh = function() _G.XLoot:ApplyOptions(true) end,
}
