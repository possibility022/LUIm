--- Finds what is wrong with a theme before it is used: values that are missing or that the widgets could not draw with.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI

local concat, format, ipairs, min, pairs, sort, tostring, type =
	table.concat, string.format, ipairs, math.min, pairs, table.sort, tostring, type

-- A message with more than this would not be read.
local MOST = 6
-- What a font role may leave out or turn off.
local OPTIONAL = {Shadow = true, File = true, Flags = true}
-- Fields that name a font role instead of a color.
local FONTS = {Font = true, HoverFont = true}
local NUMBERS = {"Alpha", "Size", "Height", "Outset"}

-- ####################################################################################################################
-- ##### Values #######################################################################################################
-- ####################################################################################################################

local function IsRGB(value)
	return type(value) == "table" and type(value[1]) == "number" and type(value[2]) == "number" and type(value[3]) == "number"
		and (value[4] == nil or type(value[4]) == "number")
end

-- Whether a value of the reference is something to draw: a color, a fill or an edge. Other tables are groups of values.
local function IsFill(value)
	if type(value) ~= "table" then return value == false or type(value) == "string" end
	if value[1] ~= nil then return true end
	-- A group can have a color of its own besides its fills.
	for _, field in pairs(value) do
		if type(field) == "table" and field[1] == nil then return false end
	end
	return value.Color ~= nil or value.Texture ~= nil or value.Icon ~= nil
end

-- The palette of the reference. A color of it that is missing or wrong is reported once, not wherever it is used.
local usual

local function ColorProblem(theme, value)
	if type(value) == "string" then
		local palette = theme.Palette
		if value == "OnAccent" or usual[value] or (type(palette) == "table" and IsRGB(palette[value])) then return end
		return format("names the color %q, which the palette does not have", value)
	end
	if type(value) == "table" and value.Color ~= nil then return ColorProblem(theme, value.Color) end
	if not IsRGB(value) then return "is not a color" end
end

local function FillProblem(theme, value, isEdge)
	if value == false then return end
	if type(value) ~= "table" or value[1] ~= nil then
		if isEdge then return "has to be a table with a Color, or false" end
		return ColorProblem(theme, value)
	end
	if value.Color then
		local problem = ColorProblem(theme, value.Color)
		if problem then return problem end
	elseif isEdge then
		return "has no Color"
	end
	for _, field in ipairs(NUMBERS) do
		if value[field] ~= nil and type(value[field]) ~= "number" then return "needs a number as its " .. field end
	end
	local gradient = value.Gradient
	if gradient and not (type(gradient) == "table" and type(gradient[2]) == "number" and type(gradient[3]) == "number") then
		return "has a Gradient that is not {orientation, from, to}"
	end
end

-- ####################################################################################################################
-- ##### Walking the Theme ############################################################################################
-- ####################################################################################################################

local function Compare(theme, reference, value, path, problems)
	local function Add(text) problems[#problems + 1] = path .. " " .. text end
	local key = path:match("[^.]+$")
	if value == nil then
		if not OPTIONAL[key] then Add("is missing") end
	elseif FONTS[key] then
		if type(theme.Fonts) ~= "table" or type(theme.Fonts[value]) ~= "table" then
			Add(format("names the font role %q, which does not exist", tostring(value)))
		end
	elseif type(reference) == "number" then
		if type(value) ~= "number" and not (value == false and OPTIONAL[key]) then Add("is not a number") end
	elseif path:find("^Palette%.") then
		if not IsRGB(value) then Add("is not a color") end
	elseif path:find("^Fonts%..+%.Color$") then
		local problem = ColorProblem(theme, value)
		if problem then Add(problem) end
	elseif IsFill(reference) and not path:find("^Fonts%.[^.]+$") then
		local problem = FillProblem(theme, value, type(reference) == "table" and reference.Color ~= nil and reference.Size ~= nil)
		if problem then Add(problem) end
	elseif type(value) ~= "table" or value[1] ~= nil then
		Add("is not a table of values")
	else
		for name, below in pairs(reference) do
			if not (path == "" and name == "Parent") then
				Compare(theme, below, value[name], path == "" and tostring(name) or path .. "." .. tostring(name), problems)
			end
		end
	end
end

--- Compare a theme with one that is known to be complete.
---@param theme table @ with everything it inherits
---@param reference table
---@return string? @ what is wrong, nil when the theme can be used
function UI:FindThemeProblems(theme, reference)
	local problems = {}
	usual = reference.Palette
	Compare(theme, reference, theme, "", problems)
	if #problems == 0 then return end
	sort(problems)
	local text = concat(problems, "; ", 1, min(MOST, #problems))
	if #problems > MOST then text = text .. format("; and %d more", #problems - MOST) end
	return text
end
