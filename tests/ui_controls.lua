-- Run from the repository root with Lua 5.1. The toolkit files in ui/ are the real code; frames come from the fixture.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local function Near(a, b) return math.abs(a - b) < 0.01 end
local ui = dofile("tests/fixtures/ui_frames.lua")()
local UI = ui.Load().UI
local env = ui.env

-- What the callbacks reported, newest last.
local log = {}
local function Log(name) return function(...) log[#log + 1] = {name, ...} end end
local function Last(...)
	local entry, expected = log[#log], {...}
	log = {}
	if not entry or #entry ~= #expected then return false end
	for i, value in ipairs(expected) do if entry[i] ~= value then return false end end
	return true
end
local function Quiet() local quiet = #log == 0 log = {} return quiet end

local host = env.CreateFrame("Frame", nil, env.UIParent)
host:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 100, -100)
host:SetSize(800, 500)
local function Put(control, y)
	control.frame:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -(y or 0))
	return control
end

-- ##### Switch #######################################################################################################
local toggle = Put(UI:CreateToggle(host, {onChange = Log("toggle")}))
local offAt = toggle.knob:GetLeft()
toggle:SetValue(true)
Check(toggle:GetValue() and Quiet(), "a value given to a switch is no change of the player")
local onAt = toggle.knob:GetLeft()
Check(onAt > offAt and Near(onAt + toggle.knob:GetWidth() - toggle.frame:GetLeft(), toggle.frame:GetWidth() - (offAt - toggle.frame:GetLeft())), "the knob ends as far from one end as from the other")
ui.Click(toggle.frame)
Check(Last("toggle", false) and toggle.knob:GetLeft() == onAt, "a click switches and starts the slide")
ui.Update(0.05)
Check(toggle.knob:GetLeft() < onAt and toggle.knob:GetLeft() > offAt, "the knob slides")
toggle:SetValue(false)
Check(UI.Tween:IsPlaying(toggle), "being told the new value again does not cut the slide short")
ui.Update(1)
Check(toggle.knob:GetLeft() == offAt and not toggle.on:IsShown(), "the slide ends exactly")
toggle:SetEnabled(false)
ui.Click(toggle.frame)
Check(Quiet() and toggle.frame.alpha < 1, "a disabled switch does nothing")

-- ##### Text field ###################################################################################################
local input = Put(UI:CreateInput(host, {value = "old", help = "Hint", onChange = Log("typing"), onCommit = Log("commit")}))
Check(input.box:GetText() == "old" and not input.help:IsShown() and Quiet(), "a field starts with its value")
ui.Run(input.frame, "OnMouseDown", "LeftButton")
Check(input.box:HasFocus(), "a click beside the text focuses the field too")
ui.Type("new")
Check(Last("typing", "new") and input:GetValue() == "old", "typing is reported, but not kept yet")
input:SetValue("outside")
Check(input:GetText() == "new", "a refresh does not overwrite what the player types")
ui.Key("ESCAPE")
Check(input:GetText() == "outside" and not input.box:HasFocus() and Quiet(), "Escape brings back the current value and commits nothing")
input:Focus()
ui.Type("typed")
log = {}
ui.Key("ENTER")
Check(Last("commit", "typed") and input:GetValue() == "typed" and not input.box:HasFocus(), "Enter commits once")
input:Focus()
ui.Key("ENTER")
Check(Quiet(), "an unchanged text is not committed")
input:Focus()
ui.Type("")
log = {}
Check(input.help:IsShown(), "the hint shows in an empty field")
input.frame:Hide()
Check(Last("commit", "") and ui.Focus() == nil, "hiding a field gives the keyboard back and keeps the text")
input.frame:Show()
input:SetEnabled(false)
input:Focus()
Check(ui.Focus() == nil, "a disabled field takes no focus")

local number = Put(UI:CreateInput(host, {numeric = true, min = 0, max = 10, value = 5, onCommit = Log("number")}))
local function TypeNumber(text) number:Focus() ui.Type(text) ui.Key("ENTER") end
TypeNumber("7,5")
Check(Last("number", 7.5) and number:GetText() == "7.5", "a comma is a decimal point; the value is a number")
Check(UI:ParseNumber("1,000") == 1 and UI:ParseNumber("1,5") == 1.5, "and never separates thousands")
TypeNumber("99")
Check(Last("number", 10) and number:GetText() == "10", "a number is kept in its range")
TypeNumber("abc")
Check(Quiet() and number:GetText() == "10", "no number, no change")
TypeNumber("50")
Check(Quiet() and number:GetText() == "10", "a number that ends up the same is no change, but is shown right")
Check(UI:ParseNumber("-12.5 s") == -12.5 and UI:ParseNumber(".5") == 0.5 and UI:ParseNumber("3.") == 3 and UI:ParseNumber("x") == nil, "numbers with units")
Check(UI:FormatNumber(100) == "100" and UI:FormatNumber(0.1 + 0.2) == "0.3" and UI:FormatNumber(-0.00001) == "0", "numbers without noise")

