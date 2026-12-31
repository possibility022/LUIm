--- The buttons of other addons, which usually stand around the minimap, in a panel that opens from the menu (modules/menu/): a few rows of icons in the look of LUIm, or a list
--- of the icons with the names of the addons.
---
--- A button of the library LibDBIcon gets a stand-in: an icon of LUIm that passes clicks and tooltip on to its addon, while the original is in a
--- hidden frame. A button that an addon made by itself moves into the panel and is dressed like the others. In both cases the addon goes on showing
--- and hiding its button as before. Nothing is written to the settings of an addon.
---
--- Players who like a clean map have hidden most buttons there, so a stand-in is also in the panel when its original is hidden, which it stays. The same
--- for addons that have no button at all, but say with a "launcher" of the library LibDataBroker what a click on one would do. A button that an addon made by
--- itself is left alone while it is hidden: only the addon can show it.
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

local NAME_GAP = 8 -- between an icon and its name in the list
local NAME_WIDTH = 240 -- the longest name; a longer one is cut off
local EMPTY_WIDTH = 260 -- of the text in place of the icons
local MARGIN = 8 -- to the ends of the screen
local ABOVE = 3 -- levels of a button that was moved above the icon it stands on
local LATE = 3 -- seconds after the login for buttons that are made late

-- The round frame of the buttons at the minimap, by number and by name: the client tells one or the other.
local ROUND = {[136430] = true, [136467] = true}
local ROUND_NAMES = {"minimap%-trackingborder", "ui%-minimap%-background"}

---@class LUImAddonButton
---@field key string @ saved in the settings when the button stays at the map
---@field title string
---@field button Button? @ the one of the addon
---@field own boolean? @ the addon made it by itself. All others have a stand-in
---@field launcher table? @ of LibDataBroker, for an addon without a button
---@field slot LUImAddonSlot? @ the place it has in the panel
---@field kept table? @ how it was, while the panel has it
---@field refused boolean? @ its addon took it back

---@class LUImAddonSlot : Button
---@field item LUImAddonButton
---@field entered LUImAddonButton? @ the one that was told that the mouse is on it
---@field box Frame @ where the icon is: all of the slot among icons, its left end in the list
---@field icon Texture
---@field edge Texture
---@field fill Texture
---@field name FontString @ seen in the list only
---@field hover Texture @ behind a row of the list

local items = {} ---@type table<Button|table, LUImAddonButton> @ by the button or the launcher
local slots = {} -- the icons in the panel, reused
local attic -- a hidden frame for the originals
local home -- the part of the panel where the other buttons are while they are shown
local panel
local entry

-- ####################################################################################################################
-- ##### Finding ######################################################################################################
-- ####################################################################################################################

-- Only there when another addon brought it.
local function GetBroker() return LibStub("LibDataBroker-1.1", true) end

local function FindItems()
	for name, button in pairs(LUIm.GetIconLibraryButtons()) do
		if not items[button] then items[button] = {key = name, title = name, button = button} end
	end
	for _, button in ipairs(LUIm.FindMapButtons()) do
		if not items[button] then
			local name = button:GetName()
			local title = name:gsub("_?MinimapButton_?", "")
			items[button] = {key = name, title = title ~= "" and title or name, button = button, own = true}
		end
	end
	local broker = GetBroker()
	if not broker or type(broker.DataObjectIterator) ~= "function" then return end
	for name, object in broker:DataObjectIterator() do
		if not items[object] and object.type == "launcher" then items[object] = {key = name, title = name, launcher = object} end
	end
end

-- What says how a stand-in looks and what it does.
local function GetObject(item) return item.launcher or item.button.dataObject end

-- Whether the addon of a launcher has a button too. One that it made by itself only counts while it is shown.
local function HasButton(item)
	local title = item.title:lower()
	for _, other in pairs(items) do
		if other.own then
			if other.button:IsShown() and other.title:lower() == title then return true end
		elseif other.button and (other.key == item.key or other.button.dataObject == item.launcher) then
			return true
		end
	end
	return false
end

-- Whether it can be in the panel at all. In the hidden frames a button keeps the state its addon gives it.
local function IsThere(item)
	if item.own then return item.button:IsShown() end
	local launcher = item.launcher
	return not launcher or launcher.icon ~= nil and launcher.OnClick ~= nil and not HasButton(item)
end

