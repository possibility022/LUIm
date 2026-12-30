--- The bars of the pet and of stances, forms and the like. Their buttons are made from the templates of the game, which cast and command by
--- themselves; LUIm only draws what they show.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local Bars = LUIm:GetModule("ActionBars") ---@type LUImActionBars

local CreateFrame, format, ipairs, InCombatLockdown = CreateFrame, string.format, ipairs, InCombatLockdown

local SIZE = 30
local PET_SLOTS = 10
local PET_SHOWN = "[petbattle] hide; [novehicleui,pet,nooverridebar,nopossessbar] show; hide"
local STANCE_SHOWN = "[petbattle][vehicleui] hide; show"

--- The bindings that press a button of one of these bars: of the game, and of Bartender4.
function Bars.GetSmallBindings(key, i)
	if key == "pet" then return "BONUSACTIONBUTTON" .. i, format("CLICK BT4PetButton%d:LeftButton", i) end
	return "SHAPESHIFTBUTTON" .. i, format("CLICK BT4StanceButton%d:LeftButton", i)
end

local function UpdateHotkey(button)
	local own, other = Bars.GetSmallBindings(button.barKey, button:GetID())
	local key = Bars.db.profile.hotkeys and Bars.ShortKey(GetBindingKey(own) or GetBindingKey(other)) or nil
	local text = button.HotKey or _G[button:GetName() .. "HotKey"]
	text:SetText(key or "")
	text:SetShown(key ~= nil)
end

-- A secret time cannot be given to a swipe from here, and is left out then.
local function Swipe(button, start, duration, enable)
	local cooldown = button.cooldown or _G[button:GetName() .. "Cooldown"]
	if issecretvalue(start) or issecretvalue(duration) or issecretvalue(enable) then
		cooldown:Clear()
	else
		CooldownFrame_Set(cooldown, start, duration, enable)
	end
end

-- ####################################################################################################################
-- ##### Pet ##########################################################################################################
-- ####################################################################################################################

local function UpdatePetButton(button)
	local id = button:GetID()
	local name, texture, isToken, isActive, autoCastAllowed, autoCastEnabled = GetPetActionInfo(id)
	local icon = button.icon
	icon:SetTexture(isToken and _G[texture] or texture)
	button.tooltipName = isToken and _G[name] or name
	button.isToken = isToken
	icon:SetShown(texture ~= nil)
	if texture then icon:SetDesaturated(not GetPetActionsUsable()) end
	button:SetChecked(isActive == true)
	if button.AutoCastOverlay then button.AutoCastOverlay:SetShown(autoCastAllowed == true) end
	-- Its own edge, instead of the moving sparks of the game, which one manager of the game draws for all.
	local edge = button.luimAuto
	if not edge then
		edge = button:CreateTexture(nil, "OVERLAY")
		edge:SetPoint("TOPLEFT", button, "TOPLEFT", 3, -3)
		edge:SetPoint("TOPRIGHT", button, "TOPRIGHT", -3, -3)
		edge:SetHeight(2)
		button.luimAuto = edge
	end
	local r, g, b = LUIm:GetAccent()
	edge:SetColorTexture(r, g, b, 1)
	edge:SetShown(autoCastEnabled == true)
	Swipe(button, GetPetActionCooldown(id))
	UpdateHotkey(button)
	-- An empty place is only seen while something can be put there.
	button:SetAlpha((texture or Bars.db.profile.showEmpty or button.header.grid) and 1 or 0)
end

local function OnPetDrag(button)
	if InCombatLockdown() or GetCVarBool("lockActionBars") and not IsModifiedClick("PICKUPACTION") then return end
	button:SetChecked(false)
	PickupPetAction(button:GetID())
end

local function OnPetReceive(button)
	if InCombatLockdown() or GetCursorInfo() ~= "petaction" then return end
	button:SetChecked(false)
	PickupPetAction(button:GetID())
end

local function CreatePetButton(header, i)
	local button = CreateFrame("CheckButton", "LUImPetButton" .. i, header, "PetActionButtonTemplate")
	button:SetID(i)
	button.barKey = "pet"
	button:UnregisterAllEvents()
	button:SetScript("OnEvent", nil)
	button:SetScript("OnDragStart", OnPetDrag)
	button:SetScript("OnReceiveDrag", OnPetReceive)
	button.SetHotkeys = UpdateHotkey
	Bars.Watch(button, header)
	return button
