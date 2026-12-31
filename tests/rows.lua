-- Run from the repository root with Lua 5.1: rows and sections for the settings that every module makes in the same way.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Addon = dofile("tests/fixtures/addon.lua")

local updates, isOff = 0, false
local game = Addon()
local LUIm, ui = game.LUIm, game.ui
local module = LUIm:NewModule("Panel", {
	title = "Panel", layouts = {compact = {x = 40, part = {size = 9}}},
	defaults = {profile = {
		x = 10, y = 20, point = "TOP", locked = true, unlocked = false, scale = 1, opacity = 0.8, neon = "top", font = "LUIm Noto Sans", fontSize = 12, outline = "",
		texture = "LUIm Flat", part = {enabled = true, size = 5, sizeOfNothing = 1}, color = {r = 1, g = 0, b = 0, a = 1},
	}},
})
game.Login()
local rows = LUIm.CreateRows({module = module, update = function() updates = updates + 1 end})
local part = LUIm.CreateRows({module = module, update = function() updates = updates + 1 end, find = function(profile) return profile.part end})
local profile = module.db.profile

-- ##### Rows #########################################################################################################
local scale, background, size = rows.Scale("scale"), rows.Background("opacity", {desc = "About"}), rows.FontSize("fontSize", 8, 24)
Check(scale.name == "Scale" and scale.min == 0.5 and scale.max == 2 and scale.step == 0.05 and scale.percent, "the scale is the same everywhere")
Check(background.name == "Background" and background.min == 0 and background.max == 1 and background.percent and background.desc == "About", "a row takes more fields")
Check(size.kind == "slider" and size.step == 1 and size.max == 24 and size.get() == 12, "and has the value of the setting")
size.set(14)
Check(profile.fontSize == 14 and updates == 1, "a change is saved and shown")
for _, row in ipairs({rows.NeonLine("neon"), rows.Font("font"), rows.Texture("texture"), rows.Outline("outline")}) do
	local items, found = type(row.items) == "function" and row.items() or row.items, false
	for _, item in ipairs(items) do found = found or item.value == row.get() end
	Check(row.kind == "dropdown" and found, "the list has the value: " .. row.name)
end
local color = rows.Color("Color", "color")
color.set(0.5, 0.5, 0.5)
Check(profile.color.r == 0.5 and profile.color.a == 1, "a color changes in its table")
local line, x, y = rows.Offsets()
Check(line.kind == "break" and x.min == -2500 and x.max == 2500 and y.min == -1500 and y.max == 1500, "a place on the screen")
local input = rows.Input("Number", "x", {numeric = true})
Check(input.kind == "input" and input.numeric and input.get() == 10 and input.keys[1] == "x", "a field to type into")
line, x, y = rows.Offsets(300, "left", "up")
Check(x.min == -300 and y.max == 300 and x.keys[1] == "left" and y.keys[1] == "up", "or at something else")
LUIm.db:SetProfile("Other")
Check(size.get() == 12, "a row belongs to the profile in use")
LUIm.db:SetProfile("Default")
profile = module.db.profile

-- ##### Parts ########################################################################################################
local own = false
local section = part.CreatePart("Part", {part.Enabled(), part.Slider("Size", "size", 1, 10), part.Slider("Other", "sizeOfNothing", 1, 10, {disabled = function() return own end})},
	{note = "a note", isOff = function() return isOff end})
Check(section.note() == "a note" and not section.fold(), "a part that is on is open")
Check(not section.rows[1].disabled() and not section.rows[2].disabled() and not section.rows[3].disabled(), "and can be changed")
own = true
Check(not section.rows[2].disabled() and section.rows[3].disabled(), "a row can have a reason of its own")
own, profile.part.enabled = false, false
Check(section.note() == "off" and section.fold() and not section.rows[1].disabled() and section.rows[2].disabled() and section.rows[3].disabled(), "one that is off is folded, with its switch left")
isOff, profile.part.enabled = true, true
Check(section.note() == "off" and section.rows[1].disabled() and section.rows[2].disabled(), "nothing works while what it belongs to is off")
isOff = false
Check(part.CreatePart("Rare", {part.Enabled()}, {fold = true}).fold(), "what is rare starts folded")

