--- The buttons of other addons, which usually stand around the minimap, in a panel of the dock: always two rows of icons in the look of LUIm.
---
--- A button of the library LibDBIcon gets a stand-in: an icon of LUIm that passes clicks and tooltip on to its addon, while the original is in a
--- hidden frame. A button that an addon made by itself moves into the panel and is dressed like the others. In both cases the addon goes on showing
--- and hiding its button as before, and that is how LUIm knows whether the player wants it. Nothing is written to the settings of an addon.
---
--- LUIm looks for buttons after the login, when an addon was loaded, and whenever the panel opens; then it also puts back what an addon moved in the
--- meantime. An addon that gives its button another parent wants to have it: that one stays at the map until the panel is turned on anew. So nobody
--- fights over a button. Protected buttons stay at the map too, because one of them would make the whole panel protected.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Dock = LUIm:GetModule("Dock") ---@type LUImDock

local C_Timer, CreateFrame, InCombatLockdown = C_Timer, CreateFrame, InCombatLockdown
local ceil, floor, ipairs, max, min, pairs, sort, type, unpack = math.ceil, math.floor, ipairs, math.max, math.min, pairs, table.sort, type, unpack

local ICON, SPACE, PADDING = 28, 5, 10 -- space between the icons as between auras; padding around all of them
local ROWS = 2
local MARGIN = 8 -- to the ends of the screen
local EDGE = 2 -- of LUIm:CreateIcon
local CROP = 0.08 -- the same
local ABOVE = 3 -- levels of a button that was moved above the icon it stands on
local LATE = 3 -- seconds after the login for buttons that are made late

-- The round frame of the buttons at the minimap, by number and by name: the client tells one or the other.
local ROUND = {[136430] = true, [136467] = true}
local ROUND_NAMES = {"minimap%-trackingborder", "ui%-minimap%-background"}

---@class LUImAddonButton
---@field key string @ saved in the settings when the button stays at the map
---@field title string
---@field button Button @ the one of the addon
---@field library boolean? @ made by LibDBIcon, which means that it has a stand-in
---@field slot Button? @ the icon it has in the panel
---@field kept table? @ how it was, while the panel has it
---@field refused boolean? @ its addon took it back

local items = {} ---@type table<Button, LUImAddonButton>
local slots = {} -- the icons in the panel, reused
local attic -- a hidden frame for the originals
local home -- the part of the panel where the other buttons are while they are shown
local panel
local entry

-- ####################################################################################################################
-- ##### Finding ######################################################################################################
-- ####################################################################################################################

local function AddItem(button, key, title, library)
	if not items[button] then items[button] = {key = key, title = title, button = button, library = library} end
end

local function FindItems()
	for name, button in pairs(LUIm.GetIconLibraryButtons()) do AddItem(button, name, name, true) end
	for _, button in ipairs(LUIm.FindMapButtons()) do
		local name = button:GetName()
		local title = name:gsub("_?MinimapButton_?", "")
		AddItem(button, name, title ~= "" and title or name)
	end
end

-- Whether the addon shows its button. In the hidden frames the button keeps that state.
local function IsUsed(item)
	local settings = item.button.db
	return item.button:IsShown() and not (item.library and type(settings) == "table" and settings.hide)
end

local function IsBefore(a, b)
	local first, second = a.title:lower(), b.title:lower()
	if first ~= second then return first < second end
	return a.key < b.key
end

-- ####################################################################################################################
-- ##### Dressing #####################################################################################################
-- ####################################################################################################################

local function GetPoints(region)
	local points = {}
	for i = 1, region:GetNumPoints() do points[i] = {region:GetPoint(i)} end
	return points
end

local function SetPoints(region, points)
	region:ClearAllPoints()
	for _, point in ipairs(points) do region:SetPoint(unpack(point)) end
end

local function IsRound(texture)
	local file = texture:GetTexture()
	if type(file) ~= "string" then return file ~= nil and ROUND[file] == true end
	file = file:lower()
	for _, name in ipairs(ROUND_NAMES) do
		if file:find(name) then return true end
	end
	return false
end

