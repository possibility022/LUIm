-- Run from the repository root with Lua 5.1. The toolkit files in ui/ are the real code; frames come from the fixture.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Fixture = dofile("tests/fixtures/ui_frames.lua")

local function ReadFile(path)
	local file = io.open(path, "rb")
	if not file then return end
	local content = file:read("*a")
	file:close()
	return content
end
local function Near(a, b) return math.abs(a - b) < 0.01 end
local function Whole(value) return Near(value, math.floor(value + 0.5)) end

-- ##### The toolkit stands on its own ################################################################################
local ui = Fixture()
for _, path in ipairs(ui.Files()) do
	local source = ReadFile(path)
	Check(source, path .. " is listed in ui.xml and exists")
	for _, name in ipairs({"LUI", "LibStub", "Ace%u", "AceGUI", "SavedVariables"}) do
		Check(not source:find("%f[%w_]" .. name), path .. " must not mention " .. name .. ": the toolkit is host-independent")
	end
end
local toc = ReadFile("LUIm.toc")
Check(toc:find("\nui\\ui%.xml\r?\n"), "the TOC loads the toolkit")
Check(toc:find("ui\\ui.xml", 1, true) < toc:find("core\\bridge.lua", 1, true), "the bridge loads after the toolkit")
Check(ReadFile("core/bridge.lua"), "the bridge exists")

local before = {}
for key in pairs(ui.env) do before[key] = true end
local UI = ui.Load().UI
for key in pairs(ui.env) do
	Check(before[key] or tostring(key):find("^TestAddonUI"), "the toolkit leaks the global " .. tostring(key))
end
for icon in ReadFile("ui/gallery.lua"):gmatch('UI:Icon%("(%w+)"%)') do Check(ReadFile("ui/media/" .. icon .. ".png"), "icon " .. icon) end
for _, icon in ipairs({"close", "chevron", "check", "search", "back"}) do Check(ReadFile("ui/media/" .. icon .. ".png"), "icon " .. icon) end

-- ##### Themes #######################################################################################################
local function Color(...) return table.concat({UI:Color(...)}, ",") end
UI:RegisterTheme("Child", {Parent = "Dark", Palette = {Surface = {0.5, 0.4, 0.3, 1}}, Window = {Wash = false}, Controls = {Button = {Height = 40}}})
local originalHeight = UI:Token("Controls", "Button", "Height")
UI:SetTheme("Child")
Check(Color("Surface") == "0.5,0.4,0.3,1", "a child theme changes a color")
Check(UI:Token("Controls", "Button", "Height") == 40, "a child theme changes a size")
Check(UI:Token("Controls", "Button", "Pad") == 16, "what a child does not mention comes from the parent")
Check(UI:Token("Window", "Wash") == false, "false turns a part off")
UI:SetTheme("Dark")
Check(UI:Token("Controls", "Button", "Height") == originalHeight, "resolving a child leaves the parent alone")
UI:RegisterTheme("LoopA", {Parent = "LoopB"})
UI:RegisterTheme("LoopB", {Parent = "LoopA"})
Check(not pcall(UI.SetTheme, UI, "LoopA"), "a theme that inherits from itself is refused")
Check(UI:GetTheme() == "Dark" and UI:Token("Window", "Width") == 1000, "a refused theme leaves the current one in use")
Check(not pcall(UI.Token, UI, "Controls", "Missing"), "an unknown token is an error")
local function Refused(data, ...)
	UI:RegisterTheme("Wrong", data)
	local ok, err = pcall(UI.SetTheme, UI, "Wrong")
	Check(not ok and UI:GetTheme() == "Dark" and UI:Token("Window", "Width") == 1000, "a theme with mistakes is refused, the old one stays")
	for _, part in ipairs({...}) do Check(err:find(part, 1, true), "the error names " .. part .. ": " .. err) end
