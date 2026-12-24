--- The vendor: all goods in one list to scroll, or as icons with prices, and what LUIm does there by itself. This file has the settings and the
--- visit: where it begins, and where everything ends with it.
--- goods.lua reads the goods and buys, automatic.lua sells junk, repairs and restocks, window.lua draws, game.lua hides the window of the game,
--- options.lua is the page in the settings.
---
--- - Everything here spends money or gives something away. So each thing is looked up again right before it happens, and what waits belongs to one
---   visit: when that is over, nothing of it runs any more.
--- - The window needs the bags of LUIm. What LUIm does by itself works without it, also in the window of the game or of another addon.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Sharing = LUIm.Sharing
local Bags = LUIm:GetModule("Bags") ---@type LUImBags

local C_Timer, ipairs, issecretvalue = C_Timer, ipairs, issecretvalue

---@class LUImVendorVisit @ one for each time a vendor is opened; what is delayed asks whether it is still the same
---@field skip boolean @ the player held Shift: nothing happens by itself
---@field work table? @ see automatic.lua

---@class LUImVendor : LUImModule
---@field visit LUImVendorVisit? @ while the player is at a vendor
---@field taken boolean? @ the window of the game is hidden, and LUIm shows its own
---@field window LUImItemWindow?
---@field open boolean?
local Vendor = LUIm:NewModule("Vendor", {
	title = L["Vendor"], desc = L["The goods of a vendor in one list or as icons with prices. It can sell junk, repair and restock by itself."],
	-- The places of the lists are ids of items. `stock` has the wanted number of each.
	defaults = {profile = {
		window = "luim", view = "list", width = 330, height = 420, columns = 5, size = 34, space = 6, fontSize = 12, opacity = 0.8, neon = "top",
		edges = "uncommon", itemLevel = false, -- see Bags.PaintItem
		filter = "class", folded = {}, point = "TOPLEFT", x = 16, y = -116, locked = false,
		sell = false, keep = {}, also = {}, repair = false, limit = 0, guild = false, restock = false, stock = {}, report = true,
	}},
	sharing = {
		folded = Sharing.Map(Sharing.Word, Sharing.Yes), limit = Sharing.Range(0, 1e9), -- copper
		width = Sharing.Range(260, 600), height = Sharing.Range(260, 1000), columns = Sharing.Range(4, 12),
		size = Sharing.Range(24, 56), space = Sharing.Range(2, 20), fontSize = Sharing.Range(8, 18),
		keep = Sharing.Map(Sharing.Whole, Sharing.Yes), also = Sharing.Map(Sharing.Whole, Sharing.Yes), stock = Sharing.Map(Sharing.Whole, Sharing.Range(1, 99999)),
	},
	-- Somebody could pass on a profile that sells what is dear to others. The exceptions in `keep` only protect. Without
	-- `report` the player is not told what was spent.
	trusted = {"sell", "also", "repair", "limit", "guild", "restock", "stock", "report"},
	options = function(self) return self:CreateSections() end,
	pages = function(self) return self:CreatePages() end,
	-- It stands where the game has its window, at the left. That fits both layouts, and it comes and goes, so it needs no room of its own.
})

local NEEDED = {"MerchantFrame", "C_MerchantFrame", "BuyMerchantItem", "CloseMerchant", "GetMerchantNumItems", "GetRepairAllCost", "ItemLocation"}

--- Whether the client has what this module is made for.
---@return boolean
function Vendor:HasVendor()
	for _, name in ipairs(NEEDED) do
		if _G[name] == nil then return false end
	end
	return Bags:HasBags()
end

--- The money of the player. A number that cannot be read counts as nothing: then nothing is bought.
function Vendor.GetPurse()
	local money = _G.GetMoney()
	return issecretvalue(money) and 0 or money
end

-- ####################################################################################################################
-- ##### Visit ########################################################################################################
-- ####################################################################################################################

--- Run something later, but only if the player is still at the same vendor.
---@param visit LUImVendorVisit
---@param seconds number
---@param func function @ (self, ...)
function Vendor:Later(visit, seconds, func, ...)
	local first, second = ...
	C_Timer.After(seconds, function()
		if self.visit == visit then func(self, first, second) end
	end)
end

local function Begin(self)
	if self.taken then self:OpenWindow() end
	if not self.visit.skip then self:WorkByItself() end
end

function Vendor:OnMerchantShow()
	self:EndVisit() -- straight from one vendor to the next
	self.visit = {skip = _G.IsShiftKeyDown() == true}
	-- In the next picture: only then the window of the game is open too, which decides what a click on an item does.
	self:Later(self.visit, 0, Begin)
end

--- The visit is over: nothing that waits may happen any more.
function Vendor:EndVisit()
	local visit = self.visit
	if not visit then return end
	self.visit = nil
	self:FinishWork(visit)
	self:CloseWindow()
end

--- The player closes the vendor. The hidden window of the game cannot end the visit, so LUIm has to say it, once.
function Vendor:Leave()
	if not self.visit then return end
	self:EndVisit()
	_G.CloseMerchant()
end

function Vendor:OnMerchantClosed()
	self:EndVisit()
	-- The window could not be taken or given back during the visit.
	C_Timer.After(0, function() self:UpdateGame() end)
end

-- ####################################################################################################################
-- ##### Module #######################################################################################################
-- ####################################################################################################################

--- Bring everything up to date after a change of the settings.
function Vendor:Update()
	self:UpdateGame()
	if self.window then
		self.window:Paint()
		if self.open then self:ApplyFilter() end
		self:Refresh(true)
	end
end

function Vendor:OnEnable()
	if not self:HasVendor() then return end
	LUIm.RegisterCallback(self, "ColorsChanged", "Update")
	LUIm.RegisterCallback(self, "FavoritesChanged", "QueueRefresh") -- there may be more or less junk
	LUIm.RegisterCallback(self, "BagsChanged", "UpdateGame") -- the ones of LUIm came or went
	self:RegisterEvent("MERCHANT_SHOW", "OnMerchantShow")
	self:RegisterEvent("MERCHANT_CLOSED", "OnMerchantClosed")
	self:UpdateGame()
end

function Vendor:OnDisable()
	if not self:HasVendor() then return end
	if self.taken then self:Leave() else self:EndVisit() end
	self:UpdateGame()
end

function Vendor:OnProfileChanged() self:Update() end
