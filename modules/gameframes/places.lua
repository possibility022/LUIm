--- Places of the player for frames of the game that nothing else can move. Each of them hangs from an invisible holder of LUIm, which has a fixed size and is
--- what the player drags. The size of the frame of the game changes with its content and may be secret, so it is never asked for.
---
--- Two of them are managed: the game gives them to a container, which lays out all its children below each other, again and again and in fights too. LUIm takes
--- such a frame out of there right after the game has put it in (a secure hook on UpdateFrame of the container), so that the container no
--- longer has it when it lays out the next time, which the game does whenever something in there changes. The game puts it in anew whenever it appears.
--- The usual field to be left out, ignoreFramePositionManager, would have to be written to a table of the game and would taint the container.
---
--- A frame may only change its parent when both can be seen, or neither. Otherwise the frame would appear or disappear, and the game would add it to its
--- container, or take it out, in the name of LUIm.
---
--- All of this happens outside of fights only. What appears during one stands where the game puts it, until the fight is over.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local GameFrames = LUIm:GetModule("GameFrames") ---@type LUImGameFrames

local CreateFrame, floor, hooksecurefunc, InCombatLockdown, ipairs = CreateFrame, math.floor, hooksecurefunc, InCombatLockdown, ipairs
local KeepOnScreen, type = LUIm.KeepOnScreen, type

---@class LUImGamePlace
---@field id string @ key in the settings
---@field frame string @ global name
---@field width number @ of the holder: about what the game shows there
---@field height number
---@field steady boolean? @ the player clicks it, so it does not jump to its place after a fight while it is shown
---@field other string? @ an addon that takes care of it; LUIm leaves it alone then
---@field lui string? @ its name in the settings of the module "UI Elements" of LUI, which can move it too
---@field before table? @ parent and points in the game, while LUIm has it
---@field scaled boolean? @ it has a size of the player, also while the game has put it back during a fight
local PLACES = { ---@type LUImGamePlace[]
	{id = "objectives", frame = "UIWidgetTopCenterContainerFrame", lui = "ZoneObjectives", width = 300, height = 40, title = L["Objectives"],
		note = L["What the game shows at the top center, as in a battleground."],
		desc = L["The objectives of a zone, or the score and the resources of a battleground."]},
	{id = "capture", frame = "UIWidgetBelowMinimapContainerFrame", lui = "CaptureBar", width = 200, height = 40, title = L["Bars for capturing"],
		note = L["What the game shows below its minimap."],
		desc = L["The bars for capturing points and the like. The game has them above the list of quests, which makes room for them there."]},
	{id = "loot", frame = "GroupLootContainer", lui = "GroupLoot", width = 256, height = 100, steady = true, other = "XLoot_Group", title = L["Rolls for loot"],
		note = L["The windows with need, greed and pass."],
		desc = L["Further windows are above the first, and so are messages about new items meanwhile."]},
}
GameFrames.places = PLACES

local function GetSettings(place) return GameFrames.db.profile.places[place.id] end

-- LUI holds on to what it moves: two addons would pull at the same frame. It is only asked, never changed.
local function IsMovedByLUI(place)
	local other = _G.LUI
	other = type(other) == "table" and type(other.GetModule) == "function" and other:GetModule("UI Elements", true)
	if not (other and type(other.IsEnabled) == "function" and other:IsEnabled()) then return false end
	local settings = other.db and other.db.profile and other.db.profile[place.lui]
	return settings ~= nil and settings.ManagePosition == true
end

--- Whether there is such a frame, and nobody else moves it.
---@param place LUImGamePlace
---@return boolean available, string? other @ the addon that has it
function GameFrames.IsPlaceAvailable(place)
	local frame = _G[place.frame]
	if place.other and _G.C_AddOns.IsAddOnLoaded(place.other) then return false, place.other end
	if IsMovedByLUI(place) then return false, "LUI" end
	if not frame or frame:IsForbidden() or frame.system ~= nil then return false end
	-- Managed, but not in the way this file knows.
	return not (frame.layoutParent and not frame.layoutParent.UpdateFrame)
end

local function IsWanted(place) return GameFrames.enabled and GetSettings(place).own and GameFrames.IsPlaceAvailable(place) end

-- ####################################################################################################################
-- ##### Taking and Giving Back #######################################################################################
-- ####################################################################################################################

local function SetParent(frame, parent)
	if frame:GetParent() == parent then return true end
	if frame:IsShown() and frame:GetParent():IsVisible() ~= parent:IsVisible() then return false end
	frame:SetParent(parent)
	return true
end

-- In the game all of them have a scale of 1, and it only changes that for the viewers of a tournament. It never touches a frame while the setting is 1.
local function SetScale(place, scale)
	if scale == 1 and not place.scaled then return end
	place.scaled = scale ~= 1
	_G[place.frame]:SetScale(scale)
end