local function IsHiddenAtMap(item)
	if item.launcher then return true end
	local settings = item.button.db
	return not item.button:IsShown() or not item.own and type(settings) == "table" and settings.hide
end

local function IsUsed(item) return IsThere(item) and (Dock.db.profile.buttonsHidden or not IsHiddenAtMap(item)) end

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

-- As large as the icons in the panel.
local function FitSize(button) button:SetScale(Dock.db.profile.buttonsSize / max(1, button:GetWidth(), button:GetHeight())) end

-- Put the picture of a button inside of the edge.
local function FitPicture(button, kept)
	local picture, inset = kept.picture.region, LUIm:GetIconLook().edge / button:GetScale()
	picture:ClearAllPoints()
	picture:SetPoint("TOPLEFT", button, "TOPLEFT", inset, -inset)
	picture:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -inset, inset)
end

-- Give a button of an addon the size and the look of the others: without its round frame, and its picture inside of the edge. What cannot be
-- told apart stays as it is.
local function Dress(button, kept)
	kept.scale = button:GetScale()
	FitSize(button)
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
		local picture = pictures[1]
		kept.picture = {region = picture, points = GetPoints(picture), width = picture:GetWidth(), height = picture:GetHeight()}
		FitPicture(button, kept)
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
	if item.own then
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

local function UpdateItem(item)
	if item.kept and item.button:GetParent() ~= item.kept.home then
		item.refused = true
		LUIm.Call(GiveBack, item)
	end
	local wanted = entry.running and not item.refused and not Dock.db.profile.buttonsOut[item.key] and not item.button:IsProtected()
	if wanted and not item.kept then
		LUIm.Call(Take, item)
	elseif item.kept and not wanted then
		LUIm.Call(GiveBack, item)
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
	for _, item in pairs(items) do
		if item.button then UpdateItem(item) end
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

local function IsList() return Dock.db.profile.buttonsStyle == "list" end

local function SetLit(slot, lit)
	slot.hover:SetShown(lit and IsList())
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

-- A button that an addon made by itself answers the mouse itself. Its name in the list passes on to it what happens there.
local function Pass(button, script, ...)
	local handler = button:GetScript(script)
	if handler then LUIm.Call(handler, button, ...) end
end

local function Enter(slot)
	SetLit(slot, true)
	local item = slot.item
	slot.entered = item
	if item.own then return Pass(item.button, "OnEnter") end
	local object = GetObject(item)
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
	if not item then return end
	if item.own then return Pass(item.button, "OnLeave") end
	local object = GetObject(item)
	if object.OnLeave then LUIm.Call(object.OnLeave, slot) end
end

local function Leave(slot)
	EndEnter(slot)
	panel:CloseSoon()
end

local function Click(slot, ...)
	local item = slot.item
	if item.own then
		-- Some addons listen to the mouse button and not to the click.
		Pass(item.button, item.button:GetScript("OnClick") and "OnClick" or "OnMouseUp", ...)
	else
		local object = GetObject(item)
		-- Some addons open their menu at the original. It cannot be seen, but the menu is in the right place then.
		if item.kept then Tie(item, slot.box) end
		if object.OnClick then LUIm.Call(object.OnClick, slot, ...) end
	end
	UpdateSoon() -- the picture may be another one now
end

local function CreateSlot(index)
	local slot = CreateFrame("Button", nil, panel)
	slot.hover = slot:CreateTexture(nil, "BACKGROUND", nil, 1)
	slot.hover:SetAllPoints(slot)
	slot.hover:SetColorTexture(1, 1, 1, 0.1)
	slot.hover:Hide()
	slot.box = CreateFrame("Frame", nil, slot)
	slot.box:SetPoint("LEFT", slot, "LEFT", 0, 0)
	slot.icon = LUIm:CreateIcon(slot.box)
	slot.edge = LUIm:CreateIconEdge(slot.box)
	slot.edge:Hide()
	-- Many of these pictures are not square, and the edge would shine through beside them.
	slot.fill = slot.box:CreateTexture(nil, "BORDER", nil, 2)
	slot.fill:SetAllPoints(slot.icon)
	slot.fill:SetColorTexture(0, 0, 0)
	slot.name = Dock.CreateText(slot)
	slot.name:SetTextColor(1, 1, 1)
	slot.name:SetPoint("LEFT", slot.box, "RIGHT", NAME_GAP, 0)
	slot.name:SetJustifyH("LEFT")
	slot.name:SetWordWrap(false)
	slot:RegisterForClicks("AnyUp")
	slot:SetScript("OnEnter", Enter)
	slot:SetScript("OnLeave", Leave)
	slot:SetScript("OnClick", Click)
	slots[index] = slot
	return slot
