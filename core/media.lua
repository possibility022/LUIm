--- Fonts and textures, shared with other addons through LibSharedMedia.

---@class LUIm
local LUIm = select(2, ...)

local ipairs = ipairs

local Media = LibStub("LibSharedMedia-3.0")

-- What an entry of a dropdown shows its medium with.
local PREVIEW = {font = "font", statusbar = "texture", background = "texture"}

--- The file of a medium. One that is not installed is replaced by the default of its kind, if there is one.
---@param kind string @ "font", "statusbar", "border", "background" or "sound"
---@param name string
---@return string?
function LUIm:GetMedia(kind, name)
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