end
Refused({Palette = {Accent = {1, 1, 1}}, Fonts = {}}, "Controls is missing", "Fonts.Body is missing", "more")
Refused({Parent = "Dark", Controls = {Toggle = {Width = "wide"}}}, "Controls.Toggle.Width is not a number")
Refused({Parent = "Dark", Controls = {Toggle = {On = "Pink"}}}, 'Controls.Toggle.On names the color "Pink"')
Refused({Parent = "Dark", Controls = {Toggle = {Edge = "Accent"}}}, "Controls.Toggle.Edge has to be a table")
Refused({Parent = "Dark", Controls = {Button = {Plain = {Font = "Fancy"}}}}, 'names the font role "Fancy"')
Refused({Parent = "Dark", Controls = {Toggle = false}}, "Controls.Toggle is not a table")
Refused({Parent = "Dark", Fonts = {Label = {Color = false}}, Palette = {Line = false}}, "Fonts.Label.Color is not a color", "Palette.Line is not a color")
UI:RegisterTheme("Alone", {
	Palette = UI:Token("Palette"), Fonts = UI:Token("Fonts"), Time = UI:Token("Time"), Window = UI:Token("Window"),
	Page = UI:Token("Page"), Controls = UI:Token("Controls"),
})
UI:SetTheme("Alone")
Check(UI:GetTheme() == "Alone", "a theme without a parent that has everything can be used")
Check(not pcall(UI.RegisterTheme, UI, "Alone", {}) and UI:GetTheme() == "Alone" and pcall(UI.SetTheme, UI, "Alone"), "the theme in use cannot be replaced by a broken one")
UI:SetTheme("Dark")

Check(select(4, UI:Color({Color = "Text", Alpha = 0.3})) == 0.3, "a fill has its own alpha")
Check(select(4, UI:Color({Color = "Text", Alpha = 0.3}, 0.7)) == 0.7, "a given alpha wins")
UI:SetAccent(1, 1, 1)
Check(Color("Accent") == "1,1,1,1", "the host sets the accent")
Check(Color("OnAccent") == Color("Dark"), "marks on a bright accent are dark")
UI:SetAccent(0.3, 0.1, 0.4)
Check(Color("OnAccent") == Color("Light"), "marks on a dark accent are light")

