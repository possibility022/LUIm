-- Run from the repository root with Lua 5.1: the look of the chat. The windows are small stand-ins that do what the ones of the game do:
-- fade their tabs, open for a whisper, and show the box to type into. Their messages are poison, because LUIm may not even look at them.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Load = dofile("tests/fixtures/addon.lua")

local function Near(a, b) return math.abs(a - b) < 0.001 end
local function Is(region, left, bottom, width, height)
	return Near(region:GetLeft(), left) and Near(region:GetBottom(), bottom) and Near(region:GetWidth(), width) and Near(region:GetHeight(), height)
end

local TEXTURES = {"Background", "TopLeftTexture", "TopTexture", "ButtonFrameBackground"}
local TAB_TEXTURES = {"Left", "Middle", "Right", "HighlightLeft", "HighlightMiddle", "HighlightRight"}
local WHISPER = {r = 1, g = 0.5, b = 1}

-- ##### Stand-ins ####################################################################################################
local function Client(game, options)
	local env, ui = game.env, game.ui
	local client = {style = options.style or "classic", saved = {}}
	env.CHAT_FRAMES, env.CHAT_FRAME_TEXTURES, env.NORMAL_FONT_COLOR = {}, TEXTURES, {r = 1, g = 0.82, b = 0}
	env.SetChatWindowShown = function(id, shown) client.saved[id] = shown end
	local dock = env.CreateFrame("Frame", "GeneralDockManager", env.UIParent)
	env.GENERAL_CHAT_DOCK, dock.docked = dock, {}
	env.FCFDock_GetSelectedWindow = function(manager) return manager.selected end

	local alphas, alerting = {}, {}
	env.ChatFrameUtil = {
		GetTabAlphas = function(tab) return alphas[tab][1], alphas[tab][2] end,
		GetActiveWindow = function() return client.active end,
	}

	function env.FCFTab_UpdateColors(tab, selected)
		for _, name in ipairs({"ActiveLeft", "ActiveMiddle", "ActiveRight"}) do tab[name]:SetShown(selected) end
		local color = tab.selectedColorTable or env.NORMAL_FONT_COLOR
		tab.Text:SetTextColor(color.r, color.g, color.b)
		tab.glow:SetVertexColor(color.r, color.g, color.b)
	end
	local function UpdateAlpha(window)
		local tab = env[window:GetName() .. "Tab"]
		if not window.isDocked or window == dock.selected then
			alphas[tab] = {1, 0.4}
		else
			alphas[tab] = alerting[tab] and {1, 1} or {0.6, 0.2}
		end
		tab:SetAlpha(alphas[tab][window.hasBeenFaded and 1 or 2])
	end
	function client.UpdateTabs()
		for _, window in ipairs(dock.docked) do
			local tab = env[window:GetName() .. "Tab"]
			window:SetShown(window == dock.selected)
			UpdateAlpha(window)
			env.FCFTab_UpdateColors(tab, window == dock.selected)
			tab:SetParent(dock)
		end
	end
	function client.Alert(window, on)
		local tab = env[window:GetName() .. "Tab"]
		alerting[tab] = on or nil
		tab.glow:SetShown(on)
		UpdateAlpha(window)
	end
	function client.Select(window)
		dock.selected = window
		client.UpdateTabs()
	end
	function client.Undock(window)
		for i, docked in ipairs(dock.docked) do if docked == window then table.remove(dock.docked, i) end end
		window.isDocked = nil
		local tab = env[window:GetName() .. "Tab"]
		tab:SetParent(env.UIParent)
		alphas[tab] = {1, 0.4}
		window:Show()
		env.FCFTab_UpdateColors(tab, true)
		tab:SetAlpha(1)
	end
	-- As far as the mouse has brought it: 0 is away from the chat, 1 is over it for a while.
	function client.Fade(window, share)
		for _, each in ipairs(window == dock.selected and dock.docked or {window}) do
			local tab = env[each:GetName() .. "Tab"]
			each.hasBeenFaded = share > 0
			tab:SetAlpha(alphas[tab][2] + share * (alphas[tab][1] - alphas[tab][2]))
			if not each.isDocked then each.buttonFrame:SetAlpha(0.2 + 0.8 * share) end
		end
	end

	local function Texture(owner, name)
		local texture = owner:CreateTexture()
		texture:SetTexture("Interface\\ChatFrame\\" .. (name or "x"))
		texture:SetPoint("TOPLEFT", owner, "TOPLEFT", 0, 0)
		if name then env[name] = texture end
		return texture
	end
	local function Text(owner)
		local text = owner:CreateFontString()
		text:SetFont("Fonts\\ARIALN.TTF", 14, "")
		return text
	end

	local function CreateTab(name)
		local tab = env.CreateFrame("Button", name .. "Tab", env.UIParent)
		tab:SetSize(64, 32)
		for _, texture in ipairs(TAB_TEXTURES) do tab[texture] = Texture(tab) end
		for _, texture in ipairs({"ActiveLeft", "ActiveMiddle", "ActiveRight"}) do tab[texture] = Texture(tab) end
		tab.glow = Texture(tab, name .. "TabGlow")
		tab.glow:ClearAllPoints()
		tab.glow:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 8, 0)
		tab.glow:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -8, 0)
		tab.glow:Hide()
		tab.Text = tab:CreateFontString()
		tab.Text:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
		tab:SetAlpha(0.4)
		return tab
	end

	local function CreateBox(name, window)
		local box = env.CreateFrame("EditBox", name .. "EditBox", env.UIParent)
		box:SetPoint("TOPLEFT", window, "BOTTOMLEFT", -5, -2)
		box:SetPoint("RIGHT", window, "RIGHT", 16, 0)
		box:SetHeight(32)
		box:SetFont("Fonts\\ARIALN.TTF", 14, "")
		box:Hide()
		for _, part in ipairs({"Left", "Mid", "Right"}) do
			Texture(box, name .. "EditBox" .. part)
			box["focus" .. part] = Texture(box)
			box["focus" .. part]:Hide()
		end
		box.header, box.prompt = Text(box), Text(box)
		function box:SetFocusRegionsShown(shown)
			for _, part in ipairs({"Left", "Mid", "Right"}) do self["focus" .. part]:SetShown(shown) end
		end
		function box:SetFocusRegionVertexColors() end
		return box
	end

	function client.NewWindow(id, docked, shown)
		local name = "ChatFrame" .. id
		local tab = CreateTab(name)
		local window = env.CreateFrame("ScrollingMessageFrame", name, env.UIParent)
		window.GetID = function() return id end
		window:SetFrameLevel(5)
		window:SetSize(430, 120)
		window:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", docked and 32 or 600, 95)
		window:SetFont("Fonts\\ARIALN.TTF", 14, "")
		for _, method in ipairs({"GetMessageInfo", "GetNumMessages", "AddMessage"}) do
			window[method] = function() error("LUIm looked at the messages") end
		end
		for _, texture in ipairs(TEXTURES) do Texture(window, name .. texture) end
		window.Background = env[name .. "Background"]
		window.Background:ClearAllPoints()
		window.Background:SetPoint("TOPLEFT", window, "TOPLEFT", -2, 3)
		window.Background:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", 15, -6)
		window.buttonFrame = env.CreateFrame("Frame", name .. "ButtonFrame", window)
		window.buttonFrame.alpha = docked and 1 or 0.2
		window.editBox = CreateBox(name, window)
		window:SetScript("OnShow", function() client.saved[id] = true end)
		window:SetScript("OnHide", function() client.saved[id] = false end)
		env.CHAT_FRAMES[#env.CHAT_FRAMES + 1] = name
		window:SetShown(shown == true)
		tab:SetShown(docked == true or shown == true)
		alphas[tab] = {1, 0.4}
		env.FCFTab_UpdateColors(tab, true)
		if docked then
			window.isDocked = 1
			dock.docked[#dock.docked + 1] = window
		end
		return window
	end
	env.FCF_OpenTemporaryWindow = function()
		local window = client.NewWindow(#env.CHAT_FRAMES + 1, true)
		env[window:GetName() .. "Tab"].selectedColorTable = WHISPER
		client.UpdateTabs()
		return window
	end

	-- Enter, and then Escape or the message is sent.
	function client.Open(window)
		local box = window.editBox
		client.active = box
		box:Show()
		box:SetFocusRegionsShown(true)
		box:SetAlpha(1)
		box:SetFocusRegionVertexColors({r = 0.25, g = 1, b = 0.25})
	end
	function client.Close(window)
		local box = window.editBox
		client.active = nil
		if client.style == "classic" then return box:Hide() end
		box:SetAlpha(0.35)
		box:SetFocusRegionsShown(false)
	end

	client.NewWindow(1, true, true)
	client.NewWindow(2, true)
	client.NewWindow(3, false, true)
	client.NewWindow(4, false)
	local filters = env.CreateFrame("Frame", "CombatLogQuickButtonFrame_Custom", env.ChatFrame2Tab)
	Texture(filters, "CombatLogQuickButtonFrame_CustomTexture")
	env.ChatFrame2.CombatLogQuickButtonFrame = filters
	dock.selected = env.ChatFrame1
	client.UpdateTabs()
	local friends = env.CreateFrame("Button", "QuickJoinToastButton", env.UIParent)
	friends.Toast = env.CreateFrame("Frame", nil, friends)
	client.dock, client.friends = dock, friends
	ui.Update(0)
	return client
end

-- Prat with its modules as AceAddon makes them: the state is set before the module does anything.
local function AddPrat(game, on)
	local env = game.env
	local prat = {modules = {}, log = {}}
	env.Prat3DB = env.Prat3DB or {}
	env.C_AddOns.IsAddOnLoaded = function() return false end
	prat.db = env.LibStub("AceDB-3.0"):New("Prat3DB", {profile = {modules = {["*"] = 3}}}, true)
	for _, name in ipairs({"Editbox", "Buttons", "OriginalButtons", "ChatTabs", "SideTabs", "Font", "Frames", "Timestamps", "Bubbles", "Fading"}) do
		local module = {db = prat.db:RegisterNamespace("Prat_" .. name, {profile = {on = on[name] == true, font = name == "Bubbles" or nil, fontsize = name == "Bubbles" and 14 or nil}}), enabled = on[name] == true}
		function module:IsEnabled() return self.enabled end
		function module:SetEnabledState(state) self.enabled = state end
		function module:OnValueChanged() end
		function module:Set(state)
			self:SetEnabledState(state)
			prat.log[#prat.log + 1] = name .. (state and " on" or " off")
			if self.OnSet then self.OnSet(state) end
		end
		prat.modules[name] = module
	end
	prat.Addon = {
		GetModule = function(_, name, silent) return prat.modules[name] or not silent and error("no module") or nil end,
		UpdateProfile = function()
			env.C_Timer.After(0, function()
				for _, module in pairs(prat.modules) do module:Set(module.db.profile.on) end
			end)
		end,
	}
	prat.db.RegisterCallback(prat, "OnProfileChanged", function() prat.Addon.UpdateProfile() end)
	env.Prat = prat
	return prat
end

local function Start(options)
	options = options or {}
	local game = Load({forever = options.forever, savedVariables = options.savedVariables})
	local client = Client(game, options)
	if options.before then options.before(game, client) end
	game.Login()
	if not options.noUpdate then game.ui.Update(0) end
	return game, client, game.LUIm:GetModule("Chat"), game.env
end

local function Find(module, frame)
	for _, window in ipairs(module.windows) do if window.frame == frame then return window end end
end
local function CheckErrors(game, why) Check(#game.ui.errors == 0, why .. ": " .. tostring(game.ui.errors[1])) end

-- Everything of a client that LUIm may change, to compare it later.
local function Snapshot(env, client)
	local list = {}
	local function Add(name, region)
		local points = {}
		for i = 1, region:GetNumPoints() do
			local point, to, toPoint, x, y = region:GetPoint(i)
			points[i] = table.concat({point, tostring(to), toPoint, x, y}, " ")
		end
		local font = region.font or {}
		list[name] = table.concat({tostring(region.shown), tostring(region.alpha), tostring(region.texture), tostring(font.file), tostring(font.size),
			tostring(font.flags), table.concat(region.textColor or {}, ","), tostring(region.mouse ~= false), table.concat(points, ";")}, "|")
	end
	for _, name in ipairs(env.CHAT_FRAMES) do
		local window, tab = env[name], env[name .. "Tab"]
		local box = window.editBox
		for _, region in ipairs({window, tab, box, window.buttonFrame}) do Add(region:GetName(), region) end
		for _, texture in ipairs(TEXTURES) do Add(name .. texture, env[name .. texture]) end
		for key, region in pairs(tab) do if type(region) == "table" and region.kind and key ~= "parent" then Add(name .. "Tab." .. key, region) end end
		for key, region in pairs(box) do if type(region) == "table" and region.kind and key ~= "parent" then Add(name .. "Box." .. key, region) end end
		for _, part in ipairs({"Left", "Mid", "Right"}) do Add(name .. "Box" .. part, env[name .. "EditBox" .. part]) end
	end
	Add("dock", client.dock)
	Add("friends", client.friends)
	Add("filters", env.CombatLogQuickButtonFrame_CustomTexture)
	return list
end
local function CheckSame(before, after, why)
	for name, value in pairs(before) do Check(after[name] == value, why .. ": " .. name .. "\n" .. value .. "\n" .. tostring(after[name])) end
end

for _, forever in ipairs({false, true}) do
	-- ##### Panel ####################################################################################################
	local before
	local game, client, module, env = Start({forever = forever, before = function(game, client) before = Snapshot(game.env, client) end})
	local ui, LUIm = game.ui, game.LUIm
	CheckErrors(game, "it starts")
	local general, alone = Find(module, env.ChatFrame1), Find(module, env.ChatFrame3)
	Check(#module.windows == 4, "all windows are known")
	Check(Is(general.text, 30, 89, 447, 129), "the panel is where the background of the game was")
	Check(Is(general.whole, 30, 89, 447, 155), "and with the tabs 26 higher")
	Check(general.text:GetFrameLevel() < env.ChatFrame1:GetFrameLevel(), "behind the text")
	Check(general.text.backdrop.fill.color[4] == 0.3 and general.text.backdrop.pieces[1].color[4] == 0.3, "the shadow is as faint as the surface")
	for _, texture in ipairs(TEXTURES) do Check(not env["ChatFrame1" .. texture]:IsShown(), "no second background: " .. texture) end
	Check(not env.CombatLogQuickButtonFrame_CustomTexture:IsShown(), "nor one behind the filters of the combat log")
	Check(general.text:IsVisible() and not Find(module, env.ChatFrame2).text:IsVisible() and alone.text:IsVisible(), "one panel for the docked windows, one for the other")
	client.Select(env.ChatFrame2)
	Check(not general.text:IsVisible() and Find(module, env.ChatFrame2).text:IsVisible(), "it goes with the chosen window")
	client.Select(env.ChatFrame1)

	-- ##### Tabs #####################################################################################################
	local tab, other = env.ChatFrame1Tab, env.ChatFrame2Tab
	for _, name in ipairs(TAB_TEXTURES) do Check(not tab[name]:IsShown(), "no texture of the game: " .. name) end
	Check(not tab.ActiveLeft:IsShown() and general.line:IsShown() and not Find(module, env.ChatFrame2).line:IsShown() and alone.line:IsShown(), "a line below the chosen one")
	local r, g, b = LUIm:GetAccent()
	Check(general.line:GetHeight() == 2 and general.line.color[1] == r and general.line.color[2] == g and general.line.color[3] == b, "2 high, in the accent")
	Check(tab.Text.textColor[1] == 1 and tab.Text.textColor[3] == 1 and other.Text.textColor[1] < 1, "the others are darker")
	Check(tab.Text.font.file == LUIm:GetMedia("font", "LUIm Noto Sans") and tab.Text.font.size == 10, "in the font of LUIm, as large as before")
	client.Select(env.ChatFrame2)
	Check(not general.line:IsShown() and Find(module, env.ChatFrame2).line:IsShown() and not other.ActiveLeft:IsShown(), "the line follows the choice")
	client.Select(env.ChatFrame1)

	Check(client.dock:GetAlpha() == 0 and env.ChatFrame3Tab:GetAlpha() == 0, "no tabs without the mouse")
	Check(general.whole:GetAlpha() == 0 and general.text:GetAlpha() == 1, "nor their part of the panel")
	client.Fade(env.ChatFrame1, 0.5)
	Check(Near(client.dock:GetAlpha(), 0.5) and tab:GetAlpha() == 1 and other:GetAlpha() == 1, "they fade in together: " .. client.dock:GetAlpha())
	Check(Near(general.whole:GetAlpha(), 0.5) and Near(general.text:GetAlpha(), 0.5), "with the panel")
	Check(env.ChatFrame3Tab:GetAlpha() == 0, "but not the ones of another window")
	client.Fade(env.ChatFrame1, 1)
	Check(client.dock:GetAlpha() == 1 and general.whole:GetAlpha() == 1 and general.text:GetAlpha() == 0, "until they are there")
	client.Select(env.ChatFrame2)
	Check(client.dock:GetAlpha() == 1 and Find(module, env.ChatFrame2).whole:GetAlpha() == 1, "a click on another tab changes nothing")
	client.Fade(env.ChatFrame2, 0)
	Check(client.dock:GetAlpha() == 0 and Find(module, env.ChatFrame2).whole:GetAlpha() == 0, "and they go")
	client.Select(env.ChatFrame1)
	client.Fade(env.ChatFrame3, 0.5)
	Check(Near(env.ChatFrame3Tab:GetAlpha(), 0.5) and Near(alone.whole:GetAlpha(), 0.5) and client.dock:GetAlpha() == 0, "a window that stands alone has its own")
	client.Fade(env.ChatFrame3, 0)

	-- ##### Whispers #################################################################################################
	local whisper = env.FCF_OpenTemporaryWindow()
	local window = Find(module, whisper)
	local whisperTab = env[whisper:GetName() .. "Tab"]
	Check(window and not env[whisper:GetName() .. "Background"]:IsShown() and not whisperTab.Left:IsShown(), "a window for a whisper looks the same at once")
	Check(whisperTab.Text.textColor[1] == WHISPER.r and whisperTab.Text.textColor[2] == WHISPER.g, "but keeps its color")
	Check(client.dock:GetAlpha() == 0, "alone it shows nothing")
	client.Alert(whisper, true)
	Check(client.dock:GetAlpha() == 1 and general.whole:GetAlpha() == 1, "a new whisper shows the tabs")
	Check(whisperTab.glow:IsShown() and whisperTab.glow:GetHeight() == 2 and whisperTab.glow:GetTexture() == nil, "with a line that blinks")
	client.Fade(env.ChatFrame1, 0.5)
	client.Fade(env.ChatFrame1, 0)
	Check(client.dock:GetAlpha() == 1, "also when the mouse was there")
	client.Alert(whisper, false)
	Check(client.dock:GetAlpha() == 0 and general.whole:GetAlpha() == 0, "until it is read")
	client.Undock(whisper)
	client.Fade(whisper, 0)
	Check(whisperTab:GetAlpha() == 0 and window.text:IsVisible() and window.line:IsShown(), "it can stand alone")
	CheckErrors(game, "so far")

	-- ##### Box ######################################################################################################
	local box = env.ChatFrame1EditBox
	client.Fade(env.ChatFrame1, 1)
	client.Open(env.ChatFrame1)
	Check(Is(box, 30, 218, 447, 26), "the box is where the tabs are: " .. box:GetLeft() .. " " .. box:GetBottom() .. " " .. box:GetWidth() .. " " .. box:GetHeight())
	Check(client.dock:GetAlpha() == 0 and general.whole:GetAlpha() == 0 and general.text:GetAlpha() == 1, "and takes their place")
	Check(not env.ChatFrame1EditBoxLeft:IsShown() and not box.focusLeft:IsShown(), "without the textures of the game")
	Check(general.boxFill:IsVisible() and general.boxFill.color[4] == 0.7, "darker than the chat")
	Check(general.boxShadow.fill.color[4] == 0 and general.boxShadow.pieces[1].color[4] == 0.7, "with a shadow around it")
	Check(general.boxEdge.top:IsShown() and general.boxEdge.top.color[1] == 0.25 and general.boxEdge.left.color[2] == 1, "its edge has the color of the channel")
	Check(box.font.file == LUIm:GetMedia("font", "LUIm Noto Sans") and box.font.size == 14 and box.header.font.file == box.font.file, "and the font")
	client.Fade(env.ChatFrame1, 0)
	client.Fade(env.ChatFrame1, 0.5)
	Check(client.dock:GetAlpha() == 0, "the mouse does not bring the tabs back while typing")
	client.Close(env.ChatFrame1)
	Check(not box:IsShown() and Near(client.dock:GetAlpha(), 0.5), "but afterwards")
	client.Fade(env.ChatFrame1, 0)

	-- ##### Buttons ##################################################################################################
	Check(env.ChatFrame1.buttonFrame:GetAlpha() == 0 and client.friends:GetAlpha() == 0 and env.ChatFrame3.buttonFrame:GetAlpha() == 0, "the buttons go with the tabs")
	Check(client.friends.Toast.ignoreParentAlpha, "but not what pops up there")
	client.Fade(env.ChatFrame1, 1)
	Check(env.ChatFrame1.buttonFrame:GetAlpha() == 1 and client.friends:GetAlpha() == 1, "and come with them")
	client.Fade(env.ChatFrame1, 0)
	client.Fade(env.ChatFrame3, 1)
	Check(env.ChatFrame3.buttonFrame:GetAlpha() == 1 and env.ChatFrame1.buttonFrame:GetAlpha() == 0, "each with its window")
	client.Fade(env.ChatFrame3, 0)

	-- ##### Dock #####################################################################################################
	local switch
	for _, feature in ipairs(LUIm:GetModule("Dock").features) do if feature.id == "chat" then switch = feature end end
	client.Fade(env.ChatFrame1, 1)
	switch.set(false)
	Check(not general.text:IsVisible() and not general.whole:IsVisible() and not alone.text:IsVisible() and not env.ChatFrame3Tab:IsVisible(), "the switch of the dock hides the panels too")
	Check(client.friends:GetAlpha() == 0, "and the button for friends, even when the mouse has just left")
	client.Fade(env.ChatFrame1, 0.5)
	client.Alert(env.ChatFrame2, true)
	client.Select(env.ChatFrame1)
	Check(not general.whole:IsVisible() and not client.dock:IsVisible() and client.friends:GetAlpha() == 0, "neither the mouse nor a whisper brings anything back")
	client.Open(env.ChatFrame1)
	Check(box:IsVisible() and general.boxFill:IsVisible() and not general.text:IsVisible(), "the player can still type")
	client.Close(env.ChatFrame1)
	client.Alert(env.ChatFrame2, false)
	client.Fade(env.ChatFrame1, 0)
	switch.set(true)
	Check(general.text:IsVisible() and alone.text:IsVisible() and client.dock:IsVisible() and client.dock:GetAlpha() == 0, "and everything is back")

	-- ##### Settings #################################################################################################
	local rows = {}
	for _, section in ipairs(module:CreateSections()) do
		for _, row in ipairs(section.rows) do
			rows[#rows + 1] = row
			if row.kind == "text" and not section.hidden then Check(row.hidden(), "nor about its speech bubbles") end
		end
		if section.hidden then Check(section.hidden(), "nothing about Prat without Prat") end
	end
	local function Row(name, n)
		for _, row in ipairs(rows) do
			if row.name == name then
				if (n or 1) == 1 then return row end
				n = n - 1
			end
		end
	end
	Row("Background").set(0.5)
	Row("Background", 2).set(1)
	Check(general.text.backdrop.fill.color[4] == 0.5 and general.boxFill.color[4] == 1, "both can be darker")
	Row("Font").set("LUIm Prototype")
	Check(env.ChatFrame1.font.file == LUIm:GetMedia("font", "LUIm Prototype") and env.ChatFrame1.font.size == 14 and tab.Text.font.size == 10, "another font, with the same sizes")
	Row("Always show the tabs").set(true)
	Check(client.dock:GetAlpha() == 1 and env.ChatFrame3Tab:GetAlpha() == 1 and alone.whole:GetAlpha() == 1, "tabs that stay")
	Check(Row("Hide the buttons too").disabled(), "and the buttons with them")
	client.Open(env.ChatFrame1)
	Check(client.dock:GetAlpha() == 0, "but the box still takes their place")
	client.Close(env.ChatFrame1)
	Row("Always show the tabs").set(false)
	Check(not Row("Hide the buttons too").disabled(), "tabs that go can take them along")
	Row("Hide the buttons too").set(false)
	Check(env.ChatFrame1.buttonFrame:GetAlpha() == 1 and Near(env.ChatFrame3.buttonFrame:GetAlpha(), 0.2) and not client.friends.Toast.ignoreParentAlpha, "buttons as the game has them")
	client.Fade(env.ChatFrame3, 0.5)
	Check(Near(env.ChatFrame3.buttonFrame:GetAlpha(), 0.6), "and fades them")
	client.Fade(env.ChatFrame3, 0)
	Row("Hide the buttons too").set(true)
	LUIm:SetAccentCustom(true)
	LUIm:SetAccentColor(0.25, 0.5, 0.75)
	Check(general.line.color[1] == 0.25, "the line follows the accent")

	-- The player chooses another size in the menu of a tab.
	env.ChatFrame1:SetFont(env.ChatFrame1.font.file, 18, "")
	module:Update()
	Check(env.ChatFrame1.font.size == 18, "the size is the one of the game")
	env.ChatFrame1:SetFont(env.ChatFrame1.font.file, 14, "")

	-- ##### Combat ###################################################################################################
	ui.combat = true
	local second = env.FCF_OpenTemporaryWindow()
	Check(Find(module, second).boxTaken and Find(module, second).tabTaken, "a whisper in a fight looks the same")
	game.EndCombat()

	-- ##### Off ######################################################################################################
	client.Open(env.ChatFrame1)
	client.Close(env.ChatFrame1)
	module:SetEnabled(false)
	local after = Snapshot(env, client)
	CheckSame(before, after, "turned off, everything is as before")
	client.Fade(env.ChatFrame1, 1)
	client.Alert(second, true)
	client.Alert(second, false)
	Check(client.dock:GetAlpha() == 1 and tab:GetAlpha() == 1 and Near(other:GetAlpha(), 0.6), "and is left alone")
	client.Fade(env.ChatFrame1, 0)
	env.FCF_OpenTemporaryWindow()
	Check(tab.ActiveLeft:IsShown() and tab.Left:IsShown() and Near(tab:GetAlpha(), 0.4), "also by the game's own events")
	Row("Background").set(0.2)
	Check(not general.text:IsShown(), "a setting does not turn it on")
	module:SetEnabled(true)
	Check(general.text:IsVisible() and general.text.backdrop.fill.color[4] == 0.2 and client.dock:GetAlpha() == 0 and not tab.Left:IsShown(), "on again")
	CheckErrors(game, "at the end")

	-- Off before the login: nothing is touched.
	game, client, module, env = Start({forever = forever, before = function(game, client) before = Snapshot(game.env, client) end,
		savedVariables = {profileKeys = {["Player - Realm"] = "Default"}, profiles = {Default = {modules = {Chat = false}}}}})
	Check(#module.windows == 0, "a module that is off knows no window")
	CheckSame(before, Snapshot(env, client), "off from the start")
end

-- ##### The other style ##############################################################################################
do -- the box is always there, and waits
	local game, client, module, env = Start({style = "im", before = function(_, client) client.idle = true end})
	local box, window = env.ChatFrame1EditBox, Find(module, env.ChatFrame1)
	box:Show()
	client.Close(env.ChatFrame1)
	Check(box:IsShown() and box:GetAlpha() == 0 and box.mouse == false and box.prompt:GetAlpha() == 0, "a box that waits is not seen, and not in the way of the tabs")
	client.Open(env.ChatFrame1)
	Check(box:GetAlpha() == 1 and box.mouse and box.prompt:GetAlpha() == 1 and window.typing, "only while the player types")
	client.Close(env.ChatFrame1)
	Check(box:GetAlpha() == 0 and not window.typing, "and gone again")
	module:SetEnabled(false)
	Check(Near(box:GetAlpha(), 0.35) and box.mouse and box.prompt:GetAlpha() == 1, "off, it waits as before")
	CheckErrors(game, "the other style")
end

-- ##### A client without some parts ##################################################################################
do
	local game, _, module = Start({before = function(game)
		local env = game.env
		env.ChatFrameUtil, env.FCFTab_UpdateColors, env.FCF_OpenTemporaryWindow, env.QuickJoinToastButton, env.CHAT_FRAME_TEXTURES = nil, nil, nil, nil, nil
		for i = 1, 4 do
			env["ChatFrame" .. i].editBox, env["ChatFrame" .. i .. "EditBox"], env["ChatFrame" .. i].buttonFrame = nil, nil, nil
			env["ChatFrame" .. i .. "Tab"].glow = nil
		end
	end})
	CheckErrors(game, "parts may be missing")
	module:SetEnabled(false)
	CheckErrors(game, "also when it is turned off")
end

-- ##### Settings of Text and Box #####################################################################################
do
	local sizes = {}
	local game, client, module, env = Start({before = function(game)
		game.env.SetChatWindowSize = function(id, size) sizes[id] = size end
		for i, name in ipairs(game.env.CHAT_FRAMES) do
			local window = game.env[name]
			window.fading = i ~= 3
			function window:SetFading(fading) self.fading = fading end
			function window:GetFading() return self.fading end
		end
	end})
	local ui, LUIm, main, alone = game.ui, game.LUIm, env.ChatFrame1, env.ChatFrame3
	local rows = {}
	for _, section in ipairs(module:CreateSections()) do
		for _, row in ipairs(section.rows) do if row.name then rows[rows[row.name] and row.name .. " 2" or row.name] = row end end
	end
	local function Font(frame) local _, size, flags = frame:GetFont() return size .. flags end

	-- The outline.
	local before = Font(main)
	Check(before == "14" and rows["Outline"].get() == "", "as in the game by default")
	rows["Outline"].set("OUTLINE")
	Check(Font(main) == "14OUTLINE" and Font(alone) == "14OUTLINE", "thin, for all windows")
	rows["Outline"].set("THICKOUTLINE")
	Check(Font(main) == "14THICKOUTLINE", "thick")
	rows["Font size"].set(18)
	Check(Font(main) == "18THICKOUTLINE" and sizes[1] == 18 and rows["Font size"].get() == 18, "with another size, which the game saves")
	rows["Outline"].set("")
	Check(Font(main) == "18", "and without an outline again")
	rows["Font size"].set(14)
	Check(rows["Font size"].setOnRelease and not rows["Font size"].hidden() and not rows["Font size"].disabled(), "the size is only saved when the mouse lets go")

	-- Somebody else, such as Prat, sets an outline while the font is the one of LUIm.
	main:SetFont("x", 14, "OUTLINE")
	module:Update()
	Check(Font(main) == "14OUTLINE" and main.font.file == LUIm:GetMedia("font", "LUIm Noto Sans"), "it stays")
	rows["Outline"].set("THICKOUTLINE")
	rows["Outline"].set("")
	Check(Font(main) == "14OUTLINE", "also after another one of LUIm")
	main:SetFont("x", 14, "")
	module:Update()
	Check(Font(main) == "14", "and goes again")

	-- Old lines.
	Check(main.fading and not alone.fading, "nothing about old lines by default")
	rows["Keep old lines"].set(true)
	Check(not main.fading and not alone.fading, "they stay")
	module:Update()
	rows["Keep old lines"].set(false)
	Check(main.fading and not alone.fading, "as each window had it")

	-- The box below the text.
	local window = Find(module, main)
	client.Fade(main, 1)
	client.Open(main)
	local box, background = main.editBox, main.Background
	Check(Near(box:GetBottom(), background:GetTop()) and client.dock:GetAlpha() == 0, "in the place of the tabs by default")
	rows["Below the text"].set(true)
	Check(Near(box:GetTop(), background:GetBottom()) and Near(box:GetLeft(), background:GetLeft()) and Near(box:GetRight(), background:GetRight()) and Near(box:GetHeight(), 26), "below the text")
	Check(client.dock:GetAlpha() == 1 and window.whole:GetAlpha() == 1, "the tabs stay while the player types")
	client.Close(main)
	Check(client.dock:GetAlpha() == 1, "and afterwards")
	client.Fade(main, 0)
	client.Open(main)
	Check(client.dock:GetAlpha() == 0 and window.whole:GetAlpha() == 0, "without the mouse they are gone as always")
	client.Close(main)
	client.Fade(alone, 1)
	client.Open(alone)
	Check(env.ChatFrame3Tab:GetAlpha() == 1, "also for a window that stands alone")
	rows["Below the text"].set(false)
	Check(env.ChatFrame3Tab:GetAlpha() == 0, "above again it takes their place")
	client.Close(alone)

	-- Another profile, and the module off.
	for name, value in pairs({["Outline"] = "OUTLINE", ["Keep old lines"] = true, ["Below the text"] = true}) do rows[name].set(value) end
	LUIm.db:SetProfile("Other")
	Check(Font(main) == "14" and main.fading and Near(box:GetBottom(), background:GetTop()), "another profile")
	LUIm.db:SetProfile("Default")
	Check(Font(main) == "14OUTLINE" and not main.fading and Near(box:GetTop(), background:GetBottom()), "the first one again")
	module:SetEnabled(false)
	Check(Font(main) == "14" and main.fading and not alone.fading and main.font.file == "Fonts\\ARIALN.TTF" and box.points[1][2] == main, "turned off all of it is as in the game")
	rows["Keep old lines"].set(false)
	rows["Keep old lines"].set(true)
	rows["Outline"].set("THICKOUTLINE")
	Check(main.fading and Font(main) == "14", "settings wait")
	module:SetEnabled(true)
	Check(not main.fading and Font(main) == "14THICKOUTLINE", "for the module")
	CheckErrors(game, "text and box")
end

-- Prat decides whether lines fade, and about the font and its size.
do
	local prat
	local game, _, module, env = Start({before = function(game)
		prat = AddPrat(game, {Fading = true, Font = true})
		game.env.SetChatWindowSize = function() end
		local window = game.env.ChatFrame1
		window.fading = true
		function window:SetFading(fading) self.fading = fading end
		function window:GetFading() return self.fading end
	end})
	local rows = {}
	for _, section in ipairs(module:CreateSections()) do
		for _, row in ipairs(section.rows) do if row.name then rows[row.name] = rows[row.name] or row end end
	end
	Check(module:DescribePrat() == nil, "nothing to say at the top of the page: that part of Prat is always on")
	Check(rows["Keep old lines"].disabled() and rows["Keep old lines"].desc():find("Prat", 1, true), "the setting says it")
	Check(rows["Font size"].disabled() and rows["Font size"].desc():find("Prat", 1, true), "and so does the one for the size")
	rows["Keep old lines"].set(true)
	Check(env.ChatFrame1.fading, "LUIm leaves it alone")
	prat.modules.Fading:Set(false)
	game.ui.Update(0)
	Check(not env.ChatFrame1.fading and not rows["Keep old lines"].disabled(), "until it is turned off in Prat")
	prat.modules.Fading.OnSet = function() env.ChatFrame1:SetFading(true) end
	prat.modules.Fading:Set(true)
	game.ui.Update(0)
	Check(env.ChatFrame1.fading and Find(module, env.ChatFrame1).fading == nil, "then it is Prat's again")
	CheckErrors(game, "Prat and old lines")
end

-- ##### Prat #########################################################################################################
do
	local prat
	local game, client, module, env = Start({before = function(game) prat = AddPrat(game, {Editbox = true, Buttons = true, Font = true, Frames = true}) end})
	local ui, window = game.ui, Find(module, env.ChatFrame1)
	Check(not window.boxTaken and env.ChatFrame1EditBoxLeft:IsShown() and env.ChatFrame1.buttonFrame:GetAlpha() == 1, "what Prat styles is left alone")
	Check(window.tabTaken and window.text:IsVisible() and env.ChatFrame1.font.file == game.LUIm:GetMedia("font", "LUIm Noto Sans"), "and only that")
	client.Fade(env.ChatFrame1, 1)
	client.Open(env.ChatFrame1)
	Check(client.dock:GetAlpha() == 1, "its box does not take the place of the tabs")
	client.Close(env.ChatFrame1)
	client.Fade(env.ChatFrame1, 0)
	local sections = module:CreateSections()
	Check(not sections[1].hidden() and sections[1].rows[1].text():find("the box to type into, the buttons beside the chat.", 1, true), "which the page says: " .. sections[1].rows[1].text())
	Check(sections[4].rows[1].disabled() and sections[3].rows[2].disabled() and sections[2].rows[4].name == "Background" and not sections[2].rows[4].disabled(), "and its settings cannot be changed")

	-- Turned off and on in Prat.
	prat.modules.Editbox:Set(false)
	Check(not window.boxTaken, "Prat puts its things away first")
	ui.Update(0)
	Check(window.boxTaken and not env.ChatFrame1EditBoxLeft:IsShown(), "then LUIm takes over")
	local seen
	prat.modules.Editbox.OnSet = function() seen = env.ChatFrame1EditBoxLeft:IsShown() end
	prat.modules.Editbox:Set(true)
	Check(seen and not window.boxTaken, "and the box is the one of the game again before Prat changes it")
	prat.modules.Font.db.profile.fontface = "Something"
	prat.modules.Font:OnValueChanged()
	prat.modules.Frames.db.profile.framealphastatic = true
	for _, texture in ipairs(TEXTURES) do env["ChatFrame1" .. texture]:Hide() end
	prat.modules.Frames:OnValueChanged()
	ui.Update(0)
	Check(not window.text:IsShown() and window.font == nil, "it follows a setting of Prat")
	prat.modules.ChatTabs:Set(true)
	Check(not window.text:IsShown() and not window.tabTaken and env.ChatFrame1Tab.Left:IsShown() and client.dock:GetAlpha() == 1, "the other parts can be Prat's too")
	Check(not env.ChatFrame1Background:IsShown(), "a background that Prat has hidden stays so")
	prat.modules.Frames.db.profile.framealphastatic = false
	prat.modules.Frames.OnSet = function() for _, texture in ipairs(TEXTURES) do env["ChatFrame1" .. texture]:Show() end end
	prat.modules.Frames:Set(true)
	ui.Update(0)
	Check(window.text:IsShown() and not env.ChatFrame1Background:IsShown(), "a background of the game that Prat brings back goes again")
	CheckErrors(game, "Prat")

	-- Prat starts after LUIm and drops the font of the last session.
	game, client, module, env = Start({before = function(game)
		prat = AddPrat(game, {Font = true})
		prat.modules.Font.db.profile.fontface = "Something"
	end, noUpdate = true})
	Check(env.ChatFrame1.font.file == "Fonts\\ARIALN.TTF", "a font that Prat has set stays")
	prat.modules.Font.db.profile.fontface = nil
	game.ui.Update(0)
	Check(env.ChatFrame1.font.file == game.LUIm:GetMedia("font", "LUIm Noto Sans"), "one that it forgets does not")

	-- The installer: only in a copy, and only what LUIm does.
	game = Start({before = function(game)
		game.env.Prat3DB = {profileKeys = {["Player - Realm"] = "Default"}, namespaces = {Prat_Font = {profiles = {Default = {size = {ChatFrame1 = 14}}}}}}
		prat = AddPrat(game, {Editbox = true, Buttons = true, Font = true, Timestamps = true, Bubbles = true})
	end})
	env, module = game.env, game.LUIm:GetModule("Chat")
	local installer = game.LUIm.Installer
	installer:Show()
	installer.window:OpenPage("addons")
	game.ui.Update(1)
	local blocks = installer.window.pages.view.blocks
	Check(blocks[1].entries[2].row.label:GetText():find("LUIm Default", 1, true), "the installer offers a copy for Prat")
	blocks[1].entries[3].row.spec.set(true)
	blocks[2].entries[1].row.spec.buttons[1].onClick()
	game.ui.Update(1)
	game.ui.Update(1)
	CheckErrors(game, "setting it up")
	Check(prat.db:GetCurrentProfile() == "LUIm Default", "Prat uses the copy")
	Check(not prat.modules.Editbox.enabled and not prat.modules.Buttons.enabled and not prat.modules.OriginalButtons.enabled, "what LUIm does is off")
	Check(prat.modules.Font.enabled and prat.modules.Timestamps.enabled and prat.modules.Font.db.profile.size.ChatFrame1 == 14, "the rest is as before")
	Check(Find(module, env.ChatFrame1).boxTaken, "and LUIm has the box at once")
	local saved = env.Prat3DB.namespaces
	Check(prat.modules.Bubbles.db.profile.fontsize == 11 and prat.modules.Bubbles.enabled and not (saved.Prat_Bubbles.profiles.Default or {}).fontsize, "speech bubbles are smaller, in the copy only")
	local function Hint()
		for _, section in ipairs(module:CreateSections()) do
			for _, row in ipairs(section.rows) do if row.kind == "text" and not section.hidden then return not row.hidden() end end
		end
	end
	Check(Hint(), "the settings say who sets their size")
	prat.modules.Bubbles.db.profile.font = false
	Check(not Hint(), "but not when Prat leaves their font alone")
	prat.modules.Bubbles.db.profile.font, prat.modules.Bubbles.db.profile.fontsize = true, 12
	blocks[1].entries[3].row.spec.set(true)
	blocks[2].entries[1].row.spec.buttons[1].onClick()
	game.ui.Update(1)
	Check(prat.modules.Bubbles.db.profile.fontsize == 12, "a size the player has chosen stays")
	Check(saved.Prat_Editbox.profiles.Default == nil or saved.Prat_Editbox.profiles.Default.on == nil, "the profile of the player is unchanged")
	prat.db:SetProfile("Default")
	game.ui.Update(1)
	game.ui.Update(1)
	Check(prat.modules.Editbox.enabled and not Find(module, env.ChatFrame1).boxTaken, "and brings everything back")
	CheckErrors(game, "at the end")
end

-- ##### The installer: the size of the text ##########################################################################
do
	local function Open(options)
		options = options or {}
		local sizes = {}
		local game, client, module, env = Start({savedVariables = options.saved, before = function(game, client)
			game.env.SetChatWindowSize = options.noSize == nil and function(id, size) sizes[id] = size end or nil
			local other = game.env.ChatFrame3
			local file, _, flags = other:GetFont()
			other:SetFont(file, 16, flags)
			if options.prat then AddPrat(game, options.prat) end
			if options.before then options.before(game.env, client) end
		end})
		local installer = game.LUIm.Installer
		installer:Show()
		installer:SetWay("steps")
		installer.window:OpenPage("chat")
		game.ui.Update(1)
		CheckErrors(game, "the page opens")
		local function IsShown(i) return not installer.window.pages.view.blocks[1].entries[i].hidden end
		return game, env, sizes, installer.window.pages.view.blocks[1].entries[1].spec, IsShown, module, client
	end
	local function Size(window) return select(2, window:GetFont()) end

	local game, env, sizes, toggle, IsShown, module, client = Open()
	local installer = game.LUIm.Installer
	Check(IsShown(1) and toggle.get() == true and not toggle.disabled(), "it is chosen at the first time")
	Check(not IsShown(3) and not IsShown(4), "nothing is said about Prat")
	Check(Size(env.ChatFrame1) == 14 and next(sizes) == nil, "and waits for the click")
	local whisper = env.FCF_OpenTemporaryWindow()
	whisper.GetID = function() return 11 end
	installer:Install()
	game.ui.Update(1)
	Check(Size(env.ChatFrame1) == 12 and Size(env.ChatFrame2) == 12 and sizes[1] == 12 and sizes[2] == 12, "then the game shows it and saves it")
	Check(Size(env.ChatFrame3) == 16 and not sizes[3], "a window with a size of its own keeps it")
	Check(Size(whisper) == 12 and not sizes[11], "one for a whisper gets it, but nothing is saved for it")
	Check(env.ChatFrame1.font.file == game.LUIm:GetMedia("font", "LUIm Noto Sans"), "in the font of LUIm")
	installer:Show()
	installer.window:RefreshPage()
	Check(toggle.get() == true and toggle.disabled(), "afterwards there is nothing to do")
	env.ChatFrame1:SetFont("x", 14, "")
	installer.window:RefreshPage()
	Check(toggle.get() == false and not toggle.disabled(), "who has installed LUIm has to choose it")
	installer:Install()
	Check(Size(env.ChatFrame1) == 14 and sizes[1] == 12, "otherwise nothing changes")
	installer:Show()
	toggle.set(true)
	installer:Install()
	Check(Size(env.ChatFrame1) == 12, "and can")
	CheckErrors(game, "installing the size")

	game, env, sizes, toggle = Open()
	toggle.set(false)
	game.LUIm.Installer:Install()
	Check(Size(env.ChatFrame1) == 14 and next(sizes) == nil, "it can be left out at the first time too")
	for name, options in pairs({["without the function of the game"] = {noSize = true}, ["with Prat, which has a size of its own"] = {prat = {Font = true}}}) do
		game, env, sizes, toggle, IsShown = Open(options)
		Check(not IsShown(1) and not IsShown(2) and IsShown(3) == (options.prat ~= nil), "there is no choice " .. name)
		game.LUIm.Installer:Install()
		game.ui.Update(1)
		Check(Size(env.ChatFrame1) == 14 and next(sizes) == nil, "and nothing changes " .. name)
		CheckErrors(game, name)
	end
	game, env, sizes, toggle, IsShown = Open({prat = {Bubbles = true}})
	Check(IsShown(1) and IsShown(4), "with Prat it says where the bubbles get smaller")

	-- What every layout gives the chat.
	for _, layout in ipairs(game.LUIm.layouts) do
		local settings = game.LUIm:GetLayoutSettings(game.LUIm:GetModule("Chat"), layout.id)
		Check(settings.font == "LUIm Noto Sans" and settings.opacity == 0.3 and settings.boxOpacity == 0.7, "font and backgrounds are the same in every layout: " .. layout.id)
	end
end

-- ##### Values Nobody Planned For ####################################################################################
for _, forever in ipairs({false, true}) do
	local before
	local game, client, module, env = Start({forever = forever, before = function(game, client)
		game.env.SetChatWindowSize = function() end
		before = Snapshot(game.env, client)
	end})
	local ui = game.ui
	local function Regions()
		client.Open(env.ChatFrame1)
		client.Fade(env.ChatFrame1, 1)
		client.Fade(env.ChatFrame3, 0.5)
		client.Close(env.ChatFrame1)
		local list = {}
		for _, name in ipairs(env.CHAT_FRAMES) do list[name], list[name .. "Tab"], list[name .. "Box"] = env[name], env[name .. "Tab"], env[name].editBox end
		return list
	end
	dofile("tests/fixtures/sweep.lua")(ui, Check, module:CreateSections(), Regions, function(why)
		local window = Find(module, env.ChatFrame1)
		local general, box = window.text, env.ChatFrame1.editBox
		Check(general.backdrop.fill.color[4] == general.backdrop.pieces[1].color[4], why .. ": the shadow is as faint as the surface")
		Check(select(2, box:GetFont()) <= box:GetHeight(), why .. ": the text fits into the box")
	end)
	client.Fade(env.ChatFrame1, 0)
	client.Fade(env.ChatFrame3, 0)
	module:SetTextSize(14)
	module:SetEnabled(false)
	CheckSame(before, Snapshot(env, client), "turned off after all of that")
	CheckErrors(game, "values nobody planned for")
end

-- The buttons follow the tabs, so there is no choice when Prat has those.
do
	local game, client, module, env = Start({before = function(game) AddPrat(game, {ChatTabs = true}) end})
	local row = module:CreateSections()[3].rows[2]
	Check(row.name == "Hide the buttons too" and module.db.profile.hideButtons and env.ChatFrame1.buttonFrame:GetAlpha() == 1, "the buttons stay as they are")
	Check(row.disabled() and client.style == "classic", "and the setting says so")
	CheckErrors(game, "the tabs of Prat")
end

print("Chat checks passed: " .. passed)
