--- The numbers above enemies and the scrolling text of the interface.
---
--- - The client draws the numbers itself. Their font is the global DAMAGE_TEXT_FONT, which it reads while the player logs in: that is how the game offers
---   it, and the only global of the game LUIm writes. So it is set before the login, and once more for each font that another addon brings until then.
---   Size, gravity and duration are settings of the client (CVars), which it uses at once. What they were is kept, and comes back.
--- - The scrolling text is drawn by the interface with the font object CombatTextFont. Its size comes from CombatTextConstants, which the game needs for
---   calculating with secret values: nothing is written there.
---
--- While the addon NiceDamage is on, which does the same, nothing of this happens. Only what LUIm has changed before goes back.

---@class LUIm
local LUIm = select(2, ...)
local Extras = LUIm:GetModule("Extras") ---@type LUImExtras

local ipairs, pairs, tonumber, tostring = ipairs, pairs, tonumber, tostring

local Media = LibStub("LibSharedMedia-3.0")

local OTHER = "NiceDamage"
local CVARS = {WorldTextScale = "numbersScale", WorldTextGravity = "numbersGravity", WorldTextRampDuration = "numbersDuration"}

-- ####################################################################################################################
-- ##### NiceDamage ###################################################################################################
-- ####################################################################################################################

--- Whether NiceDamage takes care of the numbers. While the game starts it may only be about to be loaded.
function Extras:HasNiceDamage()
	local addons = _G.C_AddOns
	if addons.IsAddOnLoaded(OTHER) then return true end
	-- Turned on is not enough: the client may refuse it, for example as out of date.
	return not _G.IsLoggedIn() and (addons.IsAddOnLoadable(OTHER, _G.UnitGUID("player")))
end

-- Installed but turned off it does not offer its fonts. This one the owner uses, and it can be used where it is.
local FONT, FILE = "Pepsi Modern", "Interface\\AddOns\\" .. OTHER .. "\\fonts\\pepsi.otf"

local function OfferFont()
	if Media:IsValid("font", FONT) or not _G.C_AddOns.DoesAddOnExist(OTHER) or not _G.C_UIFileAsset.IsKnownFile(FILE) then return end
	Media:Register("font", FONT, FILE, Media.LOCALE_BIT_western + Media.LOCALE_BIT_ruRU)
end

-- ####################################################################################################################
-- ##### Changes ######################################################################################################
-- ####################################################################################################################

local function UpdateCVars(settings, saved, on)
	local cvars = _G.C_CVar
	if not cvars then return end
	for cvar, key in pairs(CVARS) do
		-- Which of the two there is differs between clients.
		for _, ending in ipairs({"", "_v2"}) do
			local name = cvar .. ending
			local current = cvars.GetCVar(name)
			if current == nil then
				saved[name] = nil
			elseif on then
				saved[name] = saved[name] or current
				if tonumber(current) ~= settings[key] then cvars.SetCVar(name, tostring(settings[key])) end
			elseif saved[name] then
				cvars.SetCVar(name, saved[name])
				saved[name] = nil
			end
		end
	end
end

local gameFont -- what the client had for the numbers

local function UpdateWorldFont(file)
	gameFont = gameFont or _G.DAMAGE_TEXT_FONT
	_G.DAMAGE_TEXT_FONT = file or gameFont
end

local scrollingFont -- how the font object was

local function UpdateScrolling(file)
	local font = _G.CombatTextFont
	if not font or not file and not scrollingFont then return end
	if not scrollingFont then
		local name, size, flags = font:GetFont()
		scrollingFont = {file = name, size = size, flags = flags or ""}
	end
	font:SetFont(file or scrollingFont.file, scrollingFont.size, scrollingFont.flags)
end

-- ####################################################################################################################
-- ##### Module #######################################################################################################
-- ####################################################################################################################

--- The file of a font of the settings, or nil when it is not there: then the font of the game stays.
---@param key string
---@return string?
function Extras:GetFont(key) return Media:Fetch("font", self.db.profile[key], true) end

-- It also runs before the login, when no module is on yet.
function Extras:UpdateNumbers()
	if self:HasNiceDamage() then return end
	local settings = self.db.profile
	local numbers, scrolling = self:IsWanted() and settings.numbers, self:IsWanted() and settings.scrolling
	if numbers or scrolling then Media.RegisterCallback(self, "LibSharedMedia_Registered", "OnMediaRegistered") else Media.UnregisterCallback(self, "LibSharedMedia_Registered") end
	UpdateCVars(settings, self.db.global.cvars, numbers)
	if numbers or gameFont then UpdateWorldFont(numbers and self:GetFont("numbersFont") or nil) end
	UpdateScrolling(scrolling and self:GetFont("scrollingFont") or nil)
end

function Extras:OnMediaRegistered(_, kind, name)
	if kind == "font" and (name == self.db.profile.numbersFont or name == self.db.profile.scrollingFont) then self:UpdateNumbers() end
end

function Extras:OnSettingsLoaded()
	if self:HasNiceDamage() then
		-- It was turned on since the last time. What LUIm has changed goes back first; NiceDamage sets its own values when it is loaded, after this.
		return UpdateCVars(self.db.profile, self.db.global.cvars, false)
	end
	OfferFont()
	self:UpdateNumbers()
end

Extras:AddPart(Extras.UpdateNumbers)
