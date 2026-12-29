-- A stand-in for the parts of the WoW frame API the UI toolkit uses, with real geometry: sizes and positions are resolved from
-- anchors, so tests can check where things end up. Not a test itself; load it with dofile("tests/fixtures/ui_frames.lua").
--   local ui = dofile("tests/fixtures/ui_frames.lua")({width = 1920, height = 1080, scale = 1})
--   ui.env     the global environment the toolkit files run in
--   ui.Load()  loads every file of ui/ui.xml, returns the addon's private table
--   ui.Update(seconds)  runs OnUpdate handlers and timers
--   ui.Enter/Leave/Click/Wheel(frame), ui.Escape()  player actions
-- Strict where the client is: an error in a script or a timer stops only that script and is kept in ui.errors, which every test
-- has to find empty at its end; OnShow and OnHide run only for frames that were really seen; OnTextChanged comes late.
-- The client adds this one to the string library.
string.trim = string.trim or function(text) return (text:gsub("^%s+", ""):gsub("%s+$", "")) end

return function(options)
	options = options or {}
	local physicalHeight = options.height or 1080
	local env = setmetatable({}, {__index = _G})
	env._G = env
	local frames, timers, errors = {}, {}, {}
	local ui = {env = env, frames = frames, errors = errors, cursor = {0, 0}, mouseDown = false, brokenFonts = {}, protectedNames = {}}

	-- Run something the way the client runs scripts.
	local function Isolated(handler, ...)
		local arguments, count = {...}, select("#", ...)
		local ok, err = xpcall(function() handler(unpack(arguments, 1, count)) end, debug.traceback)
		if not ok then errors[#errors + 1] = err end
	end
	local function Script(self, event, ...)
		local handler = self.scripts[event]
		if handler then Isolated(handler, self, ...) end
	end

	local Region = {}
	Region.__index = Region
	local function New(kind, parent)
		return setmetatable({kind = kind, parent = parent, points = {}, scripts = {}, children = {}, regions = {}, shown = true, alpha = 1, scale = 1,
			enabled = true, level = parent and (parent.level or 0) + 1 or 0}, Region)
	end

	-- Geometry. Everything is resolved in the region's own units; anchors to a region of another scale are converted.
	local X = {LEFT = 0, RIGHT = 1, TOPLEFT = 0, BOTTOMLEFT = 0, TOPRIGHT = 1, BOTTOMRIGHT = 1}
	local Y = {TOP = 1, TOPLEFT = 1, TOPRIGHT = 1, BOTTOM = 0, BOTTOMLEFT = 0, BOTTOMRIGHT = 0}
	local Rect
	local function Axis(self, size, map, offsetIndex, low)
		local anchors = {}
		for _, p in ipairs(self.points) do
			local to = p[2] or self.parent
			local l, b, w, h = Rect(to)
			if not l then return end
			local ratio = to:GetEffectiveScale() / self:GetEffectiveScale()
			local start, length = (low == "x" and l or b) * ratio, (low == "x" and w or h) * ratio
			anchors[map[p[1]] or 0.5] = start + (map[p[3]] or 0.5) * length + p[offsetIndex]
		end
		if anchors[0] and anchors[1] then return anchors[0], anchors[1] - anchors[0] end
		if anchors[0] then return anchors[0], size end
		if anchors[1] then return anchors[1] - size, size end
		if anchors[0.5] then return anchors[0.5] - size / 2, size end
	end
	local Resolve
	-- Every anchor asks for the rectangle of what it is tied to, so each one is worked out only once per question.
	local known
	function Rect(self)
		local outermost = not known
		if outermost then known = {} end
		local found = known[self]
		if not found then
			found = {Resolve(self)}
			known[self] = found
		end
		if outermost then known = nil end
		return found[1], found[2], found[3], found[4]
	end
	function Resolve(self)
		if self.rect then return unpack(self.rect) end
		if #self.points == 0 then
			local holder = self.parent
			if holder and holder.scrollChild == self then
				local l, b, _, h = Rect(holder)
				if not l then return end
				return l, b + h - (self.height or 0) + (holder.scroll or 0), self.width or 0, self.height or 0
			end
			return
		end
		local w, h = self:NaturalSize()
		local l, rw = Axis(self, w, X, 4, "x")
		local b, rh = Axis(self, h, Y, 5, "y")
		if not l or not b then return end
		return l, b, rw, rh
	end
	function Region:NaturalSize()
		if self.kind == "FontString" then
			-- With a width of its own a text is as wide as that, whatever is in it.
			local fixed = self.width and self.width > 0
			return fixed and self.width or (self.text or ""):find("|K", 1, true) and self:GetDrawnWidth() or self:GetStringWidth(), self:GetStringHeight()
		end
		return self.width or 0, self.height or 0
	end
	function Region:GetWidth() local _, _, w = Rect(self) return w or (self:NaturalSize()) end
	function Region:GetHeight() local _, _, _, h = Rect(self) return h or select(2, self:NaturalSize()) end
	function Region:GetSize() return self:GetWidth(), self:GetHeight() end
	function Region:GetLeft() return (Rect(self)) end
	function Region:GetBottom() return (select(2, Rect(self))) end
	function Region:GetRight() local l, _, w = Rect(self) return l and l + w end
	function Region:GetTop() local _, b, _, h = Rect(self) return b and b + h end
	local function Resized(self) Script(self, "OnSizeChanged", self:GetSize()) end
	function Region:SetSize(w, h)
		assert(type(w) == "number" and type(h or w) == "number", "SetSize needs numbers")
		local changed = self.width ~= w or self.height ~= (h or w)
		self.width, self.height = w, h or w
		if changed then Resized(self) end
	end
	function Region:SetWidth(w) if self.width ~= w then self.width = w Resized(self) end end
	function Region:SetHeight(h) if self.height ~= h then self.height = h Resized(self) end end
	function Region:ClearAllPoints() self.points = {} end
	function Region:SetPoint(point, to, toPoint, x, y)
		assert(type(to) == "table" and type(toPoint) == "string", "the toolkit always gives all SetPoint arguments")
		for i = #self.points, 1, -1 do if self.points[i][1] == point then table.remove(self.points, i) end end
		self.points[#self.points + 1] = {point, to, toPoint, x or 0, y or 0}
	end
	function Region:GetNumPoints() return #self.points end
	function Region:GetPoint(index) return unpack(self.points[index or 1]) end
	function Region:SetAllPoints(to)
		to = to or self.parent
		self.points = {{"TOPLEFT", to, "TOPLEFT", 0, 0}, {"BOTTOMRIGHT", to, "BOTTOMRIGHT", 0, 0}}
	end
	-- Effective scales are remembered until one of the scales or parents changes. Tests may set UIParent.scale directly.
	local scales, screenScale = {}, nil
	function Region:SetScale(s) self.scale, scales = s, {} end
	function Region:GetScale() return self.scale end
	function Region:GetEffectiveScale()
		if env.UIParent and env.UIParent.scale ~= screenScale then scales, screenScale = {}, env.UIParent.scale end
		local scale = scales[self]
		if not scale then
			scale = self.scale * (self.parent and self.parent:GetEffectiveScale() or 1)
			scales[self] = scale
		end
		return scale
	end

	-- Visibility.
	local function Visible(self, list)
		if not self:IsVisible() then return list end
		list[#list + 1] = self
		for _, child in ipairs(self.children) do Visible(child, list) end
		return list
	end
	function Region:IsShown() return self.shown end
	function Region:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
	function Region:Show()
		if self.shown then return end
		self.shown = true
		for _, frame in ipairs(Visible(self, {})) do
			if frame:IsVisible() then Script(frame, "OnShow") end
		end
	end
	function Region:Hide()
		if not self.shown then return end
		local visible = Visible(self, {})
		self.shown = false
		for _, frame in ipairs(visible) do
			if not frame:IsVisible() then Script(frame, "OnHide") end
		end
	end
	function Region:SetShown(shown) if shown then self:Show() else self:Hide() end end
	function Region:SetAlpha(a) self.alpha = a end
	function Region:GetAlpha() return self.alpha end
	function Region:SetIgnoreParentAlpha(ignore) self.ignoreParentAlpha = ignore end
	function Region:GetParent() return self.parent end
	function Region:SetParent(parent)
		if parent == self.parent then return end
		for i, child in ipairs(self.parent and self.parent.children or {}) do
			if child == self then table.remove(self.parent.children, i) break end
		end
		self.parent, scales = parent, {}
		parent.children[#parent.children + 1] = self
	end
	function Region:GetName() return self.name end
	function Region:GetChildren() return unpack(self.children) end
	function Region:GetRegions() return unpack(self.regions) end
	function Region:IsObjectType(kind) return self.kind == kind end

	-- Frames.
	function Region:SetScript(event, handler) self.scripts[event] = handler end
	function Region:GetScript(event) return self.scripts[event] end
	function Region:HookScript(event, handler)
		local old = self.scripts[event]
		self.scripts[event] = old and function(...) old(...) handler(...) end or handler
	end
	function Region:IsEnabled() return self.enabled end
	function Region:SetEnabled(enabled) self.enabled = enabled end
	function Region:Enable() self.enabled = true end
	function Region:Disable() self.enabled = false end
	function Region:SetFrameLevel(level) self.level = level end
	function Region:GetFrameLevel() return self.level end
	function Region:SetFrameStrata(strata) self.strata = strata end
	function Region:GetFrameStrata() return self.strata or (self.parent and self.parent.GetFrameStrata and self.parent:GetFrameStrata()) or "MEDIUM" end
	function Region:RegisterEvent(event) self.events = self.events or {} self.events[event] = true end
	function Region:IsEventRegistered(event) return self.events ~= nil and self.events[event] == true end
	function Region:UnregisterEvent(event) if self.events then self.events[event] = nil end end
	function Region:UnregisterAllEvents() self.events = nil end
	function Region:SetScrollChild(child) self.scrollChild = child end
	function Region:SetVerticalScroll(offset) self.scroll = offset end
	function Region:GetVerticalScroll() return self.scroll or 0 end
	function Region:SetHorizontalScroll(offset) self.scrollX = offset end
	function Region:GetHorizontalScroll() return self.scrollX or 0 end
	function Region:StopMovingOrSizing() self.moving = false end
	function Region:StartMoving() self.moving = true end
	-- The pointer is over a frame while it is over anything inside of it.
	function Region:IsMouseOver()
		if self.hovered then return true end
		for _, child in ipairs(self.children) do if child.shown and child:IsMouseOver() then return true end end
		return false
	end
	function Region:SetID(id) self.id = id end
	function Region:GetID() return self.id or 0 end
	function Region:SetCooldown(start, duration) self.cooldown = {start, duration} end
	function Region:Clear() self.cooldown = nil end
	function Region:EnableMouseWheel(enabled) self.wheel = enabled end
	function Region:SetHyperlinksEnabled(enabled) self.hyperlinks = enabled end
	function Region:SetPassThroughButtons(...)
		assert(not ui.combat, "protected in combat")
		self.passThrough = {...}
	end
	function Region:IsProtected() return self.protected == true end
	function Region:IsForbidden() return false end
	function Region:SetMouseClickEnabled(enabled) self.mouseClick = enabled end
	function Region:SetMouseMotionEnabled(enabled) self.mouseMotion = enabled end
	-- What the client allows only outside of a fight.
	function Region:EnableKeyboard(enabled)
		assert(not ui.combat, "protected in combat")
		self.keyboard = enabled
	end
	function Region:SetPropagateKeyboardInput(propagate)
		assert(not ui.combat, "protected in combat")
		self.passesKeys = propagate
	end
	function Region:EnableMouse(enabled) self.mouse = enabled end
	function Region:RegisterForDrag(...) self.dragButtons = select("#", ...) > 0 end
	for _, name in ipairs({"SetMovable", "SetClampedToScreen", "SetToplevel", "Raise",
		"RegisterForClicks", "SetMotionScriptsWhileDisabled", "SetUserPlaced", "SetClipsChildren", "SetPropagateMouseClicks"}) do
		Region[name] = function() end
	end

	function Region:SetHitRectInsets(left, right, top, bottom) self.hitRect = {left, right, top, bottom} end

	-- Animations: only what they were told, and whether they run. A hidden frame has none that run.
	function Region:CreateAnimationGroup()
		local group = {owner = self, list = {}}
		function group:SetLooping(kind) self.looping = kind end
		function group:CreateAnimation(kind)
			local animation = {kind = kind}
			local names = {"Target", "FromAlpha", "ToAlpha", "Smoothing", "Duration", "Order"}
			if kind == "Translation" then
				function animation:SetOffset(x, y) self.x, self.y = x, y end
			end
			for _, name in ipairs(names) do
				animation["Set" .. name] = function(_, value) animation[name:sub(1, 1):lower() .. name:sub(2)] = value end
			end
			self.list[#self.list + 1] = animation
			return animation
		end
		function group:Play(_, offset)
			assert(self.owner:IsVisible(), "nobody sees this animation")
			self.playing, self.offset = true, offset or 0
		end
		function group:Stop() self.playing = false end
		function group:IsPlaying() return self.playing == true end
		self.animations = group
		return group
	end

	-- Textures.
	local function Child(self, kind, layer)
		local region = New(kind, self)
		region.layer = layer
		self.regions[#self.regions + 1] = region
		return region
	end
	function Region:CreateTexture(_, layer, _, subLevel)
		local texture = Child(self, "Texture", layer)
		texture.subLevel = subLevel
		return texture
	end
	function Region:CreateFontString(_, layer) return Child(self, "FontString", layer) end
	function Region:SetColorTexture(r, g, b, a) self.texture, self.color, self.gradient = nil, {r, g, b, a or 1}, nil end
	function Region:SetTexture(texture) self.texture, self.gradient = texture, nil end
	function Region:GetTexture() return self.texture end
	function Region:SetAtlas(atlas) self.atlas = atlas end
	function Region:SetDesaturated(gray) self.gray = gray end
	function Region:SetVertexColor(r, g, b, a) self.color, self.gradient = {r, g, b, a or 1}, nil end
	function Region:SetGradient(orientation, from, to) self.gradient = {orientation, from, to} end
	function Region:SetTexCoord(...) self.coord = {...} end
	function Region:SetSnapToPixelGrid(snap) self.snap = snap end
	function Region:SetTexelSnappingBias(bias) self.snapBias = bias end
	function Region:SetBlendMode(mode) self.blend = mode end
	function Region:SetRotation(angle) self.rotation = angle end
	function Region:SetDrawLayer(layer, sub) self.layer, self.subLevel = layer, sub end
	function Region:GetDrawLayer() return self.layer or "ARTWORK", self.subLevel or 0 end

	-- Status bars.
	function Region:SetStatusBarTexture(texture) self.barTexture = texture end
	function Region:GetStatusBarTexture()
		self.barRegion = self.barRegion or self:CreateTexture(nil, "ARTWORK")
		return self.barRegion
	end
	function Region:SetMinMaxValues(low, high) self.low, self.high = low, high end
	function Region:SetValue(value) self.value = value end
	function Region:SetColorReaction(on) self.colorReaction = on end -- added by oUF
	function Region:SetColorTapping(on) self.colorTapping = on end
	function Region:SetStatusBarColor(r, g, b, a) self.barColor = {r, g, b, a or 1} end
	function Region:SetReverseFill(reverse) self.reverseFill = reverse end

	-- Texts: every character is half as wide as the font is tall.
	local function FontSize(self) return self.font and self.font.size or 12 end
	local function Length(text) return (select(2, tostring(text):gsub("[^\128-\191]", ""))) end
	-- A font object brings its alignment and its color along.
	function Region:SetFontObject(font) assert(font, "no font object") self.font, self.justify, self.textColor = font, "CENTER", nil end
	function Region:GetFontObject() return self.font end
	function Region:SetFont(file, size, flags)
		if ui.brokenFonts[file] then return false end
		self.font = {file = file, size = size, flags = flags}
		return true
	end
	function Region:GetFont() if self.font then return self.font.file, self.font.size, self.font.flags end end
	function Region:SetText(text)
		assert(self.kind ~= "FontString" or self.font, "a text needs its font first")
		text = tostring(text or "")
		local changed = self.text ~= text
		self.text = text
		if changed and self.kind == "EditBox" then self:TextChanged(false) end
	end
	function Region:SetFormattedText(format, ...) self:SetText(format:format(...)) end
	function Region:GetText() return self.text or (self.kind == "EditBox" and "" or nil) end
	function Region:SetTextColor(...) self.textColor = {...} end
	function Region:GetTextColor() return unpack(self.textColor or {1, 1, 1, 1}) end
	function Region:SetJustifyH(value) self.justify = value end
	function Region:SetJustifyV() end
	function Region:SetWordWrap(wrap) self.wrap = wrap end
	function Region:SetMaxLines(lines) self.maxLines = lines end
	function Region:SetNonSpaceWrap() end
	function Region:SetSpacing(space) self.spacing = space end
	function Region:SetAlphaFromBoolean(value, yes, no) self.alpha = value and yes or no end
	function Region:SetReverse() end
	function Region:SetDrawEdge() end
	function Region:SetDrawSwipe() end
	function Region:SetDrawBling() end
	function Region:SetHideCountdownNumbers() end
	function Region:SetShadowColor() end
	function Region:SetShadowOffset() end
	-- A protected name, |K...|k, has no width for those who ask for the one of the text. Only what is drawn has it, with the name behind it.
	function Region:GetUnboundedStringWidth() return Length((self.text or ""):gsub("|K.-|k", "")) * FontSize(self) / 2 end
	function Region:GetDrawnWidth()
		local text = (self.text or ""):gsub("|H.-|h", ""):gsub("|h", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|K(.-)|k", ui.protectedNames)
		return Length(text) * FontSize(self) / 2
	end
	function Region:IsTruncated() return not self.wrap and (self.width or 0) > 0 and self:GetDrawnWidth() > self.width end
	function Region:GetStringWidth()
		local natural = self:GetUnboundedStringWidth()
		if self.width and self.width > 0 then return math.min(self.width, natural) end
		return natural
	end
	function Region:GetStringHeight()
		if (self.text or "") == "" then return 0 end
		local lines = 1
		if self.wrap and self.width and self.width > 0 then
			lines = math.max(1, math.ceil(self:GetUnboundedStringWidth() / self.width))
		end
		return lines * FontSize(self)
	end

	-- Edit boxes. One at a time has the focus; a multi-line box is as tall as its text.
	local focus
	local late = {}
	-- The client tells about changed texts later, once per box.
	function ui.FlushText()
		local boxes = late
		late = {}
		for _, entry in ipairs(boxes) do Script(entry[1], "OnTextChanged", entry[2]) end
	end
	function Region:TextChanged(byPlayer)
		if self.multiLine then
			local lines = 1 + select(2, self.text:gsub("\n", ""))
			self:SetHeight(lines * FontSize(self))
		end
		for _, entry in ipairs(late) do
			if entry[1] == self then
				entry[2] = entry[2] or byPlayer
				return
			end
		end
		late[#late + 1] = {self, byPlayer}
	end
	function Region:SetFocus()
		if focus == self or not self.enabled then return end
		if focus then focus:ClearFocus() end
		focus = self
		Script(self, "OnEditFocusGained")
	end
	function Region:ClearFocus()
		if focus ~= self then return end
		focus = nil
		Script(self, "OnEditFocusLost")
	end
	function Region:HasFocus() return focus == self end
	function Region:SetMultiLine(multiLine) self.multiLine = multiLine end
	function Region:SetMaxLetters(letters) self.maxLetters = letters end
	function Region:GetNumLetters() return select(2, (self.text or ""):gsub("[^\128-\191]", "")) end
	function Region:HighlightText(from, to) self.highlight = {from or 0, to or -1} end
	function Region:SetCursorPosition(position) self.cursorPosition = position end
	function Region:SetTextInsets(...) self.insets = {...} end
	function Region:SetAutoFocus(auto) self.autoFocus = auto end
	function ui.Focus() return focus end
	-- The player replaces the text of the box with the focus. With `pending` OnTextChanged is still to come: see ui.FlushText.
	function ui.Type(text, pending)
		assert(focus, "nothing has the keyboard")
		assert(focus:IsVisible(), "a hidden box keeps the keyboard")
		if (focus.maxLetters or 0) > 0 then text = text:sub(1, focus.maxLetters) end
		focus.text = text
		focus:TextChanged(true)
		if not pending then ui.FlushText() end
	end
	-- Enter, Escape, or an arrow key ("UP", "DOWN") in the box with the focus. Escape goes to it before anything else.
	function ui.Key(key)
		local event = key == "ENTER" and "OnEnterPressed" or key == "ESCAPE" and "OnEscapePressed" or "OnArrowPressed"
		assert(focus, "nothing has the keyboard")
		Script(focus, event, key)
	end

	-- Globals.
	local UIParent = New("Frame")
	UIParent.scale = options.scale or 1
	-- The screen is 768 units high at scale 1.
	UIParent.rect = {0, 0, 768 / UIParent.scale * (options.width or 1920) / physicalHeight, 768 / UIParent.scale}
	env.UIParent = UIParent
	env.CreateFrame = function(kind, name, parent, template)
		local frame = New(kind, parent)
		frame.name, frame.template = name, template
		if name then env[name] = frame end
		if parent then parent.children[#parent.children + 1] = frame end
		frames[#frames + 1] = frame
		return frame
	end
	env.CreateFont = function(name)
		assert(not env[name], "font object names are unique")
		local font = {name = name}
		-- Tells nothing about success, unlike the one of a FontString.
		function font:SetFont(file, size, flags)
			assert(not self.used, "font objects never change")
			assert(not ui.brokenFonts[file], "a font object got a font that does not work")
			self.file, self.size, self.flags = file, size, flags
		end
		function font:GetFont() return self.file, self.size, self.flags end
		function font:SetTextColor(...) self.color = {...} end
		function font:SetShadowColor(...) self.shadow = {...} end
		function font:SetShadowOffset() self.used = true end
		env[name] = font
		return font
	end
	env.GameFontNormal = {GetFont = function() return "Fonts\\FRIZQT__.TTF", 12, "" end}
	env.CreateColor = function(r, g, b, a) return {r = r, g = g, b = b, a = a} end
	env.GetPhysicalScreenSize = function() return options.width or 1920, physicalHeight end
	env.GetCursorPosition = function() return ui.cursor[1], ui.cursor[2] end
	env.IsMouseButtonDown = function() return ui.mouseDown end
	env.InCombatLockdown = function() return ui.combat == true end
	-- Blizzard's own names come first, so the client hides them before the toolkit's.
	env.UISpecialFrames = {"ItemRefTooltip", "ColorPickerFrame"}
	env.geterrorhandler = function() return function(err) errors[#errors + 1] = err end end
	env.C_Timer = {
		After = function(delay, callback) timers[#timers + 1] = {delay, callback} end,
		NewTimer = function(delay, callback)
			local timer = {delay = delay}
			function timer:Cancel() self.cancelled = true end
			timers[#timers + 1] = {delay, function() if not timer.cancelled then callback(timer) end end}
			return timer
		end,
		NewTicker = function(delay, callback)
			local ticker = {}
			function ticker:Cancel() self.cancelled = true end
			local function Tick()
				if ticker.cancelled then return end
				callback(ticker)
				timers[#timers + 1] = {delay, Tick}
			end
			timers[#timers + 1] = {delay, Tick}
			return ticker
		end,
	}
	env.GameTooltip = {
		SetOwner = function(self, owner) self.owner, self.lines = owner, {} end,
		SetText = function(self, text) self.lines = {text} end, -- as in the client, what was there is gone
		AddLine = function(self, text) self.lines[#self.lines + 1] = text end,
		Show = function(self) self.shown = true end,
		Hide = function(self) self.shown, self.owner = false, nil end,
		IsOwned = function(self, owner) return self.owner == owner end,
	}

	-- The color picker: ui.PickColor is the player moving in it, ui.CancelColor the Cancel button, ui.AcceptColor the OK button.
	-- It takes Escape itself while it listens to the keyboard, which another addon may have turned off.
	ui.pickerKeyboard = false
	local picker = New("Frame", UIParent)
	picker.shown = false
	UIParent.children[#UIParent.children + 1] = picker
	env.ColorPickerFrame = picker
	function picker:SetupColorPickerAndShow(info)
		self.info, self.rgb, self.a = info, {info.r, info.g, info.b}, info.opacity
		info.swatchFunc()
		self:Show()
	end
	function picker:GetColorRGB() return unpack(self.rgb) end
	function picker:GetColorAlpha() return self.a end
	function ui.PickColor(r, g, b, a)
		picker.rgb, picker.a = {r, g, b}, a or 1
		picker.info.swatchFunc()
	end
	function ui.CancelColor()
		Isolated(picker.info.cancelFunc)
		picker:Hide()
	end
	function ui.AcceptColor()
		Isolated(picker.info.swatchFunc)
		picker:Hide()
	end

	-- ui.Load
	function ui.Files()
		local files = {}
		for line in io.lines("ui/ui.xml") do
			local file = line:match('<Script file="([^"]+)"')
			if file then files[#files + 1] = "ui/" .. file:gsub("\\", "/") end
		end
		return files
	end
	function ui.Load(private)
		private = private or {}
		for _, file in ipairs(ui.Files()) do
			local chunk = assert(loadfile(file))
			setfenv(chunk, env)
			chunk("TestAddon", private)
		end
		return private
	end

	-- Player actions and time.
	function ui.Update(seconds)
		ui.FlushText()
		local due = timers
		timers = {}
		for _, timer in ipairs(due) do
			timer[1] = timer[1] - seconds
			if timer[1] <= 0 then Isolated(timer[2]) else timers[#timers + 1] = timer end
		end
		for i = 1, #frames do
			local frame = frames[i]
			if frame.scripts.OnUpdate and frame:IsVisible() then Script(frame, "OnUpdate", seconds) end
		end
	end
	function ui.Fire(event, ...)
		for i = 1, #frames do
			local frame = frames[i]
			if frame.events and frame.events[event] then Script(frame, "OnEvent", event, ...) end
		end
	end
	local function Run(frame, event, ...)
		assert(frame:IsVisible(), "the player cannot reach a hidden frame")
		Script(frame, event, ...)
	end
	ui.Run = Run
	-- The button goes down over a frame: everyone who listens hears of it before the frame does.
	function ui.Press(frame, button)
		button = button or "LeftButton"
		assert(frame:IsVisible(), "the player cannot reach a hidden frame")
		local hovered = frame.hovered
		frame.hovered = true
		ui.Fire("GLOBAL_MOUSE_DOWN", button)
		if picker:IsVisible() then ui.CancelColor() end
		frame.hovered = hovered
		if frame:IsVisible() then Run(frame, "OnMouseDown", button) end
	end
	function ui.Enter(frame) frame.hovered = true Run(frame, "OnEnter") end
	function ui.Leave(frame) frame.hovered = false Run(frame, "OnLeave") end
	function ui.Click(frame, button)
		button = button or "LeftButton"
		ui.Press(frame, button)
		if frame:IsVisible() then Run(frame, "OnMouseUp", button) end
		if frame:IsVisible() and frame.enabled then
			Run(frame, "OnClick", button)
			Script(frame, "PostClick", button, false)
		end
	end
	-- Who gets a click at a place of the screen, in units of UIParent: the frame that is on top. Two at the same height are an error, as the client
	-- does not say which of them it is. `root` is the window that is in front: only what belongs to it counts.
	local STRATA = {BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8}
	local function TakesClicks(frame)
		if frame.mouseClick ~= nil then return frame.mouseClick end
		return frame.mouse == true or frame.mouse == nil and (frame.kind == "Button" or frame.kind == "ItemButton" or frame.kind == "EditBox")
	end
	local function Contains(frame, x, y)
		local left, bottom, width, height = Rect(frame)
		if not left then return false end
		local scale = frame:GetEffectiveScale() / env.UIParent:GetEffectiveScale()
		if x < left * scale or x >= (left + width) * scale or y < bottom * scale or y >= (bottom + height) * scale then return false end
		-- What is scrolled out of sight cannot be hit either.
		local parent = frame.parent
		while parent do
			if parent.scrollChild and not Contains(parent, x, y) then return false end
			parent = parent.parent
		end
		return true
	end
	local function BelongsTo(frame, root)
		while frame and frame ~= root do frame = frame.parent end
		return frame ~= nil
	end
	function ui.GetTarget(root, x, y)
		local best, rank, tie
		for i = 1, #frames do
			local frame = frames[i]
			if TakesClicks(frame) and frame:IsVisible() and BelongsTo(frame, root) and Contains(frame, x, y) then
				local height = STRATA[frame:GetFrameStrata()] * 100000 + frame:GetFrameLevel()
				if not best or height > rank then
					best, rank, tie = frame, height, nil
				elseif height == rank then
					tie = frame
				end
			end
		end
		assert(not tie, "two frames at the same height take the clicks")
		return best
	end
	-- Press at a place, move and let go. Only the frame on top hears of it, whatever lies below.
	function ui.Drag(root, x, y, moveX, moveY)
		local frame = ui.GetTarget(root, x, y)
		local scale = env.UIParent:GetEffectiveScale()
		ui.cursor[1], ui.cursor[2] = x * scale, y * scale
		ui.Press(frame)
		local dragged = frame.dragButtons and frame.scripts.OnDragStart ~= nil
		if dragged then Run(frame, "OnDragStart", "LeftButton") end
		ui.cursor[1], ui.cursor[2] = (x + moveX) * scale, (y + moveY) * scale
		ui.Update(0)
		if dragged then Run(frame, "OnDragStop") end
		if frame:IsVisible() then Run(frame, "OnMouseUp", "LeftButton") end
		return frame
	end
	-- The wheel goes to the first frame under the pointer that listens to it.
	function ui.Wheel(frame, delta)
		while frame and not frame.wheel do frame = frame.parent end
		if frame then Run(frame, "OnMouseWheel", delta) end
		return frame
	end
	-- Like CloseSpecialWindows: hides every shown frame of the list, all in one go.
	function ui.Escape()
		if picker:IsVisible() and ui.pickerKeyboard then
			ui.CancelColor()
			return true
		end
		local found = false
		for _, name in pairs(env.UISpecialFrames) do
			local frame = env[name]
			if frame and frame:IsShown() then frame:Hide() found = true end
		end
		return found
	end
	function ui.Pixels(region, value)
		return value * region:GetEffectiveScale() * physicalHeight / 768
	end
	return ui
end
