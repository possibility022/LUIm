--- Favorites: items the player has marked. LUIm never sells one, neither as junk nor from a list, see modules/vendor/automatic.lua. The mark counts for
--- all items of the kind. Selling one by hand is left to the player. In the bags they leave their usual group for one of their own, see groups.lua.
---
--- They are marked with a tool of the window. While it is on, a plain button of LUIm lies over each item and takes the click, so the button of the game
--- below hears nothing of it. A click with a key held was not used: the game has meanings of its own for those, and the player can change them.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local UI = LUIm.UI

local CreateFrame, pairs = CreateFrame, pairs

local ABOVE = 20 -- levels: more than an item button has parts

Bags.STAR = "Interface\\AddOns\\" .. LUIm.name .. "\\media\\icons\\star.tga"

--- Whether the player has marked an item. It works while the bags of LUIm are off, too.
---@param id number?
---@return boolean
function Bags.IsFavorite(id) return id ~= nil and Bags.db.profile.favorites[id] == true end

---@param id number
---@param favorite boolean
function Bags.SetFavorite(id, favorite)
	Bags.db.profile.favorites[id] = favorite or nil
	LUIm.callbacks:Fire("FavoritesChanged")
	LUIm.callbacks:Fire("OptionsChanged")
end

-- ####################################################################################################################
-- ##### Marking ######################################################################################################
-- ####################################################################################################################

local marks = {} -- button of an item -> what lies over it

local function PaintMark(mark)
	local favorite = Bags.IsFavorite(mark.id)
	-- The item itself shows the star of a favorite.
	mark.shade:SetShown(not favorite)
	mark.star:SetShown(not favorite)
	mark.star:SetVertexColor(1, 1, 1, mark:IsMouseOver() and 0.9 or 0.4)
end

local function CreateMark(window)
	local mark = CreateFrame("Button", nil, window.content)
	mark.shade = mark:CreateTexture(nil, "BACKGROUND")
	mark.shade:SetAllPoints(mark)
	mark.shade:SetColorTexture(0, 0, 0, 0.45)
	mark.star = mark:CreateTexture(nil, "ARTWORK")
	mark.star:SetPoint("CENTER", mark, "CENTER", 0, 0)
	mark.star:SetTexture(Bags.STAR)
	mark:SetScript("OnClick", function() Bags.SetFavorite(mark.id, not Bags.IsFavorite(mark.id)) end)
	mark:SetScript("OnEnter", function()
		PaintMark(mark)
		UI:ShowTooltip(mark, mark.name, L["A click marks all items of this kind, or takes the mark away. LUIm never sells what is marked, and it has a group of its own in the bags."])
	end)
	mark:SetScript("OnLeave", function()
		PaintMark(mark)
		UI:HideTooltip(mark)
		window:CheckMouse()
	end)
	return mark
end

--- Lay the marks over the items a window shows, or take them away. The window calls it whenever something in it has changed.
---@param window LUImItemWindow
function Bags.PlaceMarks(window)
	for button, mark in pairs(marks) do
		if mark.window == window and not (window.marking and window.shown[button]) then mark:Hide() end
	end
	if not window.marking then return end
	local size = window.info.getSettings().size
	for button in pairs(window.shown) do
		local item, mark = Bags.GetItemOf(button), marks[button]
		if item and item.link and item.id then
			if not mark then
				mark = CreateMark(window)
				mark.window, marks[button] = window, mark
				mark:SetAllPoints(button)
			end
			mark.id, mark.name = item.id, item.name
			mark:SetFrameLevel(button:GetFrameLevel() + ABOVE)
			mark.star:SetSize(size * 0.6, size * 0.6)
			PaintMark(mark)
			mark:Show()
		elseif mark then
			mark:Hide()
		end
	end
end

---@param window LUImItemWindow
---@param marking boolean
function Bags.SetMarking(window, marking)
	if (window.marking or false) == marking then return end
	window.marking = marking
	Bags.PlaceMarks(window)
end

--- The tool for it at the top of a window.
---@param window LUImItemWindow
function Bags.AddMarkTool(window)
	window:AddTool({
		icon = "star", title = L["Mark favorites"], active = function() return window.marking end,
		text = function()
			if window.marking then return L["Click to use the items again."] end
			return L["Click, then click the items you want to keep. They move to the group \"Favorites\", and LUIm never sells them."]
		end,
		onClick = function() Bags.SetMarking(window, not window.marking) end,
	})
end
