--- The bags the player wears, in a line above the items: to put one on, take it off, or change it for a larger one. A button at the top of the window shows
--- the line, and it is gone again the next time the window opens.
---
--- It works as on the bar of the game: `PutItemInBag` and `PickupBagFromSlot` are what its buttons call, always at a click or a drag of the player. The
--- game decides what happens then, also to the items in a bag that is changed. The backpack is not in the line, because it cannot be changed.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local UI = LUIm.UI

local CreateFrame, InCombatLockdown, ipairs, issecretvalue, type = CreateFrame, InCombatLockdown, ipairs, issecretvalue, type

local LEFT, TOP = 10, 36 -- of what is below the title, see PAD and TITLE in window.lua
local SIZE, GAP = 24, 6 -- as the places for bags in the bank
local HEIGHT = SIZE + 8 -- of the line, with the space below it

local NEEDED = {"PutItemInBag", "PickupBagFromSlot", "GetInventoryItemTexture", "IsInventoryItemLocked"}

local function Readable(value)
	if not issecretvalue(value) then return value end
end

-- ####################################################################################################################
-- ##### Moving a Bag #################################################################################################
-- ####################################################################################################################

--- Whether the client lets the player change bags here.
---@return boolean
function Bags.CanChangeBags()
	for _, name in ipairs(NEEDED) do
		if type(_G[name]) ~= "function" then return false end
	end
	return type(_G.C_Container.ContainerIDToInventoryID) == "function"
end

-- Take the bag off, or lay down what hangs at the mouse.
local function Move(button, func)
	if not Bags.taken then return end
	if InCombatLockdown() then return LUIm:Print(L["Not in a fight. Please try again after it."]) end
	func(button.slot)
end

local function PickUp(button) Move(button, _G.PickupBagFromSlot) end

local function LayDown(button)
	if _G.CursorHasItem() then Move(button, _G.PutItemInBag) end
end

-- ####################################################################################################################
-- ##### Line #########################################################################################################
-- ####################################################################################################################

local buttons = {} -- one for each place

local function CreateButton(window, bag, slot)
	local button = CreateFrame("Button", nil, window.frame)
	button.bag, button.slot = bag, slot
	button:SetSize(SIZE, SIZE)
	button.icon = LUIm:CreateIcon(button)
	button.edge = LUIm:CreateIconEdge(button)
	button.edge:SetVertexColor(0.2, 0.2, 0.2) -- as an empty place for an item
	button.light = button:CreateTexture(nil, "OVERLAY")
	button.light:SetAllPoints(button)
	button.light:SetColorTexture(1, 1, 1, 0.2)
	button.light:Hide()
	button:RegisterForDrag("LeftButton")
	button:SetScript("OnDragStart", PickUp)
	button:SetScript("OnReceiveDrag", LayDown)
	button:SetScript("OnClick", LayDown)
	button:SetScript("OnEnter", function()
		button.light:Show()
		UI:ShowTooltip(button, button.title, button.text)
	end)
	button:SetScript("OnLeave", function()
		button.light:Hide()
		UI:HideTooltip(button)
		window:CheckMouse()
	end)
	return button
end

local function CreateButtons(window)
	for _, bag in ipairs(Bags.GetCarried()) do
		-- Neither the backpack nor the ring for keys is a bag that is put on.
		local slot = bag > 0 and Readable(_G.C_Container.ContainerIDToInventoryID(bag))
		if slot then buttons[#buttons + 1] = CreateButton(window, bag, slot) end
	end
end

--- Show or hide the line, for as long as the own bags are shown.
---@param top number @ how much is above it already
---@return number height @ with the line
function Bags:DrawEquipped(top)
	local window, shown = self.window, self.equipped == true and self:IsOwn()
	if shown and #buttons == 0 then CreateButtons(window) end
	for i, button in ipairs(buttons) do
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", window.frame, "TOPLEFT", LEFT + (i - 1) * (SIZE + GAP), -TOP - top)
		button:SetShown(shown)
	end
	return shown and top + HEIGHT or top
end

--- How high the line is while the own bags are shown.
---@return number
function Bags:GetEquippedHeight() return self.equipped and HEIGHT or 0 end

--- Bring the bags in the line up to date.
function Bags:PaintEquipped()
	if not self.equipped or not self:IsOwn() then return end
	for _, button in ipairs(buttons) do
		local texture = Readable(_G.GetInventoryItemTexture("player", button.slot))
		button.icon:SetTexture(texture)
		button.icon:SetDesaturated(texture ~= nil and Readable(_G.IsInventoryItemLocked(button.slot)) == true)
		button.edge:SetShown(texture == nil)
		if texture then
			local free, total = 0, 0
			for _, item in ipairs(self.items) do
				if item.bag == button.bag then
					total = total + 1
					if not item.link then free = free + 1 end
				end
			end
			local name = Readable(_G.C_Container.GetBagName(button.bag))
			button.title = name and name ~= "" and name or L["Bag %d"]:format(button.bag)
			button.text = L["%d of %d free"]:format(free, total) .. "\n" .. L["Drag the bag out to take it, or lay another one on it to change them."]
		else
			button.title = button.bag == self.REAGENTS and L["Place for a reagent bag"] or L["Place for a bag"]
			button.text = L["Lay a bag on it."]
		end
		if button.light:IsShown() then UI:ShowTooltip(button, button.title, button.text) end -- the mouse is still there
	end
end

-- ####################################################################################################################
-- ##### Showing ######################################################################################################
-- ####################################################################################################################

--- The button at the top of the window.
---@param window LUImItemWindow
function Bags.AddEquippedTool(window)
	if not Bags.CanChangeBags() then return end
	window:AddTool({
		icon = "bags", title = function() return Bags.equipped and L["Hide the equipped bags"] or L["Show the equipped bags"] end,
		text = L["To put a bag on, take it off, or change it for another one."],
		active = function() return Bags.equipped == true end,
		hidden = function() return not Bags:IsOwn() end,
		onClick = function()
			Bags.equipped = not Bags.equipped or nil
			Bags:Refresh(true)
		end,
	})
end

--- The window closes: the next time it opens without the line.
function Bags:ForgetEquipped()
	if not self.equipped then return end
	self.equipped = nil
	self.window:Paint()
end