-- ##### Clicking away ################################################################################################
local seen
local presser = Put(UI:CreateButton(host, {text = "Go", onClick = function() seen = number:GetValue() end}), 60)
number:Focus()
ui.Type("4")
ui.Press(number.box)
Check(number.box:HasFocus() and Quiet(), "a click into the text keeps the keyboard: the player selects something")
ui.Click(presser.frame)
Check(seen == 4 and Last("number", 4) and ui.Focus() == nil, "a click elsewhere keeps what was typed before the click arrives")
number:Focus(true)
ui.Fire("PLAYER_REGEN_DISABLED")
Check(ui.Focus() == nil, "a field nobody clicked gives the keyboard back when a fight begins")
ui.Click(number.frame)
ui.Fire("PLAYER_REGEN_DISABLED")
Check(number.box:HasFocus(), "one the player clicked keeps it")
number:Focus(true)
ui.Fire("PLAYER_REGEN_DISABLED")
Check(number.box:HasFocus(), "also when it is focused again")
number:ClearFocus()

-- ##### Text area ####################################################################################################
local area = Put(UI:CreateTextArea(host, {height = 60, value = "one", onCommit = Log("area")}))
local around = UI:CreateScroll(host)
area.frame:SetParent(around.child)
area:Style() -- the fixture does not tell an area its size when it is placed
Check(area.scroll:GetRange() == 0, "a short text does not scroll")
Check(ui.Wheel(area.box, -1) == around.frame, "and leaves the wheel to the page")
area:SetValue(string.rep("line\n", 30))
Check(area.scroll:GetRange() > 0 and Quiet(), "a long one does")
Check(ui.Wheel(area.box, -1) == area.scroll.frame, "with the wheel")
area.frame:SetParent(host)
area:Focus()
ui.Press(area.scroll.thumb)
Check(area.box:HasFocus(), "its scroll bar does not end the typing")
ui.Type("two\nlines")
Check(area.scroll:GetRange() == 0, "the area follows the text")
ui.Key("ESCAPE")
Check(Last("area", "two\nlines"), "leaving the area keeps the text")
local locked = Put(UI:CreateTextArea(host, {value = "fixed", readOnly = true, onCommit = Log("locked"), onChange = Log("locked")}))
locked:SelectAll()
Check(locked.box:HasFocus() and locked.box.highlight[2] == -1, "select all")
ui.Type("changed")
Check(locked:GetText() == "fixed", "a read-only text cannot be changed")
ui.Key("ESCAPE")
Check(Quiet(), "and reports nothing")

-- ##### Slider #######################################################################################################
local slider = Put(UI:CreateSlider(host, {min = 0, max = 1, step = 0.1, value = 0.5, onChange = Log("change"), onCommit = Log("done")}))
local function CursorAt(control, share)
	local zone = control.zone
	local half = control.thumb:GetWidth() / 2
	ui.cursor = {(zone:GetLeft() + half + share * (zone:GetWidth() - 2 * half)) * zone:GetEffectiveScale(), 0}
end
Check(slider.field:GetText() == "0.5", "the field shows the value with the decimals of the step")
ui.mouseDown = true
CursorAt(slider, 0.31)
ui.Run(slider.zone, "OnMouseDown", "LeftButton")
Check(Last("change", 0.3), "a click on the track jumps to the nearest step, without float noise")
CursorAt(slider, 0.33)
ui.Update(0.01)
Check(Quiet(), "moving within a step changes nothing")
CursorAt(slider, 0.7)
ui.Update(0.01)
Check(Last("change", 0.7) and slider.field:GetText() == "0.7", "dragging changes the value and the field")
slider:SetValue(0.2)
Check(slider:GetValue() == 0.7, "a refresh does not pull the thumb from under the pointer")
CursorAt(slider, 5)
ui.Update(0.01)
Check(Last("change", 1), "the end is the end")
ui.mouseDown = false
ui.Update(0.01)
Check(Last("done", 1) and not slider.dragging, "released outside the game still commits")
ui.mouseDown = true
CursorAt(slider, 1)
ui.Run(slider.zone, "OnMouseDown", "LeftButton")
ui.mouseDown = false
ui.Run(slider.zone, "OnMouseUp", "LeftButton")
Check(Quiet(), "a click that changes nothing commits nothing")
slider:SetValue(0.5)
local function Grab(offset)
	local zone, thumb = slider.zone, slider.thumb
	ui.cursor = {(thumb:GetLeft() + thumb:GetWidth() / 2 + offset) * zone:GetEffectiveScale(), 0}
	ui.mouseDown = true
	ui.Run(zone, "OnMouseDown", "LeftButton")
	ui.Update(0.01)
