--- The page "Colors": one tab for each group of LUIm.ColorGroups.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local ipairs, tContains = ipairs, tContains

-- Forever has fewer classes than Retail.
local function IsMissingClass(group, key)
	return group.id == "classes" and not tContains(_G.CLASS_SORT_ORDER, key)
end

local function CreateSections(group)
	local rows = {}
	for _, color in ipairs(group.colors) do
		local key, name = color[1], color[2]
		if not IsMissingClass(group, key) then
			rows[#rows + 1] = {
				kind = "color", name = group.id == "classes" and _G.LOCALIZED_CLASS_NAMES_MALE[key] or name,
				get = function() return LUIm:GetColor(key) end,
				set = function(r, g, b) LUIm:SetColor(key, r, g, b) end,
			}
		end
	end
	return {
		{title = group.title, rows = rows},
		{rows = {{kind = "buttons", buttons = {{
			text = L["Reset These Colors"], style = "Danger",
			confirm = L["Reset all colors on this tab to their default values?"],
			onClick = function() LUIm:ResetColors(group) end,
		}}}}},
	}
end

function LUIm.Options.CreateColorsPage()
	local tabs = {}
	for i, group in ipairs(LUIm.ColorGroups) do
		tabs[i] = {id = group.id, text = group.title, sections = function() return CreateSections(group) end}
	end
	return {id = "colors", title = L["Colors"], desc = L["The colors that all modules use."], tabs = tabs}
end