-- Give a button of an addon the size and the look of the others: without its round frame, and its picture inside of the edge. What cannot be
-- told apart stays as it is.
local function Dress(button, kept)
	kept.scale = button:GetScale()
	local scale = ICON / max(1, button:GetWidth(), button:GetHeight())
	button:SetScale(scale)
	kept.alphas = {}
	local pictures = {}
	for _, region in ipairs({button:GetRegions()}) do
		if region:IsObjectType("Texture") then
			if IsRound(region) then
				kept.alphas[region] = region:GetAlpha()
				region:SetAlpha(0)
			elseif region:GetDrawLayer() == "ARTWORK" then
				pictures[#pictures + 1] = region
			end
		end
	end
	if #pictures == 1 then
		local picture, inset = pictures[1], EDGE / scale
		kept.picture = {region = picture, points = GetPoints(picture), width = picture:GetWidth(), height = picture:GetHeight()}
		picture:ClearAllPoints()
		picture:SetPoint("TOPLEFT", button, "TOPLEFT", inset, -inset)
		picture:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -inset, inset)
	end
	-- Dragging would write a new place at the map to the settings of the addon.
	kept.onDragStart, kept.onDragStop = button:GetScript("OnDragStart"), button:GetScript("OnDragStop")
	button:SetScript("OnDragStart", nil)
	button:SetScript("OnDragStop", nil)
end

local function Undress(button, kept)
	button:SetScale(kept.scale)
	for region, alpha in pairs(kept.alphas) do region:SetAlpha(alpha) end
	local picture = kept.picture
	if picture then
		SetPoints(picture.region, picture.points)
		picture.region:SetSize(picture.width, picture.height)
	end
	if not button:GetScript("OnDragStart") then button:SetScript("OnDragStart", kept.onDragStart) end
	if not button:GetScript("OnDragStop") then button:SetScript("OnDragStop", kept.onDragStop) end
end

-- ####################################################################################################################
-- ##### Taking and Giving Back #######################################################################################
-- ####################################################################################################################

-- It was not protected when it was taken, but an addon may have tied something protected to it since.
local function IsLocked(button) return InCombatLockdown() and button:IsProtected() end

local function SetHome(item, frame)
	if item.kept.home == frame or IsLocked(item.button) then return end
	item.kept.home = frame
	item.button:SetParent(frame)
end

-- Tie a button to something of the dock. If its addon has moved it since the last time, that is its place at the map from now on.
local function Tie(item, to)
	local button, kept = item.button, item.kept
	if IsLocked(button) then return end
	if not kept.points or select(2, button:GetPoint(1)) ~= kept.tie then kept.points, kept.width = GetPoints(button), _G.Minimap:GetWidth() end
	kept.tie = to
	button:ClearAllPoints()
	button:SetPoint("CENTER", to, "CENTER", 0, 0)
end

local function Take(item)
	local button, map = item.button, _G.Minimap
	local strata = button:GetFrameStrata()
	-- By how it was next to the map, because the minimap of LUIm changes the level and the strata of the map.
	local kept = {parent = button:GetParent(), level = button:GetFrameLevel() - map:GetFrameLevel(), strata = strata ~= map:GetFrameStrata() and strata or nil}
	item.kept = kept
	if not item.library then
		Dress(button, kept)
		LUIm.movedMapButtons[button] = true
	end
	SetHome(item, attic)
	Tie(item, attic)
end

local function GiveBack(item)
	local button, kept, map = item.button, item.kept, _G.Minimap
	if IsLocked(button) then return LUIm:RunOutOfCombat(Dock.UpdateButtons) end
	item.kept, item.slot, LUIm.movedMapButtons[button] = nil, nil, nil
	if kept.alphas then Undress(button, kept) end
	if button:GetParent() == kept.home then button:SetParent(kept.parent) end
	button:SetFrameStrata(kept.strata or map:GetFrameStrata())
	button:SetFrameLevel(max(0, map:GetFrameLevel() + kept.level))
	if select(2, button:GetPoint(1)) == kept.tie then
		SetPoints(button, kept.points)
		LUIm.FitMapButton(button, kept.width)
	end
end