end
Grab(5)
Check(Quiet() and slider:GetValue() == 0.5, "taking the thumb beside its middle changes nothing")
ui.cursor[1] = ui.cursor[1] + 0.2 * (slider.zone:GetWidth() - slider.thumb:GetWidth()) * slider.zone:GetEffectiveScale()
ui.Update(0.01)
Check(Last("change", 0.7), "and it moves as far as the pointer")
ui.mouseDown = false
ui.Update(0.01)
slider:SetValue(0.123)
Grab(-3)
ui.mouseDown = false
ui.Update(0.01)
Check(slider:GetValue() == 0.123, "a value between steps survives being touched")
slider:SetValue(1)
log = {}
slider.field:Focus()
ui.Type("0.44")
ui.Key("ENTER")
Check(log[1][1] == "change" and log[1][2] == 0.4 and Last("done", 0.4), "a typed number is rounded to a step, changed and committed")
slider.field:Focus()
ui.Type("5")
ui.Key("ENTER")
Check(Last("done", 1), "a typed number stays in the range")
Check(slider.zone.scripts.OnMouseWheel == nil and slider.frame.scripts.OnMouseWheel == nil, "the wheel belongs to the page")
slider:SetValue(0.123)
Check(slider:GetValue() == 0.123 and slider.field:GetText() == "0.123" and Quiet(), "a value between steps is shown as it is")
slider:SetEnabled(false)
ui.Run(slider.zone, "OnMouseDown", "LeftButton")
Check(Quiet() and not slider.dragging, "a disabled slider does nothing")

local percent = Put(UI:CreateSlider(host, {min = 0, max = 1, step = 0.01, value = 0.75, percent = true, onCommit = Log("percent")}))
Check(percent.field:GetText() == "75%", "percent")
percent.field:Focus()
ui.Type("29")
ui.Key("ENTER")
Check(Last("percent", 0.29) and percent.field:GetText() == "29%", "a percentage is typed as it is shown")
local wide = Put(UI:CreateSlider(host, {min = -100, max = 100, step = 1, bigMin = -1000, bigMax = 1000, value = 0, onCommit = Log("wide")}))
wide.field:Focus()
ui.Type("640")
ui.Key("ENTER")
Check(Last("wide", 640) and Near(wide.thumb:GetRight(), wide.zone:GetRight()), "a typed number may leave the track's range")
wide.field:Focus()
ui.Type("5000")
ui.Key("ENTER")
Check(Last("wide", 1000), "but not the big range")
local uneven = UI:CreateSlider(host, {min = 0, max = 1, step = 0.3, value = 0})
Check(uneven:Round(0.96) == 0.9 and uneven:Round(1) == 1, "the end of an uneven range can be reached")
local coarse = UI:CreateSlider(host, {min = 0, max = 100, step = 1, dragStep = 5, value = 0})
Check(coarse:Round(13) == 15 and coarse:Round(13, true) == 13, "the thumb may move in larger steps than a typed value")
local unit = UI:CreateSlider(host, {min = 0, max = 10, step = 0.5, value = 2.5, format = "%.1f s"})
Check(unit.field:GetText() == "2.5 s", "a format with a unit")

-- ##### Menu and dropdown ############################################################################################
local Menu = UI.Menu
local simple = {{value = "a", text = "Alpha"}, {value = "b", text = "Beta"}, {header = true, text = "More"}, {value = "c", text = "Gamma", disabled = true}, "plain"}
local dropdown = Put(UI:CreateDropdown(host, {items = simple, value = "a", onChange = Log("pick")}))
local function Row(text)
	for _, row in ipairs(Menu.rows) do
		if row.frame:IsVisible() and row.label:GetText() == text then return row end
	end