-- ##### Position #####################################################################################################
local place = rows.CreatePositionSection({lock = "locked", desc = "Drag it."})
Check(place.title == "Position" and #place.rows == 4 and place.rows[1].get() == true and place.action.hidden(), "the place of a window")
place.rows[1].set(false)
Check(profile.locked == false and not place.rows[1].get() and not place.action.hidden(), "it is unlocked")
local other = rows.CreatePositionSection({unlock = "unlocked", desc = "Drag it.", isOff = function() return isOff end, rows = {rows.Slider("Width", "fontSize", 8, 24)}})
Check(other.rows[1].get() == true and #other.rows == 5, "modules that save the opposite show the same")
other.rows[1].set(false)
Check(profile.unlocked == true and not other.rows[1].get(), "and it works")
other.rows[1].set(true)
Check(profile.unlocked == false, "both ways")
isOff = true
Check(other.rows[3].disabled() and other.rows[5].disabled(), "it can be turned off with the rest")
isOff = false
profile.locked, profile.x, profile.y, profile.point, profile.fontSize = true, 1, 2, "LEFT", 20
updates = 0
Check(not place.action.hidden(), "somebody moved it")
place.action.onClick()
Check(profile.x == 10 and profile.y == 20 and profile.point == "TOP" and profile.fontSize == 20 and updates == 1, "it goes back with its corner, the rest stays, and one update is enough")
Check(place.action.hidden(), "then there is nothing to do")

module.GetDefaultPlace = function() return {point = "LEFT", x = 5, y = 6} end
place.action.onClick()
Check(profile.point == "LEFT" and profile.x == 5 and profile.y == 6 and place.action.hidden(), "a module can say itself where it belongs")
module.GetDefaultPlace = nil

-- ##### Layouts ######################################################################################################
LUIm.db.profile.layout = "compact"
Check(not place.action.hidden() and LUIm.GetInstalledSettings(module).x == 40, "a layout has a place of its own")
place.action.onClick()
Check(profile.x == 40 and profile.y == 20, "which is the one to go back to")
local colored = LUIm.CreateSection("Color", {color, {kind = "text", text = "By hand"}})
colored.action.onClick()
profile.color.g = 0.7
Check(LUIm.GetInstalledSettings(module).color.g == 0 and module.info.defaults.profile.color.g == 0, "what is given back is a copy")
Check(section.action.hidden() == false, "the size of the part is another one in the layout")

-- ##### Shared settings ##############################################################################################
LUIm.Options:Toggle()
ui.Update(1)
local window = LUIm.Options.window
window:OpenPage("general")
local icons
for _, block in ipairs(window.pages.view.blocks) do if block.section.title == "Icons" then icons = block.section end end
Check(icons.action.hidden(), "the look of the icons is the usual one")
icons.rows[1].set(0)
Check(LUIm:GetIconLook().edge == 0 and not icons.action.hidden(), "until it is changed")
icons.action.onClick()
Check(LUIm:GetIconLook().edge == LUIm.defaults.profile.icons.edge, "and it can be set back")
Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))

