--- What the player can do with the bank itself where the window of the game is hidden, see game.lua: the places for bags, buying the next one, tidying.
--- Everything here happens at a click of the player and is done by the functions of the game.
---
--- - A bag is put in, taken out and changed as in the window of the game: by picking up what is in the place.
--- - Buying is protected. So the button is one the game has made for addons, `BankPanelPurchaseButtonScriptTemplate`, and its click is the one of the game:
---   it asks, and buys after a yes. Never set an OnClick of it, and keep nothing in its fields.
--- - The question of the game stays open when the player walks away from it; a yes then does nothing. LUIm does not close it: the game would take
---   its list of questions for one an addon has written, and could refuse to buy the next time.
--- - The window of the game has no button to deposit everything in Forever, so there is none here.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bank = LUIm:GetModule("Bank") ---@type LUImBank
local UI = LUIm.UI

local CreateFrame, InCombatLockdown, issecretvalue, type = CreateFrame, InCombatLockdown, issecretvalue, type

local TEMPLATE = "BankPanelPurchaseButtonScriptTemplate"

-- ####################################################################################################################
-- ##### Places for Bags ##############################################################################################
-- ####################################################################################################################

-- The places are items of a bag of their own.
local function GetPlaces() return _G.Enum.BagIndex and _G.Enum.BagIndex.Characterbanktab end

--- Which place for a bag belongs to a part of the bank. The first part is the bank itself and has none.
---@param tab table @ see Bank:ReadBank
---@return number? slot
function Bank:GetBagSlot(tab)
	local api, first = _G.C_Bank, _G.Enum.BagIndex and _G.Enum.BagIndex.CharacterBankTab_1
	if not self.taken or not first or not GetPlaces() then return end
	if type(api.ShouldUsePlayerBagsInBank) ~= "function" or not api.ShouldUsePlayerBagsInBank() then return end
	local slot = tab.ID - first + 1
	return slot > 1 and slot or nil
end

--- The bag in a place.
---@param slot number
---@return table? info @ as the game describes an item; nothing if there is none
function Bank:GetBagInfo(slot)
	local info = _G.C_Container.GetContainerItemInfo(GetPlaces(), slot)
	if not issecretvalue(info) then return info end
end

--- Take the bag out, put in the one that hangs at the mouse, or change one for the other.
---@param slot number
function Bank:MoveBag(slot)
	if not self.taken or not self.kind then return end
	if InCombatLockdown() then return LUIm:Print(L["Not in a fight. Please try again after it."]) end
	_G.C_Container.PickupContainerItem(GetPlaces(), slot)
end

-- ####################################################################################################################
-- ##### Buying #######################################################################################################
-- ####################################################################################################################

local buy, look -- the button of the game, and what LUIm draws on it

--- The place that can be bought next.
---@return table? data @ {tabCost, canAfford, ...}; nothing if there is no other, or no button for it
function Bank:GetNextPlace()
	local api, templates = _G.C_Bank, _G.C_XMLUtil
	if not self.taken or not self.kind or type(api.FetchNextPurchasableBankTabData) ~= "function" then return end
	if not templates or type(templates.GetTemplateInfo) ~= "function" or not templates.GetTemplateInfo(TEMPLATE) then return end
	if type(api.HasMaxBankTabs) == "function" and api.HasMaxBankTabs(self.kind) then return end
	local data = api.FetchNextPurchasableBankTabData(self.kind)
	if data == nil or issecretvalue(data) or issecretvalue(data.tabCost) then return end
	return data
end

local function PaintBuy(hovered)
	if hovered then look.sign:SetTextColor(LUIm:GetAccent()) else look.sign:SetTextColor(0.75, 0.75, 0.75) end
end

local function ExplainBuy()
	local data = Bank:GetNextPlace()
	if not data then return end
	local text = data.tabCost > 0 and L["Price: %s"]:format(LUIm.WriteMoney(data.tabCost)) or L["It costs nothing."]
	if not data.canAfford then text = text .. "\n" .. L["You do not have enough money."] end
	UI:ShowTooltip(buy, L["Another place in the bank"], text .. "\n" .. L["The game asks before it is yours."])
end

--- The button that buys the next place. Whoever asks puts it somewhere.
---@param window LUImItemWindow
---@param size number
---@return Button
function Bank:GetBuyButton(window, size)
	if not buy then
		buy = CreateFrame("Button", nil, window.frame, TEMPLATE)
		look = {edge = LUIm:CreateIconEdge(buy), sign = buy:CreateFontString(nil, "OVERLAY")}
		look.edge:SetVertexColor(0.35, 0.35, 0.35)
		look.sign:SetPoint("CENTER", buy, "CENTER", 0, 0)
		LUIm.SetFont(look.sign, 18)
		look.sign:SetText("+")
		buy:SetScript("OnEnter", function()
			PaintBuy(true)
			ExplainBuy()
		end)
		buy:SetScript("OnLeave", function()
			PaintBuy()
			UI:HideTooltip(buy)
			window:CheckMouse()
		end)
		PaintBuy()
	end
	buy:SetSize(size, size)
	buy:SetAttribute("overrideBankType", self.kind)
	return buy
end

function Bank:HideBuyButton()
	if buy then buy:Hide() end
end

-- ####################################################################################################################
-- ##### Tidying ######################################################################################################
-- ####################################################################################################################

--- Whether tidying the real bank belongs into LUIm's window.
---@return boolean
function Bank:CanTidy() return self.taken == true and type(_G.C_Container.SortBank) == "function" end

--- Let the game tidy the real bank. It asks before, unless the player has turned that off in the window of the game; so does LUIm.
function Bank:Tidy()
	local kind = self.kind
	if not kind or not self:CanTidy() or #(_G.C_Bank.FetchPurchasedBankTabData(kind) or {}) == 0 then return end
	local function Sort()
		if self.kind == kind and self.taken then _G.C_Container.SortBank(kind) end
	end
	if type(_G.GetCVarBool) == "function" and not _G.GetCVarBool("bankConfirmTabCleanUp") then return Sort() end
	UI:ShowDialog(self.window.frame, {
		title = L["Tidy the bank?"], text = L["The game moves the items to other places and puts stacks together."],
		buttons = {{text = _G.CANCEL or L["Cancel"]}, {text = L["Tidy"], style = "Primary", onClick = Sort}},
	})
end
