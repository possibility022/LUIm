--- The bags of the game, which stay the ones that are opened and closed: by the keys, the button in the dock, vendors, the bank, the auction house, mail,
--- Escape. LUIm only looks at whether one of them is open and does the same with its window.
---
--- - No function of the game is replaced or called. LUIm hears of it through `hooksecurefunc`, after the game has done its work.
--- - The frames of the game are laid under a frame that is hidden, so that they are open without being seen. They are not protected, by the code of
---   the game. Turned off, they get back their place.
--- - The window follows in the next picture. One action of the game calls several of the functions, and only the result counts.
---
--- While another addon for bags is on, nothing of this happens, not even the hooks. On a click of the player LUIm turns it off, see Bags:ReplaceOthers.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags

local C_Timer, CreateFrame, hooksecurefunc, InCombatLockdown, ipairs, next, pairs, type =
	C_Timer, CreateFrame, hooksecurefunc, InCombatLockdown, ipairs, next, pairs, type

-- ####################################################################################################################
-- ##### Other Addons #################################################################################################
-- ####################################################################################################################

local OTHERS = {"BetterBags", "AdiBags", "Bagnon", "Baganator", "ArkInventory", "OneBag3", "Combuctor", "Sorted", "LiteBag", "cargBags_Nivaya",
	"Inventorian"}

-- The bags of LUI are one of its modules. It is only asked, never changed.
local function HasLUIBags()
	local other = _G.LUI
	other = type(other) == "table" and type(other.GetModule) == "function" and other:GetModule("Bags", true)
	return other and type(other.IsEnabled) == "function" and other:IsEnabled()
end

local function FindOther()
	for _, name in ipairs(OTHERS) do
		if _G.C_AddOns.IsAddOnLoaded(name) then return name end
	end
	if HasLUIBags() then return "LUI" end
end

-- Its bags are made for a controller, and LUIm's are not.
local function HasController()
	local input = _G.InputUtil
	return input ~= nil and type(input.IsGamepadUIEnabled) == "function" and input.IsGamepadUIEnabled()
end

--- Why LUIm leaves the bags alone.
---@return string? reason @ for the player
function Bags:GetObstacle()
	if not self:HasBags() then return L["This game has other bags than the ones this module is made for."] end
	local other = FindOther()
	if other then return L["The addon %s shows the bags. LUIm leaves them alone until its bags are turned off, which needs a /reload."]:format(other) end
	if HasController() then return L["The game is played with a controller, and has bags of its own for that."] end
end