-- ##### Pages of the modules #########################################################################################
-- Every setting has a row, and no two rows change the same one. What has none is named here.
LUIm.db.profile.layout = false
game.env.C_Container = game.env.C_Container or {}
game.env.C_Container.GetContainerItemInfo = function() end -- or "All Items" has nothing to set
game.env.C_Item = game.env.C_Item or {}
game.env.C_Item.GetItemInfoInstant = game.env.C_Item.GetItemInfoInstant or function() end
local WITHOUT_RESET = {
	Entries = true, -- of the dock
	["Edit Mode"] = true, ["Known characters"] = true, ["Things to use"] = true, -- no settings of LUIm
	Favorites = true, ["Never sell"] = true, ["Sell as well"] = true, ["Always in the bags"] = true, -- lists the player has made
}
local HAS_BUTTONS = {Dock = true, DamageMeter = true, Storage = true, Bags = true, Bank = true, Vendor = true, Extras = true} -- for something else than a place
for name, without in pairs({
	-- The tab "Places" changes the arrangement with the entries and bars. The buttons of addons are saved with the dock and set on the page of the menu.
	Dock = {arrangement = true, buttonsCollect = true, buttonsByClick = true, buttonsHidden = true, buttonsSize = true, buttonsRows = true, buttonsOut = true,
		buttonsStyle = true, buttonsSpace = true, buttonsPadding = true, buttonsFontSize = true},
	Minimap = {point = true}, Tooltip = {point = true}, Chat = {}, -- a drag may change it, and the row "Horizontal" brings it back
	DamageMeter = {}, Storage = {},
	Dialogs = {point = true}, GameFrames = {}, RaidMenu = {point = true}, Quests = {point = true}, Extras = {},
	-- What is folded in the window, and the lists of items.
	Bags = {point = true, folded = true, favorites = true}, Bank = {point = true, folded = true}, Vendor = {point = true, folded = true, keep = true, also = true, stock = true},
}) do
	local owner = LUIm:GetModule(name)
	local seen, titles = {}, {}
	local function Look(sections)
		if type(sections) == "function" then sections = sections(owner) end
		for _, section in ipairs(sections) do
			if section.title then
				Check(not titles[section.title], "a title comes once: " .. section.title)
				titles[section.title] = true
				Check(section.action or WITHOUT_RESET[section.title], "it can be set back: " .. section.title)
			end
			Check(not section.action or section.action.hidden(), "but nothing was changed yet: " .. tostring(section.title))
			for _, row in ipairs(section.rows) do
				Check(row.kind ~= "buttons" or HAS_BUTTONS[name] and section.title ~= "Position", "there is no button for it: " .. name)
				local key = row.keys and row.keys[1]
				-- A setting that is a table can have a row for each part of it.
				for group, value in pairs(owner.db.profile) do
					if key and type(value) == "table" and row.source.find() == value then seen[group] = true end
					for _, part in pairs(type(value) == "table" and value or {}) do
						if key and type(part) == "table" and row.source.find() == part then seen[group] = true end
					end
				end
				if key and row.source.find() == owner.db.profile then
					Check(not seen[key], "there is one row only for " .. key)
					seen[key] = true
				end
			end
		end
	end
	Look(owner.info.options)
	for _, page in ipairs(owner.info.pages and owner.info.pages(owner) or {}) do
		for _, tab in ipairs(page.tabs or page.pages) do Look(tab.sections) end
	end
	for key in pairs(owner.info.defaults.profile) do Check(seen[key] or without[key], name .. " has a row for " .. key) end
end

-- ##### The same thing everywhere ####################################################################################
do
	-- Names that are written large in the middle: those of addons and units, and of what the game calls so.
	local LARGE = {["Edit Mode"] = true, ["Buttons of Spoken"] = true, ["Arena Enemies"] = true}
	local RANGES = {Scale = {0.5, 2, 0.05}, Background = {0, 1, 0.05}, ["Neon line"] = {}}
	local count = 0
	local function CheckName(name)
		if type(name) == "function" then name = name() end
		if not name or LARGE[name] then return end
		for word in name:gmatch(" (%a+)") do Check(not word:find("^%u%l"), "only the first letter is large: " .. name) end
	end
	local function CheckRows(list, where)
		for _, row in ipairs(list) do
			count = count + 1
			CheckName(row.name)
			local range = RANGES[row.name]
			-- The numbers above enemies have the range of the game.
			if range and row.kind == "slider" and not (row.keys and row.keys[1] == "numbersScale") then
				Check(row.percent and row.min == range[1] and row.max == range[2] and row.step == range[3], where .. " has the usual range: " .. row.name)
			end
			if row.name == "Neon line" and row.kind == "dropdown" then Check(#row.items == #LUIm.GetNeonItems(), where .. " has all neon lines") end
			for _, button in ipairs(row.buttons or {}) do
				if type(button.text) == "string" then
					for word in button.text:gmatch(" (%a%a%a%a+)") do Check(word:find("^%u"), "Every Word of a button is large: " .. button.text) end
				end
			end
		end
	end
	local function CheckSections(sections, owner)
		if type(sections) == "function" then sections = sections(owner) end
		for _, section in ipairs(sections or {}) do
			CheckName(section.title)
			CheckRows(section.rows, section.title or "")
		end
	end
	local function CheckPages(pages, owner)
		for _, page in ipairs(pages or {}) do
			CheckSections(page.sections, owner)
			for _, tab in ipairs(page.tabs or {}) do CheckSections(tab.sections, owner) end
			CheckPages(page.pages or page.children, owner)
		end
	end
	CheckPages({LUIm.Options.CreateGeneralPage(), LUIm.Options.CreateProfilesPage()})
	for _, owner in ipairs(LUIm.modules) do
		if owner ~= module then
			CheckSections(owner.info.options, owner)
			CheckPages(owner.info.pages and owner.info.pages(owner), owner)
			CheckRows(owner.info.choices or {}, owner.name)
		end
	end
	Check(count > 1000, "all pages were read")
end

print("Row checks passed: " .. passed)