--- Look for buttons, and take or give back what is not where it should be.
function Dock.UpdateButtons()
	if not _G.Minimap then return end
	if not attic then
		attic = CreateFrame("Frame")
		attic:Hide()
	end
	FindItems()
	local out = Dock.db.profile.buttonsOut
	for _, item in pairs(items) do
		if item.kept and item.button:GetParent() ~= item.kept.home then
			item.refused = true
			LUIm.Call(GiveBack, item)
		end
		local wanted = entry.running and not item.refused and not out[item.key] and not item.button:IsProtected()
		if wanted and not item.kept then
			LUIm.Call(Take, item)
		elseif item.kept and not wanted then
			LUIm.Call(GiveBack, item)
		end
	end
end

local waiting = false

-- In the next frame: an addon that is just making its button may still have to place it.
local function UpdateSoon()
	if waiting then return end
	waiting = true
	C_Timer.After(0, function()
		waiting = false
		if not entry.running then return end
		Dock.UpdateButtons()
		Dock:RedrawPanel(entry)
	end)
end

-- ####################################################################################################################
-- ##### Panel ########################################################################################################
-- ####################################################################################################################

local function SetLit(slot, lit)
	slot.edge:SetShown(lit)
	if lit then slot.edge:SetVertexColor(LUIm:GetAccent()) end
end

-- The tooltip is beside the panel, so that it does not cover the other icons.
local function ShowTooltip(slot, write)
	local below = Dock.GetTooltipAnchor(panel) == "ANCHOR_BOTTOM"
	GameTooltip:SetOwner(slot, "ANCHOR_NONE")
	local x = slot:GetLeft() - panel:GetLeft()
	if below then
		GameTooltip:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", x, -4)
	else
		GameTooltip:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", x, 4)
	end
	LUIm.Call(write, GameTooltip)
	GameTooltip:Show()
end

local function Enter(slot)
	SetLit(slot, true)
	local item = slot.item
	slot.entered = item
	local object = item.button.dataObject
	if object.OnTooltipShow then
		ShowTooltip(slot, object.OnTooltipShow)
	elseif object.OnEnter then
		LUIm.Call(object.OnEnter, slot)
	else
		ShowTooltip(slot, function(tooltip) tooltip:SetText(item.title, 1, 1, 1) end)
	end
end

-- The addon that heard of the mouse has to hear that it is gone, also when its icon went to another place in the meantime.
local function EndEnter(slot)
	local item = slot.entered
	slot.entered = nil
	SetLit(slot, false)
	if GameTooltip:IsOwned(slot) then GameTooltip:Hide() end
	local object = item and item.button.dataObject
	if object and object.OnLeave then LUIm.Call(object.OnLeave, slot) end
end

local function Leave(slot)
	EndEnter(slot)
	panel:CloseSoon()
end

local function Click(slot, ...)
	local item = slot.item
	local object = item.button.dataObject
	-- Some addons open their menu at the original. It cannot be seen, but the menu is in the right place then.
	if item.kept then Tie(item, slot) end
	if object.OnClick then LUIm.Call(object.OnClick, slot, ...) end
	UpdateSoon() -- the picture may be another one now
end

local function CreateSlot(index)
	local slot = CreateFrame("Button", nil, panel)
	slot:SetSize(ICON, ICON)
	slot.icon = LUIm:CreateIcon(slot)
	slot.edge = LUIm:CreateIconEdge(slot)
	slot.edge:Hide()
	-- Many of these pictures are not square, and the edge would shine through beside them.
	slot.fill = slot:CreateTexture(nil, "BORDER", nil, 2)
	slot.fill:SetPoint("TOPLEFT", slot, "TOPLEFT", EDGE, -EDGE)
	slot.fill:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", -EDGE, EDGE)
	slot.fill:SetColorTexture(0, 0, 0)
	slot:RegisterForClicks("AnyUp")
	slot:SetScript("OnEnter", Enter)
	slot:SetScript("OnLeave", Leave)
	slot:SetScript("OnClick", Click)
	slots[index] = slot
	return slot
end

