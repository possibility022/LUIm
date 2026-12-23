-- Run from the repository root with Lua 5.1: profiles as texts, written and read, with texts that are damaged or meant to do harm.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Addon = dofile("tests/fixtures/addon.lua")
local api = dofile("tests/fixtures/encoding.lua")

local function Start(options)
	local game = Addon(options or {})
	game.Login()
	return game, game.LUIm
end
local function NoErrors(game, why) Check(#game.ui.errors == 0, why .. ": " .. tostring(game.ui.errors[1])) end

-- A table as one text, the same for the same content.
local function Write(value)
	if type(value) ~= "table" then return type(value) .. " " .. tostring(value) end
	local parts = {}
	for key, entry in pairs(value) do parts[#parts + 1] = type(key) .. " " .. tostring(key) .. "=" .. Write(entry) end
	table.sort(parts)
	return "{" .. table.concat(parts, ",") .. "}"
end
-- The first place where two such texts differ, for the message.
local function Difference(a, b)
	local at = 1
	while a:byte(at) == b:byte(at) and at <= #a do at = at + 1 end
	return (" (%s ... / %s ...)"):format(a:sub(math.max(at - 60, 1), at + 40), b:sub(at, at + 40))
end
-- Everything that is set in the current profile, apart from what is never in a text.
local function Settings(LUIm)
	local core, modules = LUIm.Copy(LUIm.db.profile), {}
	core.installed, core.movedForBars = nil, nil
	for _, module in ipairs(LUIm.modules) do modules[module.name] = module.db.profile end
	return Write({core, modules})
end
-- Another content in a text that is well formed.
local function Forge(content, version)
	local data = api.EncodeBase64(api.CompressString(api.SerializeCBOR(content)))
	local a, b = 1, 0
	for i = 1, #data do
		a = (a + data:byte(i)) % 65521
		b = (b + a) % 65521
	end
	return ("LUIm:%d:%04x%04x:%s"):format(version or 1, b, a, data)
end
local function Open(text) return api.DeserializeCBOR(api.DecompressString(api.DecodeBase64(text:match("^LUIm:1:%x+:(.*)$")))) end

-- ##### The rules ####################################################################################################
do
	local _, LUIm = Start()
	local PLACES = {x = true, y = true, nameX = true, nameY = true, timeX = true, timeY = true}
	local function CheckDefaults(where, defaults, rules)
		for key, default in pairs(defaults) do
			if type(default) == "number" then
				Check(rules[key] or LUIm.Sharing.common[key] or PLACES[key], ("%s.%s is a number that is no place: say in `sharing` how large it can be"):format(where, tostring(key)))
			end
			if type(default) == "table" and rules[key] == nil then
				Check(next(default) ~= nil, ("%s.%s is empty by default: say in `sharing` what may be in it, or false"):format(where, tostring(key)))
				CheckDefaults(where .. "." .. tostring(key), default, rules)
			end
		end
	end
	CheckDefaults("core", LUIm.defaults.profile, LUIm.Sharing.core)
	for _, module in ipairs(LUIm.modules) do
		CheckDefaults(module.name, module.info.defaults.profile, module.info.sharing or {})
		for _, key in ipairs(module.info.trusted or {}) do Check(module.info.defaults.profile[key] ~= nil, "a setting to be trusted exists: " .. key) end
	end
	local file = assert(io.open("core/sharing.lua", "rb"))
	local code = file:read("*a")
	file:close()
	for _, word in ipairs({"loadstring", "load(", "RunScript", "setfenv"}) do Check(not code:find(word, 1, true), "a text is never run: " .. word) end
end

-- ##### Every setting there and back #################################################################################
local function EachRow(LUIm, func)
	local function Sections(sections, module)
		if type(sections) == "function" then sections = sections(module) end
		for _, section in ipairs(sections or {}) do
			for _, row in ipairs(section.rows) do func(row) end
		end
	end
	local function Page(page)
		Sections(page.sections)
		for _, tab in ipairs(page.tabs or {}) do Sections(tab.sections) end
		for _, child in ipairs(page.children or page.pages or {}) do Page(child) end
	end
	Page(LUIm.Options.CreateColorsPage())
	for _, module in ipairs(LUIm.modules) do Page(LUIm.Options.CreateModulePage(module)) end
end

for pass = 1, 6 do
	local forever = pass % 2 == 0
	local game, LUIm = Start({forever = forever})
	LUIm.Sharing.LONGEST_TEXT = 1e6 -- the stand-in does not really compress
	local tried = 0
	EachRow(LUIm, function(row)
		if not row.set or type(row.hidden) == "function" and row.hidden() then return end
		local ok, err = pcall(function()
			if row.kind == "slider" then
				local place = ({0, 1, 0.5, 0.25, 0.75, 0.1})[pass]
				row.set(row.min + math.floor((row.max - row.min) * place / row.step + 0.5) * row.step)
			elseif row.kind == "toggle" then
				if not (row.name == "Show all frames") then row.set(pass % 3 ~= 0) end
			elseif row.kind == "color" then
				row.set(pass / 7, 1 - pass / 7, pass % 2, row.hasAlpha and pass / 9 or nil)
			elseif row.kind == "input" and row.numeric then
				row.set(row.min + pass)
			elseif row.kind == "dropdown" and not row.multi and row.get and row.get() ~= nil then
				local items = type(row.items) == "function" and row.items() or row.items
				local item = items[(pass - 1) % math.max(#items, 1) + 1]
				if type(item) == "table" then item = item.value end
				if item ~= nil then row.set(item) end
			end
		end)
		Check(ok, "a setting can be changed: " .. tostring(err))
		tried = tried + 1
	end)
	Check(tried > 1000, "all settings are tried: " .. tried)
	local bags, vendor, dock = LUIm:GetModule("Bags").db.profile, LUIm:GetModule("Vendor").db.profile, LUIm:GetModule("Dock").db.profile
	bags.favorites[6948], bags.favorites[171267], bags.folded.quest = true, true, true
	vendor.keep[6948], vendor.also[25], vendor.stock[159], vendor.limit = true, true, 40, 125000
	dock.buttonsOut["LibDBIcon10_Masque"] = true
	LUIm:GetModule("Dock"):MoveEntry(LUIm:GetModule("Dock").entries[pass].id, pass % 3 == 0 and "off" or "new")
	LUIm:GetModule("Chat"):SetEnabled(false)
	LUIm.db.profile.layout = "compact"
	local before = Settings(LUIm)
	local text, problem = LUIm.Sharing.Export()
	Check(text, problem)
	local content = LUIm.Sharing.Read(text)
	Check(content and content.name == "Default" and content.version == "0.1.0" and content.trades, "the text says what is in it")
	Check(not LUIm.Sharing.Create(content, "Copy", true), "a profile is made")
	Check(LUIm.db:GetCurrentProfile() == "Default" and Settings(LUIm) == before, "and nothing else happens")
	LUIm.db:SetProfile("Copy")
	Check(Settings(LUIm) == before, "it has the same settings, pass " .. pass .. Difference(before, Settings(LUIm)))
	Check(LUIm.db.profile.installed == true, "and the installer does not ask")
	NoErrors(game, "all settings at once")
	-- The other client reads it too. Settings that differ there by default are its own.
	local other, OtherLUIm = Start({forever = not forever})
	OtherLUIm.Sharing.LONGEST_TEXT = 1e6
	Check(not OtherLUIm.Sharing.Create(OtherLUIm.Sharing.Read(text), "Copy", true), "the other client reads it")
	OtherLUIm.db:SetProfile("Copy")
	Check(not OtherLUIm:GetModule("Chat").enabled and OtherLUIm:GetModule("Bags").db.profile.favorites[171267], "with the settings")
	NoErrors(other, "in the other client")
	-- And it is all there in the next session.
	game.ui.Fire("PLAYER_LOGOUT")
	local _, Next = Start({forever = forever, savedVariables = game.env.LUImDB})
	Check(Next.db:GetCurrentProfile() == "Copy" and Settings(Next) == before, "after a logout as well")
end

-- ##### What is in a text ############################################################################################
do
	local game, LUIm = Start()
	local Sharing = LUIm.Sharing
	local text = Sharing.Export()
	Check(#text < 300 and Write(Open(text)) == Write({name = "Default", version = "0.1.0", core = {}, modules = {UnitFrames = {mirrored = true, flat = true}}}), "without changes there is next to nothing in it: " .. Write(Open(text)))

	-- Characters, realms and friends, wherever they are saved.
	local storage = LUIm:GetModule("Storage").db.global
	storage.characters = {["Somebody - Farrealm"] = {class = "MAGE", money = 5, bags = {[25] = 1}}, ["Anna Surname"] = {class = "MAGE"}}
	LUIm.db.global.barArrangements["Player - Realm"] = {id = "few", layout = "lui"}
	LUIm.db.profile.movedForBars = {bars = "Player - Realm", id = "columns", units = {
		boss = {from = -25, x = -200, y = 100, point = "RIGHT", anchor = ""},
	}}
	LUIm:GetModule("DamageMeter").db.char.layout = "Player - Realm"
	local units = LUIm:GetModule("UnitFrames").db.profile.units
	units.boss.x, units.boss.y, units.boss.point = -200, 100, "RIGHT"
	local content = Open(Sharing.Export())
	local written = Write(content)
	for _, word in ipairs({"Player", "Realm", "Somebody", "Farrealm", "Anna", "Surname", "movedForBars", "characters", "barArrangements"}) do
		Check(not written:find(word, 1, true), "not in the text: " .. word)
	end
	Check(content.modules.UnitFrames.units.boss.x == nil and content.modules.UnitFrames.units.boss.y == 100, "frames that moved aside for the bars are where they were")
	Check(units.boss.x == -200 and LUIm.db.profile.movedForBars.bars == "Player - Realm", "but only in the text")

	for name, wanted in pairs({
		["Player"] = false, ["Player - Realm"] = false, ["my player"] = false, ["Heal (Realm)"] = false, ["anna"] = false, ["Somebody's"] = false,
		["Healer"] = true, ["Players"] = true, ["Annabel"] = true, ["Raid"] = true,
	}) do
		LUIm.db:SetProfile(name)
		Check(Open(Sharing.Export()).name == (wanted and name or nil), "the name of a profile, unless it names somebody: " .. name)
	end
	NoErrors(game, "writing")
end

-- ##### Damaged texts ################################################################################################
do
	local game, LUIm = Start()
	local Sharing = LUIm.Sharing
	LUIm:SetColor("MANA", 0.5, 0.5, 0.5)
	LUIm:GetModule("Bags").db.profile.columns = 12
	local text = Sharing.Export()
	local before = Write(game.env.LUImDB)
	local function Refused(broken, why)
		local content, problem = Sharing.Read(broken)
		Check(content == nil and type(problem) == "string" and problem ~= "", why)
		return problem
	end
	local seed = 7
	local function Random(most)
		seed = (seed * 16807) % 2147483647
		return seed % most + 1
	end
	for length = 0, #text - 1, 3 do Refused(text:sub(1, length), "a text that was cut at " .. length) end
	for _ = 1, 300 do
		local at = Random(#text)
		local letter = string.char(Random(255))
		if not letter:find("%s") and letter ~= text:sub(at, at) and not (at <= 7) then Refused(text:sub(1, at - 1) .. letter .. text:sub(at + 1), "a letter is another one at " .. at) end
	end
	Refused("", "nothing")
	Refused("hello", "something else")
	Refused(text .. text, "twice the same")
	Refused("LUIm:1:00000001:", "no data")
	Refused("!WA:2!abcdef", "a text of another addon")
	Check(Refused(("A"):rep(Sharing.LONGEST_TEXT + 1), "too long"):find("too long"), "a very long text is not even looked at")
	Check(Refused(Forge({core = {}}, 2), "newer"):find("newer version"), "a text from a newer version says so")
	Check(Refused("LUIm:99999999999999999999:whatever", "much newer"):find("newer version"), "whatever comes behind the number")
	for _, content in ipairs({5, "text", true}) do Refused(Forge(content), "data that is no profile") end
	Check(Sharing.Read("  " .. text:gsub("(" .. ("."):rep(40) .. ")", "%1\r\n") .. "\n"), "line breaks do no harm")
	-- A client that answers with nothing in place of an error.
	local decompress = game.env.C_EncodingUtil.DecompressString
	game.env.C_EncodingUtil.DecompressString = function() end
	Refused(text, "the client gives nothing back")
	game.env.C_EncodingUtil.DecompressString = function() return ("x"):rep(500001) end
	Refused(text, "too much data in a short text")
	game.env.C_EncodingUtil.DecompressString = decompress
	local compress = game.env.C_EncodingUtil.CompressString
	game.env.C_EncodingUtil.CompressString = function() end
	Check(select(2, Sharing.Export()), "a text that could not be made is a problem for the player, not an error")
	game.env.C_EncodingUtil.CompressString = compress
	Check(Write(game.env.LUImDB) == before, "nothing was changed by any of it")
	NoErrors(game, "damaged texts")
	game.env.C_EncodingUtil = nil
	Check(not Sharing.IsAvailable(), "a client without the functions is noticed")
end

-- ##### Hostile texts ################################################################################################
do
	local game, LUIm = Start()
	local Sharing = LUIm.Sharing
	local content = Sharing.Read(Forge({
		name = "|cffff0000Red|r\n" .. ("x"):rep(200), version = "|T1:99|t", something = {1, 2, 3},
		core = {
			installed = false, movedForBars = {bars = "x", units = {boss = {from = 1}}}, layout = "unknown", accent = "red", unknown = 5,
			modules = {Chat = false, Bags = "yes", Unknown = true, [5] = true}, colors = {MANA = {r = 7, g = 0.4, b = "blue", x = 1}, NEW = {r = 1, g = 1, b = 1}},
		},
		modules = {
			Unknown = {a = 1}, Minimap = 5, Storage = {characters = {["A - B"] = {}}, own = false, global = {characters = {}}},
			Bags = {columns = 1e9, size = 0, space = -36, point = "NOWHERE", order = "a|Tb|t", x = 1 / 0, y = 0 / 0, folded = {quest = 5, use = true}, favorites = {[1.5] = true, text = true, [25] = true, [-1] = true}, groupOrder = "new"},
			UnitFrames = {units = {player = {width = -5, scale = 0, grow = "X", buffs = {count = 100000, enabled = true}}, party = {inRaid = "hide; show"}, nobody = {enabled = true}}, style = {font = ("f"):rep(5000)}},
			Dock = {arrangement = {bars = {{entries = {"bags", "bags", "unknown", 5}}, {entries = {"gold", "bags"}, follow = false, size = 1000, x = 5, hover = 1}, "x"}, off = {unknown = true, mail = true}}},
		},
	}))
	Check(#content.name == 50 and content.name:sub(1, 14) == "cffff0000Redrx", "the name is one that can be shown: " .. content.name)
	Check(content.version == nil, "and so is the version")
	Check(Write(content.core) == Write({modules = {Chat = false}, colors = {MANA = {g = 0.4}}}), "of the shared settings only what fits: " .. Write(content.core))
	local modules = content.modules
	Check(modules.Unknown == nil and modules.Minimap == nil and Write(modules.Storage) == Write({own = false}), "nothing that is not in a profile")
	Check(Write(modules.Bags) == Write({folded = {use = true}, favorites = {[25] = true}}), "impossible values are left out: " .. Write(modules.Bags))
	Check(Write(modules.UnitFrames) == Write({units = {player = {buffs = {enabled = true}}}}), "at every depth: " .. Write(modules.UnitFrames))
	Check(Write(modules.Dock.arrangement) == Write({bars = {{entries = {"bags"}}, {entries = {"gold"}, follow = true, x = 5}}, off = {mail = true}}), "bars have entries that exist, each once: " .. Write(modules.Dock.arrangement))

	-- Deep and wide tables.
	local deep = {}
	for i = 1, 90 do deep = {[i % 2 == 0 and "units" or "player"] = deep} end
	Check(Sharing.Read(Forge({core = deep, modules = {UnitFrames = deep}})), "a deep table is only followed as far as the settings go")
	local wide = {}
	for i = 1, 11000 do wide[i] = true end
	content = Sharing.Read(Forge({modules = {Bags = {favorites = wide}}}))
	local count = 0
	for _ in pairs(content.modules.Bags.favorites) do count = count + 1 end
	Check(count == 10000, "a list has an end")
	NoErrors(game, "hostile texts")
end

-- Possible values at their limits, and words that mean nothing: the addon has to live with them.
local opened = 0
for seed = 1, 12 do
	local random = seed * 7919
	local function Random(most)
		random = (random * 16807) % 2147483647
		return random % most + 1
	end
	local NUMBERS = {0, 1, 6, -5, -1, -36, -100, 0.5, 2, 40, 100, 400, 2000, 5000, -5000, 0.05, 1.5, 8, 1 / 0, 0 / 0, 1e300}
	local WORDS = {"", "nonsense", "TOP", "BOTTOMRIGHT", "class", "player", "target", "focus", "pet", "UP", "LEFT", "both", "%s", "[luim:level]", "all", "none", "custom"}
	local function Disturb(settings)
		for key, value in pairs(settings) do
			local kind = type(value)
			if kind == "table" then Disturb(value)
			elseif Random(3) == 1 then
				if kind == "boolean" then settings[key] = Random(2) == 1
				elseif kind == "number" then settings[key] = NUMBERS[Random(#NUMBERS)]
				else settings[key] = WORDS[Random(#WORDS)] end
			end
		end
	end
	-- With bags that have something in them, because their window looks for a width that fits.
	local game = Addon({forever = seed % 2 == 0, files = false})
	local client = dofile("tests/fixtures/bags.lua").Client(game)
	for bag = 0, 4 do
		client.bags[bag].size = 30
		for slot = 1, 25 do client.bags[bag][slot] = {id = (bag * 25 + slot) % 12 + 1} end
	end
	game.LoadAddon()
	game.Login()
	local LUIm = game.LUIm
	local content = {core = LUIm.Copy(LUIm.defaults.profile), modules = {}}
	Disturb(content.core)
	for _, module in ipairs(LUIm.modules) do
		content.modules[module.name] = LUIm.Copy(module.info.defaults.profile)
		Disturb(content.modules[module.name])
	end
	content.core.modules = {Bags = true}
	LUIm.Sharing.LONGEST_TEXT = 1e6
	content = LUIm.Sharing.Read(Forge(content))
	Check(not LUIm.Sharing.Create(content, "Odd", true), "it is a profile")
	LUIm.db:SetProfile("Odd")
	game.ui.Update(0)
	NoErrors(game, "a profile with odd values, seed " .. seed)
	if LUIm:GetModule("Bags").taken then
		game.env.ToggleAllBags()
		game.ui.Update(0)
		game.ui.Update(0)
		opened = opened + (LUIm:GetModule("Bags").window.frame:IsVisible() and 1 or 0)
		NoErrors(game, "and with the bags open, seed " .. seed)
		game.env.ToggleAllBags()
	end
	LUIm:GetModule("UnitFrames"):StartPreview()
	LUIm:GetModule("UnitFrames"):StopPreview()
	LUIm.Options:Toggle()
	for _, module in ipairs(LUIm.modules) do LUIm:GetAreas(function() return true end, function(other) return other.db.profile end) LUIm.Options.window:OpenPage(module.name) end
	game.ui.Update(1)
	NoErrors(game, "and with the settings open, seed " .. seed)
	LUIm.db:SetProfile("Default")
	NoErrors(game, "there is a way back, seed " .. seed)
end

Check(opened > 3, "the bags were open in some of them: " .. opened)

-- ##### Names of new profiles ########################################################################################
do
	local _, LUIm = Start()
	local Sharing = LUIm.Sharing
	LUIm:GetModule("Bags").db.profile.columns = 12
	local content = Sharing.Read(Sharing.Export())
	Check(Sharing.GetFreeName("Default") == "Default 2" and Sharing.GetFreeName("Raid") == "Raid" and Sharing.GetFreeName(nil) == "Imported", "a name nobody has yet")
	local long = ("\196\133"):rep(50)
	LUIm.db:SetProfile(long:sub(1, 92))
	Check(Sharing.GetFreeName(long) == long:sub(1, 92) .. " 2", "a long name is cut between letters, with room for a number")
	Check(Sharing.GetFreeName(("\128"):rep(300)) == "Imported" and Sharing.GetFreeName(" | ") == "Imported", "and one of nothing but broken letters is none")
	LUIm.db:SetProfile("Default")
	for _, name in ipairs({"", "   ", ("x"):rep(51), "Default", " Default "}) do
		Check(Sharing.CheckName(name) and Sharing.Create(content, name, true), "no name for a new profile: " .. name)
	end
	Check(#LUIm.db:GetProfiles() == 2 and LUIm:GetModule("Bags").db.profile.columns == 12, "no profile is made or replaced")
	Check(not Sharing.Create(content, " New ", true) and LUIm.db.profiles.New, "spaces around it do not count")
	-- What an older profile with that name left behind does not come back.
	LUIm:GetModule("Minimap").db.profiles.Again = {size = 300}
	Sharing.Create(content, "Again", true)
	LUIm.db:SetProfile("Again")
	Check(LUIm:GetModule("Minimap").db.profile.size == 250 and LUIm:GetModule("Bags").db.profile.columns == 12, "only what is in the text is in the profile")
	LUIm:GetModule("Bags").db.profile.columns = 9
	LUIm.db:SetProfile("New")
	Check(LUIm:GetModule("Bags").db.profile.columns == 12, "two profiles from one text share nothing")
end

-- ##### The page #####################################################################################################
do
	local game, LUIm = Start()
	local ui, Dialog = game.ui, LUIm.UI.Dialog
	local vendor = LUIm:GetModule("Vendor").db.profile
	vendor.sell, vendor.also[19019], vendor.keep[25] = true, true, true
	LUIm.Options:Toggle()
	ui.Update(1)
	local window = LUIm.Options.window
	window:OpenPage("profiles")
	local function Block(title)
		for _, block in ipairs(window.pages.view.blocks) do
			if block.section and block.section.title == title then return block end
		end
		error("there is no section " .. title, 2)
	end
	-- The visible row of a kind, and the button with a text.
	local function Find(title, kind)
		for _, entry in ipairs(Block(title).entries) do
			if entry.row and entry.row.kind == kind and entry.row.frame:IsVisible() then return entry.row end
		end
	end
	local function Press(buttons, text)
		for _, button in ipairs(buttons) do
			if button.frame:IsVisible() and button.label:GetText() == text then
				ui.Click(button.frame)
				ui.Update(1)
				return
			end
		end
		error("there is no button " .. text, 2)
	end
	local function PressRow(title, text)
		for _, entry in ipairs(Block(title).entries) do
			local row = entry.row
			if row and row.kind == "buttons" and row.frame:IsVisible() then
				for _, button in ipairs(row.buttons) do
					if button.frame:IsVisible() and button.label:GetText() == text then return Press({button}, text) end
				end
			end
		end
		error("there is no button " .. text, 2)
	end

	PressRow("Export", "Show the Text")
	local area = Dialog.area
	Check(Dialog:IsShown() and area.box:HasFocus() and area.box.highlight[2] == -1, "the text is selected, ready to be copied")
	local text = area:GetText()
	Check(LUIm.Sharing.Read(text), "and it is a profile")
	Check(area.frame:GetTop() < Dialog.text:GetBottom() and area.frame:GetBottom() > Dialog.buttons[1].frame:GetTop() and area.frame:GetRight() < Dialog.frame:GetRight(), "nothing overlaps")
	area.box.highlight = nil
	ui.Click(area.box)
	Check(area.box.highlight and area.box:HasFocus(), "a click selects it again")
	ui.Type("x")
	Check(area:GetText() == text, "it cannot be changed")
	ui.Key("ESCAPE")
	Check(not Dialog:IsShown() and ui.Focus() == nil, "Escape closes it")

	Check(not Find("Import", "text") and not Find("Import", "input") and not Find("Import", "toggle"), "at first there is only a place for the text")
	PressRow("Import", "Read the Text")
	Check(Find("Import", "text").label:GetText():find("Paste a text"), "without a text nothing is read")
	local function Paste(new)
		ui.Click(Find("Import", "textarea").control.box)
		Find("Import", "textarea").control:Focus()
		ui.Type(new)
		PressRow("Import", "Read the Text")
	end
	Paste(text:sub(1, -5))
	Check(Find("Import", "text").label:GetText():find("damaged") and not Find("Import", "input"), "a damaged one says so, and nothing can be imported")
	Paste(text)
	local told = Find("Import", "text").label:GetText()
	Check(told:find('"Default"', 1, true) and told:find("LUIm 0.1.0", 1, true) and told:find("Unit Frames, Dock", 1, true) and told:find("trust"), "the page says what is in the text: " .. told)
	Check(Find("Import", "input").control:GetText() == "Default 2" and Find("Import", "toggle").control:GetValue() == false, "with a name that is free, and without selling")
	local function Name(name)
		Find("Import", "input").control:Focus()
		ui.Type(name)
		PressRow("Import", "Import")
	end
	Name("Default")
	Check(Dialog:IsShown() and Dialog.text:GetText():find("already"), "a profile is never replaced")
	Press(Dialog.buttons, "OK")
	Name("Friend")
	Check(Dialog:IsShown() and #LUIm.db:GetProfiles() == 1, "there is a question first")
	Check(Dialog.buttons[1].frame:GetLeft() > Dialog.frame:GetLeft() and Dialog.buttons[3].frame:IsVisible(), "with room for its three buttons")
	Press(Dialog.buttons, "Cancel")
	Check(#LUIm.db:GetProfiles() == 1 and Find("Import", "input").control:GetText() == "Friend", "which can be cancelled")
	PressRow("Import", "Import")
	Press(Dialog.buttons, "Only Make It")
	Check(LUIm.db.profiles.Friend and LUIm.db:GetCurrentProfile() == "Default", "the profile can be made without using it")
	Check(not Find("Import", "input") and Find("Import", "textarea").control:GetText() == "", "the page is empty again")
	Paste(text)
	PressRow("Import", "Import")
	Press(Dialog.buttons, "Make and Use It")
	vendor = LUIm:GetModule("Vendor").db.profile
	Check(LUIm.db:GetCurrentProfile() == "Default 2" and vendor.sell == false and next(vendor.also) == nil and vendor.keep[25], "or used at once. It sells nothing by itself")
	Paste(text)
	ui.Click(Find("Import", "toggle").control.frame)
	ui.Update(1)
	PressRow("Import", "Import")
	Press(Dialog.buttons, "Make and Use It")
	vendor = LUIm:GetModule("Vendor").db.profile
	Check(vendor.sell and vendor.also[19019], "unless the player wants that")
	Paste("   ")
	Check(Find("Import", "text").label:GetText():find("Paste a text"), "spaces are no text")
	NoErrors(game, "the page")

	game.env.C_EncodingUtil = nil
	window:RefreshPage()
	for _, title in ipairs({"Export", "Import"}) do
		local ok, block = pcall(Block, title)
		Check(not ok or #block.entries == 0 or not block.entries[1].row or not block.entries[1].row.frame:IsVisible(), "a client without the functions does not offer it")
	end
	NoErrors(game, "without the functions")
end

print("Sharing checks passed: " .. passed)
