--- Fonts and textures, shared with other addons through LibSharedMedia.

---@class LUIm
local LUIm = select(2, ...)

local ipairs = ipairs

local Media = LibStub("LibSharedMedia-3.0")

-- These textures are drawn by tools/textures.lua. Other addons can use them too.
local FOLDER = "Interface\\AddOns\\" .. LUIm.name .. "\\media\\"
-- Noto Sans has no Asian letters. There the game's own font is used, which GetMedia falls back to.
Media:Register("font", "LUIm Noto Sans", FOLDER .. "fonts\\NotoSans-SemiCondensedBold.ttf", Media.LOCALE_BIT_western + Media.LOCALE_BIT_ruRU)
-- Free for personal use; Prototype.txt has to stay beside it. It has no Cyrillic letters either.
Media:Register("font", "LUIm Prototype", FOLDER .. "fonts\\Prototype.ttf", Media.LOCALE_BIT_western)
Media:Register("border", "LUIm Glow", FOLDER .. "borders\\glow.tga")
Media:Register("border", "LUIm Neon", FOLDER .. "borders\\neon.tga") -- a glow, to be colored
Media:Register("statusbar", "LUIm Flat", FOLDER .. "statusbars\\flat.tga")
Media:Register("statusbar", "LUIm Gradient", FOLDER .. "statusbars\\gradient.tga")
Media:Register("statusbar", "LUIm Smooth", FOLDER .. "statusbars\\smooth.tga")

-- The files of LUI itself, unchanged, under the names it gives them; README.md says whose they are. Its border is only called "glow" there, which
-- could be anybody's. Should LUI be on as well, it has registered the others already, and they are the same.
Media:Register("border", "LUI_Glow", FOLDER .. "lui\\glow.tga")
Media:Register("statusbar", "LUI_Gradient", FOLDER .. "lui\\gradient.tga")
Media:Register("statusbar", "LUI_Minimalist", FOLDER .. "lui\\minimalist.tga")

-- "Flat" comes with the addon SharedMedia, which LUIm requires. Should it have another name there one day, "LUIm Flat" looks the same.
-- The other one was a texture of LUIm that somebody may have chosen.
local SUBSTITUTES = {Flat = "LUIm Flat", ["LUIm Flat Lower"] = "LUIm Flat"}
-- The default of the library for borders is none at all, so a frame would lose its border with the addon that brought it.
local USUAL = {border = "LUIm Glow"}

-- What an entry of a dropdown shows its medium with.
local PREVIEW = {font = "font", statusbar = "texture", background = "texture"}

--- The file of a medium. One that is not installed is replaced by the default of its kind, if there is one. Nil for "None".
---@param kind string @ "font", "statusbar", "border", "background" or "sound"
---@param name string
---@return string?
function LUIm:GetMedia(kind, name)
	if not Media:IsValid(kind, name) then name = SUBSTITUTES[name] or USUAL[kind] or name end
	return Media:Fetch(kind, name)
end

--- Everything there is of a kind, as items for a dropdown of the toolkit.
---@param kind string
---@return table[]
function LUIm:GetMediaItems(kind)
	local items = {}
	local preview = PREVIEW[kind]
	for i, name in ipairs(Media:List(kind)) do
		items[i] = {value = name, text = name}
		if preview then items[i][preview] = Media:Fetch(kind, name) end
	end
	return items
end
