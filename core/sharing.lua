--- Profiles as texts, to be passed on: LUIm.Sharing.Export() writes the current one, Read() looks at a text and Create() makes a new profile of it.
---
--- A text from somebody else is not to be trusted. It is only read as data by functions of the client, and nothing of it gets into the settings
--- unless it is known here: Check() goes through the defaults, not through the text, and asks for each setting whether the value is a possible one.
--- What is unknown or does not fit is left out. The same check runs before a text is written, so that nothing gets into one by accident.
---
--- For most settings the default says what fits: a value of the same type. A rule says more, and is needed for tables that are empty by default and
--- for settings that can be something else than their default. Those are left out of the text until there is a rule for them. A rule is a function
--- that gets the value and returns it, or a cleaned copy, or nothing; `false` means that the setting is never in a text. Rules go by the name of the
--- setting, at every depth: COMMON for all, `info.sharing` for a module, LUIm.Sharing.core for what is not in a module. `extras` in such a table names
--- the settings that have no default; they need a rule too.
---
--- `info.trusted = {"sell", ...}` of a module has the settings that make LUIm sell or spend something. They are only taken over when the player
--- wants that too.
---
--- The text is "LUIm:<format>:<checksum>:<data>". The data is a table, as CBOR, compressed and in Base64:
---   {name?, version, core = settings, modules = {[name] = settings}}, all without what is as by default.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local format, gmatch, gsub, ipairs, next, pairs, pcall, strlenutf8, tonumber, type =
	string.format, string.gmatch, string.gsub, ipairs, next, pairs, pcall, strlenutf8, tonumber, type

---@class LUImSharing
local Sharing = {}
LUIm.Sharing = Sharing

local FORMAT = 1 -- another one when older versions could not read the data any more
local PREFIX = "LUIm"

--- The longest text that is read. A usual one has a few thousand letters.
Sharing.LONGEST_TEXT = 50000
--- The longest name AceDB accepts, in letters.
Sharing.LONGEST_NAME = 50
local LARGEST = 500000 -- bytes of the data; the client unpacks all of it first, so what limits that is the length of the text
local MOST = 10000 -- entries of a list
local LONGEST_WORD = 100 -- bytes

-- ####################################################################################################################
-- ##### Rules ########################################################################################################
-- ####################################################################################################################

--- A number from `low` to `high`. This leaves out what is no number or endless as well.
function Sharing.Range(low, high)
	return function(value)
		if type(value) == "number" and value >= low and value <= high then return value end
	end
end

function Sharing.OneOf(...)
	local allowed = {}
	for _, value in ipairs({...}) do allowed[value] = true end
	return function(value)
		if type(value) == "string" and allowed[value] then return value end
	end
end

--- A short text without line breaks and the like, and without the sign that begins colors and pictures.
function Sharing.Word(value)
	if type(value) == "string" and #value <= LONGEST_WORD and not value:find("[%c|]") then return value end
end

function Sharing.Yes(value) return value == true or nil end

--- The number of an item, or of how many.
function Sharing.Whole(value)
	if type(value) == "number" and value >= 1 and value <= 2147483647 and value % 1 == 0 then return value end
end

--- A table with free keys.
function Sharing.Map(checkKey, checkValue)
	return function(value)
		if type(value) ~= "table" then return end
		local map, count = {}, 0
		for key, entry in pairs(value) do
			key, entry = checkKey(key), checkValue(entry)
			if key ~= nil and entry ~= nil then
				map[key], count = entry, count + 1
				if count == MOST then break end
			end
		end
		return next(map) ~= nil and map or nil
	end
end

