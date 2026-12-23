--- The look of LUIm's icons as a skin for the addon Masque, which skins the buttons of other addons: the action bars of Bartender4, and
--- the player's own buffs with BlizzBuffsFacade. Nothing uses it before the player chooses it in Masque or in the installer.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

-- Loaded before LUIm, see OptionalDeps in the TOC.
local Masque = LibStub("Masque", true)

local pairs, pcall = pairs, pcall

LUIm.MASQUE_SKIN = "LUIm"

-- ####################################################################################################################
-- ##### Skin #########################################################################################################
-- ####################################################################################################################

-- Masque measures everything on a button of 36 and stretches it to the real one. The numbers here are for the real size: action
-- buttons are 45 wide, the player's buffs 30. The rest is the same as in LUIm:CreateIcon, and tools/textures.lua draws it.
local BASE = 36
local EDGE, REACH = 2, 3
local COVERED = 0.5 -- of the picture on each side, by the edge: both are stretched, and nothing may shine through between them
local FOLDER = "Interface\\AddOns\\" .. LUIm.name .. "\\media\\borders\\"

-- Masque keeps these tables.
local accent = {1, 1, 1} -- of the active button
local coords = {0.08, 0.92, 0.08, 0.92} -- of the picture

-- A layer for action buttons, with another one for auras in it.
local function Layer(create)
	local layer = create(45, "action")
	layer.Aura = create(30, "aura")
	return layer
end

local function CreateFrameLayer(size, name)
	local width = (size + 2 * REACH) * BASE / size
	return {Texture = FOLDER .. "iconframe" .. name, Color = {0, 0, 0, 1}, Width = width, Height = width}
end

-- Most edges get their color from the addon that shows them.
local function CreateEdgeLayer(_, name) return {Texture = FOLDER .. "iconedge" .. name, Width = BASE, Height = BASE} end

local function CreateActiveLayer(size, name)
	local layer = CreateEdgeLayer(size, name)
	layer.Color = accent
	return layer
end

-- The size of the picture.
local function Inner(values)
	return function(size)
		local width = (size - 2 * (EDGE - COVERED)) * BASE / size
		local layer = {Width = width, Height = width}
		for key, value in pairs(values) do layer[key] = value end
		return layer
	end
end

local function AddSkin()
	-- What is not named here comes from the plain square skin of Masque.
	local template = "Blizzard Classic"
	Masque:AddSkin(LUIm.MASQUE_SKIN, {
		API_VERSION = 120001, Shape = "Square", Template = Masque:GetSkin(template) and template or nil,
		Description = L["The icons of LUIm: a thick edge in the color of the kind, a black line and a small shadow."],
		Version = LUIm.GetVersion(),
		Icon = Layer(Inner({TexCoords = coords})),
		Backdrop = Layer(Inner({Color = {0, 0, 0, 0.5}, UseColor = true})),
		Normal = Layer(CreateFrameLayer),
		Pushed = Layer(Inner({Color = {0, 0, 0, 0.4}, UseColor = true})),
		Highlight = Layer(Inner({Color = {1, 1, 1, 0.2}, UseColor = true})),
		Flash = Layer(Inner({Color = {0.8, 0, 0, 0.4}, UseColor = true})),
		Checked = Layer(CreateActiveLayer),
		SlotHighlight = "Checked",
		Border = Layer(CreateEdgeLayer),
		DebuffBorder = Layer(CreateEdgeLayer),
		EnchantBorder = Layer(CreateEdgeLayer),
		IconBorder = Layer(CreateEdgeLayer),
		Cooldown = Layer(Inner({Color = {0, 0, 0, 0.8}})),
		ChargeCooldown = "Cooldown",
		CooldownLoC = "Cooldown",
	})
end

-- ####################################################################################################################
-- ##### Changes ######################################################################################################
-- ####################################################################################################################

--- Draw the buttons again that have the skin, after a change of the skin or of the settings of Masque.
function LUIm:RefreshMasque()
	local db = self.Installer.FindDatabase("MasqueDB")
	if not db then return end
	for id, settings in pairs(db.profile.Groups) do
		if settings.SkinID == self.MASQUE_SKIN then
			-- There can be settings without a group, of an addon that is off. Masque calls that an error while it looks for errors.
			local ok, group = pcall(Masque.GetGroupByID, Masque, id)
			if ok and group then group:ReSkin() end
		end
	end
end

if Masque then
	AddSkin()
	local waiting = false
	local function Refresh()
		waiting = false
		LUIm:RunOutOfCombat(LUIm.RefreshMasque, LUIm)
	end
	-- The edge and the shadow are drawn in the textures, so only what is cut off the picture follows the settings of the icons.
	local function Follow()
		local r, g, b = LUIm:GetAccent()
		local crop = LUIm:GetIconLook().crop
		if r == accent[1] and g == accent[2] and b == accent[3] and crop == coords[1] then return end
		accent[1], accent[2], accent[3] = r, g, b
		coords[1], coords[2], coords[3], coords[4] = crop, 1 - crop, crop, 1 - crop
		-- A color that is being dragged changes many times in a second.
		if waiting then return end
		waiting = true
		C_Timer.After(0.2, Refresh)
	end
	LUIm.RegisterCallback(accent, "ColorsChanged", Follow)
	LUIm.RegisterCallback(accent, "IconsChanged", Follow)
end