end
Check(dropdown.label:GetText() == "Alpha", "a dropdown shows the text of its value")
dropdown:SetValue("gone")
Check(dropdown.label:GetText() == "gone" and Quiet(), "a value the list does not have is still named")
dropdown:SetValue(nil)
Check(dropdown.label:GetText() == "None", "nothing chosen")
dropdown:SetValue("a")
ui.Click(dropdown.frame)
Check(Menu:IsOpen(dropdown.frame) and Row("Alpha").check:IsShown() and not Row("Beta").check:IsShown(), "the open menu marks the chosen entry")
Check(not Menu.filter.frame:IsShown() and ui.Focus() == nil, "a short list has no filter")
Check(Menu.frame:GetTop() < dropdown.frame:GetBottom() and Menu.frame:GetWidth() >= dropdown.frame:GetWidth(), "the menu opens below, at least as wide")
Check(Near(Menu.frame:GetEffectiveScale(), dropdown.frame:GetEffectiveScale()), "at the scale of what opened it")
ui.Click(Row("More").frame)
ui.Click(Row("Gamma").frame)
Check(Menu:IsOpen() and Quiet(), "headers and disabled entries cannot be chosen")
ui.Click(Row("Beta").frame)
Check(Last("pick", "b") and not Menu:IsOpen() and dropdown.label:GetText() == "Beta", "choosing closes the menu")
ui.Click(dropdown.frame)
ui.Click(Row("Beta").frame)
Check(Quiet(), "choosing the same again is no change")
ui.Click(dropdown.frame)
ui.Click(Row("plain").frame)
Check(Last("pick", "plain"), "a plain value stands for itself")
ui.Click(dropdown.frame)
ui.Run(Menu.catcher, "OnMouseDown", "LeftButton")
Check(not Menu:IsOpen() and Quiet(), "a click elsewhere only closes the menu")
UI:PushEscape("window", Log("window"))
ui.Click(dropdown.frame)
Check(ui.Escape() and not Menu:IsOpen() and Quiet(), "Escape closes the menu, not the window under it")
ui.Update(0.01)
Check(ui.Escape() and Last("window"), "then the window")
ui.Click(dropdown.frame)
host:Hide()
ui.Update(0.01)
Check(not Menu:IsOpen(), "the menu closes when its dropdown hides")
host:Show()
ui.Click(dropdown.frame)
dropdown:SetEnabled(false)
Check(not Menu:IsOpen(), "or is disabled")
ui.Click(dropdown.frame)
Check(not Menu:IsOpen(), "and does not open again")

