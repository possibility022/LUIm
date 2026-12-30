--- The notices of the game with an arrow ("You have unspent talent points") that point at a button of its menu. That menu is hidden while the dock is
--- there, but not the notices: they belong to the screen. Here they get a place at the icon of the dock that does the same.
---
--- How it stays clean: a notice is an ordinary frame, which nothing protected is tied to. LUIm calls only what every frame of the client has (its points, the
--- opacity of its arrow) and writes no field. It calls no function that the game wrote in Lua either: those keep what they were told in the frame, and
--- opening the talents reads that. So the arrow of the game cannot be turned; it is made invisible, and LUIm has one of its own.
--- The game places a notice again and again while it is seen, with AnchorAndRotate, and uses its frame for other notices later. A secure hook on that
--- function brings it to the dock, and takes everything back when the frame has another notice.
---
--- There are two kinds. The other one, the pointers of the tutorials with their moving arrows, says the same about talents after a new level when the player has
--- tutorials turned on. They have arrows for every direction, and the game places them only once. The same rules hold for them.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local Dock = LUIm:GetModule("Dock") ---@type LUImDock

local CreateFrame, C_Timer, hooksecurefunc, ipairs, max, min = CreateFrame, C_Timer, hooksecurefunc, ipairs, math.max, math.min
local pairs, select, type, unpack = pairs, select, type, unpack

local GAP = 24 -- between the icon and the notice; the arrow is in it
local ARROW_WIDTH, ARROW_HEIGHT = 53, 21
local EDGE = 6 -- to the side of the screen

-- The game has two buttons for the talents and gives the notice to the one that is not in the menu of Forever.
local SAME = {PlayerSpellsMicroButton = "TalentMicroButton", TalentMicroButton = "PlayerSpellsMicroButton"}

local arrows = {} ---@type table<Frame, Texture> @ for each notice LUIm knows
local before = {} ---@type table<Frame, table> @ the place in the game of those that are at the dock

-- ####################################################################################################################
-- ##### Places #######################################################################################################
-- ####################################################################################################################

-- The old addon does the same with its own menu.
local function IsMovedByLUI()
	local other = _G.LUI
	other = type(other) == "table" and type(other.GetModule) == "function" and other:GetModule("Micromenu", true)
	return other ~= nil and other ~= false and type(other.IsEnabled) == "function" and other:IsEnabled() == true
end

-- Whether there is anything of LUIm a notice could go to.
local function IsActive() return Dock.enabled or LUIm:GetModule("Menu"):IsShownSomewhere() end

local function FindMenuCell(native)
	for _, cell in ipairs(LUIm:GetModule("Menu"):GetCells()) do
		if native and cell.entry.native == native and cell:IsVisible() then return cell end
	end
end

-- What on the dock stands for a button of the game that cannot be seen. While the button in the menu can be, as in a vehicle, the notice is left to the game.
local function FindCell(region)
	if not IsActive() or not region then return end
	local name = region:GetName()
	local cell = FindMenuCell(region) or FindMenuCell(name and _G[SAME[name]])
	local bags = region == _G.MainMenuBarBackpackButton and Dock.enabled and Dock.entryCells.bags
	if bags and bags:IsVisible() then cell = bags end
	if not cell or (cell == bags and region or cell.entry.native):IsVisible() or IsMovedByLUI() then return end
	return cell
end

local function GiveBack(tip)
	local place = before[tip]
	if not place then return end
	before[tip] = nil
	arrows[tip]:Hide()
	tip.Arrow:SetAlpha(1)
	-- Unless the game has placed it already.
	if select(2, tip:GetPoint(1)) ~= place.cell then return end
	tip:ClearAllPoints()
	tip:SetPoint(place.point, place.region, place.other, place.x, place.y)
end

-- Runs for each frame that is drawn while the game shows a notice, so it does nothing when all is as it should be.
local function Place(tip)
	local cell = tip.info and FindCell(tip.relativeRegion)
	if not cell then return GiveBack(tip) end
	local point, region, other, x, y = tip:GetPoint(1)
	if region == cell then return end
	local left, bottom, right, top = LUIm.GetArea(cell)
	if not left then return end
	before[tip] = {cell = cell, point = point, region = region, other = other, x = x, y = y}
	-- Below the icon in the upper half of the screen, otherwise above it, and never beyond the sides.
	local below, scale = bottom + top > UIParent:GetHeight(), tip:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local middle, half = (left + right) / 2, tip:GetWidth() * scale / 2 + EDGE
	local aside = (max(half, min(UIParent:GetWidth() - half, middle)) - middle) / scale
	tip:ClearAllPoints()
	tip:SetPoint(below and "TOP" or "BOTTOM", cell, below and "BOTTOM" or "TOP", aside, below and -GAP or GAP)
	tip.Arrow:SetAlpha(0)
	local arrow = arrows[tip]
	arrow:ClearAllPoints()
	arrow:SetPoint(below and "BOTTOM" or "TOP", tip, below and "TOP" or "BOTTOM", -aside, below and -2 or 2)
	-- The arrow of the game, which points down in its file.
	if below then arrow:SetTexCoord(0.78515625, 0.9921875, 0.58789063, 0.546875) else arrow:SetTexCoord(0.78515625, 0.9921875, 0.546875, 0.58789063) end
	arrow:Show()
end

-- ####################################################################################################################
-- ##### Pointers of the Tutorials ####################################################################################
-- ####################################################################################################################

