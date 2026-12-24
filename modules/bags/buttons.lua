--- The buttons of the items: one for each place of a bag, made once, and never used for another place.
---
--- Using an item is protected. The game allows it only while the code that runs at the click has read nothing an addon has written. So the button is
--- one of the game with all its scripts, and this file keeps to the following:
---
--- - The click asks for the bag and the place. Both are numbers the client keeps: `SetID` of the button is the place, `SetID` of its parent the bag.
---   They are set once, by the methods of the client, and are not fields.
--- - Never call `Initialize`, `SetBagID`, `UpdateExtended`, `SetIsExtended`, `SetHasItem`, `UpdateCooldown`, `SetReadable` or `SetMatchesSearch` of the
---   button, nor `SetItemButtonCount`, `SetItemButtonQuality` or `SetItemButtonOverlay` of the game. Each of them writes a field, such as
---   `containerFrame`, `isExtended`, `count` or `hasItem`, and a click reads some of these.
--- - Never keep anything of LUIm in a field of the button either. What belongs to it is in tables of this file.
--- - Safe are the methods of the client for frames and textures: place, size, shown or hidden, pictures and colors, and the cooldown. They write no
---   fields. Scripts are only added to with `HookScript`.
---
--- What this costs: when a stack is given back to a vendor the question of the game speaks of one item, and the mouse does not turn into a
--- magnifying glass over a book. The click does the right thing in both cases.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local Bags = LUIm:GetModule("Bags") ---@type LUImBags

local CreateFrame, floor, ipairs, issecretvalue, max, min, tostring = CreateFrame, math.floor, ipairs, issecretvalue, math.max, math.min, tostring

local TEMPLATE = "ContainerFrameItemButtonTemplate"
local POOR, UNCOMMON, RARE = 0, 2, 3
local EDGES = {all = POOR, uncommon = UNCOMMON, rare = RARE} -- from which quality on the edge is colored
local SMALLEST, DIGIT, SHARE = 6, 0.6, 0.6 -- the font of a number, how wide a digit is for each size of it, and how much of the button it may be high
local NO_LEVEL = 1 -- shirts and tabards have this one

-- What is worn or wielded, and has a level that matters.
local GEAR = {}
for _, name in ipairs({"Weapon", "Armor"}) do
	local class = (_G.Enum.ItemClass or {})[name]
	if class then GEAR[class] = true end
end

-- ####################################################################################################################
-- ##### Look #########################################################################################################
-- ####################################################################################################################

---@class LUImItemLook @ what LUIm draws on a button
---@field icon Texture
---@field edge Texture
---@field count FontString
---@field mark FontString
---@field rank Texture
---@field shade Texture
---@field star Texture? @ made for the first favorite
---@field starBack Texture?
---@field button Button
---@field pale boolean? @ without color, as long as it shows this item
---@field size number?
---@field fontSize number?
---@field countSize number? @ the font of the number, which is smaller when it has many digits

--- Give a button the look of an item. It works for any button, also for one that is not a place of a bag.
---@param button Button
---@return LUImItemLook
function Bags.CreateItemLook(button)
	local look = {button = button}
	look.icon = LUIm:CreateIcon(button)
	look.edge = LUIm:CreateIconEdge(button)
	look.rank = button:CreateTexture(nil, "OVERLAY", nil, 1)
	look.rank:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
	look.count = button:CreateFontString(nil, "OVERLAY")
	look.count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -3, 3)
	look.count:SetJustifyH("RIGHT")
	look.count:SetTextColor(1, 1, 1)
	look.mark = button:CreateFontString(nil, "OVERLAY")
	look.mark:SetPoint("TOPRIGHT", button, "TOPRIGHT", -4, -2)
	-- Darkens what the search leaves out. The alpha of the button itself is one of the things the game has its own idea of.
	look.shade = button:CreateTexture(nil, "OVERLAY", nil, 7)
	look.shade:SetAllPoints(button)
	look.shade:SetColorTexture(0, 0, 0, 0.75)
	look.shade:Hide()
	return look
end

local function SizeStar(look)
	local size = (look.size or look.button:GetWidth()) * 0.36
	look.star:SetSize(size, size)
	look.starBack:SetSize(size + 5, size + 5)
end