-- The picture of a stand-in, as the original has it: DeathNote for example makes its own paler while its alarm is off.
local function PaintIcon(slot, button)
	local object, original = button.dataObject, button.icon
	local coords = object.iconCoords
	local left, right, top, bottom = 0, 1, 0, 1
	if type(coords) == "table" and #coords == 4 then left, right, top, bottom = unpack(coords) end
	local x, y = (right - left) * CROP, (bottom - top) * CROP
	slot.icon:SetTexture(object.icon or original and original:GetTexture())
	slot.icon:SetTexCoord(left + x, right - x, top + y, bottom - y)
	slot.icon:SetVertexColor(object.iconR or 1, object.iconG or 1, object.iconB or 1)
	slot.icon:SetAlpha(original and original:GetAlpha() or 1)
end

-- A button in the panel answers the mouse by itself. Its scripts are only added to, once.
local function HookButton(item)
	if item.hooked then return end
	item.hooked = true
	item.button:HookScript("OnEnter", function()
		if item.kept and item.slot then SetLit(item.slot, true) end
	end)
	item.button:HookScript("OnLeave", function()
		if not item.kept or not item.slot then return end
		SetLit(item.slot, false)
		panel:CloseSoon()
	end)
	-- Its place is free when the addon hides it. When the panel closes it is still shown.
	item.button:HookScript("OnHide", function()
		if item.kept and not item.button:IsShown() then UpdateSoon() end
	end)
end

local function PlaceButton(item, slot)
	local button = item.button
	HookButton(item)
	SetHome(item, home)
	button:SetFrameStrata(panel:GetFrameStrata())
	button:SetFrameLevel(slot:GetFrameLevel() + ABOVE)
	Tie(item, slot)
end

local function FillSlot(slot, item)
	local moved = slot.entered and slot.entered ~= item
	if moved then EndEnter(slot) end
	slot.item, item.slot = item, slot
	SetLit(slot, slot:IsMouseOver())
	slot.icon:SetShown(item.library == true)
	slot:EnableMouse(item.library == true)
	if item.library then PaintIcon(slot, item.button) else PlaceButton(item, slot) end
	slot:Show()
	if moved and item.library and slot:IsMouseOver() then Enter(slot) end
end

local function GetPanel()
	if panel then return panel end
	panel = Dock.CreatePanel("LUImDockButtons")
	panel.empty = Dock.CreateText(panel)
	LUIm.SetFont(panel.empty, 11)
	panel.empty:SetTextColor(0.6, 0.6, 0.6)
	panel.empty:SetText(L["No addon has a button here."])
	panel.empty:SetPoint("CENTER", panel, "CENTER", 0, 0)
	home = CreateFrame("Frame", nil, panel)
	home:SetAllPoints(panel)
	return panel
end

