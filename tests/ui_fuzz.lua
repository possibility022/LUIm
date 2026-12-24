-- Run from the repository root with Lua 5.1. Random pages, some of them with errors in their settings, used in random ways by a
-- player and a host. After every step the toolkit has to be in order. The same numbers give the same run everywhere:
--   lua tests/ui_fuzz.lua <seeds> <steps> <first seed>    e.g. "300 200 1" for a long run, "1 90 17" to repeat seed 17
local SEEDS, STEPS, FIRST = tonumber(arg and arg[1]) or 25, tonumber(arg and arg[2]) or 100, tonumber(arg and arg[3]) or 1
local Fixture = dofile("tests/fixtures/ui_frames.lua")
local LightTheme = dofile("tests/fixtures/ui_light_theme.lua")

local checks = 0
local KINDS = {"toggle", "slider", "input", "dropdown", "color", "buttons", "text", "textarea", "custom"}
-- The errors the settings below throw on purpose. Anything else in ui.errors is a bug.
local PLANNED = "planned error"

local function RunSeed(seed)
	-- Not math.random: its numbers differ from one Lua to the next.
	local state = seed * 48271 % 2147483647
	local function Random(count)
		state = state * 16807 % 2147483647
		return count and state % count + 1 or state / 2147483647
	end
	for _ = 1, 5 do Random() end
	local function Chance(count) return Random(count) == 1 end
	local function Pick(list) return list[Random(#list)] end

	local step, operation = 0, "start"
	local function Check(value, why)
		if not value then
			error(string.format("%s\nseed %d, step %d (%s); repeat with: lua tests/ui_fuzz.lua 1 %d %d", tostring(why), seed, step, operation, STEPS, seed), 0)
		end
		checks = checks + 1
	end

	local ui = Fixture({width = 1920, height = 1080, scale = 0.7})
	local UI, env = ui.Load().UI, ui.env
	LightTheme(UI)
	local picker = env.ColorPickerFrame
	ui.pickerKeyboard = Chance(2)
	local window
	local byPlayer = false
	local flags = {}

	-- ##### Descriptions ##############################################################################################
	local function Flag() local i = Random(6) return function() return flags[i] end end
	local function Flip() flags[Random(6)] = Chance(2) end
	local function Boom() error(PLANNED) end
	-- Fails now and then, always, or never.
	local function Moody(func)
		if not Chance(12) then return func end
		local i = Random(6)
		return function(...) if flags[i] then Boom() end return func(...) end
	end
	local function Value(kind, i)
		if kind == "toggle" then return Chance(2) end
		if kind == "slider" then return Random(100) end
		if kind == "dropdown" then return Random(20) end
		if kind == "color" then return {Random(), Random(), Random(), 1} end
		return "text " .. i
	end
	local function Setting(place, i)
		local kind, id = Pick(KINDS), place .. "-" .. i
		local value = Value(kind, i)
		local items = {}
		for j = 1, 20 do items[j] = j end
		local row = {
			kind = kind, name = not (kind == "custom" and Chance(2)) and "Row " .. id or nil, desc = "About " .. id, min = 0, max = 100, step = 1,
			items = Chance(2) and Moody(function() return items end) or items, wide = Chance(4) or nil, hasAlpha = true,
			setOnRelease = Chance(3) or nil, confirm = Chance(6) or nil, text = Moody(function() return "text " .. id .. (flags[1] and (" more"):rep(30) or "") end),
			hidden = Chance(3) and Moody(Flag()) or nil, disabled = Chance(4) and Moody(Flag()) or nil,
			format = kind == "slider" and Chance(6) and Moody(function(number) return number .. " s" end) or nil,
			buttons = {{text = "B" .. i, onClick = Flip, confirm = Chance(3) or nil}, {text = "C"}},
		}
		row.get = Moody(function() return value end)
		row.set = function(new, ...)
			Check(byPlayer, "a setting was changed without the player: " .. kind)
			if Chance(8) then return false end
			if Chance(20) then Boom() end
			if kind == "color" then value = {new, ...} else value = new end
			Flip()
			if Chance(25) then window:RebuildPage() elseif Chance(40) then window:OpenPage("p" .. Random(5)) end
		end
		row.create = Moody(function(parent)
			if Chance(15) then return {} end
			local frame = env.CreateFrame("Frame", nil, parent)
			frame:SetSize(40, 20)
			return {frame = frame}
		end)
		if Chance(25) then row[Pick({"items", "min", "get", "buttons"})] = "nonsense" end
		return row
	end
	local function Sections(place)
		return Moody(function()
			local sections = {}
			for a = 1, Random(3) do
				local rows = {}
				for i = 1, Random(7) do rows[i] = Setting(place .. a, i) end
				sections[a] = {title = Moody(function() return "Section " .. a end), rows = rows, hidden = Chance(4) and Moody(Flag()) or nil}
				if Chance(3) then sections[a].fold = Chance(2) and Moody(Flag()) or Chance(2) end
				if Chance(4) then
					sections[a].action = {text = "Link", hidden = Chance(2) and Moody(Flag()) or nil, confirm = Chance(3) or nil, onClick = Moody(Flip)}
				end
			end
			return sections
		end)
	end
	local function Groups()
		local pages = {}
		for i = 1, Random(3) + 2 do
			local id = "p" .. i
			pages[i] = {id = id, title = "Page " .. i, desc = "About"}
			if i % 3 == 0 then
				pages[i].tabs = {{id = 1, text = "one", sections = Sections(id .. "x")}, {id = 2, text = "two", sections = Sections(id .. "y")}}
			else
				pages[i].sections = Sections(id)
			end
			if i == 2 then
				pages[i].children = {{id = "c1", title = "Child 1", sections = Sections("c1")},
					{id = "c2", title = "Child 2", sections = Sections("c2"), children = {{id = "d1", title = "Deep", sections = Sections("d1"), children = {}}}}}
			end
		end
		return {{title = "None", pages = {}}, {title = "Main", pages = pages}}
	end
	window = UI:CreateSettingsWindow({name = "Fuzz", title = "Fuzz", groups = Groups(),
		footer = {right = {{text = "Done", style = "Primary", onClick = function() window:Hide() end}}}})

	-- ##### Operations ################################################################################################
	local function Seen(test)
		local list = {}
		for _, frame in ipairs(ui.frames) do if frame:IsVisible() and test(frame) then list[#list + 1] = frame end end
		return #list > 0 and Pick(list) or nil
	end
	-- What the player can reach: a menu or a dialog covers everything else.
	local function Reachable(frame)
		local top = (UI.Menu:IsOpen() and UI.Menu.frame) or (UI.Dialog:IsShown() and UI.Dialog.scrim:IsVisible() and UI.Dialog.frame)
		while top and frame and frame ~= top do frame = frame.parent end
		return not top or frame ~= nil
	end
	local function Click()
		local button = Seen(function(frame) return frame.kind == "Button" and Reachable(frame) end)
		if not button then return end
		ui.Enter(button)
		ui.Click(button)
		if Chance(2) and button:IsVisible() then ui.Leave(button) end
		button.hovered = false
	end
	local function Tick() ui.Update(Pick({0, 0.02, 0.2, 1})) end
	local player = {
		click = Click, click2 = Click, click3 = Click, tick = Tick, tick2 = Tick,
		focus = function()
			local box = Seen(function(frame) return frame.kind == "EditBox" and frame.enabled and Reachable(frame) end)
			if box then ui.Press(box) if box:IsVisible() then box:SetFocus() end end
		end,
		type = function()
			if ui.Focus() then ui.Type(Pick({"abc", "", "12", "Row", "99", "x y"}), Chance(2)) end
		end,
		enter = function() if ui.Focus() then ui.Key("ENTER") end end,
		down = function() if ui.Focus() then ui.Key("DOWN") end end,
		escape = function() if ui.Focus() then ui.Key("ESCAPE") else ui.Escape() end end,
		drag = function()
			local zone = Seen(function(frame) return frame.kind == "Frame" and frame.scripts.OnMouseDown and frame.scripts.OnMouseUp and Reachable(frame) end)
			if not zone then return end
			ui.mouseDown = true
			ui.cursor = {Random(1300), Random(700)}
			ui.Press(zone)
			ui.Update(0.01)
			ui.cursor = {Random(1300), Random(700)}
			ui.Update(0.01)
			ui.mouseDown = false
			if Chance(2) and zone:IsVisible() then ui.Run(zone, "OnMouseUp", "LeftButton") end
			ui.Update(0.01)
		end,
		wheel = function()
			local frame = Seen(function(candidate) return candidate.wheel end)
			if frame then ui.Wheel(frame, Chance(2) and 1 or -1) end
		end,
		pick = function() if picker:IsShown() then ui.PickColor(Random(), Random(), Random(), Random()) end end,
		accept = function() if picker:IsShown() then ui.AcceptColor() end end,
		fight = function() ui.combat = not ui.combat if ui.combat then ui.Fire("PLAYER_REGEN_DISABLED") end end,
		toggle = function() if Chance(3) or not window:IsShown() then window:Toggle() end end,
		hideAll = function() env.UIParent:Hide() ui.Update(Random() * 0.3) env.UIParent:Show() end,
		hideFrame = function() if Chance(4) then window.frame:Hide() end end,
		describe = function() if Chance(4) then window:SetPages(Groups()) end end,
		rebuild = function() window:RebuildPage() end,
		search = function() window:Search(Pick({"row", "row 1", "page 3", "", "zzz"})) end,
		open = function() window:OpenPage(Pick({"p1", "p2", "p3", "c1", "c2", "d1"}), Random(3)) end,
		scale = function()
			if not Chance(4) then return end
			local screen, scale = env.UIParent, Pick({0.65, 0.8, 1})
			screen.scale, screen.rect = scale, {0, 0, 768 * 16 / 9 / scale, 768 / scale}
			ui.Fire("UI_SCALE_CHANGED")
			ui.Update(0.2)
		end,
	}
	-- These must not change a setting.
	local host = {
		accent = function() UI:SetAccent(Random(), Random(), Random()) end,
		theme = function() UI:SetTheme(Chance(2) and "TestLight" or "Dark") end,
		refresh = function() Flip() window:RefreshPage() end,
	}
	local names = {}
	for name in pairs(player) do names[#names + 1] = name end
	for name in pairs(host) do names[#names + 1] = name end
	table.sort(names)

	-- ##### What always holds #########################################################################################
	local function CheckPage(page)
		Check(not page.busy, "a page stays busy")
		local owner, shown = {}, {}
		for _, block in ipairs(page.blocks) do
			for _, entry in ipairs(block.entries) do
				local row = entry.row
				if row then
					Check(not owner[row.frame], "a row shows two settings")
					Check(row.spec == entry.spec, "a row shows another setting than its place")
					owner[row.frame] = entry
					if row.frame:IsShown() then shown[#shown + 1] = row.frame end
				end
			end
		end
		for _, child in ipairs(page.scroll.child.children) do
			if child.kind == "Frame" and child:IsShown() then Check(owner[child], "a row is left over") end
		end
		if page.again or step % 5 > 0 then return end
		for i, a in ipairs(shown) do
			for j = i + 1, #shown do
				local b = shown[j]
				Check(a:GetLeft() + 0.01 >= b:GetRight() or b:GetLeft() + 0.01 >= a:GetRight()
					or a:GetBottom() + 0.01 >= b:GetTop() or b:GetBottom() + 0.01 >= a:GetTop(), "two rows overlap")
			end
		end
	end
	local function CheckAll()
		for i, err in ipairs(ui.errors) do
			-- Errors that carry the word "nonsense" or a type come from Lua or the rows and belong to the wrong fields above.
			local text = tostring(err)
			Check(text:find(PLANNED, 1, true) or text:find("^UI page: ") or text:find("rows%.lua:%d+: bad argument #1 to 'ipairs'")
				or text:find("attempt to call a string value", 1, true), text)
			ui.errors[i] = nil
		end
		Check(not ui.Focus() or ui.Focus():IsVisible(), "a hidden field has the keyboard")
		CheckPage(window.pages.view)
		if window.pages.resultView then CheckPage(window.pages.resultView) end
		Check(not window:IsShown() or window.frame:IsShown(), "a window counts as open but is hidden")
		if not UI.Dialog:IsShown() then return end
		Check(UI.Dialog.scrim:IsVisible() and window:IsShown(), "a question nobody can see")
	end

	for i = 1, STEPS do
		step, operation = i, Pick(names)
		byPlayer = player[operation] ~= nil
		local ok, err = xpcall(player[operation] or host[operation], debug.traceback)
		byPlayer = false
		Check(ok or tostring(err):find(PLANNED, 1, true), err)
		CheckAll()
		if operation:find("^tick") then
			byPlayer = true
			ui.Update(0)
			byPlayer = false
			CheckAll()
			local open = UI.Menu:IsOpen() or UI.Dialog:IsShown() or window:IsShown() or picker:IsShown()
			Check(open == env.TestAddonUIEscape:IsShown(), "Escape is taken while nothing is open, or the other way round")
		end
	end
end

for seed = FIRST, FIRST + SEEDS - 1 do
	local ok, err = pcall(RunSeed, seed)
	if not ok then
		print("UI fuzz failed with seed " .. seed)
		error(err, 0)
	end
end
print("UI fuzz checks passed: " .. checks)
