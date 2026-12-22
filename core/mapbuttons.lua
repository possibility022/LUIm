--- The buttons that other addons put around the minimap: how to find them, and how to keep them at its edge when its size changes. Those of the
--- library LibDBIcon are known to it; the others are found by their names. Nothing here writes to the settings of another addon.

---@class LUIm
local LUIm = select(2, ...)

local ipairs, pairs, sqrt, type = ipairs, pairs, math.sqrt, type

--- Buttons made without the library that are somewhere else for now, as keys. They are no children of the map then.
LUIm.movedMapButtons = {}

-- The name has to say what it is, so that signs and pins on the map are left alone.
local PART_OF_NAME = "MinimapButton"
local OF_THE_GAME = {ExpansionLandingPageMinimapButton = true}

--- The library most addons use for their button. It is only there when another addon brought it.
---@return table?
function LUIm.GetIconLibrary() return LibStub("LibDBIcon-1.0", true) end

--- The buttons of that library.
---@return table<string, Button> buttons @ by the name the addon gave
function LUIm.GetIconLibraryButtons()
	local library, buttons = LUIm.GetIconLibrary(), {}
	if library and type(library.GetButtonList) == "function" and type(library.GetMinimapButton) == "function" then
		for _, name in ipairs(library:GetButtonList()) do buttons[name] = library:GetMinimapButton(name) end
	end
	return buttons
end

--- The buttons at the map that addons made without the library.
---@return Button[]
function LUIm.FindMapButtons()
	local found, known = {}, {}
	if not _G.Minimap then return found end
	for _, button in pairs(LUIm.GetIconLibraryButtons()) do known[button] = true end
	for _, frame in ipairs({_G.Minimap:GetChildren()}) do
		if not frame:IsForbidden() and not known[frame] and frame:IsObjectType("Button") then
			local name = frame:GetName()
			if name and name:find(PART_OF_NAME, 1, true) and not OF_THE_GAME[name] then found[#found + 1] = frame end
		end
	end
	return found
end

-- Where a button stands, from the middle of the map. Nothing for one that is not placed around it.
local function GetPlace(button)
	local point, to, toPoint, x, y = button:GetPoint(1)
	if button:GetNumPoints() == 1 and point == "CENTER" and to == _G.Minimap and toPoint == "CENTER" then return x, y end
end

--- Addons take the distance of their button from the size of the map. Give a button the distance for the size the map has now. One that is placed in
--- another way stays where it is.
---@param button Button
---@param width number @ of the map when the button was placed
function LUIm.FitMapButton(button, width)
	local x, y = GetPlace(button)
	if not x then return end
	local distance = sqrt(x * x + y * y)
	local wanted = distance + (_G.Minimap:GetWidth() - width) / 2 / button:GetScale()
	if distance == 0 or wanted <= 0 then return end
	button:SetPoint("CENTER", _G.Minimap, "CENTER", x * wanted / distance, y * wanted / distance)
end

--- Change the size of the map and take the buttons at its edge along. Only outside of combat.
---@param width number
---@param height number
function LUIm.ResizeMap(width, height)
	local map, places = _G.Minimap, {}
	local oldWidth = map:GetWidth()
	local buttons = LUIm.FindMapButtons()
	for button in pairs(LUIm.movedMapButtons) do buttons[#buttons + 1] = button end
	for _, button in ipairs(buttons) do places[button] = {GetPlace(button)} end
	map:SetSize(width, height)
	if oldWidth == width then return end
	-- The library does it by itself when it is asked to.
	local library = LUIm.GetIconLibrary()
	if library and type(library.SetButtonRadius) == "function" and library.radius then LUIm.Call(library.SetButtonRadius, library, library.radius) end
	for button, place in pairs(places) do
		-- An addon that follows the size of the map has done it already.
		local x, y = GetPlace(button)
		if x == place[1] and y == place[2] then LUIm.FitMapButton(button, oldWidth) end
	end
end