--- Set the size of what is on a button.
---@param look LUImItemLook
---@param size number @ of the button
---@param fontSize number
function Bags.SizeItemLook(look, size, fontSize)
	if look.size == size and look.fontSize == fontSize then return end
	look.size, look.fontSize = size, fontSize
	look.countSize = fontSize
	LUIm.SetFont(look.count, fontSize, "OUTLINE")
	LUIm.SetFont(look.mark, min(fontSize + 4, size * 0.7), "OUTLINE")
	look.rank:SetSize(size * 0.45, size * 0.45)
	if look.star then SizeStar(look) end
end

-- The sign of a favorite, with a dark one behind it, so that it can be seen on any picture.
local function PaintStar(look, shown)
	if not look.star then
		if not shown then return end
		local button = look.button
		look.starBack = button:CreateTexture(nil, "OVERLAY", nil, 2)
		look.starBack:SetTexture(Bags.STAR)
		look.starBack:SetVertexColor(0, 0, 0)
		look.star = button:CreateTexture(nil, "OVERLAY", nil, 3)
		look.star:SetTexture(Bags.STAR)
		look.star:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 3, 3)
		look.starBack:SetPoint("CENTER", look.star, "CENTER", 0, 0)
		SizeStar(look)
	end
	look.star:SetShown(shown)
	look.starBack:SetShown(shown)
	if shown then look.star:SetVertexColor(LUIm:GetAccent()) end
end

local function GetEdgeColor(item, settings)
	if settings.edges == "none" then return end
	if item.quest then return LUIm:GetColor("Warning") end
	local quality = item.quality
	if quality and quality >= (EDGES[settings.edges] or UNCOMMON) then return _G.C_Item.GetItemQualityColor(quality) end
end