end

-- The picture of a stand-in, as the original has it: DeathNote for example makes its own paler while its alarm is off.
local function PaintIcon(slot, item)
	local object, original = GetObject(item), item.button and item.button.icon
	local coords = object.iconCoords
	local left, right, top, bottom = 0, 1, 0, 1
	if type(coords) == "table" and #coords == 4 then left, right, top, bottom = unpack(coords) end
	local crop = LUIm:GetIconLook().crop
	local x, y = (right - left) * crop, (bottom - top) * crop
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
	button:SetFrameLevel(slot.box:GetFrameLevel() + ABOVE)
	if not IsLocked(button) then
		FitSize(button) -- the settings may be others by now
		if item.kept.picture then FitPicture(button, item.kept) end
	end
	Tie(item, slot.box)
end

local function FillSlot(slot, item)
	local moved = slot.entered and slot.entered ~= item
	if moved then EndEnter(slot) end
	slot.item, item.slot = item, slot
	SetLit(slot, slot:IsMouseOver())
	slot.icon:SetShown(not item.own)
	-- In the list the name of a button of its own is clicked here.
	local answers = not item.own or IsList()
	slot:EnableMouse(answers)
	if item.own then PlaceButton(item, slot) else PaintIcon(slot, item) end
	slot:Show()
	if moved and answers and slot:IsMouseOver() then Enter(slot) end
end

local function GetPanel()
	if panel then return panel end
	panel = Dock.CreatePanel("LUImDockButtons")
	panel.empty = Dock.CreateText(panel)
	LUIm.SetFont(panel.empty, 11)
	panel.empty:SetTextColor(0.6, 0.6, 0.6)
	panel.empty:SetJustifyH("LEFT")
	panel.empty:SetWordWrap(true)
	panel.empty:SetWidth(EMPTY_WIDTH)
	home = CreateFrame("Frame", nil, panel)
	home:SetAllPoints(panel)
	return panel
end

-- Why there is nothing in the panel, and where to look.
local function GetEmptyText()
	local out, hidden = false, false
	for _, item in pairs(items) do
		if IsThere(item) then
			if Dock.db.profile.buttonsOut[item.key] then out = true elseif not IsUsed(item) then hidden = true end
		end
	end
	if hidden then return L["Your addons have buttons, but they are hidden at the minimap. \"Also buttons that are hidden at the minimap\" in the settings of the menu brings them here."] end
	if out then return L["All buttons are taken out of the panel. Choose some at \"Addons in the panel\" in the settings of the menu."] end
	return L["No addon has a button for the minimap or for panels like this one. Some addons turn theirs off by themselves: look in their settings."]
end

local function PlaceSlot(i, item, x, y, width, height)
	local settings = Dock.db.profile
	local slot = slots[i] or CreateSlot(i)
	slot:ClearAllPoints()
	slot:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -y)
	slot:SetSize(width, height)
	slot.box:SetSize(height, height)
	slot.name:SetShown(IsList())
	if IsList() then slot.name:SetWidth(width - height - NAME_GAP) end
	LUIm.SetFont(slot.name, settings.buttonsFontSize)
	LUIm.Call(FillSlot, slot, item)
end

-- How wide the longest name of the list is.
local function MeasureNames(shown)
	local widest = 0
	for i, item in ipairs(shown) do
		local name = (slots[i] or CreateSlot(i)).name
		LUIm.SetFont(name, Dock.db.profile.buttonsFontSize)
		name:SetWidth(0)
		name:SetText(item.title)
		widest = max(widest, name:GetStringWidth())
	end
	return min(NAME_WIDTH, ceil(widest) + 1)
end