--- The other addons for bags that are on, if turning them off would give the bags to LUIm. The bags of LUI are none of them: they are a module, which
--- only LUI turns off.
---@return string[]
function Bags:GetOthers()
	local names, addons = {}, _G.C_AddOns
	if not self:HasBags() or HasController() or type(addons.DisableAddOn) ~= "function" or type(addons.GetAddOnEnableState) ~= "function" then return names end
	for _, name in ipairs(OTHERS) do
		if addons.IsAddOnLoaded(name) then names[#names + 1] = name end
	end
	return names
end

--- What happens to them, as a question.
---@return string
function Bags:DescribeReplacing()
	local text = L["LUIm turns off %s for this character only and reloads the interface. Its settings stay. To go back, turn it on again in the game's list of addons."]
		:format(table.concat(self:GetOthers(), ", "))
	if HasLUIBags() then text = text .. "\n\n" .. L["The bags of LUI are on too. They have to be turned off in the settings of LUI."] end
	return text
end

--- Turn them off for this character and reload the interface. Only from a click of the player.
function Bags:ReplaceOthers()
	if InCombatLockdown() then return LUIm:Print(L["Not in a fight. Please try again after it."]) end
	local addons, others = _G.C_AddOns, self:GetOthers()
	if #others == 0 then return end
	local character = _G.UnitGUID("player") -- as the game's own list of addons names it
	for i, name in ipairs(others) do
		LUIm.Call(addons.DisableAddOn, name, character)
		if addons.GetAddOnEnableState(name, character) ~= 0 then
			for back = 1, i - 1 do LUIm.Call(addons.EnableAddOn, others[back], character) end
			return LUIm:Print(L["%s could not be turned off. Please do it in the game's list of addons."]:format(name))
		end
	end
	if not self:IsWanted() then self:SetEnabled(true) end
	LUIm.Reload()
end

-- ####################################################################################################################
-- ##### Bags of the Game #############################################################################################
-- ####################################################################################################################

local hidden -- what is below it cannot be seen
local places = {} -- frame -> where it was

local function GetFrames()
	local frames = {_G.ContainerFrameCombinedBags}
	for i = 1, _G.NUM_CONTAINER_FRAMES or 0 do frames[#frames + 1] = _G["ContainerFrame" .. i] end
	return frames
end

local function IsGameOpen()
	for _, frame in ipairs(GetFrames()) do
		if frame:IsShown() then return true end
	end
	return false
end

-- Nothing of the game runs at this: below a hidden frame, hiding one is no event.
local function CloseFrames()
	for _, frame in ipairs(GetFrames()) do frame:Hide() end
end

local function HideFrames()
	hidden = hidden or CreateFrame("Frame")
	hidden:Hide()
	for _, frame in ipairs(GetFrames()) do
		if frame:GetParent() ~= hidden then
			places[frame] = {parent = frame:GetParent(), strata = frame:GetFrameStrata(), level = frame:GetFrameLevel()}
			frame:SetParent(hidden)
		end
	end
end

local function ReturnFrames()
	CloseFrames()
	for frame, place in pairs(places) do
		frame:SetParent(place.parent)
		frame:SetFrameStrata(place.strata)
		frame:SetFrameLevel(place.level)
	end
	places = {}
end

-- ####################################################################################################################
-- ##### Following ####################################################################################################
-- ####################################################################################################################

local wanted = false
local front = false -- the game has opened bags for something: the own ones are needed, whatever the window shows
local queued = false

--- Open or close the window as the game wants it.
function Bags:FollowGame()
	queued = false
	if not self.taken then return end
	-- A single bag that is still open must not count for the next time.
	if not wanted then CloseFrames() end
	self:SetOpen(wanted)
	if front then self:ShowOwn() end
	front = false
end

local function Follow(open)
	if not Bags.taken then return end
	wanted = open
	if queued then return end
	queued = true
	C_Timer.After(0, function() Bags:FollowGame() end)
end

-- With separate bags the game would open the ones that are still closed first. There is only one window here: it closes.
local function OnToggle() Follow(not Bags.open and IsGameOpen()) end
local function OnChange() Follow(IsGameOpen()) end
local function OnOpen()
	front = true
	OnChange()
end

local HOOKS = {
	ToggleAllBags = OnToggle, ToggleBackpack = OnToggle, ToggleBag = OnToggle,
	OpenAllBags = OnOpen, OpenBackpack = OnOpen, OpenBag = OnOpen, OpenAllBagsMatchingContext = OnOpen,
	CloseAllBags = OnChange, CloseBackpack = OnChange, CloseBag = OnChange,
	-- Something that fills the screen may take the bags along.
	ContainerFrame_SetFullScreenFrame = function() if Bags.taken then HideFrames() end end,
	ContainerFrame_ClearFullScreenFrame = function() if Bags.taken then HideFrames() end end,
}
local hooked = false

local function AddHooks()
	if hooked then return end
	hooked = true
	for name, handler in pairs(HOOKS) do
		if type(_G[name]) == "function" then hooksecurefunc(name, handler) end
	end
end

--- The player closes the window with its own button.
function Bags:CloseGame()
	wanted = false
	self:FollowGame()
end

-- Vendor and bank, while LUIm has hidden the window of the game that would open the bags and close them again.
local askers = {}
local opened = false -- LUIm did it for one of them

--- Open the bags for such a window.
---@param module LUImModule
function Bags:OpenFor(module)
	askers[module] = true
	if self.open then return self:ShowOwn() end
	self:SetOpen(true)
	opened = self.open == true
end

--- That window closes. The bags stay if they were open before, if another one of them needs them, or if the game has opened its own in the meantime: for a
--- mailbox the player goes to straight from here, or by a key.
---@param module LUImModule
function Bags:CloseFor(module)
	askers[module] = nil
	if next(askers) or not opened then return end
	opened = false
	if self.open and not IsGameOpen() then self:CloseGame() end
end

-- ####################################################################################################################
-- ##### Taking and Giving Back #######################################################################################
-- ####################################################################################################################

-- Runs outside of combat only. The module may have been turned on or off since.
local function Update()
	local self = Bags
	local take = self.enabled and not self:GetObstacle()
	if take and not self.taken then
		self:SetOpen(false) -- it may show remembered bags
		self:PrepareWindow()
		wanted = IsGameOpen()
		HideFrames()
		self.taken = true
		AddHooks()
		self:HookTooltip()
		self.PrepareButtons()
		self:FollowGame()
	elseif self.taken and not take then
		self:SetOpen(false)
		self.taken = nil
		ReturnFrames()
	end
	LUIm.callbacks:Fire("BagsChanged")
	LUIm.callbacks:Fire("OptionsChanged")
end

--- Take the bags of the game or give them back, whichever is due; after the fight if there is one.
function Bags:UpdateGame()
	if not self:HasBags() then return end
	LUIm:RunOutOfCombat(Update)
end

--- Another addon has started. One for bags may do so late.
function Bags:OnAddonLoaded(_, name)
	for _, other in ipairs(OTHERS) do
		if other == name then return self:UpdateGame() end
	end
	self:WatchPrices()
end