-- Only outside of combat.
local function Take(place)
	local frame, point = _G[place.frame], GetSettings(place).point
	-- A managed frame that is hidden has no place. It gets one when it appears.
	if frame.layoutParent and not frame:IsShown() then return end
	local before = place.before or {parent = frame:GetParent(), points = GameFrames.GetPoints(frame)}
	if not SetParent(frame, UIParent) then return end
	place.before = before
	SetScale(place, GetSettings(place).scale)
	frame:ClearAllPoints()
	frame:SetPoint(point, place.holder, point, 0, 0)
end

-- Only outside of combat. The container puts a managed frame into its row the next time it does that.
local function GiveBack(place)
	local frame, before = _G[place.frame], place.before
	if before and not SetParent(frame, before.parent) then return end
	SetScale(place, 1)
	if not before then return end
	place.before = nil
	GameFrames.SetPoints(frame, before.points)
end

local managed = {} -- frame -> place
local hooked = {} -- containers

-- The game has put a frame into its container.
local function OnManaged(_, frame)
	local place = managed[frame]
	if not place then return end
	place.before = nil
	place.missed = nil
	if not IsWanted(place) then return end
	if not InCombatLockdown() then
		Take(place)
	elseif place.steady then
		place.missed = true
	else
		GameFrames:Update()
	end
end

local function Hook(place)
	local frame = _G[place.frame]
	local container = frame.layoutParent
	if not container then return end
	managed[frame] = place
	if hooked[container] then return end
	hooked[container] = true
	hooksecurefunc(container, "UpdateFrame", OnManaged)
	-- While it was hidden, nothing could be taken out of it or given back.
	container:HookScript("OnShow", function() GameFrames:Update() end)
end

-- ####################################################################################################################
-- ##### Places #######################################################################################################
-- ####################################################################################################################

-- The size of a place on the screen.
local function GetSize(place, settings) return place.width * settings.scale, place.height * settings.scale end

local function GetPlace(place, settings)
	return KeepOnScreen(settings.point, settings.x, settings.y, GetSize(place, settings))
end

local function PlaceHolder(place)
	local settings = GetSettings(place)
	place.holder:SetSize(GetSize(place, settings))
	place.holder:ClearAllPoints()
	place.holder:SetPoint(settings.point, UIParent, settings.point, GetPlace(place, settings))
end

local function CreateHolder(place) place.holder = CreateFrame("Frame", nil, UIParent) end

local function CreateMover(place)
	local mover = LUIm:CreateMover(place.holder, function() return GetPlace(place, GetSettings(place)) end, function(x, y)
		local settings = GetSettings(place)
		x, y = KeepOnScreen(settings.point, x, y, GetSize(place, settings))
		x, y = floor(x + 0.5), floor(y + 0.5)
		if x == settings.x and y == settings.y then return end
		settings.x, settings.y = x, y
		PlaceHolder(place)
	end)
	mover.text:SetText(place.title)
	return mover
end

--- Show what the frames are dragged with while they are unlocked, and not in combat.
---@param event string?
function GameFrames:UpdateMovers(event)
	for _, place in ipairs(PLACES) do
		local unlocked = place.holder ~= nil and self.db.profile.unlocked and IsWanted(place) or false
		if unlocked and not place.mover then place.mover = CreateMover(place) end
		if place.mover then place.mover:Update(unlocked, event) end
	end
end

GameFrames:AddPart(function(self)
	for _, place in ipairs(PLACES) do
		if IsWanted(place) then
			if not place.holder then CreateHolder(place) end
			PlaceHolder(place)
			Hook(place)
			if not (place.missed and _G[place.frame]:IsShown()) then Take(place) end
		else
			GiveBack(place)
		end
	end
	self:UpdateMovers()
end)

--- The places of the layout that was installed last, or else the default ones. Which frames have one stays.
function GameFrames:ResetPlaces()
	local defaults = LUIm:GetLayoutSettings(self, LUIm.db.profile.layout or "").places
	for _, place in ipairs(PLACES) do
		local settings, default = GetSettings(place), defaults[place.id]
		settings.point, settings.x, settings.y = default.point, default.x, default.y
	end
	self:Update()
	LUIm.callbacks:Fire("OptionsChanged")
end

--- See core/layouts.lua. What the game places is not told: it makes room by itself.
function GameFrames:AddPlaceAreas(add, settings)
	for _, place in ipairs(PLACES) do
		local own = settings.places[place.id]
		if own.own and self.IsPlaceAvailable(place) then
			local x, y = GetPlace(place, own)
			local width, height = GetSize(place, own)
			local fromLeft, fromBottom = LUIm.GetFractions(own.point)
			local left, bottom = fromLeft * (UIParent:GetWidth() - width) + x, fromBottom * (UIParent:GetHeight() - height) + y
			add(place.title, left, bottom, left + width, bottom + height)
		end
	end
end