-- ##### Restyling ####################################################################################################
local styled = {}
local broken = {Style = function() error("broken widget") end}
local late = UI:Register({Style = function() styled[#styled + 1] = "layout" end}, UI.ORDER_LAYOUT)
UI:Register(broken)
local early = UI:Register({Style = function() styled[#styled + 1] = "control" end})
UI:Restyle()
Check(late and early and #styled == 2, "one broken widget does not stop the others")
Check(styled[1] == "control" and styled[2] == "layout", "controls restyle before what is laid out by their size")
Check(#ui.errors == 1 and ui.errors[1]:find("broken widget"), "the error of a widget is reported")
broken.Style = function() end

-- ##### Fonts ########################################################################################################
local holder = ui.env.CreateFrame("Frame", nil, ui.env.UIParent)
local first, second = UI:CreateText(holder, "Label"), UI:CreateText(holder, "Label")
Check(first.font == second.font, "texts of one role share a font object")
local oldFont = first.font
local function FontCount()
	local count = 0
	for key in pairs(ui.env) do if tostring(key):find("^TestAddonUIFont") then count = count + 1 end end
	return count
end
local colored, fontCount, drawn = UI:CreateText(holder, "NavGroup"), FontCount(), 0
local counter = UI:Register({Style = function() drawn = drawn + 1 end})
ui.Update(0.01)
drawn = 0
for i = 1, 50 do UI:SetAccent(i / 50, 0.5, 0.2) end
Check(drawn == 0, "a new accent waits for the next frame")
ui.Update(0.01)
Check(counter and drawn == 1 and colored.textColor[1] == 1, "and is drawn once, however often it changed")
Check(FontCount() == fontCount, "another color needs no other font object")
UI:Configure({accent = {1, 0.5, 0.2}, font = "NEW.TTF"})
Check(first.font.file == "NEW.TTF", "a new font arrives also with an accent that is the same")
ui.brokenFonts["BROKEN.TTF"] = true
UI:SetFont(second, "Label", nil, "BROKEN.TTF")
Check(second.font.file == "NEW.TTF", "a font that does not work is replaced by the one of the role")
UI:Configure({font = "BROKEN.TTF"})
Check(first.font.file == "Fonts\\FRIZQT__.TTF", "or by the font of the game")
UI.font = nil
UI:SetFont(second, "Label")
UI:RefreshTheme()
Check(#ui.errors == 1 and first.font == oldFont, "and nothing breaks")
UI:RegisterTheme("BigText", {Parent = "Dark", Fonts = {Label = {Size = 20}}})
UI:SetTheme("BigText")
Check(first.font ~= oldFont and first.font.size > oldFont.size, "another look is another font object")
UI:SetTheme("Dark")
Check(first.font == oldFont, "a look that was used before is reused")

-- ##### Painting #####################################################################################################
local texture = holder:CreateTexture()
UI:Paint(texture, {Icon = "close", Color = "Text", TexCoord = {0, 0.5, 0, 0.5}})
Check(texture.texture == "Interface\\AddOns\\TestAddon\\ui\\media\\close.png", "icons are found in the host addon's folder")
UI:Paint(texture, "Surface")
Check(texture.texture == nil and texture.coord[2] == 1, "a repainted texture keeps nothing of the last fill")
UI:Paint(texture, {Color = "Accent", Gradient = {"VERTICAL", 0, 0.5}})
Check(texture.gradient and texture.gradient[3].a == 0.5, "a gradient fill")
UI:Paint(texture, false)
Check(not texture:IsShown(), "false hides a texture")

-- ##### Pixel grid ###################################################################################################
for _, setup in ipairs({{1920, 1080, 1}, {2560, 1440, 0.64}, {3840, 2160, 0.53}, {1366, 768, 0.9}}) do
	local screen = Fixture({width = setup[1], height = setup[2], scale = setup[3]})
	local kit = screen.Load().UI
	local where = table.concat(setup, "x")
	local parent = screen.env.UIParent
	Check(Near(screen.Pixels(parent, kit.Pixel:Length(parent, 0.01)), 1), "a line is never thinner than a pixel at " .. where)
	kit.Gallery:Toggle()
	screen.Update(1)
	local window = kit.Gallery.window
	Check(#screen.errors == 0, "no errors at " .. where .. ": " .. tostring(screen.errors[1]))
	local share = window.frame:GetWidth() * window.frame:GetScale() / parent:GetWidth()
	Check(share <= 0.951 and window.frame:GetHeight() * window.frame:GetScale() / parent:GetHeight() <= 0.951, "the window fits the screen at " .. where)
	for _, region in ipairs({window.frame, window.sidebar, window.header, window.content, window.footer, window.edge.top, window.close.frame,
		window.navRows[1].frame, window.footerRight[1].frame, window.footerRight[1].fill}) do
		for _, side in ipairs({"GetLeft", "GetTop", "GetRight", "GetBottom"}) do
			Check(Whole(screen.Pixels(region, region[side](region))), side .. " is on a whole pixel at " .. where)
		end
	end
	Check(Near(window.content:GetLeft(), window.sidebar:GetRight()) and Near(window.content:GetBottom(), window.footer:GetTop())
		and Near(window.content:GetTop(), window.header:GetBottom()), "the parts of the window meet at " .. where)
end

-- ##### Animations ###################################################################################################
local values, done = {}, 0
local owner = {frame = holder}
local function Play(to) UI.Tween:Play(owner, {from = 0, to = to, duration = 1, onUpdate = function(v) values[#values + 1] = v end, onDone = function() done = done + 1 end}) end
Play(10)
ui.Update(0.5)
Check(values[1] > 0 and values[1] < 10 and UI.Tween:IsPlaying(owner), "halfway")
ui.Update(0.7)
Check(values[#values] == 10 and done == 1 and not UI.Tween:IsPlaying(owner), "ends exactly at the target")
Play(5)
Play(7)
ui.Update(2)
Check(values[#values] == 7 and done == 2, "a new animation replaces the old one")
holder:Hide()
Play(3)
ui.Update(0.01)
Check(values[#values] == 3 and done == 3, "a hidden owner jumps to the end")
holder:Show()

-- ##### Buttons ######################################################################################################
local clicks = 0
local button = UI:CreateButton(holder, {text = "OK", onClick = function() clicks = clicks + 1 end, tooltip = "Help"})
Check(button.frame:GetWidth() >= 78 - 1, "a short button keeps the minimum width")
button:SetText("A much longer label than before")
local wide = button.frame:GetWidth()
Check(wide > button.label:GetStringWidth(), "a button grows with its text")
button:SetText("OK")
Check(button.frame:GetWidth() < wide, "and shrinks again")
ui.Enter(button.frame)
Check(ui.env.GameTooltip.lines[1] == "Help", "tooltip")
local hoverColor = button.fill.color[1]
ui.Leave(button.frame)
Check(button.fill.color[1] ~= hoverColor and not ui.env.GameTooltip.shown, "hover is drawn and ends")
ui.Click(button.frame)
Check(clicks == 1, "click")
button:SetEnabled(false)
ui.Click(button.frame)
Check(clicks == 1 and button.frame.alpha < 1, "a disabled button is dimmed and does nothing")
button:SetEnabled(true)
ui.Enter(button.frame)
button.frame:Hide()
button.frame:Show()
Check(not button.hovered, "hiding a button ends its hover")

-- ##### Scrolling ####################################################################################################
local scroll = UI:CreateScroll(holder)
scroll.frame:SetPoint("TOPLEFT", ui.env.UIParent, "TOPLEFT", 0, 0)
scroll.frame:SetSize(200, 100)
scroll:SetContentHeight(100.4)
Check(scroll:GetRange() == 0 and not scroll.bar:IsShown(), "a rounding difference is not a scroll range")
scroll:SetContentHeight(400)
Check(scroll:GetRange() == 300 and scroll.bar:IsShown(), "content that does not fit scrolls")
scroll:ScrollTo(9999)
Check(scroll:GetOffset() == 300 and math.abs(scroll.thumb:GetBottom() - scroll.bar:GetBottom()) < 3, "the end is the end, for the thumb too")
scroll:SetContentHeight(150)
Check(scroll:GetOffset() == 50, "shorter content pulls the position back")
scroll:SetContentHeight(1000)
scroll:ScrollTo(0)
ui.Run(scroll.frame, "OnMouseWheel", -1)
ui.Run(scroll.frame, "OnMouseWheel", -1)
ui.Update(1)
Check(scroll:GetOffset() == 2 * UI:Token("Controls", "Scroll", "Step"), "fast wheel steps add up")
scroll:Reveal(0, 20)
Check(scroll:GetOffset() == 0, "reveal scrolls up")
scroll:Reveal(500, 20)
Check(scroll:GetOffset() == 420, "reveal scrolls down just far enough")
scroll:ScrollTo(0)
local barTop, barScale = scroll.bar:GetTop(), scroll.bar:GetEffectiveScale()
ui.cursor, ui.mouseDown = {0, (barTop - 5) * barScale}, true
ui.Run(scroll.thumb, "OnMouseDown", "LeftButton")
ui.cursor = {0, (barTop - 500) * barScale}
ui.Update(0.01)
Check(scroll:GetOffset() == 900, "dragging the thumb past the end stops at the end")
ui.mouseDown = false
ui.Update(0.01)
Check(not scroll.dragging, "a button released outside the game ends the drag")

-- ##### Escape and the window ########################################################################################
local closed = {}
UI:PushEscape("outer", function() closed[#closed + 1] = "outer" end)
UI:PushEscape("inner", function() closed[#closed + 1] = "inner" end)
Check(ui.Escape() and closed[1] == "inner" and #closed == 1, "Escape closes the innermost first")
ui.Update(0.01)
Check(ui.Escape() and closed[2] == "outer", "then the next one")
ui.Update(0.01)
Check(not ui.Escape(), "then Escape is free for the game menu")
UI:PushEscape("once", function() closed[#closed + 1] = "once" end)
UI:ReleaseEscape("once")
Check(not ui.Escape() and #closed == 2, "something closed another way leaves the stack without its callback")

local selected = {}
local window = UI:CreateWindow({name = "UITestWindow", title = "Test", nav = {
	{title = "One", items = {{id = "a", text = "A"}, {id = "b", text = "B"}}},
	{title = "Two", items = {{id = "c", text = "C"}}},
}, onSelect = function(id) selected[#selected + 1] = id end})
Check(not window:IsShown() and #selected == 0, "a new window is hidden and has no page")
window:Show()
ui.Update(1)
Check(selected[1] == "a" and window.frame:GetAlpha() == 1, "the first page opens with the window")
ui.Click(window.navRows[3].frame)
Check(window:GetSelected() == "c" and window.navRows[3].marker:IsShown() and not window.navRows[1].marker:IsShown(), "a click chooses a page")
local contentTop = window.content:GetTop()
window:ShowTabsHost(true)
Check(window.content:GetTop() < contentTop, "tabs take their room from the content")
window:ShowTabsHost(false)
Check(Near(window.content:GetTop(), contentTop), "and give it back")
ui.env.UIParent:Hide()
Check(window:IsShown(), "hiding the whole UI does not close the window")
ui.env.UIParent:Show()
Check(ui.Escape() and not window:IsShown(), "Escape closes the window")
ui.Update(1)
Check(not window.frame:IsShown(), "after its fade")
window:Show()
window:Hide()
window:Show()
ui.Update(1)
Check(window:IsShown() and window.frame:IsShown() and window.frame:GetAlpha() == 1, "reopening during the fade keeps it open")
window:SetNav({{title = "Only", items = {{id = "c", text = "C"}}}})
Check(not window.navRows[2].frame:IsShown() and window.navRows[1].marker:IsShown(), "a shorter page list hides the spare rows")
Check(#ui.errors == 1, "no further errors: " .. tostring(ui.errors[2]))

window:SetHeader("Title", "Description")
Check(window.description:GetTop() < window.title:GetBottom(), "the description is below the title")
local label = window.navRows[1].label
Check(label.justify == "LEFT", "a text keeps its alignment when its role changes")
-- ##### Closed windows ###############################################################################################
local function WindowParts() return window.title.font.size, window.frame:GetWidth(), window.close.frame:GetWidth() end
UI:RegisterTheme("Other", {Parent = "Dark", Fonts = {PageTitle = {Size = 40}}, Window = {Width = 900, Close = {Size = 40}}})
local size, width, close = WindowParts()
window:Hide()
ui.Update(1)
UI:SetTheme("Other")
Check(size == window.title.font.size and Near(width, window.frame:GetWidth()), "a closed window is not drawn")
window:Show()
size, width, close = WindowParts()
Check(size > 35 and math.abs(width - 900) < 1 and math.abs(close - 40) < 1, "but is right when it opens")
window:Hide()
ui.Update(1)
UI:SetTheme("Dark")
window.frame:Show()
Check(math.abs(window.frame:GetWidth() - 1000) < 1, "also when someone else shows its frame")
window.frame:Hide()

-- ##### A window that has to be scaled down ##########################################################################
do
	local small = Fixture({width = 1024, height = 768, scale = 1.2})
	local toolkit = small.Load().UI
	local fitted = toolkit:CreateSettingsWindow({name = "Fitted", title = "T", footer = {right = {{text = "Done"}}}, groups = {{pages = {
		{id = 1, title = "A", sections = {{rows = {{kind = "toggle", name = "x", get = function() return true end, set = function() end}}}}}}}}})
	fitted:Show()
	small.Update(1)
	local function OnGrid(when)
		local button = fitted.footerRight[1]
		Check(fitted.frame:GetScale() < 1, "the window is scaled down")
		for name, part in pairs({button = button.frame, edge = button.edge.top, close = fitted.close.frame, toggle = fitted.pages.view.blocks[1].entries[1].row.control.frame}) do
			Check(Whole(small.Pixels(part, part:GetHeight())), name .. " has whole pixels " .. when)
		end
	end
	OnGrid("from the start")
	local screen = small.env.UIParent
	screen.scale, screen.rect = 1.3, {0, 0, 1024 / 1.3, 768 / 1.3}
	small.Fire("UI_SCALE_CHANGED")
	small.Update(0.2)
	OnGrid("after the scale of the UI changed")
	Check(#small.errors == 0, "no errors: " .. tostring(small.errors[1]))
end

-- ##### Gallery and live theme change ################################################################################
UI.Gallery:Toggle()
local gallery = UI.Gallery.window
for _, row in ipairs(gallery.navRows) do ui.Click(row.frame) end
UI:SetTheme("Child")
UI:SetTheme("BigText")
UI:SetTheme("Dark")
ui.Update(1)
Check(#ui.errors == 1, "every gallery page opens and restyles: " .. tostring(ui.errors[2]))
Check(UI:Capitals("bags") == "BAGS" and UI:Capitals("Schl\195\188ssel") == "Schl\195\188ssel", "capitals only for plain letters")

print("UI toolkit checks passed: " .. passed)
