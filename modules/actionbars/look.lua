--- How a button looks: as core/masque.lua draws the buttons of Bartender4 with its skin "LUIm", from the same files, so that the two cannot be told apart.
--- Masque is not needed for it.

---@class LUIm
local LUIm = select(2, ...)
local Bars = LUIm:GetModule("ActionBars") ---@type LUImActionBars

local ipairs = ipairs

local EDGE, REACH, COVERED = 2, 3, 0.5 -- as in core/masque.lua
local INSIDE = EDGE - COVERED
local FOLDER = "Interface\\AddOns\\" .. LUIm.name .. "\\media\\borders\\"

local Look = {}
Bars.Look = Look

local function Spread(region, button, inset)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", button, "TOPLEFT", inset, -inset)
	region:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -inset, inset)
end

--- Draw a button. Safe to call again: after a change of the accent, or after something drew it anew.
---@param button table @ an action, pet or stance button
---@param size number
function Look.Apply(button, size)
	-- LibActionButton leaves the look alone then.
	button.MasqueSkinned = true
	button:SetSize(size, size)
	local kind = size > 30 and "action" or "aura"
	local name = button:GetName()
	local icon = button.icon or _G[name .. "Icon"]
	if button.IconMask then icon:RemoveMaskTexture(button.IconMask) end
	local crop = LUIm:GetIconLook().crop
	icon:SetTexCoord(crop, 1 - crop, crop, 1 - crop)
	Spread(icon, button, INSIDE)
	if button.SlotBackground then button.SlotBackground:Hide() end
	if button.SlotArt then button.SlotArt:Hide() end

	-- The game has the icon on the layer BACKGROUND too: without the sublevel below it, this would lie over the icon and darken it.
	local back = button.luimBack
	if not back then
		back = button:CreateTexture(nil, "BACKGROUND", nil, -1)
		button.luimBack = back
	end
	Spread(back, button, INSIDE)
	back:SetColorTexture(0, 0, 0, 0.5)

	local normal = button:GetNormalTexture() or button.NormalTexture
	if normal then
		normal:SetTexture(FOLDER .. "iconframe" .. kind)
		normal:SetTexCoord(0, 1, 0, 1)
		normal:SetVertexColor(0, 0, 0, 1)
		Spread(normal, button, -REACH)
	end

	local function Flat(texture, r, g, b, a)
		if not texture then return end
		texture:SetColorTexture(r, g, b, a)
		Spread(texture, button, INSIDE)
	end
	Flat(button:GetPushedTexture(), 0, 0, 0, 0.4)
	Flat(button:GetHighlightTexture(), 1, 1, 1, 0.2)
	Flat(button.Flash, 0.8, 0, 0, 0.4)

	local r, g, b = LUIm:GetAccent()
	local checked = button.GetCheckedTexture and button:GetCheckedTexture()
	if checked then
		checked:SetTexture(FOLDER .. "iconedge" .. kind)
		checked:SetTexCoord(0, 1, 0, 1)
		checked:SetVertexColor(r, g, b, 1)
		Spread(checked, button, 0)
	end
	if button.Border then
		button.Border:SetTexture(FOLDER .. "iconedge" .. kind)
		button.Border:SetTexCoord(0, 1, 0, 1)
		Spread(button.Border, button, 0)
	end

	for _, key in ipairs({"cooldown", "chargeCooldown", "lossOfControlCooldown"}) do
		local cooldown = button[key] or key == "cooldown" and _G[name .. "Cooldown"]
		if cooldown then Spread(cooldown, button, INSIDE) end
	end
end