--- A table with the numbers from 1 on.
function Sharing.List(checkValue, most)
	return function(value)
		if type(value) ~= "table" then return end
		local list = {}
		for i = 1, most do
			local entry = value[i]
			if entry ~= nil then entry = checkValue(entry) end
			if entry ~= nil then list[#list + 1] = entry end
		end
		return #list > 0 and list or nil
	end
end

local Range, OneOf = Sharing.Range, Sharing.OneOf
local Part = Range(0, 1)

Sharing.Point = OneOf("TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT")
Sharing.Scale = Range(0.5, 2)
Sharing.Place = Range(-5000, 5000)

-- Values beyond these would be errors, or so many frames that the client stands still. They are at least as wide as what can be set by the player;
-- tests/sharing.lua tries every setting.
local COMMON = {
	point = Sharing.Point, relativePoint = Sharing.Point, outline = OneOf("", "OUTLINE", "THICKOUTLINE", "shared"),
	r = Part, g = Part, b = Part, a = Part, alpha = Part, opacity = Part, boxOpacity = Part, empty = Part, emptyAlpha = Part, fade = Part, dimBrightness = Part,
	scale = Sharing.Scale, size = Range(6, 400), width = Range(0, 2000), height = Range(1, 2000), foot = Range(0, 100),
	-- With no space, or a negative one, a window of items would never be done with looking for a width: the size is always more than what is taken away.
	space = Range(0, 100), spacing = Range(-5, 200), groupSpacing = Range(0, 200), iconGap = Range(0, 200),
	fontSize = Range(6, 100), timeSize = Range(6, 100), iconSize = Range(6, 100), borderSize = Range(1, 50), padding = Range(1, 50),
	columns = Range(1, 40), count = Range(1, 40), perRow = Range(1, 40), groupsPerRow = Range(1, 8),
}

Sharing.common = COMMON

--- The rules for the settings that are not in a module. Each file adds the ones for what it owns.
Sharing.core = {}

-- ####################################################################################################################
-- ##### Checking #####################################################################################################
-- ####################################################################################################################

-- Whether a list, which goes into a text as a whole, is the one of the defaults.
local function IsSame(list, default)
	if type(list) ~= "table" or type(default) ~= "table" or #list ~= #default or #list == 0 then return list == default end
	for i, value in ipairs(list) do
		if value ~= default[i] then return false end
	end
	return true
end

--- A table of its own with everything that may be in a text and is not as by default, or nil.
---@param saved any
---@param defaults table
---@param rules table
local function Check(saved, defaults, rules)
	if type(saved) ~= "table" then return end
	local result
	for _, key in ipairs(rules.extras or {}) do
		local value = defaults[key] == nil and saved[key]
		if value then value = (rules[key] or COMMON[key])(value) end
		if value then
			result = result or {}
			result[key] = value
		end
	end
	for key, default in pairs(defaults) do
		local value, rule, kind = saved[key], rules[key], type(default)
		if rule == nil then rule = COMMON[key] end
		if value == nil or rule == false then
			value = nil
		elseif rule then
			value = rule(value)
		elseif type(value) ~= kind then
			value = nil
		elseif kind == "table" then
			value = Check(value, default, rules)
		elseif kind == "number" then
			value = Sharing.Place(value)
		elseif kind == "string" then
			value = Sharing.Word(value)
		end
		if value ~= nil and not IsSame(value, default) then
			result = result or {}
			result[key] = value
		end
	end
	return result
end

local function CheckCore(core) return Check(core, LUIm.defaults.profile, Sharing.core) or {} end

local function CheckModules(modules)
	local result = {}
	if type(modules) ~= "table" then return result end
	for _, module in ipairs(LUIm.modules) do
		local defaults = module.info.defaults
		if defaults and defaults.profile then result[module.name] = Check(modules[module.name], defaults.profile, module.info.sharing or {}) end
	end
	return result
end

-- ####################################################################################################################
-- ##### Names ########################################################################################################
-- ####################################################################################################################

-- A name without control characters, "|" and broken letters, and not too long, or nil.
local function CleanName(name, most)
	if type(name) ~= "string" then return end
	local clean, count = "", 0
	for letter in gmatch(name:sub(1, 1000), "[%z\1-\127\194-\244][\128-\191]*") do
		if #letter <= 4 and not letter:find("[%c|]") then
			clean, count = clean .. letter, count + 1
			if count == most then break end
		end
	end
	clean = clean:trim()
	return clean ~= "" and clean or nil
end

-- Whether a word, or several, stand in a text by themselves. Both in the form for searching.
local function HasWord(text, word)
	local from, to = text:find(word, 1, true)
	while from do
		if not text:sub(from - 1, from - 1):find("[%w\128-\255]") and not text:sub(to + 1, to + 1):find("[%w\128-\255]") then return true end
		from, to = text:find(word, from + 1, true)
	end
	return false
end

-- Whether a text has the name of a character of the player or of a realm in it. Characters are "Name - Realm", in Forever "Name Surname".
local function NamesSomebody(text)
	text = LUIm.UI:Fold(text)
	local function Names(key)
		if type(key) ~= "string" then return false end
		key = LUIm.UI:Fold(key)
		local name, realm = key:match("^(.-) %- (.+)$")
		if realm and HasWord(text, realm) then return true end
		for word in gmatch(name or key, "%S+") do
			if HasWord(text, word) then return true end
		end
		return false
	end
	for key in pairs(LUIm.db.sv.profileKeys or {}) do
		if Names(key) then return true end
	end
	local storage = LUIm:GetModule("Storage")
	for key in pairs(storage and storage.db.global.characters or {}) do
		if Names(key) then return true end
	end
	return false
end

local function Exists(name)
	for _, other in ipairs(LUIm.db:GetProfiles()) do
		if other == name then return true end
	end
	return false
end

--- A name for a new profile that no profile has yet.
---@param name string?
---@return string
function Sharing.GetFreeName(name)
	local start = CleanName(name, Sharing.LONGEST_NAME - 4) or L["Imported"] -- a number has to fit
	local free, number = start, 1
	while Exists(free) do
		number = number + 1
		free = start .. " " .. number
	end
	return free
end

-- ####################################################################################################################
-- ##### Writing ######################################################################################################
-- ####################################################################################################################

--- Whether the client has the functions for it.
---@return boolean
function Sharing.IsAvailable()
	local api = _G.C_EncodingUtil
	if type(api) ~= "table" then return false end
	for _, name in ipairs({"SerializeCBOR", "DeserializeCBOR", "CompressString", "DecompressString", "EncodeBase64", "DecodeBase64"}) do
		if type(api[name]) ~= "function" then return false end
	end
	return true
end

-- Adler-32. It tells a text that was cut or changed by accident; against intent there are the checks of every value.
local function GetChecksum(text)
	local a, b = 1, 0
	for i = 1, #text do
		a = (a + text:byte(i)) % 65521
		b = (b + a) % 65521
	end
	return format("%04x%04x", b, a)
end

local prepared = {}

--- Change what is written, for settings that only make sense here.
---@param change fun(core: table, modules: table<string, table>) @ gets copies of all settings of the profile
function Sharing.BeforeExport(change) prepared[#prepared + 1] = change end

local function Encode(content)
	local api = _G.C_EncodingUtil
	return api.EncodeBase64(api.CompressString(api.SerializeCBOR(content)))
end

local function Decode(data)
	local api = _G.C_EncodingUtil
	local plain = api.DecompressString(api.DecodeBase64(data))
	if #plain > LARGEST then return end
	return api.DeserializeCBOR(plain)
end

--- The current profile as a text.
---@return string? text
---@return string? problem @ for the player
function Sharing.Export()
	local core, modules = LUIm.Copy(LUIm.db.profile), {}
	for _, module in ipairs(LUIm.modules) do modules[module.name] = LUIm.Copy(module.db.profile) end
	for _, change in ipairs(prepared) do LUIm.Call(change, core, modules) end
	local name = LUIm.db:GetCurrentProfile()
	local ok, data = pcall(Encode, {
		name = not NamesSomebody(name) and name or nil, version = C_AddOns.GetAddOnMetadata(LUIm.name, "Version"),
		core = CheckCore(core), modules = CheckModules(modules),
	})
	if not ok or type(data) ~= "string" then return nil, L["The text could not be made."] end
	local text = format("%s:%d:%s:%s", PREFIX, FORMAT, GetChecksum(data), data)
	if #text > Sharing.LONGEST_TEXT then return nil, L["The profile is too large for a text."] end
	return text
end

-- ####################################################################################################################
-- ##### Reading ######################################################################################################
-- ####################################################################################################################

---@class LUImSharedProfile
---@field name string?
---@field version string? @ of LUIm, that wrote it
---@field core table @ settings that are not as by default
---@field modules table<string, table>
---@field trades boolean @ it has settings that sell or spend something

--- What is in a text. Nothing is changed.
---@param text string
---@return LUImSharedProfile? content
---@return string? problem @ for the player
function Sharing.Read(text)
	if #text > Sharing.LONGEST_TEXT then return nil, L["This text is too long for a profile of LUIm."] end
	-- Where it was passed on it may have been broken into lines.
	text = gsub(text, "%s+", "")
	local version, rest = text:match("^" .. PREFIX .. ":(%d+):(.*)$")
	if not version then return nil, L["This is not a profile of LUIm."] end
	if tonumber(version) > FORMAT then return nil, L["This text is from a newer version of LUIm. Update LUIm to read it."] end
	local checksum, data = rest:match("^(%x+):([%w+/=]+)$")
	local ok, content = false, nil
	if checksum and checksum == GetChecksum(data) then ok, content = pcall(Decode, data) end
	if not ok or type(content) ~= "table" then return nil, L["This text is damaged or not complete."] end
	local result = {name = CleanName(content.name, Sharing.LONGEST_NAME), core = CheckCore(content.core), modules = CheckModules(content.modules), trades = false}
	if type(content.version) == "string" and #content.version <= 20 then result.version = content.version:match("^[%w.%-]+$") end
	for _, module in ipairs(LUIm.modules) do
		local settings = result.modules[module.name]
		for _, key in ipairs(settings and module.info.trusted or {}) do
			if settings[key] ~= nil then result.trades = true end
		end
	end
	return result
end

--- The titles of the modules that are on in a profile that was read.
---@param content LUImSharedProfile
---@return string[]
function Sharing.GetModules(content)
	local titles = {}
	for _, module in ipairs(LUIm.modules) do
		local on = content.core.modules and content.core.modules[module.name]
		if on == nil then on = module.info.enabled ~= false end
		if on then titles[#titles + 1] = module.info.title end
	end
	return titles
end

--- What is wrong with the name of a new profile, or nil.
---@param name string
---@return string? problem @ for the player
function Sharing.CheckName(name)
	name = name:trim()
	if name == "" or strlenutf8(name) > Sharing.LONGEST_NAME then return L["The new profile needs a name."] end
	if Exists(name) then return L["There is a profile \"%s\" already. Choose another name."]:format(name) end
end

--- Make a new profile. It is not switched to. Without a good name nothing happens.
---@param content LUImSharedProfile
---@param name string
---@param trusted boolean @ also take over what sells or spends something
---@return string? problem @ for the player
function Sharing.Create(content, name, trusted)
	local problem = Sharing.CheckName(name)
	if problem then return problem end
	name = name:trim()
	local core = LUIm.Copy(content.core)
	core.installed = true -- the player has chosen a look, so the installer does not have to ask
	LUIm.db.profiles[name] = core
	for _, module in ipairs(LUIm.modules) do
		local settings = LUIm.Copy(content.modules[module.name] or {})
		for _, key in ipairs(not trusted and module.info.trusted or {}) do settings[key] = nil end
		module.db.profiles[name] = next(settings) ~= nil and settings or nil
	end
end