-- The rows are filled one after the other. There are only more than two when they would be wider than the screen.
local function Draw()
	Dock.UpdateButtons()
	local shown = {}
	for _, item in pairs(items) do
		item.slot = nil
		if item.kept and IsUsed(item) and not IsLocked(item.button) then
			shown[#shown + 1] = item
		elseif item.kept then
			SetHome(item, attic) -- otherwise it would appear somewhere in the panel when its addon shows it
		end
	end
	sort(shown, IsBefore)

	local room = UIParent:GetWidth() / panel:GetScale() - 2 * (MARGIN + PADDING)
	local columns = max(1, min(ceil(#shown / ROWS), floor((room + SPACE) / (ICON + SPACE))))
	local rows = ceil(#shown / columns)
	for i, item in ipairs(shown) do
		local slot = slots[i] or CreateSlot(i)
		local column, row = (i - 1) % columns, floor((i - 1) / columns)
		slot:ClearAllPoints()
		slot:SetPoint("TOPLEFT", panel, "TOPLEFT", PADDING + column * (ICON + SPACE), -PADDING - row * (ICON + SPACE))
		LUIm.Call(FillSlot, slot, item)
	end
	for i = #shown + 1, #slots do
		if slots[i].entered then EndEnter(slots[i]) end
		slots[i]:Hide()
	end

	panel.empty:SetShown(#shown == 0)
	if #shown == 0 then
		panel:SetSize(floor(panel.empty:GetUnboundedStringWidth() + 1.5) + 2 * PADDING, ICON + 2 * PADDING)
	else
		panel:SetSize(columns * (ICON + SPACE) - SPACE + 2 * PADDING, rows * (ICON + SPACE) - SPACE + 2 * PADDING)
	end
end

-- ####################################################################################################################
-- ##### Entry ########################################################################################################
-- ####################################################################################################################

local LISTENER = {} -- owner of the callbacks of the libraries
local ATTRIBUTES = {"icon", "iconCoords", "iconR", "iconG", "iconB"}

-- The libraries can come with an addon that is loaded later, so this is tried again. Listening twice is the same as once.
local function Listen()
	local icons, broker = LUIm.GetIconLibrary(), LibStub("LibDataBroker-1.1", true)
	if not icons or not icons.RegisterCallback then return end
	icons.RegisterCallback(LISTENER, "LibDBIcon_IconCreated", UpdateSoon)
	if not broker or not broker.RegisterCallback then return end
	for _, name in ipairs(ATTRIBUTES) do
		broker.RegisterCallback(LISTENER, "LibDataBroker_AttributeChanged__" .. name, function()
			if panel and panel:IsShown() then UpdateSoon() end
		end)
	end
end

local function StopListening()
	local icons, broker = LUIm.GetIconLibrary(), LibStub("LibDataBroker-1.1", true)
	if icons and icons.UnregisterAllCallbacks then icons.UnregisterAllCallbacks(LISTENER) end
	if broker and broker.UnregisterAllCallbacks then broker.UnregisterAllCallbacks(LISTENER) end
end

entry = {
	id = "buttons", title = L["Buttons of addons"], icon = "addons", place = "dock",
	desc = L["Opens a panel with the buttons that addons put at the minimap."],
	available = function() return _G.Minimap ~= nil end,
	events = {"PLAYER_ENTERING_WORLD", "ADDON_LOADED"},
	getPanel = GetPanel, draw = Draw,
	byClick = function() return Dock.db.profile.buttonsByClick end,
	onEvent = function(_, event)
		Listen()
		UpdateSoon()
		if event == "PLAYER_ENTERING_WORLD" then C_Timer.After(LATE, UpdateSoon) end
	end,
	start = function()
		for _, item in pairs(items) do item.refused = nil end
		LUIm.RegisterCallback(LISTENER, "ProfileChanged", UpdateSoon)
		Listen()
		UpdateSoon()
	end,
}
Dock:AddPanelEntry(entry)

local Close = entry.stop
entry.stop = function(self)
	Close(self)
	LUIm.UnregisterCallback(LISTENER, "ProfileChanged")
	StopListening()
	Dock.UpdateButtons()
end

-- ####################################################################################################################
-- ##### Settings #####################################################################################################
-- ####################################################################################################################

local function GetChoices()
	FindItems()
	local list, choices = {}, {}
	for _, item in pairs(items) do
		if IsUsed(item) then list[#list + 1] = item end
	end
	sort(list, IsBefore)
	for i, item in ipairs(list) do choices[i] = {value = item.key, text = item.title} end
	return choices
end

function Dock:CreateButtonsSection()
	local function IsOff() return self:FindEntry(entry.id) == "off" end
	return {title = L["Buttons of addons"], hidden = function() return not entry.available() end, rows = {
		{kind = "toggle", name = L["Collect the buttons of addons"], desc = L["Those around the minimap move into a panel that opens at the dock. Turned off, they go back."],
			get = function() return not IsOff() end, set = function(on) self:MoveEntry(entry.id, on and 1 or "off") end},
		{kind = "toggle", name = L["Open the panel by a click"], desc = L["Otherwise it opens under the mouse."], disabled = IsOff,
			get = function() return self.db.profile.buttonsByClick end, set = function(value) self.db.profile.buttonsByClick = value end},
		{kind = "dropdown", name = L["Addons in the panel"], desc = L["The buttons of the others stay at the minimap."], wide = true, multi = true,
			items = GetChoices, disabled = IsOff,
			get = function(key) return not self.db.profile.buttonsOut[key] end,
			set = function(key, checked)
				self.db.profile.buttonsOut[key] = not checked or nil
				for _, item in pairs(items) do
					if item.key == key then item.refused = nil end
				end
				UpdateSoon()
			end},
	}}
end
