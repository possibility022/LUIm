--- The settings of other addons. LUIm never changes a profile of the player: it makes a copy whose name starts with "LUIm", changes
--- that and switches this character to it. Choosing the old profile in the other addon brings everything back.

---@class LUIm
local LUIm = select(2, ...)
local Installer = LUIm.Installer ---@type LUImInstaller

local AceDB = LibStub("AceDB-3.0")

local pairs, rawget, strlenutf8, type = pairs, rawget, strlenutf8, type

local PREFIX = "LUIm"
local LONGEST = 50 -- letters AceDB allows in the name of a profile

-- By the saved variable: the name of each copy, and of the profile it was made from. The name alone does not tell: the player can have a
-- profile that starts with "LUIm" too, and long names are cut.
LUIm.defaults.global = {profileCopies = {["*"] = {}}}

--- The database of another addon that uses AceDB, or nil when the addon is not there.
---@param name string @ of its saved variable, such as "MasqueDB"
---@return table?
function Installer.FindDatabase(name)
	local saved = _G[name]
	if type(saved) ~= "table" then return nil end
	for db in pairs(AceDB.db_registry) do
		if rawget(db, "sv") == saved then return db end
	end
end

--- The profile that LUIm uses in place of the current one.
---@param variable string @ see Installer.FindDatabase
---@return string name @ the current one if it is a copy already
---@return boolean exists
function Installer.GetCopyName(variable)
	local db, copies = Installer.FindDatabase(variable), LUIm.db.global.profileCopies[variable]
	local current = db:GetCurrentProfile()
	if copies[current] then return current, true end
	local start = current:sub(1, #PREFIX) == PREFIX and current or PREFIX .. " " .. current
	while strlenutf8(start) > LONGEST - 4 do start = start:gsub("[^\128-\191][\128-\191]*$", "") end -- a number has to fit
	local name, number = start, 1
	while db.profiles[name] and copies[name] ~= current do
		number = number + 1
		name = start .. " " .. number
	end
	return name, db.profiles[name] ~= nil
end

-- Namespaces are the parts of a database: Bartender4 has one for each kind of bar. The ones of parts that are not loaded count too.
local function CopyProfile(saved, from, to)
	local profiles = saved.profiles
	if profiles then profiles[to] = profiles[from] and LUIm.Copy(profiles[from]) end
	for _, namespace in pairs(saved.namespaces or {}) do CopyProfile(namespace, from, to) end
end

local function GetSettings(saved, namespace, profile)
	if namespace then
		saved.namespaces = saved.namespaces or {}
		saved.namespaces[namespace] = saved.namespaces[namespace] or {}
		saved = saved.namespaces[namespace]
	end
	saved.profiles = saved.profiles or {}
	saved.profiles[profile] = saved.profiles[profile] or {}
	return saved.profiles[profile]
end

--- Change the copy of the current profile and switch to it. A copy that is there is used again, with everything the player changed
--- in it. The addon applies its settings at once, so this may only be called outside of combat if that needs it.
---@param variable string @ see Installer.FindDatabase; the addon has to be there
---@param change fun(get: (fun(namespace: string?): table), exists: boolean) @ writes the settings; `exists` tells whether the copy was there before. `get` returns the ones of the copy, or those of one of its namespaces. Settings that have their default can be missing
---@return string name @ of the copy
---@return boolean switched @ false: it was in use already, and the addon has to be told about the changes
function Installer.UseProfileCopy(variable, change)
	local db = Installer.FindDatabase(variable)
	local current, saved = db:GetCurrentProfile(), db.sv
	local name, exists = Installer.GetCopyName(variable)
	-- A profile is only made when it is first read.
	if not exists and db.profile then
		CopyProfile(saved, current, name)
		LUIm.db.global.profileCopies[variable][name] = current
	end
	change(function(namespace) return GetSettings(saved, namespace, name) end, exists)
	if name == current then return name, false end
	-- With LibDualSpec a profile can belong to a specialization, which would bring the old one back at the next login.
	if db.IsDualSpecEnabled and db:IsDualSpecEnabled() then db:SetDualSpecProfile(name) else db:SetProfile(name) end
	return name, true
end