end

local function UpdatePet()
	local header = Bars.bars.pet
	if not header then return end
	for _, button in ipairs(header.buttons) do LUIm.Call(UpdatePetButton, button) end
end

-- ####################################################################################################################
-- ##### Stances ######################################################################################################
-- ####################################################################################################################

local function UpdateStanceButton(button)
	local id = button:GetID()
	local texture, isActive, isCastable = GetShapeshiftFormInfo(id)
	local icon = button.icon or _G[button:GetName() .. "Icon"]
	icon:SetTexture(texture)
	button:SetChecked(isActive == true)
	local bright = isCastable and 1 or 0.4
	icon:SetVertexColor(bright, bright, bright)
	if texture then Swipe(button, GetShapeshiftFormCooldown(id)) end
	UpdateHotkey(button)
end

local function CreateStanceButton(header, i)
	local button = CreateFrame("CheckButton", "LUImStanceButton" .. i, header, "StanceButtonTemplate")
	button:SetID(i)
	button.barKey = "stance"
	Bars.Watch(button, header)
	return button
end

local function UpdateStances()
	local header = Bars.bars.stance
	if not header then return end
	for i = 1, header.count do LUIm.Call(UpdateStanceButton, header.buttons[i]) end
end

-- ####################################################################################################################
-- ##### Arranging ####################################################################################################
-- ####################################################################################################################

local function ArrangeSmallBar(key, name, count, create, condition)
	local settings = Bars.db.profile.bars[key]
	local header = Bars.bars[key]
	if not header then
		if not settings.enabled then return end
		header = Bars.CreateHeader(key, name)
	end
	header.count = settings.enabled and math.min(count, settings.buttons) or 0
	for i = 1, header.count do
		header.buttons[i] = header.buttons[i] or create(header, i)
	end
	for i, button in ipairs(header.buttons) do
		button:SetShown(i <= header.count)
		Bars.Look.Apply(button, SIZE)
	end
	Bars.Show(header, condition)
end

--- Outside of combat only, as everything about the bars.
function Bars.ArrangeSmallBars()
	ArrangeSmallBar("pet", "Pet", PET_SLOTS, CreatePetButton, PET_SHOWN)
	ArrangeSmallBar("stance", "Stance", GetNumShapeshiftForms(), CreateStanceButton, STANCE_SHOWN)
	UpdatePet()
	UpdateStances()
end

local function OnUnitPet(_, _, unit)
	if unit == "player" then UpdatePet() end
end

local function OnPetGrid(_, event)
	local header = Bars.bars.pet
	if not header then return end
	header.grid = event == "PET_BAR_SHOWGRID"
	UpdatePet()
end

-- A new form is another number of buttons, which can only be arranged outside of a fight.
local function OnForms(self)
	local header = self.bars.stance
	local settings = self.db.profile.bars.stance
	if settings.enabled and (not header or header.count ~= math.min(GetNumShapeshiftForms(), settings.buttons)) then self:Update() end
	UpdateStances()
end

function Bars:EnableSmallBars()
	for _, event in ipairs({"PET_BAR_UPDATE", "PET_BAR_UPDATE_COOLDOWN", "PET_BAR_UPDATE_USABLE", "PET_UI_UPDATE", "UPDATE_VEHICLE_ACTIONBAR",
		"PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "PLAYER_FARSIGHT_FOCUS_CHANGED", "PLAYER_MOUNT_DISPLAY_CHANGED"}) do
		self:RegisterEvent(event, UpdatePet)
	end
	self:RegisterEvent("UNIT_PET", OnUnitPet)
	self:RegisterEvent("PET_BAR_SHOWGRID", OnPetGrid)
	self:RegisterEvent("PET_BAR_HIDEGRID", OnPetGrid)
	for _, event in ipairs({"UPDATE_SHAPESHIFT_FORM", "UPDATE_SHAPESHIFT_FORMS", "UPDATE_SHAPESHIFT_USABLE", "UPDATE_SHAPESHIFT_COOLDOWN"}) do
		self:RegisterEvent(event, OnForms)
	end
end
