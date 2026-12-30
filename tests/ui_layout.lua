-- Run from the repository root with Lua 5.1. The toolkit files in ui/ are the real code; frames come from the fixture.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local function Near(a, b) return math.abs(a - b) < 0.01 end
local ui = dofile("tests/fixtures/ui_frames.lua")()
local UI = ui.Load().UI
local env = ui.env
dofile("tests/fixtures/ui_light_theme.lua")(UI)

local host = env.CreateFrame("Frame", nil, env.UIParent)
host:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 100, -50)
host:SetSize(800, 500)
local page = UI:CreatePage(host)
page.frame:SetAllPoints(host)

local values, sets = {}, {}
local function Row(kind, name, value, row)
	row = row or {}
	row.kind, row.name = kind, name
	values[name] = value
	row.get = row.get or function() return values[name] end
	row.set = row.set or function(new) values[name] = new sets[#sets + 1] = name end
	return row
end
local function RowOf(spec, where)
	for _, block in ipairs((where or page).blocks) do
		for _, entry in ipairs(block.entries) do if entry.spec == spec then return entry.row end end
	end
end
local function Quiet() local quiet = #sets == 0 sets = {} return quiet end

-- ##### Columns ######################################################################################################
local a, b, c = Row("toggle", "A", true), Row("toggle", string.rep("A long name ", 12), false), Row("toggle", "C", false)
local wide, last = Row("toggle", "Wide", false, {wide = true}), Row("toggle", "Last", false)
page:SetSections({{title = "First", rows = {a, b, c, wide, last}}, {rows = {Row("toggle", "Untitled", true)}}})
local A, B, C, Wide, Last = RowOf(a).frame, RowOf(b).frame, RowOf(c).frame, RowOf(wide).frame, RowOf(last).frame
Check(Near(A:GetTop(), B:GetTop()) and Near(A:GetRight(), B:GetLeft()), "two rows stand side by side")
Check(Near(A:GetHeight(), B:GetHeight()) and A:GetHeight() > UI:Token("Page", "RowHeight") + 1, "and share the height of the taller one")
Check(RowOf(b).label:GetRight() <= RowOf(b).control.frame:GetLeft(), "a long name wraps beside its control")
Check(C:GetTop() < A:GetTop() and Near(Wide:GetTop(), C:GetBottom()) and Wide:GetWidth() > A:GetWidth() * 1.9, "a wide row starts a line of its own")
Check(Near(Last:GetLeft(), A:GetLeft()) and Near(Last:GetWidth(), A:GetWidth()), "the last odd row stays in the left column")
Check(page.titles[1]:GetText() == "FIRST" and not (page.titles[2] and page.titles[2]:IsShown()), "headings are capitals, and optional")
host:SetWidth(500)
ui.Run(page.frame, "OnSizeChanged") -- the fixture does not pass sizes on to anchored frames
Check(Near(B:GetTop(), A:GetBottom()) and Near(A:GetWidth(), Wide:GetWidth()), "a narrow page has one column")
host:SetWidth(800)
ui.Run(page.frame, "OnSizeChanged") -- the fixture does not pass sizes on to anchored frames
Check(Near(A:GetTop(), B:GetTop()), "and two again")
local slider = Row("slider", "A slider with a name", 5, {min = 0, max = 10, step = 1, width = 700})
page:SetSections({{rows = {slider, a}}})
Check(RowOf(slider).control.frame:GetLeft() > RowOf(slider).label:GetLeft() + UI:Token("Page", "MinLabel") - 1, "a control gives way to its name")

-- ##### Line breaks and texts ########################################################################################
local before, behind = Row("toggle", "Before", true), Row("toggle", "Behind", true)
local breakRow = {kind = "break", hidden = function() return values.Before == false end}
page:SetSections({{rows = {before, breakRow, behind}}, {title = "Only a break", rows = {{kind = "break"}}}})
Check(Near(RowOf(behind).frame:GetTop(), RowOf(before).frame:GetBottom()) and Near(RowOf(behind).frame:GetLeft(), RowOf(before).frame:GetLeft()), "a break starts a new line")
Check(not (page.titles[1] and page.titles[1]:IsShown()), "a section with nothing else stays away")
values.Before = false
page:Refresh()
Check(Near(RowOf(behind).frame:GetTop(), RowOf(before).frame:GetTop()), "a hidden break does nothing")
local plainText, strongText = {kind = "text", text = "Plain"}, {kind = "text", text = "Strong", font = "Label"}
page:SetSections({{rows = {strongText}}})
local strongColor = table.concat(RowOf(strongText).label.textColor, ",")
page:SetSections({{rows = {plainText}}})
Check(table.concat(RowOf(plainText).label.textColor, ",") ~= strongColor, "a text has the font it asks for, also in a row used before")
-- The client works out sizes when somebody asks for one, and calls OnSizeChanged in the middle of that.
local pageScroll, late = page.scroll.frame, Row("toggle", "Late", true, {hidden = function() return true end})
local getHeight = pageScroll.GetHeight
page.layoutWidth = nil
function pageScroll:GetHeight()
	self.GetHeight = getHeight
	ui.Run(page.frame, "OnSizeChanged")
	return getHeight(self)
end
page:SetSections({{title = "Late", rows = {late, plainText}}})
Check(#ui.errors == 0 and page.titles[1]:GetText() == "LATE" and not RowOf(late), "a size that arrives while the page changes is no error: " .. tostring(ui.errors[1]))
UI:ShowTooltip(host, "Title", function() return "asked" end)
Check(env.GameTooltip.lines[2] == "asked", "the text of a tooltip may be a function")
UI:HideTooltip(host)

-- ##### Hidden and disabled ##########################################################################################
local master = Row("toggle", "Master", true)
local dependent = Row("toggle", "Dependent", true, {disabled = function() return not values.Master end})
local shy = Row("toggle", "Shy", true, {hidden = function() return not values.Master end})
local after = Row("toggle", "After", true)
page:SetSections({{title = "One", rows = {master, dependent, shy, after}}, {title = "Two", hidden = function() return not values.Master end, rows = {a}}})
local masterFrame, height = RowOf(master).frame, page.scroll.contentHeight
ui.Click(RowOf(master).control.frame)
Check(values.Master == false and #sets == 1, "a click reaches the setting once")
Check(not RowOf(dependent).control.frame:IsEnabled() and RowOf(dependent).label.alpha < 1, "a dependent row is disabled")
Check(RowOf(shy) == nil and Near(RowOf(after).frame:GetLeft(), masterFrame:GetLeft()), "a hidden row leaves no gap")
Check(RowOf(a) == nil and page.scroll.contentHeight < height, "nor does a hidden section")
Check(RowOf(master).frame == masterFrame, "a refresh keeps the frames")
ui.Click(RowOf(master).control.frame)
Check(RowOf(shy) ~= nil and RowOf(dependent).control.frame:IsEnabled() and page.scroll.contentHeight == height, "everything comes back")
page:SetSections({{title = "None", rows = {Row("toggle", "Gone", true, {hidden = true})}}})
Check(page.empty:IsShown() and not page.titles[1]:IsShown(), "an empty page says so")
page:SetSections({{rows = {a, {kind = "nonsense"}}}})
Check(RowOf(a) and #ui.errors == 1 and ui.errors[1]:find("nonsense"), "an unknown row is reported, the others stay")
page:SetSections({{rows = {Row("toggle", "Broken", true, {disabled = function() error("bad callback") end}), a}}})
Check(RowOf(a).frame:IsShown() and #ui.errors >= 2, "a broken callback does not take the page down")
ui.errors[1] = nil
for i = #ui.errors, 1, -1 do ui.errors[i] = nil end
Quiet()

-- ##### Settings with an error in them ###############################################################################
local function Errors() local count = #ui.errors for i = count, 1, -1 do ui.errors[i] = nil end return count end
local function Boom() error("boom") end
local healed = Row("dropdown", "Healed", 1, {items = Boom})
local bad = {
	Row("toggle", "No get", true, {get = Boom}), healed, Row("input", "Format", 5, {numeric = true, format = Boom}),
	Row("slider", "Text in a slider", "abc", {min = 0, max = 1}), Row("slider", "Range", 1, {min = "low"}), Row("slider", "Bad format", 1, {format = "%q%d"}),
	Row("toggle", "Disabled", true, {disabled = Boom}), Row("toggle", "Hidden", true, {hidden = Boom}), Row("color", "Color", "red"),
	Row("dropdown", "No list", 1, {items = 5}), Row("dropdown", "Several", 1, {multi = true, items = {1}, get = Boom}),
	{kind = "custom", name = "Custom", create = function() return {} end}, {kind = "custom", name = "Custom two", create = Boom},
	{kind = "custom", name = "Measures", wide = true, create = function(parent) return {frame = env.CreateFrame("Frame", nil, parent), Refresh = Boom} end},
	{kind = "custom", create = function(parent) return {frame = env.CreateFrame("Frame", nil, parent), Measure = Boom} end},
	{kind = "buttons", name = "No buttons"}, {kind = "buttons", name = "Style", buttons = {{text = "x", style = "Odd"}}}, {kind = "text", text = Boom},
	{kind = "toggle", name = Boom, get = Boom}, Row("textarea", "Area", 1, {get = Boom}),
}
local good = Row("toggle", "Good", true)
local mixed = {}
for _, spec in ipairs(bad) do mixed[#mixed + 1] = spec end
mixed[#mixed + 1] = good
page:SetSections({{title = "Mixed", rows = mixed}})
Check(Errors() == #bad, "every broken setting is reported once")
for i, spec in ipairs(bad) do
	local row = RowOf(spec)
	Check(row and row.frame:IsShown() and row.hint:GetText() == "Error" and row.enabled == false and row.label.alpha < 1, "a row stands in for broken setting " .. i)
	Check(row.label:GetText() == (type(spec.name) == "string" and spec.name or spec.kind), "with its name")
end
Check(RowOf(good).frame:IsShown() and not page.busy, "and the others work")
page:Refresh()
page:Refresh()
page:Layout()
Check(Errors() == 0, "a refresh does not report it again")
healed.items = {1, 2}
host:Hide()
host:Show()
Check(Errors() == #bad - 1 and RowOf(healed).control:GetValue() == 1, "showing the page again gives every setting another chance")
for _, spec in ipairs(bad) do spec.kind = "toggle" spec.name, spec.get, spec.hidden, spec.disabled = "Fine", function() return true end, nil, nil end
local reused = {}
for _, kind in ipairs({"toggle", "slider", "input", "dropdown", "color", "textarea", "buttons", "text"}) do
	reused[#reused + 1] = Row(kind, "Reused " .. kind, kind == "slider" and 1 or kind == "color" and {1, 1, 1} or "x", {buttons = {{text = "x"}}, items = {"x"}})
end
page:SetSections({{rows = reused}})
UI:SetTheme("TestLight")
UI:SetTheme("Dark")
Check(Errors() == 0, "a row that showed a broken setting works for the next one")
local moody, late = Row("slider", "Moody", 1, {min = 0, max = 10}), Row("input", "Late", 5, {numeric = true, parse = Boom})
page:SetSections({{title = Boom, note = Boom, rows = {moody, late}}})
page:Refresh()
Check(Errors() == 1 and RowOf(moody).control, "an error in a heading is reported once and costs only the heading")
moody.get = Boom
page:Refresh()
page:Refresh()
Check(Errors() == 1 and RowOf(moody).hint, "a setting can also break later")
RowOf(late).control:Focus()
ui.Type("6")
ui.Key("ENTER")
ui.Update(0.01)
Check(Errors() == 1 and RowOf(late).hint and values.Late == 5, "or while the player uses it")
local arrange = page.Arrange
page.Arrange = Boom
page:Layout()
page.Arrange = arrange
Check(Errors() == 1 and not page.busy, "even an error of the toolkit does not stop the page for good")
Quiet()

-- ##### Long headings ################################################################################################
local action = {text = "Open it", onClick = function() end}
page:SetSections({
	{title = string.rep("long title ", 20), note = "note", action = action, rows = {a}},
	{title = "Short", note = string.rep("long note ", 30), action = action, rows = {b}},
	{title = "Short", note = "note", action = action, rows = {c}},
})
for i = 1, 3 do
	local edge = page.actions[i].label:GetLeft()
	local note, link = page.notes[i], page.actions[i].frame
	Check(page.titles[i]:GetRight() < edge and (note:GetRight() < edge or note:GetTop() <= link:GetBottom()), "a heading stays clear of its link")
end
-- A note is never cut off: one that does not fit after its title goes below it, on as many lines as it needs.
for i = 1, 3 do
	local note = page.notes[i]
	Check(note:IsShown() and not note:IsTruncated(), "a note is shown whole")
	Check(note:GetBottom() >= RowOf(({a, b, c})[i]).frame:GetTop(), "and stays above the rows")
end
Check(page.notes[1]:GetTop() <= page.titles[1]:GetBottom() and page.notes[2]:GetTop() <= page.titles[2]:GetBottom(), "below a title that leaves it no room")
Check(Near(page.notes[2]:GetLeft(), page.titles[2]:GetLeft()) and page.notes[2]:GetStringHeight() > page.notes[3]:GetStringHeight(), "a long one wraps")
Check(page.notes[3]:GetLeft() > page.titles[3]:GetRight(), "a short one stays after its title")
Check(Near(page.actions[1].label:GetRight(), page.actions[3].label:GetRight()), "the links stay in line")

-- ##### Folding ######################################################################################################
do
	local first, second, third = Row("toggle", "First", true), Row("toggle", "Second", true), Row("toggle", "Third", true, {hidden = function() return values.away end})
	local done, isDone = 0, false
	local reset = {text = "Reset", style = "Danger", confirm = "Sure?", hidden = function() return isDone end, onClick = function() done, isDone = done + 1, true end}
	local open, closed, alone = {title = "Open", fold = false, rows = {first}}, {title = "Closed", fold = function() return true end, action = reset, note = "off", rows = {second}},
		{title = "Alone", fold = true, rows = {third}}
	page:SetSections({{title = "Plain", rows = {a}}, open, closed, alone})
	Check(RowOf(first).frame:IsShown() and not RowOf(second) and not RowOf(third), "a folded section shows its heading only")
	Check(#page.folders == 3 and page.titles[3]:IsShown() and page.notes[3]:GetText() == "off", "with its note")
	Check(page.folders[1].frame:GetTop() - page.folders[2].frame:GetTop() > page.folders[2].frame:GetTop() - page.folders[3].frame:GetTop(), "and takes less room")
	Check(page.actions[1].frame:GetFrameLevel() > page.folders[2].frame:GetFrameLevel(), "the link in the heading gets its own clicks")
	closed.note = string.rep("long note ", 30)
	page:Refresh()
	local folder, note = page.folders[2].frame, page.notes[3]
	Check(not note:IsTruncated() and note:GetBottom() >= folder:GetBottom() and folder:GetBottom() >= page.folders[3].frame:GetTop(),
		"a long note of a folded section makes its heading taller")
	closed.note = "off"
	page:Refresh()
	ui.Click(page.folders[2].frame)
	Check(RowOf(second).frame:IsShown() and done == 0, "a click on the heading opens it")
	Check(RowOf(second).frame:GetTop() <= page.folders[2].frame:GetBottom() and page.folders[3].frame:GetTop() < RowOf(second).frame:GetBottom(), "in its place")
	ui.Click(page.folders[1].frame)
	Check(not RowOf(first), "and folds an open one")
	page:SetSections({open, closed})
	Check(not RowOf(first) and RowOf(second), "a page that is opened again is as it was left")
	page:SetSections({open, closed, alone})
	Check(page:Reveal(third) and RowOf(third).frame:IsShown(), "a setting that is looked for opens its section")
	page:SetFolded(alone, true)
	values.away = true
	page:Refresh()
	Check(not page.folders[3].frame:IsShown(), "a section with nothing in it has no heading either")
	values.away = nil
	page:Refresh()
	Check(page.folders[3].frame:IsShown() and not RowOf(third), "it comes back folded")
	ui.Click(page.actions[1].frame)
	Check(done == 0 and UI.Dialog:IsShown(), "a link in a heading can ask")
	ui.Click(UI.Dialog.buttons[2].frame)
	Check(done == 1 and not page.actions[1].frame:IsShown(), "and hide when there is nothing to do")
	page:SetSections({{title = "Plain", rows = {a}}})
	Check(not page.folders[1].frame:IsShown(), "nothing of it stays")
	Quiet()
end

-- ##### Refused and confirmed ########################################################################################
local refused = Row("toggle", "Refused", false, {set = function() return false end})
local number = Row("input", "Number", 5, {numeric = true, set = function() return false end})
local asks = Row("toggle", "Asks", true, {confirm = function(value) return not value and "Really?" end})
local pressed = 0
local button = {kind = "buttons", name = "Button", buttons = {{text = "Go", confirm = true, onClick = function() pressed = pressed + 1 end}, {text = "Off", disabled = true}}}
page:SetSections({{rows = {refused, number, asks, button}}})
ui.Click(RowOf(refused).control.frame)
Check(RowOf(refused).control:GetValue() == false, "a refused switch goes back")
RowOf(number).control:Focus()
ui.Type("9")
ui.Key("ENTER")
Check(RowOf(number).control:GetText() == "5", "a refused number too")
local Dialog = UI.Dialog
ui.Click(RowOf(asks).control.frame)
Check(Dialog:IsShown() and Dialog.text:GetText() == "Really?" and values.Asks == true, "a question comes before the change")
ui.Click(Dialog.buttons[1].frame)
Check(values.Asks == true and RowOf(asks).control:GetValue() == true, "Cancel shows the old value")
ui.Click(RowOf(asks).control.frame)
ui.Escape() ui.Update(0.01)
Check(values.Asks == true and RowOf(asks).control:GetValue() == true, "so does Escape")
ui.Click(RowOf(asks).control.frame)
ui.Click(Dialog.buttons[2].frame)
Check(values.Asks == false and not Dialog:IsShown(), "OK changes it")
ui.Click(RowOf(asks).control.frame)
Check(values.Asks == true and not Dialog:IsShown(), "no question when the function returns false")
ui.Click(RowOf(button).buttons[1].frame)
Check(pressed == 0 and Dialog:IsShown(), "a button can ask too")
ui.Click(Dialog.buttons[2].frame)
ui.Click(RowOf(button).buttons[2].frame)
Check(pressed == 1 and not RowOf(button).buttons[2].frame:IsEnabled(), "and then runs once")
Quiet()

-- ##### Reused rows ##################################################################################################
local function Everything(prefix)
	return {
		Row("toggle", prefix .. "toggle", true), Row("slider", prefix .. "slider", 3, {min = 0, max = 10, step = 1}),
		Row("dropdown", prefix .. "dropdown", 1, {items = {1, 2}}), Row("input", prefix .. "input", prefix),
		Row("color", prefix .. "color", {1, 0, 0}, {set = function(r, g, blue) values[prefix .. "color"] = {r, g, blue} sets[#sets + 1] = prefix .. "color" end}),
		Row("textarea", prefix .. "area", prefix), {kind = "text", text = prefix}, {kind = "buttons", buttons = {{text = prefix, onClick = function() sets[#sets + 1] = prefix .. "button" end}}},
	}
end
local old, new = Everything("old"), Everything("new")
page:SetSections({{rows = old}})
local count, oldRows = #ui.frames, {}
for i, spec in ipairs(old) do oldRows[i] = RowOf(spec) end
ui.Click(oldRows[5].control.frame)
Check(env.ColorPickerFrame:IsShown(), "the picker is open for the old row")
oldRows[4].control:Focus()
ui.Type("typed")
Quiet()
page:SetSections({{rows = new}})
Check(values.oldinput == "typed" and values.newinput == "new", "what was typed is kept by the setting it was typed for")
Check(#ui.frames == count, "another page of the same kinds makes no frame")
for i, spec in ipairs(new) do Check(RowOf(spec) == oldRows[i], spec.kind .. " rows are reused") end
Check(not env.ColorPickerFrame:IsShown(), "a picker does not stay open for a row that is gone")
Check(RowOf(new[4]).control:GetText() == "new" and RowOf(new[6]).control:GetText() == "new" and RowOf(new[7]).label:GetText() == "new", "a reused row shows the new setting")
sets = {}
ui.Click(RowOf(new[1]).control.frame)
RowOf(new[2]).control:Typed(7)
RowOf(new[3]).control:Picked(2)
ui.Click(RowOf(new[5]).control.frame)
ui.PickColor(0, 1, 0)
env.ColorPickerFrame:Hide()
ui.Click(RowOf(new[8]).buttons[1].frame)
for _, name in ipairs(sets) do Check(name:find("^new"), "only the new setting is called: " .. name) end
Check(#sets == 5 and values.newslider == 7 and values.newdropdown == 2 and values.newcolor[2] == 1, "every control reaches it")
Quiet()

-- ##### Refreshing during use ########################################################################################
local drag, text, follower = Row("slider", "Drag", 0, {min = 0, max = 100, step = 1}), Row("input", "Text", "x"),
	Row("toggle", "Follower", false, {hidden = function() return values.Drag < 50 end})
local released = Row("slider", "Released", 0, {min = 0, max = 100, step = 1, setOnRelease = true})
page:SetSections({{rows = {drag, text, released, follower}}})
RowOf(text).control:Focus()
ui.Type("half")
page:Refresh()
Check(ui.Focus() == RowOf(text).control.box and RowOf(text).control:GetText() == "half", "a refresh leaves the field being typed in alone")
ui.Key("ESCAPE")
local control = RowOf(drag).control
local function Cursor(share, on)
	local zone = on.zone
	ui.cursor = {(zone:GetLeft() + zone:GetWidth() * share) * zone:GetEffectiveScale(), 0}
end
ui.mouseDown = true
Cursor(0.2, control) ui.Run(control.zone, "OnMouseDown", "LeftButton")
Cursor(0.9, control) ui.Update(0.01)
Check(control.dragging and values.Drag > 80 and RowOf(follower) ~= nil, "a drag goes on while the page changes around it")
ui.mouseDown = false ui.Update(0.01)
Check(not control.dragging and RowOf(drag).control == control, "and ends normally")
Quiet()
control = RowOf(released).control
ui.mouseDown = true
Cursor(0.5, control) ui.Run(control.zone, "OnMouseDown", "LeftButton")
Check(Quiet() and values.Released == 0, "with setOnRelease nothing is set while dragging")
ui.mouseDown = false ui.Update(0.01)
Check(#sets == 1 and values.Released == 50, "but once at the end")
local many = {fire = true}
local multi = {kind = "dropdown", name = "Multi", multi = true, items = {"fire", "ice"}, get = function(key) return many[key] end, set = function(key, checked) many[key] = checked end}
page:SetSections({{rows = {multi}}})
ui.Click(RowOf(multi).control.frame)
RowOf(multi).control:Picked("ice", true)
Check(many.ice == true and UI.Menu:IsOpen(RowOf(multi).control.frame) and RowOf(multi).control.label:GetText() == "fire, ice", "several choices, and the menu stays open")
page:SetSections({})
Check(not UI.Menu:IsOpen(), "a menu closes with its row")

-- Changes come many times a second while the player looks for a color.
local listed = 0
local picked, followed = Row("color", "Picked", {1, 0, 0}, {set = function(r, g, blue) values.Picked = {r, g, blue} end}), {rows = {}}
for i = 1, 5 do followed.rows[i] = Row("dropdown", "List " .. i, 1, {items = function() listed = listed + 1 return {1, 2} end}) end
table.insert(followed.rows, 1, picked)
page:SetSections({followed})
ui.Click(RowOf(picked).control.frame)
listed = 0
for i = 1, 10 do ui.PickColor(0, i / 10, 0) end
Check(listed == 0 and values.Picked[2] == 1, "a moving color does not ask for every list again")
ui.AcceptColor()
ui.Update(0.01)
Check(listed == 5 and values.Picked[2] == 1, "but once at the end")

-- What is typed is there for the button that is clicked next.
local typed, saw = Row("input", "Typed", "old"), nil
local reader = {kind = "buttons", buttons = {{text = "Read", onClick = function() saw = values.Typed end}}}
page:SetSections({{rows = {typed, reader}}})
RowOf(typed).control:Focus()
ui.Type("new")
ui.Click(RowOf(reader).buttons[1].frame)
Check(saw == "new", "a button finds the value typed just before")

-- Keeping a text can describe the page anew while it is described anew.
local first, second = Row("toggle", "First", true), Row("toggle", "Second", true)
local nested = Row("input", "Nested", "", {set = function() page:SetSections({{rows = {first}}}) end})
page:SetSections({{rows = {nested}}})
RowOf(nested).control:Focus()
ui.Type("x")
page:SetSections({{rows = {second}}})
local visible = 0
for _, frame in ipairs(page.scroll.child.children) do if frame:IsShown() and frame.kind == "Frame" then visible = visible + 1 end end
Check(visible == 1 and RowOf(second) and not RowOf(first), "the last description wins and no row is left over")
Quiet()

-- ##### Pointer ######################################################################################################
local tip = Row("toggle", "Tip", true, {desc = "Explains"})
page:SetSections({{rows = {tip}}})
local tipRow = RowOf(tip)
ui.Enter(tipRow.frame)
Check(tipRow.hover:IsShown() and env.GameTooltip.lines[1] == "Tip" and env.GameTooltip.lines[2] == "Explains", "the pointer lights the row and explains it")
tipRow.frame.hovered = false
ui.Enter(tipRow.control.frame)
ui.Update(0.01)
Check(tipRow.hover:IsShown() and env.GameTooltip.shown, "also over the control")
ui.Leave(tipRow.control.frame)
Check(not tipRow.hover:IsShown() and not env.GameTooltip.shown, "until it leaves")

-- ##### Custom rows ##################################################################################################
local created, refreshed = 0, 0
local custom = {kind = "custom", create = function(parent)
	created = created + 1
	return {frame = env.CreateFrame("Frame", nil, parent), Measure = function(_, width) return width / 10 end, Refresh = function() refreshed = refreshed + 1 end}
end}
page:SetSections({{rows = {custom}}})
Check(created == 1 and refreshed > 0 and RowOf(custom).frame:GetHeight() > 60, "a custom row measures itself")
local object = RowOf(custom).control.frame
page:SetSections({{rows = {a}}})
Check(not object:IsShown(), "it goes with its row")
page:SetSections({{rows = {custom}}})
Check(created == 1 and object:IsVisible(), "and is made only once")

-- ##### Folding ######################################################################################################
Check(UI:Fold("\197\187\195\179\197\130ty") == "zolty" and UI:Fold("Stra\195\159e") == "strasse", "accents do not matter")
Check(UI:Fold("\208\160\208\149\208\153\208\148") == UI:Fold("\209\128\208\181\208\185\208\180"), "nor do Cyrillic capitals")
Check(UI:Fold("\228\184\173") == "\228\184\173", "other scripts stay as they are")

-- ##### Settings window ##############################################################################################
local asked = {}
local function Page(id, title, rows, more)
	local entry = {id = id, title = title, sections = function() asked[id] = (asked[id] or 0) + 1 return {{title = "Part of " .. title, rows = rows}} end}
	for key, value in pairs(more or {}) do entry[key] = value end
	return entry
end
local function Long(name)
	local rows = {}
	for i = 1, 60 do rows[i] = Row("toggle", name .. " " .. i, false) end
	return rows
end
local special = Row("toggle", "\197\154wiat\197\130o", true, {desc = "Lamp", keywords = {"glow"}})
local tabTwo = Long("Two")
tabTwo[50] = special
local child = Row("toggle", "Child setting", true)
local window = UI:CreateSettingsWindow({name = "UISettingsTest", title = "Test", groups = {
	{title = "Main", pages = {
		Page("first", "First", Long("One")),
		{id = "tabs", title = "Tabs", tabs = {{id = "one", text = "One", sections = {{rows = Long("TabOne")}}}, {id = "two", text = "Two", sections = {{rows = tabTwo}}}}},
	}},
	{title = "More", pages = {
		Page("parent", "Parent", {Row("toggle", "Parent setting", true)}, {children = {
			Page("kid", "Kid", {child}), Page("kid2", "Kid Two", {Row("toggle", "Other", true, {hidden = true})}),
		}}),
		Page("never", "Never", {Row("toggle", "Unseen", true)}),
	}},
}})
Check(next(asked) == nil, "no page is built before the window opens")
window:Show()
ui.Update(1)
local view = window.pages.view
Check(window:GetPage() == "first" and asked.first == 1 and not asked.never, "only the first page is")
local function Nav(name)
	for _, row in ipairs(window.navRows) do if row.frame:IsShown() and row.label:GetText() == name then return row end end
end
local function Go(name) ui.Click(assert(Nav(name), "not in the sidebar: " .. name).frame) ui.Update(1) end
view.scroll:ScrollTo(200)
Go("Tabs")
Check(view.scroll:GetOffset() == 0 and window.tabs:GetValue() == "one", "a new page starts at its top and first tab")
ui.Click(window.tabs.buttons[2].frame)
view.scroll:ScrollTo(120)
Go("First")
Check(view.scroll:GetOffset() == 200 and not window.tabsHost:IsShown() and asked.first == 1, "a page remembers its position and is not built again")
Go("Tabs")
local _, tab = window:GetPage()
Check(tab == "two" and window.tabs:GetValue() == "two" and view.scroll:GetOffset() == 120, "and its tab, with the position of the tab")

-- ##### Pages under a page ###########################################################################################
Check(Nav("Parent").arrow:IsShown() and not Nav("Never").arrow:IsShown(), "an arrow marks pages with pages under them")
ui.Click(Nav("Parent").frame)
Check(window.navScroll.clip:GetHorizontalScroll() ~= 0, "the new list slides in")
ui.Update(1)
Check(window.navScroll.clip:GetHorizontalScroll() == 0 and window.navScroll.clip:GetAlpha() == 1, "and arrives")
Check(window:GetPage() == "parent" and Nav("Kid") and Nav("Back") and not Nav("First") and Nav("General").marker:IsShown(), "the sidebar shows the pages below")
Go("Kid")
Check(window:GetPage() == "kid" and Nav("Kid").marker:IsShown(), "which open like any other")
Go("Back")
Check(window:GetPage() == "kid" and Nav("Parent").marker:IsShown(), "the way back keeps the page and marks where it is")
Go("Parent")
Check(window:GetPage() == "kid", "going in again leads to the last page")
Go("Back") Go("First")
Check(window:GetPage() == "first" and Nav("First").marker:IsShown(), "and the top level works after it")

-- ##### Search #######################################################################################################
local function Type(text) window.search:Focus() ui.Type(text) end
Type("swi") Type("swiatlo")
Check(not window:IsSearching(), "a search waits until the typing rests")
ui.Update(1)
local results = window.pages.resultView
Check(window:IsSearching() and #results.blocks == 1 and #results.blocks[1].entries == 1 and RowOf(special, results), "an accented name is found without accents")
Check(asked.never == 1 and not view.frame:IsShown() and not Nav("First").marker:IsShown(), "the search knows every page and hides the open one")
Check(results.titles[1]:GetText() == "TABS > TWO", "results tell where they are")
ui.Click(RowOf(special, results).control.frame)
Check(values[special.name] == false, "results are working settings")
for _, query in ipairs({"lamp", "GLOW", "tabs two glow"}) do
	Type(query) ui.Update(1)
	Check(#results.blocks == 1 and RowOf(special, results), "found by " .. query)
end
Type("other") ui.Update(1)
Check(#results.blocks == 0 and results.empty:IsShown(), "hidden settings are not found")
Type("setting") ui.Update(1)
Check(RowOf(child, results) and #results.blocks == 2, "pages under pages are searched")
Type("part") ui.Update(1)
local shown = 0
for _, block in ipairs(results.blocks) do shown = shown + #block.entries end
Check(shown == 60 and window.description:GetText():find("60"), "a wide search is cut and says so")
Type("glow") ui.Update(1)
ui.Click(results.actions[1].frame)
Check(not window:IsSearching() and window.search:GetText() == "", "the link ends the search")
_, tab = window:GetPage()
local target = RowOf(special, view)
Check(window:GetPage() == "tabs" and tab == "two" and UI.Tween:IsPlaying(target) and target.flash:IsShown(), "opens the tab and lights the setting up")
Check(target.frame:GetTop() <= window.content:GetTop() and target.frame:GetBottom() >= window.content:GetBottom(), "in sight")
ui.Update(3)
Check(not target.flash:IsShown(), "for a moment")
Type("glow") ui.Update(1)
ui.Key("ESCAPE")
Check(not window:IsSearching() and window:IsShown() and window:GetPage() == "tabs" and window.title:GetText() == "Tabs" and view.frame:IsShown(), "Escape in the field ends the search")
Type("glow") ui.Update(1)
window.search:ClearFocus()
ui.Escape() ui.Update(0.01)
Check(not window:IsSearching() and window:IsShown(), "Escape elsewhere too, before it closes the window")
Type("glow") ui.Update(1)
Go("First")
Check(not window:IsSearching() and window:GetPage() == "first" and Nav("First").marker:IsShown(), "so does choosing a page")
Type("glow") ui.Update(1)
window:Hide() ui.Update(1)
window:Show() ui.Update(1)
Check(not window:IsSearching() and window.title:GetText() == "First" and view.frame:IsVisible(), "a closed window forgets the search")
Type("child") ui.Update(1)
ui.Click(results.actions[1].frame) ui.Update(1)
Check(window:GetPage() == "kid" and Nav("Back") and Nav("Kid").marker:IsShown(), "a link leads into the list below a page")

Go("Back") Go("First")
Type("glow") ui.Update(1)
Type("") ui.Update(1)
Check(not window:IsSearching() and window:GetPage() == "first" and window.search.box:HasFocus(), "emptying the field ends the search and leaves the keyboard")
Type("  ") ui.Update(1)
Check(window.search.box:HasFocus() and window.search:GetText() == "  ", "spaces alone are left as they are")
Type("glow")
window:OpenPage("tabs")
window.search:Focus()
ui.Update(1)
Check(window.search.box:HasFocus() and not window:IsSearching(), "a search that was waiting does not come after a page was opened")
window.search:ClearFocus()
window:OpenPage("kid")

-- ##### Texts of the toolkit #########################################################################################
Type("glow") ui.Update(1)
UI:Configure({strings = {Back = "Zurueck", Search = "Suche", Open = "Oeffnen", ["1 setting"] = "1 Einstellung"}})
Check(Nav("Zurueck") and window.search.help:GetText() == "Suche" and window.title:GetText() == "Suche" and window.description:GetText() == "1 Einstellung"
	and results.actions[1]:GetText() == "Oeffnen", "translations that come late reach what is there already")
UI:Configure({strings = {Back = "Back", Search = "Search", Open = "Open", ["1 setting"] = "1 setting"}})
window:StopSearch()

-- ##### Changes from outside #########################################################################################
values["Child setting"] = false
window:RefreshPage()
Check(RowOf(child, view).control:GetValue() == false, "a refresh shows changes made elsewhere")
window:Hide() ui.Update(1)
values["Child setting"] = true
window:Show()
Check(RowOf(child, view).control:GetValue() == true, "opening the window does it by itself")
Check(window:OpenPage("nowhere") == false and window:OpenPage("first") and window:GetPage() == "first", "pages open by their id")
window:RebuildPage()
Check(asked.first == 2 and view.scroll:GetOffset() == 200, "a rebuilt page asks again and stays where it was")
window:OpenPage("tabs")
window:ForgetSections()
window:OpenPage("first")
Check(asked.first == 3, "a forgotten page asks again when it is opened")
window:ForgetSections()
window:RefreshPage()
Check(asked.first == 3, "the open one does not")
Check(not window:IsBusy(), "a window nobody touches is not busy")
window.search:Focus()
Check(window:IsBusy() and UI:HasFocus() and UI:HasFocus(window.frame) and not UI:HasFocus(host), "one with the keyboard is")
window.search:ClearFocus()
Check(not UI:HasFocus() and not window:IsBusy(), "until it is given back")
ui.Update(1)
Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))

-- ##### Closing with a question ######################################################################################
local guarded = Row("input", "Guarded", "old", {confirm = true})
local broken = Row("dropdown", "Broken", 1, {items = Boom})
local small = UI:CreateSettingsWindow({name = "UISmallTest", title = "Small", onSelect = function(id) if id == "bad" then error("bad page") end end,
	groups = {{pages = {}}, {pages = {{id = "g", title = "G", sections = {{rows = {guarded, broken}}}}, {id = "none", title = "None", children = {}}}}}})
small:Show()
Check(Errors() == 1 and small:IsShown() and small.frame:IsShown() and not small.pages.view.busy, "a broken setting does not keep the window from opening")
ui.Update(1)
RowOf(guarded, small.pages.view).control:Focus()
ui.Type("new")
Check(ui.Escape() and Dialog:IsShown() and Dialog.scrim:IsVisible() and small:IsShown(), "a question keeps the window open")
ui.Update(0.01)
ui.Escape()
ui.Update(0.01)
Check(not Dialog:IsShown() and small:IsShown() and RowOf(guarded, small.pages.view).control:GetText() == "old", "Escape answers it first")
Check(ui.Escape() and not small:IsShown(), "and then closes the window")
ui.Update(1)
small:Show()
ui.Update(1)
RowOf(guarded, small.pages.view).control:Focus()
ui.Type("new")
small.frame:Hide()
ui.Update(1)
Check(not Dialog:IsShown() and values.Guarded == "old" and not UI:HasEscape(small) and not UI:HasEscape(Dialog), "no question is left behind when the window was hidden from outside")
Errors()

-- ##### Describing the window anew ###################################################################################
small:Show()
ui.Update(1)
Check(Errors() == 1, "an opened window tries the broken setting again")
local function Item(name)
	for _, item in ipairs(small.navRows) do if item.frame:IsShown() and item.label:GetText() == name then return item end end
end
ui.Click(Item("None").frame)
Check(small:GetPage() == "none" and not Item("None").arrow:IsShown() and small.pages.view.empty:IsShown(), "a page with an empty list of pages is an empty page")
small:SetPages({{title = "Empty", pages = {}}, {title = "Full", pages = {{id = "new", title = "New", sections = {}}}}})
Check(small:GetPage() == "new" and small.title:GetText() == "New", "the first page there is replaces the one that is gone")
small:SetPages({{pages = {{id = "last", title = "Last", sections = {{rows = {a}}}}}}})
Check(RowOf(a, small.pages.view), "a page with a row")
small:SetPages({{title = "Empty", pages = {}}})
Check(small:GetPage() == nil and #small.pages.view.blocks == 0 and small.title:GetText() == "", "without any page nothing of the old one stays")
small:Hide()
small:SetPages({{pages = {{id = "bad", title = "Bad", sections = {}}}}})
ui.Update(1)
small:Show()
Check(small:IsShown() and small.frame:IsShown() and Errors() == 1, "nor does an error of the host keep the window closed")
small:Toggle()
Check(not small:IsShown(), "and it closes again")
ui.Update(1)

-- ##### Themes #######################################################################################################
window:OpenPage("tabs", "one")
local row = view.blocks[1].entries[1].row
local before = {row.frame:GetHeight(), row.frame:GetLeft() - window.content:GetLeft(), view.cards[1].color[1], row.control.frame:GetWidth()}
UI:SetTheme("TestLight")
-- Sizes are rounded to whole pixels.
Check(math.abs(row.frame:GetHeight() - 52) < 0.8 and math.abs(row.frame:GetLeft() - window.content:GetLeft() - 26) < 0.8, "the sizes of a page come from the theme")
Check(view.cards[1].color[1] ~= before[3] and row.control.frame:GetWidth() > before[4], "so do its colors and controls")
UI:SetTheme("Dark")
Check(Near(row.frame:GetHeight(), before[1]) and Near(row.frame:GetLeft() - window.content:GetLeft(), before[2]), "and everything comes back")

-- ##### Gallery ######################################################################################################
UI.Gallery:Toggle()
local gallery = UI.Gallery.window
for _, theme in ipairs({"Dark", "TestLight"}) do
	UI:SetTheme(theme)
	for _, record in ipairs(gallery.pages.order) do
		for _, entry in ipairs(record.page.tabs or {{}}) do
			gallery:OpenPage(record.page.id, entry.id)
			ui.Update(0.1)
			local lowest
			for _, block in ipairs(gallery.pages.view.blocks) do
				for _, item in ipairs(block.entries) do
					if item.row then
						Check(not lowest or item.row.frame:GetTop() <= lowest + 0.01, "rows of " .. tostring(record.page.id) .. " are in order")
						lowest = item.row.frame:GetTop()
						Check(item.row.frame:GetHeight() > 0, "and have a height")
					end
				end
			end
		end
	end
end
local start = os.clock()
gallery:OpenPage("general")
gallery:OpenPage("stress")
print(string.format("320 rows reopened in %.0f ms (offline)", (os.clock() - start) * 1000))
Check(#ui.errors == 0, "the gallery has no errors: " .. tostring(ui.errors[1]))

print("UI layout checks passed: " .. passed)