local DIRECTIONS = {"UP", "DOWN", "LEFT", "RIGHT"}

local pointers = {} ---@type table<Frame, boolean> @ those LUIm knows
local pointed = {} ---@type table<Frame, table> @ the place in the game of those that are at the dock

local function SavePoint(frame) return {frame:GetPoint(1)} end
local function SetOnlyPoint(frame, ...)
	frame:ClearAllPoints()
	frame:SetPoint(...)
end

local function GiveBackPointer(pointer)
	local place = pointed[pointer]
	if not place then return end
	pointed[pointer] = nil
	for arrow, point in pairs(place.arrows) do SetOnlyPoint(arrow, unpack(point)) end
	-- Unless the game has put the frame away, or shows something else with it.
	if select(2, pointer:GetPoint(1)) ~= place.cell then return end
	SetOnlyPoint(pointer, unpack(place.frame))
	SetOnlyPoint(pointer.Content, unpack(place.content))
	if place.started then
		place.started.Anim:Stop()
		place.started:Hide()
	end
end

local function PlacePointer(pointer)
	local cell = FindCell(pointer.currentTarget)
	if not cell then return GiveBackPointer(pointer) end
	if pointed[pointer] and select(2, pointer:GetPoint(1)) == cell then return end
	GiveBackPointer(pointer)
	local _, bottom, _, top = LUIm.GetArea(cell)
	if not bottom then return end
	local below = bottom + top > UIParent:GetHeight()
	local place = {cell = cell, frame = SavePoint(pointer), content = SavePoint(pointer.Content), arrows = {}}
	pointed[pointer] = place
	SetOnlyPoint(pointer, below and "TOP" or "BOTTOM", cell, below and "BOTTOM" or "TOP", 0, below and -10 or 10)
	SetOnlyPoint(pointer.Content, below and "TOP" or "BOTTOM", pointer, below and "BOTTOM" or "TOP", 0, below and 5 or -5)
	-- The game shows its second arrow a little later. Without a place none of them can be seen.
	local wanted = below and "UP" or "DOWN"
	for _, direction in ipairs(DIRECTIONS) do
		for i = 1, direction ~= wanted and 2 or 0 do
			local arrow = pointer["Arrow_" .. direction .. i]
			place.arrows[arrow] = SavePoint(arrow)
			arrow:ClearAllPoints()
		end
	end
	local arrow = pointer["Arrow_" .. wanted .. 1]
	if not arrow:IsShown() then
		place.started = arrow
		arrow:Show()
		arrow.Anim:Play()
	end
end

-- The game hides a pointer together with the button it is about, and shows it with that button, also in a vehicle.
local function WatchPointer(pointer)
	if not pointers[pointer] then
		if not (pointer.Content and pointer.Arrow_UP1 and pointer.Arrow_DOWN1) then return end
		pointers[pointer] = true
		pointer:HookScript("OnShow", PlacePointer)
		pointer:HookScript("OnHide", function() C_Timer.After(0, function() Dock:UpdateNotices() end) end)
	end
	-- Before its arrow starts to move: that needs a frame that can be seen.
	if not pointer:IsShown() and FindCell(pointer.currentTarget) then pointer:Show() end
	PlacePointer(pointer)
end

local watchingPointers = false

local function UpdatePointers()
	local tutorials = _G.TutorialPointerFrame
	if type(tutorials) ~= "table" or type(tutorials.Show) ~= "function" or type(tutorials.InUseFrames) ~= "table" then return end
	if not watchingPointers then
		if not IsActive() then return end
		watchingPointers = true
		hooksecurefunc(tutorials, "Show", UpdatePointers)
	end
	if IsActive() then
		for _, pointer in pairs(tutorials.InUseFrames) do WatchPointer(pointer) end
	end
	-- What the game has put away since, or everything without the dock.
	for pointer in pairs(pointed) do
		if not IsActive() or not pointer.currentTarget then GiveBackPointer(pointer) end
	end
end

-- ####################################################################################################################
-- ##### Watching #####################################################################################################
-- ####################################################################################################################

local function Watch(tip)
	if not arrows[tip] and tip.Arrow and type(tip.AnchorAndRotate) == "function" then
		-- A child without a key: nothing is written into the frame. It is hidden with the notice.
		local holder = CreateFrame("Frame", nil, tip)
		holder:SetAllPoints(tip)
		arrows[tip] = holder:CreateTexture(nil, "ARTWORK")
		arrows[tip]:SetTexture("Interface\\TalentFrame\\TalentFrame-Parts")
		arrows[tip]:SetSize(ARROW_WIDTH, ARROW_HEIGHT)
		arrows[tip]:Hide()
		hooksecurefunc(tip, "AnchorAndRotate", Place)
	end
	if arrows[tip] then Place(tip) end
end

local watching = false

local function UpdateTips()
	local tips = _G.HelpTip
	if type(tips) ~= "table" or type(tips.Show) ~= "function" or not tips.framePool or type(tips.framePool.EnumerateActive) ~= "function" then return end
	if not watching then
		if not IsActive() then return end
		watching = true
		hooksecurefunc(tips, "Show", UpdateTips)
	end
	if IsActive() then
		for tip in tips.framePool:EnumerateActive() do Watch(tip) end
	else
		for tip in pairs(before) do GiveBack(tip) end
	end
end

--- Bring the notices that are there to where they belong now, and follow the next ones.
function Dock:UpdateNotices()
	UpdateTips()
	UpdatePointers()
end