-- The icons are filled one row after the other. There are only more rows than the settings say when they would be wider than the screen. The list is
-- filled from the top to the bottom, and goes on beside that when it would be higher than the screen.
local function Draw()
	Dock.UpdateButtons()
	local settings = Dock.db.profile
	local shown, out, size = {}, settings.buttonsOut, settings.buttonsSize
	local space, padding = settings.buttonsSpace, settings.buttonsPadding
	for _, item in pairs(items) do
		item.slot = nil
		if item.launcher then
			if IsUsed(item) and not out[item.key] then shown[#shown + 1] = item end
		elseif item.kept and IsUsed(item) and not IsLocked(item.button) then
			shown[#shown + 1] = item
		elseif item.kept then
			SetHome(item, attic) -- otherwise it would appear somewhere in the panel when its addon shows it
		end
	end
	sort(shown, IsBefore)

	local width, columns, rows = size
	if IsList() then
		width = size + NAME_GAP + MeasureNames(shown)
		local fit = max(1, floor((panel:GetRoom() - 2 * padding + space) / (size + space)))
		columns = max(1, ceil(#shown / fit))
		rows = ceil(#shown / columns)
	else
		local room = UIParent:GetWidth() / panel:GetScale() - 2 * (MARGIN + padding)
		columns = max(1, min(ceil(#shown / settings.buttonsRows), floor((room + space) / (size + space))))
		rows = ceil(#shown / columns)
	end
	for i, item in ipairs(shown) do
		local column, row
		if IsList() then
			column, row = floor((i - 1) / rows), (i - 1) % rows
		else
			column, row = (i - 1) % columns, floor((i - 1) / columns)
		end
		PlaceSlot(i, item, padding + column * (width + space), padding + row * (size + space), width, size)
	end
	for i = #shown + 1, #slots do
		if slots[i].entered then EndEnter(slots[i]) end
		slots[i]:Hide()
	end

	panel.empty:SetShown(#shown == 0)
	if #shown == 0 then
		panel.empty:ClearAllPoints()
		panel.empty:SetPoint("TOPLEFT", panel, "TOPLEFT", padding, -padding)
		panel.empty:SetText(GetEmptyText())
		panel:SetSize(EMPTY_WIDTH + 2 * padding, floor(panel.empty:GetStringHeight() + 1.5) + 2 * padding)
	else
		panel:SetSize(columns * (width + space) - space + 2 * padding, rows * (size + space) - space + 2 * padding)
	end
end

-- ####################################################################################################################
-- ##### Entry ########################################################################################################
-- ####################################################################################################################

local LISTENER = {} -- owner of the callbacks of the libraries
local ATTRIBUTES = {"icon", "iconCoords", "iconR", "iconG", "iconB"}

-- The libraries can come with an addon that is loaded later, so this is tried again. Listening twice is the same as once.
local function Listen()
	local icons, broker = LUIm.GetIconLibrary(), GetBroker()
	if icons and icons.RegisterCallback then icons.RegisterCallback(LISTENER, "LibDBIcon_IconCreated", UpdateSoon) end
	if not broker or not broker.RegisterCallback then return end
	broker.RegisterCallback(LISTENER, "LibDataBroker_DataObjectCreated", UpdateSoon)
	for _, name in ipairs(ATTRIBUTES) do
		broker.RegisterCallback(LISTENER, "LibDataBroker_AttributeChanged__" .. name, function()
			if panel and panel:IsShown() then UpdateSoon() end
		end)
	end
end

local function StopListening()
	local icons, broker = LUIm.GetIconLibrary(), GetBroker()
	if icons and icons.UnregisterAllCallbacks then icons.UnregisterAllCallbacks(LISTENER) end
	if broker and broker.UnregisterAllCallbacks then broker.UnregisterAllCallbacks(LISTENER) end
end

entry = {
	id = "buttons", title = L["Buttons of addons"],
	getPanel = GetPanel, draw = Draw,
	byClick = function() return Dock.db.profile.buttonsByClick end,
	start = function()
		for _, item in pairs(items) do item.refused = nil end
		LUIm.RegisterCallback(LISTENER, "ProfileChanged", UpdateSoon)
		LUIm.RegisterCallback(LISTENER, "IconsChanged", UpdateSoon)
		Listen()
		UpdateSoon()
	end,
}
Dock.SetUpPanelEntry(entry)
Dock.addonButtons = entry -- the menu has it, see modules/menu/buttons.lua

local events -- a frame that hears of what brings new buttons

local function OnEvent(_, event)
	Listen()
	UpdateSoon()
	if event == "PLAYER_ENTERING_WORLD" then C_Timer.After(LATE, UpdateSoon) end
end

local Close = entry.stop
entry.stop = function(self)
	Close(self)
	LUIm.UnregisterCallback(LISTENER, "ProfileChanged")
	LUIm.UnregisterCallback(LISTENER, "IconsChanged")
	StopListening()
	Dock.UpdateButtons()
end

--- Take the buttons while the menu can be seen and is to have them, and give them back otherwise. The menu calls this.
function Dock.UpdateAddonButtons()
	local wanted = _G.Minimap ~= nil and Dock.db.profile.buttonsCollect and LUIm:GetModule("Menu"):IsShownSomewhere() or false
	if wanted == (entry.running or false) then return end
	entry.running = wanted
	if wanted then
		if not events then
			events = CreateFrame("Frame")
			events:SetScript("OnEvent", OnEvent)
		end
		events:RegisterEvent("PLAYER_ENTERING_WORLD")
		events:RegisterEvent("ADDON_LOADED")
		LUIm.Call(entry.start, entry)
	else
		events:UnregisterAllEvents()
		LUIm.Call(entry.stop, entry)
	end
end

-- ####################################################################################################################
-- ##### Settings #####################################################################################################
-- ####################################################################################################################

local function GetChoices()
	FindItems()
	local list, choices = {}, {}
	for _, item in pairs(items) do
		if IsThere(item) then list[#list + 1] = item end
	end
	sort(list, IsBefore)
	for i, item in ipairs(list) do choices[i] = {value = item.key, text = item.title} end
	return choices
end

--- The section of the settings. It is on the page of the menu, while what it saves is with the dock, as before the panel moved there.
function Dock:CreateButtonsSection()
	local function Apply()
		-- The menu gets or loses its button. Not for any other setting: a panel that is open would close.
		if self.db.profile.buttonsCollect ~= (entry.running or false) then LUIm:GetModule("Menu"):Apply() end
		UpdateSoon()
	end
	local rows = self:CreateRows(Apply)
	local function IsOff() return not self.db.profile.buttonsCollect end
	-- A row with a lock of its own has to know of the one of the section too.
	local function IsNot(style) return function() return IsOff() or self.db.profile.buttonsStyle ~= style end end
	local list = {
		rows.Toggle(L["Enabled"], "buttonsCollect", {desc = L["The buttons around the minimap move into a panel that opens at the menu. Turned off, they go back."]}),
		rows.Dropdown(L["Addons in the panel"], "buttonsOut", GetChoices, {
			desc = L["The buttons of the others stay as they are at the minimap."], wide = true, multi = true,
			get = function(key) return not self.db.profile.buttonsOut[key] end,
			set = function(key, checked)
				self.db.profile.buttonsOut[key] = not checked or nil
				for _, item in pairs(items) do
					if item.key == key then item.refused = nil end
				end
				UpdateSoon()
			end,
		}),
		rows.Toggle(L["Also buttons that are hidden at the minimap"], "buttonsHidden",
			{desc = L["Those you have hidden there in the settings of their addon, and those of addons that only have one for panels like this. At the minimap they stay hidden."]}),
		rows.Dropdown(L["View"], "buttonsStyle", {{value = "icons", text = L["Icons"]}, {value = "list", text = L["List with names"]}}),
		rows.Slider(L["Size"], "buttonsSize", 16, 48, {desc = L["Of the icons in the panel."]}),
		rows.Slider(L["Spacing"], "buttonsSpace", 0, 30, {desc = L["Between the icons, and between the rows of the list."]}),
		rows.Slider(L["Padding"], "buttonsPadding", 2, 30, {desc = L["Around all of it, to the edge of the panel."]}),
		rows.Slider(L["Rows"], "buttonsRows", 1, 8, {desc = L["There are more when the panel would be wider than the screen."], disabled = IsNot("icons")}),
		rows.FontSize("buttonsFontSize", 8, 18, {desc = L["Of the names in the list."], disabled = IsNot("list")}),
		rows.Toggle(L["Open by a click"], "buttonsByClick", {desc = L["Otherwise the panel opens under the mouse."]}),
	}
	for i = 2, #list do list[i].disabled = list[i].disabled or IsOff end
	return LUIm.CreateSection(L["Buttons of addons"], list, {
		fold = IsOff, note = function() return IsOff() and L["off"] or nil end, hidden = function() return _G.Minimap == nil end,
	})
end
