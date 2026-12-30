--- The currencies the player keeps an eye on, in a line below the items of the bags. Which ones, see core/currencies.lua.
--- They are those of the character in play, so they are only there with the own bags.

---@class LUIm
local LUIm = select(2, ...)
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local Currencies = LUIm.Currencies

local CreateFrame, ipairs, min, type = CreateFrame, ipairs, math.min, type

local PAD, BETWEEN, LARGEST = 10, 12, 18

local function CreateEntry(window)
	local entry = CreateFrame("Frame", nil, window.frame)
	entry.text = entry:CreateFontString(nil, "ARTWORK")
	entry.text:SetPoint("RIGHT", entry, "RIGHT", 0, 0)
	entry.text:SetTextColor(0.9, 0.9, 0.9)
	-- A click or a drag here is one on the window.
	entry:SetMouseClickEnabled(false)
	entry:SetMouseMotionEnabled(true)
	entry:SetScript("OnEnter", function()
		local tooltip = _G.GameTooltip
		tooltip:SetOwner(entry, "ANCHOR_RIGHT")
		if entry.id and type(tooltip.SetCurrencyByID) == "function" then
			tooltip:SetCurrencyByID(entry.id)
		else
			tooltip:SetText(entry.name, 1, 1, 1)
		end
		tooltip:Show()
	end)
	entry:SetScript("OnLeave", function()
		if _G.GameTooltip:IsOwned(entry) then _G.GameTooltip:Hide() end
		window:CheckMouse()
	end)
	return entry
end

--- Fill the line, from the right, and in more lines where one is too short.
---@param held boolean? @ the items keep their places, so the line must not get higher or lower now
function Bags:DrawCurrencies(held)
	local window, settings = self.window, self.db.profile
	local list = settings.currencies and Currencies.GetShown() or {}
	local entries = window.currencies or {}
	window.currencies = entries
	local font = min(settings.fontSize, LARGEST)
	local line, width = font + 6, window:GetWantedWidth()
	local places, used, lines = {}, 0, #list > 0 and 1 or 0
	for i, currency in ipairs(list) do
		local entry = entries[i] or CreateEntry(window)
		entries[i] = entry
		entry.id, entry.name = currency.id, currency.name
		LUIm.SetFont(entry.text, font)
		entry.text:SetText(("|T%s:0|t %s"):format(currency.icon or "", LUIm.WriteNumber(currency.quantity)))
		local wide = entry.text:GetStringWidth()
		if used > 0 and used + BETWEEN + wide > width then used, lines = 0, lines + 1 end
		places[i] = {x = used > 0 and used + BETWEEN or 0, line = lines, width = wide}
		used = places[i].x + wide
	end
	local height = lines * line
	if held and height ~= window.below then return end
	for i, entry in ipairs(entries) do
		local place = places[i]
		entry:SetShown(place ~= nil)
		if place then
			entry:SetSize(place.width, line)
			entry:ClearAllPoints()
			-- The first line is the upper one; all of it stands above the search.
			entry:SetPoint("BOTTOMRIGHT", window.frame, "BOTTOMRIGHT", -PAD - place.x, window.foot + (lines - place.line) * line)
		end
	end
	window.ownBelow = height
	window:SetBelow(height)
end

--- Take the line away, where the window shows something that is only remembered.
function Bags:HideCurrencies()
	local window = self.window
	for _, entry in ipairs(window.currencies or {}) do entry:Hide() end
	window:SetBelow(0)
end

LUIm.RegisterCallback("LUImBagCurrencies", "CurrenciesChanged", function() Bags:Refresh() end)
