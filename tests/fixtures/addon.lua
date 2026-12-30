-- Loads the whole addon the way the client does: the files of LUIm.toc in their order, with the real libraries of libs/, on the
-- frames of ui_frames.lua. Only oUF is replaced, by ouf.lua. The tooltips of the game are in tooltip.lua. Not a test itself:
--   local game = dofile("tests/fixtures/addon.lua")({savedVariables = {...}, forever = true})
--   game.LUIm        the addon's table
--   game.ui, game.env   see ui_frames.lua; game.ui.combat = true starts a fight, game.EndCombat() ends it
--   game.printed     what the addon wrote to the chat
--   game.Login()     the saved settings are loaded and the player enters the world
-- Give `files = false` to get the client without the addon, and load the files with game.LoadAddon().
local Frames = dofile("tests/fixtures/ui_frames.lua")

local function ReadLines(path)
	local file = assert(io.open(path, "rb"), path .. " is missing; libraries are fetched with tools\\libs.ps1")
	local lines = {}
	for line in (file:read("*a"):gsub("\r", "") .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
	file:close()
	return lines
end

-- The Lua files behind an entry of the TOC, in the order they are loaded.
local function Expand(path, files)
	path = path:gsub("\\", "/")
	if path:find("%.lua$") then
		files[#files + 1] = path
		return
	end
	local folder = path:match("^(.*/)") or ""
	for _, line in ipairs(ReadLines(path)) do
		local file = line:match('<Script file="([^"]+)"') or line:match('<Include file="([^"]+)"')
		if file then Expand(folder .. file, files) end
	end
end

return function(options)
	options = options or {}
	local ui = Frames(options)
	local env = ui.env
	local game = {ui = ui, env = env, printed = {}}

	env.print = function(text) game.printed[#game.printed + 1] = text end
	env.issecretvalue = function(value) return value == game.SECRET end
	game.SECRET = {}
	env.securecallfunction = function(func, ...)
		local ok, err = pcall(func, ...)
		if not ok then env.geterrorhandler()(err) end
	end
	env.wipe = function(list) for key in pairs(list) do list[key] = nil end return list end
	env.strmatch = string.match
	env.strlenutf8 = function(text) return (select(2, text:gsub("[^\128-\191]", ""))) end
	env.tContains = function(list, value)
		for _, entry in ipairs(list) do if entry == value then return true end end
		return false
	end
	env.GetBuildInfo = function() return options.forever and "1.60.1" or "12.1.7" end
	env.WOW_PROJECT_ID, env.WOW_PROJECT_MAINLINE = options.project or (options.forever and 18 or 1), 1
	env.UnitClass = function() return "Mage", "MAGE" end
	env.UnitRace = function() return "Human", "Human" end
	env.UnitNameUnmodified = function() return "Player" end
	env.UnitFactionGroup = function() return "Alliance" end
	env.GetRealmName = function() return "Realm" end
	-- At the highest level, so there is no experience to show unless a test says otherwise.
	env.UnitLevel = function() return 60 end
	env.GetMaxLevelForPlayerExpansion = function() return 60 end
	env.GetCurrentRegion = function() return 3 end
	env.GetCurrentRegionName = function() return "EU" end
	env.GetLocale = function() return "enUS" end
	-- The clock. Tests may replace these: the addon asks them anew every time.
	env.date = os.date
	env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
	env.GetGameTime = function() return 12, 0 end
	env.GetServerTime = function() return 0 end
	env.GetCVarBool = function() return false end
	env.GetNumShapeshiftForms = function() return 0 end
	local loggedIn = false
	env.IsLoggedIn = function() return loggedIn end
	env.C_UIFileAsset = setmetatable({}, {__index = function() return function() return true end end})
	env.C_AddOns = {GetAddOnMetadata = function(addon, field) return addon == "LUIm" and field == "Version" and "0.1.0" or nil end}
	-- No other addon is there unless a test says otherwise.
	env.C_AddOns.DoesAddOnExist = function() return false end
	env.C_AddOns.IsAddOnLoadable = function() return false, "MISSING" end
	env.UnitGUID = function() return "Player-1-me" end
	env.C_AddOns.IsAddOnLoaded = function() return false end
	env.LOCALIZED_CLASS_NAMES_MALE = {MAGE = "Magier"}
	env.CLASS_SORT_ORDER = options.forever and {"WARRIOR", "MAGE"}
		or {"WARRIOR", "DEATHKNIGHT", "PALADIN", "MONK", "PRIEST", "SHAMAN", "DRUID", "ROGUE", "MAGE", "WARLOCK", "HUNTER", "DEMONHUNTER", "EVOKER"}
	env.SlashCmdList = {}
	env.C_EncodingUtil = dofile("tests/fixtures/encoding.lua")
	env.LUImDB = options.savedVariables
	game.forever = options.forever
	local oUF = dofile("tests/fixtures/ouf.lua")(game)
	dofile("tests/fixtures/tooltip.lua")(game)

	function game.LoadAddon()
		local private, files = {oUF = oUF}, {}
		for _, line in ipairs(ReadLines("LUIm.toc")) do
			if line ~= "" and not line:find("^#") and not line:find("oUF", 1, true) and not line:find("LibActionButton", 1, true) then Expand(line, files) end
		end
		for _, file in ipairs(files) do
			local chunk = assert(loadfile(file))
			setfenv(chunk, env)
			chunk("LUIm", private)
		end
		game.LUIm = private
	end
	function game.Login()
		ui.Fire("ADDON_LOADED", "SomethingElse")
		ui.Fire("ADDON_LOADED", "LUIm")
		loggedIn = true
		ui.Fire("PLAYER_LOGIN")
	end
	function game.EndCombat()
		ui.combat = false
		ui.Fire("PLAYER_REGEN_ENABLED")
	end

	if options.files ~= false then game.LoadAddon() end
	return game
end