-- As large as the settings say, but not wider than the button, and never so large that nothing is seen of the item.
local function WriteCount(look, text)
	if look.size and text ~= "" then
		local fitting = min(look.size * SHARE, (look.size - 5) / (#tostring(text) * DIGIT))
		local size = min(look.fontSize, max(SMALLEST, floor(fitting)))
		if size ~= look.countSize then
			look.countSize = size
			LUIm.SetFont(look.count, size, "OUTLINE")
		end
	end
	look.count:SetText(text)
end

-- The number at the lower right: how many there are, or the level of a single piece of equipment.
local function PaintCount(look, item, filled, settings)
	local count = filled and (item.count or 1) or item.free or 1
	local level = settings.itemLevel and filled and count == 1 and GEAR[item.class] and item.level
	if level and level > NO_LEVEL then
		local r, g, b = 1, 1, 1
		if item.quality then r, g, b = _G.C_Item.GetItemQualityColor(item.quality) end -- there is a fourth value, which is no opacity
		WriteCount(look, level)
		look.count:SetTextColor(r, g, b)
	else
		WriteCount(look, (count > 1 or not filled and item.free) and count or "")
		look.count:SetTextColor(1, 1, 1)
	end
end

--- Show an item, or an empty place.
---@param look LUImItemLook
---@param item LUImItem
---@param settings table @ of the window: edges, itemLevel, paleJunk
function Bags.PaintItem(look, item, settings)
	local filled = item.link ~= nil
	look.pale = settings.paleJunk and filled and item.quality == POOR or false
	look.icon:SetTexture(filled and item.icon or nil)
	look.icon:SetDesaturated(item.locked == true or look.pale)
	local r, g, b
	if filled then r, g, b = GetEdgeColor(item, settings) end
	-- An empty place has a gray edge, so that it can be seen.
	if not filled then r, g, b = 0.2, 0.2, 0.2 end
	look.edge:SetShown(r ~= nil)
	if r then look.edge:SetVertexColor(r, g, b) end
	PaintCount(look, item, filled, settings)
	look.mark:SetText(item.startsQuest and "!" or "")
	if item.startsQuest then look.mark:SetTextColor(LUIm:GetColor("Warning")) end
	look.rank:SetShown(item.rank ~= nil)
	if item.rank then look.rank:SetAtlas(item.rank) end
	PaintStar(look, filled and Bags.IsFavorite(item.id))
end

-- ####################################################################################################################
-- ##### Buttons ######################################################################################################
-- ####################################################################################################################

local parents = {} -- bag -> the frame whose number is the bag
local buttons = {} -- key of the place -> button
local looks = {} ---@type table<Button, LUImItemLook> @ made when the button is first shown
local owners = {} -- button -> item

local function GetParent(window, bag)
	local parent = parents[bag]
	if not parent then
		parent = CreateFrame("Frame", nil, window.main.content)
		parent:SetID(bag)
		parent:SetAllPoints(window.main.content)
		parents[bag] = parent
	end
	return parent
end

--- Make the button of a place if it has none yet. Outside of combat only. A bag belongs to one window, the one that asks first.
---@param window LUImItemWindow
---@param item LUImItem
---@return boolean? made
function Bags.CreateButton(window, item)
	if buttons[item.key] then return end
	local bagName = item.bag < 0 and "Keys" or item.bag
	local button = CreateFrame("ItemButton", "LUImBag" .. bagName .. "Item" .. item.slot, GetParent(window, item.bag), TEMPLATE)
	button:SetID(item.slot)
	button:Hide()
	button:HookScript("OnLeave", function() window:CheckMouse() end)
	if window.main.scroll then button:EnableMouseWheel(false) end -- the wheel is for what is behind it
	buttons[item.key], owners[button] = button, item
	return true
end

--- Make the buttons of a bag that are missing. Outside of combat only.
---@param window LUImItemWindow
---@param bag number
---@param slots number
---@return boolean? more @ some were missing
function Bags:CreateButtons(window, bag, slots)
	if issecretvalue(slots) then return end
	local more
	for slot = 1, slots do more = self.CreateButton(window, self:GetPlace(bag, slot)) or more end
	return more
end

---@return Button? @ nothing for a place that came up in a fight; it gets its button afterwards
function Bags.GetButton(item) return buttons[item.key] end

--- Show an item at a plain button of LUIm, for items that are only remembered. The button may have shown another one before. Its item needs a key that
--- no place has.
---@param item LUImItem
---@param button Button @ never one of the game
function Bags.SetButton(item, button) buttons[item.key], owners[button] = button, item end

--- The item a button stands for.
---@param button Frame?
---@return LUImItem?
function Bags.GetItemOf(button) return button and owners[button] end

local PARTS = {"icon", "Count", "IconBorder", "BattlepayItemTexture", "NewItemTexture", "flash", "IconQuestTexture"}

local function GetLook(button)
	local look = looks[button]
	if look then return look end
	if not button.Cooldown then -- a plain one
		look = Bags.CreateItemLook(button)
		looks[button] = look
		return look
	end
	-- What the game would draw makes room. These are its textures; none of them is asked for at a click.
	for _, name in ipairs(PARTS) do
		if button[name] then button[name]:SetAlpha(0) end
	end
	local normal, pushed, light = button:GetNormalTexture(), button:GetPushedTexture(), button:GetHighlightTexture()
	if normal then normal:SetAlpha(0) end
	if pushed then pushed:SetAlpha(0) end
	if light then
		light:SetColorTexture(1, 1, 1, 0.2)
		light:SetAllPoints(button)
	end
	look = Bags.CreateItemLook(button)
	local cooldown = button.Cooldown
	cooldown:ClearAllPoints()
	cooldown:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
	cooldown:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
	cooldown:SetDrawEdge(false)
	looks[button] = look
	return look
end

local function PaintCooldown(button, item)
	if not button.Cooldown then return end -- a plain one
	if not item.link then return button.Cooldown:Clear() end
	local start, duration, enabled = _G.C_Container.GetContainerItemCooldown(item.bag, item.slot)
	-- The game takes secret times only from its own code. Then the last one stays.
	if issecretvalue(start) or issecretvalue(duration) or issecretvalue(enabled) then return end
	if start and duration and start > 0 and duration > 0 and enabled ~= 0 then
		button.Cooldown:SetCooldown(start, duration)
	else
		button.Cooldown:Clear()
	end
end

--- Show a place at its button.
---@param button Button
---@param settings table @ of the window
function Bags.PaintButton(button, settings)
	local item, look, size = owners[button], GetLook(button), settings.size
	button:SetSize(size, size)
	Bags.SizeItemLook(look, size, settings.fontSize)
	Bags.PaintItem(look, item, settings)
	PaintCooldown(button, item)
end

---@param button Button
---@param matches boolean
function Bags.PaintMatch(button, matches) looks[button].shade:SetShown(not matches) end

function Bags:UpdateCooldowns()
	for _, item in ipairs(self.items) do
		local button = buttons[item.key]
		if button and looks[button] and button:IsShown() then PaintCooldown(button, item) end
	end
end

--- The game has begun or ended to move an item.
function Bags:UpdateLock(bag, slot)
	local item = self:GetPlace(bag, slot)
	local button = buttons[item.key]
	local look = button and looks[button]
	if not look or not item.link then return end
	local info = _G.C_Container.GetContainerItemInfo(bag, slot)
	item.locked = info and info.isLocked or false
	look.icon:SetDesaturated(item.locked or look.pale)
end