-- A long list.
local many = {}
for i = 1, 1000 do many[i] = {value = i, text = "Entry " .. i} end
local long = Put(UI:CreateDropdown(host, {items = function() return many end, value = 500, onChange = Log("long")}))
local framesBefore = #ui.frames
ui.Click(long.frame)
Check(#ui.frames - framesBefore < 40, "a thousand entries need only the frames in view")
Check(Row("Entry 500") and Row("Entry 500").check:IsShown(), "a long list opens at the chosen entry")
Check(Near(Menu.scroll:GetOffset() % Menu.itemHeight, 0), "with whole rows")
Check(Menu.filter.box:HasFocus(), "and is ready to be filtered")
ui.Run(Menu.scroll.frame, "OnMouseWheel", -1)
ui.Update(1)
Check(Row("Entry 505"), "scrolling draws the next entries")
ui.Type("  ENTRY 99 ")
Check(#Menu.shown == 11 and Menu.shown[1].value == 99 and Row("Entry 990"), "the filter ignores case and spaces around the text")
ui.Key("DOWN")
ui.Key("DOWN")
ui.Key("UP")
ui.Key("ENTER")
Check(Last("long", 990) and not Menu:IsOpen(), "arrow keys and Enter choose")
ui.Click(long.frame)
Check(#Menu.shown == 1000, "the next opening starts unfiltered")
ui.Type("nothing like it")
Check(Menu.empty:IsShown() and #Menu.shown == 0, "an empty result says so")
ui.Key("ENTER")
Check(Quiet() and Menu:IsOpen() and Menu.filter.box:HasFocus(), "and Enter chooses nothing")
ui.Key("ESCAPE")
Check(not Menu:IsOpen() and ui.Focus() == nil, "Escape in the filter closes the menu")
ui.Click(long.frame)
ui.Fire("PLAYER_REGEN_DISABLED")
Check(ui.Focus() == nil and Menu:IsOpen(), "the filter took the keyboard by itself and gives it back when a fight begins")
ui.Click(Menu.filter.frame)
ui.Fire("PLAYER_REGEN_DISABLED")
Check(Menu.filter.box:HasFocus(), "but not when the player clicked it")
ui.Type("Entry 7", true)
Menu:Close()
ui.FlushText()
Check(#ui.errors == 0, "a text the client reports after the menu closed does no harm")
ui.combat = true
ui.Click(long.frame)
Check(ui.Focus() == nil and Menu:IsOpen(), "in combat the filter does not take the keyboard")
ui.combat = false
Menu:Close()

-- Another list starts at its own place, not at the one of the last list.
local unchosen = Put(UI:CreateDropdown(host, {items = many}))
ui.Click(long.frame)
ui.Run(Menu.scroll.frame, "OnMouseWheel", -1)
Menu:Close()
ui.Click(unchosen.frame)
ui.Update(1)
Check(Menu.scroll:GetOffset() == 0 and Row("Entry 1"), "a list without a chosen entry opens at its top")
Menu:Close()
local names = Put(UI:CreateDropdown(host, {items = {"\197\187\195\179\197\130ty", "Red", {value = 5, text = 55}}, filter = true}))
ui.Click(names.frame)
ui.Type("zolty")
Check(#Menu.shown == 1, "the filter ignores accents")
ui.Type("\197\188\195\179\197\130")
Check(#Menu.shown == 1, "and their case")
ui.Type("55")
Check(#Menu.shown == 1, "and finds a text that is a number")
Menu:Close()

-- Opening a menu takes the keyboard from a field, which can change everything.
local victim = Put(UI:CreateDropdown(host, {items = many}), 80)
local meddler = Put(UI:CreateInput(host, {value = "", onCommit = function() victim.frame:Hide() end}), 120)
meddler:Focus()
ui.Type("x")
victim:onClick()
Check(not Menu:IsOpen() and ui.Focus() == nil, "a dropdown that went away does not open")
victim.frame:Show()
local stranger = env.CreateFrame("EditBox", nil, host)
stranger:SetScript("OnEditFocusLost", function() Menu:Close() end)
stranger:SetFocus()
victim:onClick()
Check(not Menu:IsOpen() and ui.Focus() == nil, "a menu closed while it takes the keyboard does not keep it")
local failing = Put(UI:CreateDropdown(host, {items = {}}))
failing.items = function() error("no list") end
ui.Click(failing.frame)
Check(#ui.errors == 1 and ui.errors[1]:find("no list") and not Menu:IsOpen(), "a list that fails opens nothing")
ui.errors[1] = nil
ui.Click(victim.frame)
Check(Menu:IsOpen(victim.frame), "and does not get in the way of the next menu")
Menu:Close()

-- At the bottom of the screen.
local low = UI:CreateDropdown(host, {items = many, value = 1})
low.frame:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 10, 10)
ui.Click(low.frame)
Check(Menu.frame:GetBottom() > low.frame:GetTop() and Menu.frame:GetTop() <= env.UIParent:GetHeight(), "without room below the menu opens above")
Menu:Close()

-- Several choices.
local chosen = {a = true}
local multi = Put(UI:CreateDropdown(host, {items = simple, multi = true, value = chosen, onChange = Log("multi")}))
ui.Click(multi.frame)
ui.Click(Row("Beta").frame)
Check(Last("multi", "b", true) and Menu:IsOpen() and Row("Beta").check:IsShown() and multi.label:GetText() == "Alpha, Beta", "several choices keep the menu open")
ui.Click(Row("Alpha").frame)
Check(Last("multi", "a", false) and multi.label:GetText() == "Beta" and chosen.a and not chosen.b, "a choice can be taken back; the host's table is left alone")
Menu:Close()
local picks = Put(UI:CreateDropdown(host, {items = many, multi = true, onChange = Log("picks")}))
ui.Click(picks.frame)
ui.Type("Entry 99")
ui.Click(Row("Entry 99").frame)
Check(Last("picks", 99, true) and Menu.filter.box:HasFocus() and #Menu.shown == 11, "choosing one of several keeps the filter and its keyboard")
Menu:Close()

-- Fonts and textures.
local role = UI:CreateText(host, "Input").font
local fonts = Put(UI:CreateDropdown(host, {items = {{value = 1, text = "One", font = "one.ttf"}, {value = 2, text = "Two", texture = "two.tga"}}, value = 1}))
Check(fonts.label.font.file == "one.ttf", "a font entry is shown in its font")
fonts:SetValue(2)
Check(fonts.label.font == role and fonts.preview:GetTexture() == "two.tga", "the next value takes nothing of the last one along")
ui.Click(fonts.frame)
Check(Row("One").label.font.file == "one.ttf" and Row("Two").preview:IsShown() and not Row("One").preview:IsShown(), "so do the entries of the menu")
Menu:Close()

-- ##### Color ########################################################################################################
local swatch = Put(UI:CreateSwatch(host, {value = {r = 0.2, g = 0.4, b = 0.6, a = 0.5}, hasAlpha = true, onChange = Log("color")}))
ui.Click(swatch.frame)
Check(env.ColorPickerFrame:IsShown() and Quiet(), "opening the picker is no change")
ui.PickColor(1, 0, 0, 0.25)
Check(Last("color", 1, 0, 0, 0.25), "the color changes while the player looks for it")
env.UIParent:Hide()
env.UIParent:Show()
ui.PickColor(1, 1, 0, 0.25)
Check(Last("color", 1, 1, 0, 0.25), "hiding the whole UI for a moment does not cut the picker off")
ui.CancelColor()
Check(Last("color", 0.2, 0.4, 0.6, 0.5) and swatch:GetValue()[4] == 0.5, "Cancel brings the old color back")
ui.Click(swatch.frame)
ui.PickColor(0, 1, 0, 1)
ui.Update(0.01)
Check(ui.Escape() and not env.ColorPickerFrame:IsShown() and Last("color", 0.2, 0.4, 0.6, 0.5), "so does Escape")
ui.Update(0.01)
Check(not ui.Escape(), "which is free again afterwards")
local solid = Put(UI:CreateSwatch(host, {value = {0, 0, 0, 0.3}, onChange = Log("solid")}))
Check(solid:GetValue()[4] == 1, "without transparency a color is solid")
ui.Click(swatch.frame)
local first = env.ColorPickerFrame.info
ui.Click(solid.frame)
log = {}
first.swatchFunc()
Check(Quiet(), "a swatch the picker has left changes no more")
ui.PickColor(1, 1, 1, 0.2)
Check(Last("solid", 1, 1, 1, 1), "the picker belongs to the last one")
ui.AcceptColor()
ui.Update(0.01)
Check(not ui.Escape() and Quiet() and solid:GetValue()[1] == 1, "OK keeps the color and leaves nothing for Escape")
for _, keyboard in ipairs({false, true}) do
	-- Without the keyboard the client hides the picker and the toolkit's frame in one go; with it the picker cancels by itself.
	ui.pickerKeyboard = keyboard
	UI:PushEscape("below", Log("below"))
	ui.Click(swatch.frame)
	ui.PickColor(0, 1, 0, 1)
	log = {}
	Check(ui.Escape() and Last("color", 0.2, 0.4, 0.6, 0.5) and not env.ColorPickerFrame:IsShown(), "Escape in the picker brings the old color back")
	ui.Update(0.01)
	Check(Quiet() and ui.Escape() and Last("below"), "and closes nothing below, which is left for the next Escape")
	ui.Update(0.01)
end
ui.pickerKeyboard = false
ui.Click(swatch.frame)
ui.PickColor(0, 1, 0, 1)
ui.AcceptColor()
ui.Update(0.01)
log = {}
Check(not ui.Escape() and Quiet() and swatch:GetValue()[2] == 1, "an Escape after OK does not undo it")
ui.Click(swatch.frame)
Check(swatch.picking, "a swatch knows that the player is looking for a color")
swatch:SetEnabled(false)
Check(not env.ColorPickerFrame:IsShown() and not swatch.picking, "disabling a swatch closes its picker")
env.ColorPickerFrame.info.swatchFunc()
env.ColorPickerFrame.info.cancelFunc()
Check(Quiet() and not ui.Escape(), "which cannot reach it any more")
swatch:SetEnabled(true)

-- ##### Tabs #########################################################################################################
local tabs = UI:CreateTabs(host, {tabs = {{id = "x", text = "First"}, {id = "y", text = "The second"}}, onSelect = Log("tab")})
tabs.frame:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
tabs.frame:SetWidth(400)
Check(tabs:GetValue() == "x" and Near(tabs.marker:GetWidth(), tabs.buttons[1].label:GetWidth()) and Quiet(), "the first tab is chosen, the marker is as wide as its text")
local markerAt = tabs.marker:GetLeft()
ui.Click(tabs.buttons[2].frame)
ui.Update(0.05)
Check(Last("tab", "y") and tabs.marker:GetLeft() > markerAt and tabs.marker:GetLeft() < tabs.buttons[2].label:GetLeft(), "the marker glides")
ui.Update(1)
Check(Near(tabs.marker:GetLeft(), tabs.buttons[2].label:GetLeft()) and Near(tabs.marker:GetWidth(), tabs.buttons[2].label:GetWidth()), "to its tab")
ui.Click(tabs.buttons[2].frame)
Check(Quiet(), "the chosen tab does nothing more")
tabs:SetTabs({{id = "y", text = "Kept"}, {id = "z", text = "New"}, {id = "w", text = "More"}})
Check(tabs:GetValue() == "y", "a tab that is still there stays chosen")
tabs:SetTabs({{id = "z", text = "New"}})
Check(tabs:GetValue() == "z" and not tabs.buttons[2].frame:IsShown() and Quiet(), "else the first one")
local list = {}
for i = 1, 8 do list[i] = {id = i, text = i == 3 and "A much longer name than the others have" or "Tab " .. i} end
tabs:SetTabs(list)
Check(tabs.buttons[8].label:GetRight() <= tabs.frame:GetRight() + 0.01, "too many tabs stay inside")
Check(Near(tabs.buttons[1].label:GetWidth(), tabs.buttons[1].label:GetUnboundedStringWidth()) and tabs.buttons[3].label:GetWidth() < tabs.buttons[3].label:GetUnboundedStringWidth(), "only the longest text is cut")
tabs:SetEnabled(false)
ui.Click(tabs.buttons[2].frame)
Check(Quiet(), "disabled tabs do nothing")

local window = UI:CreateWindow({name = "UIControlsWindow", title = "Test", nav = {{items = {{id = 1, text = "Page"}}}}, onHide = Log("closed")})
window:Show()
ui.Update(1)
local contentTop = window.content:GetTop()
window:SetTabs({{id = 1, text = "One"}, {id = 2, text = "Two"}}, 2, Log("page tab"))
Check(window.tabs:GetValue() == 2 and window.content:GetTop() < contentTop and Near(window.tabs.frame:GetWidth(), window.tabsHost:GetWidth()), "tabs under the header")
ui.Click(window.tabs.buttons[1].frame)
Check(Last("page tab", 1), "report to the window's owner")
window:SetTabs({{id = 7, text = "Seven"}, {id = 1, text = "One"}}, nil, Log("other"))
Check(window.tabs:GetValue() == 7, "another page's tabs start at the first one")
window:SetTabs(nil)
Check(Near(window.content:GetTop(), contentTop), "without tabs the content gets the room back")

-- ##### Dialog #######################################################################################################
local Dialog = UI.Dialog
local function Ask(options) options.onCancel = Log("cancel") UI:ShowDialog(window, options) end
Ask({title = "Sure?", text = string.rep("A long explanation. ", 10), buttons = {{text = "No", onClick = Log("no")}, {text = "Yes", style = "Primary", onClick = Log("yes")}}})
Check(Dialog:IsShown() and Dialog.scrim:IsVisible() and Near(Dialog.scrim:GetWidth(), window.frame:GetWidth()), "a dialog covers its window")
Check(Dialog.text:GetTop() < Dialog.title:GetBottom() and Dialog.buttons[1].frame:GetTop() < Dialog.text:GetBottom()
	and Dialog.buttons[1].frame:GetRight() < Dialog.buttons[2].frame:GetLeft() and Dialog.buttons[1].frame:GetBottom() > Dialog.frame:GetBottom(), "its parts do not overlap")
ui.Click(Dialog.buttons[2].frame)
Check(Last("yes") and not Dialog:IsShown(), "a button answers and closes it")
Ask({title = "Again?"})
Check(Dialog.buttons[1]:GetText() == "OK" and not Dialog.buttons[2].frame:IsShown() and not Dialog.text:IsShown(), "nothing of the last dialog is left")
Check(ui.Escape() and Last("cancel") and window:IsShown(), "Escape cancels the dialog, not the window")
ui.Update(0.01)
Ask({title = "Name", input = {value = "start"}, buttons = {{text = "Cancel"}, {text = "Create", style = "Primary", onClick = function(text) Log("name")(text) if text == "" then return false end end}}})
Check(Dialog.input.box:HasFocus() and Dialog.input:GetText() == "start", "a dialog with a field is ready to type")
ui.Type("")
ui.Key("ENTER")
Check(Last("name", "") and Dialog:IsShown() and Dialog.input.box:HasFocus(), "a refused text keeps the dialog open")
ui.Type("Raid")
ui.Key("ENTER")
Check(Last("name", "Raid") and not Dialog:IsShown() and ui.Focus() == nil, "Enter presses the primary button")
Ask({title = "Name", input = {}})
ui.Key("ESCAPE")
Check(Last("cancel") and not Dialog:IsShown(), "Escape in the field cancels")
ui.Update(0.01)
Ask({title = "Copy", area = {value = ("long "):rep(500)}, buttons = {{text = "Done", onClick = Log("done")}}})
local area = Dialog.area
Check(area.box:HasFocus() and area.box.highlight[2] == -1 and area:GetText() == ("long "):rep(500), "a long text is selected, ready to be copied")
Check(area.frame:GetTop() < Dialog.title:GetBottom() and area.frame:GetBottom() > Dialog.buttons[1].frame:GetTop()
	and Near(area.frame:GetLeft() - Dialog.frame:GetLeft(), Dialog.frame:GetRight() - area.frame:GetRight()), "between the title and the buttons")
ui.Type("x")
Check(area:GetText() == ("long "):rep(500), "it cannot be changed")
area.box.highlight = nil
ui.Click(area.box)
Check(area.box.highlight ~= nil, "a click selects it again")
ui.Key("ESCAPE")
Check(Last("cancel") and not Dialog:IsShown() and ui.Focus() == nil, "Escape closes it")
Ask({title = "Next"})
Check(not area.frame:IsShown(), "the next dialog has no such area")
UI:HideDialog()
Ask({title = "First", buttons = {{text = "Next", onClick = function() UI:ShowDialog(window, {title = "Second"}) end}}})
ui.Click(Dialog.buttons[1].frame)
Check(Dialog:IsShown() and Dialog.title:GetText() == "Second" and Quiet(), "a dialog can lead to another one")
UI:HideDialog()
Ask({title = "Open"})
env.UIParent:Hide()
env.UIParent:Show()
Check(Dialog:IsShown() and Quiet(), "hiding the whole UI is no answer")
window:Hide()
ui.Update(1)
Check(not Dialog:IsShown() and #log == 2 and log[1][1] == "cancel" and log[2][1] == "closed", "closing the window is")
Ask({title = "Too late"})
Check(not Dialog:IsShown() and Last("cancel"), "a closed window cannot ask: that counts as cancelled")
window:Show()
ui.Update(1)
Ask({title = "Fading"})
log = {}
window:Hide()
Check(not Dialog:IsShown() and log[1][1] == "cancel", "the question ends as soon as the window begins to close")
ui.Update(0.01)
Ask({title = "Fading"})
Check(not Dialog:IsShown(), "and a window that fades out asks nothing new")
window:Show()
ui.Update(1)
Check(ui.Escape() and not window:IsShown(), "reopened during the fade, Escape closes the window")
ui.Update(1)
log = {}
ui.Update(0.01)
Check(not ui.Escape(), "and leaves nothing for Escape")

-- Every fill and edge of a theme may be turned off.
local rows = {}
for i, kind in ipairs({"toggle", "slider", "input", "textarea", "dropdown", "color"}) do
	rows[i] = {kind = kind, name = kind, get = function() return kind == "toggle" or (kind == "slider" and 0.5) or (kind == "color" and {1, 1, 1}) or "x" end, set = function() end}
end
rows[#rows + 1] = {kind = "buttons", buttons = {{text = "One"}, {text = "Two", style = "Primary"}, {text = "Three", style = "Danger"}, {text = "Four", style = "Link"}}}
local plain = UI:CreateSettingsWindow({name = "UIPlainWindow", title = "Plain", icon = "icon.tga", groups = {{title = "G", pages = {
	{id = "p", title = "P", sections = {{title = "S", rows = rows}}}, {id = "q", title = "Q", children = {{id = "r", title = "R", sections = {}}}}}}}})
plain:Show()
ui.Update(1)
local function TurnOff(tokens, path)
	local data = {Parent = "Dark"}
	local at, found = data, false
	for _, name in ipairs(path) do at[name] = {} at = at[name] end
	for key, value in pairs(tokens) do
		if type(value) == "string" or (type(value) == "table" and (value[1] or (value.Color and not value.HoverColor))) then
			if key ~= "Font" and key ~= "HoverFont" then at[key], found = false, true end
		elseif type(value) == "table" then
			path[#path + 1] = key
			TurnOff(value, path)
			path[#path] = nil
		end
	end
	if not found then return end
	UI:RegisterTheme("Without", data)
	UI:SetTheme("Without")
	Check(#ui.errors == 0, "the fills of " .. table.concat(path, ".") .. " can be turned off: " .. tostring(ui.errors[1]))
end
for _, group in ipairs({"Window", "Page", "Controls"}) do TurnOff(UI:Token(group), {group}) end
UI:SetTheme("Dark")
plain:Hide()
ui.Update(1)

-- ##### Gallery ######################################################################################################
UI.Gallery:SetMedia({fonts = function() return {{value = "F", text = "F", font = "f.ttf"}} end, textures = function() return {{value = "T", text = "T", texture = "t.tga"}} end})
UI.Gallery:Toggle()
for _, row in ipairs(UI.Gallery.window.navRows) do
	ui.Click(row.frame)
	ui.Update(1)
end
UI:RegisterTheme("Big", {Parent = "Dark", Controls = {Dropdown = {Height = 40}, Toggle = {Width = 60, Height = 30}, Input = {Height = 40}}, Fonts = {Input = {Size = 20}}})
local usualHeight = fonts.frame:GetHeight()
UI:SetTheme("Big")
Check(fonts.frame:GetHeight() > usualHeight * 1.4 and input.frame:GetHeight() > usualHeight * 1.4, "controls follow a new theme")
UI:SetTheme("Dark")

Check(#ui.errors == 0, "no errors anywhere: " .. tostring(ui.errors[1]))

print("UI control checks passed: " .. passed)
