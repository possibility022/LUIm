--- Layouts: complete looks to choose from in the installer. A layout is what differs from the default settings. Every module brings
--- its own part in `info.layouts`, so a new module is installed with the others as soon as it has one.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local error, format, ipairs, pairs, type = error, string.format, ipairs, pairs, type

-- The layout that was installed last, or false.
LUIm.defaults.profile.layout = false
LUIm.Sharing.core.layout = function(id) return type(id) == "string" and LUIm:GetLayout(id) and id or nil end

--- {id, title, desc, profile? = changes of the shared settings}. The id is saved and never changes.
LUIm.layouts = {
	{id = "lui", title = L["LUI"], desc = L["The look LUI comes with: dark frames, power in the color of the class."]},
	{
		id = "compact", title = L["Compact"],
		desc = L["The colors of LUI on slim, flat bars further down, with their numbers inside. No raid and arena frames."],
	},
}

local function Change(target, changes)
	for key, value in pairs(changes) do
		if type(value) == "table" and type(target[key]) == "table" then Change(target[key], value) else target[key] = value end
	end
	return target
end

--- A copy of a table, at every depth.
---@param source table
function LUIm.Copy(source)
	local copy = {}
	for key, value in pairs(source) do copy[key] = type(value) == "table" and LUIm.Copy(value) or value end
	return copy
end

local function GetChanges(module, id) return module.info.layouts and module.info.layouts[id] or {} end

---@param id string
---@return table? layout
function LUIm:GetLayout(id)
	for _, layout in ipairs(self.layouts) do
		if layout.id == id then return layout end
	end
end

--- The settings a module would have with a layout, as a table of its own.
---@param module LUImModule|LUIm @ LUIm for the shared settings
---@param id string
function LUIm:GetLayoutSettings(module, id)
	if module == self then
		local layout = self:GetLayout(id)
		return Change(LUIm.Copy(self.defaults.profile), LUIm.Copy(layout and layout.profile or {}))
	end
	local defaults = module.info.defaults
	return Change(LUIm.Copy(defaults and defaults.profile or {}), GetChanges(module, id))
end

--- Replace all settings of the current profile with a layout. LUIm:ApplyProfile() has to follow.
---@param id string
function LUIm:SetLayout(id)
	local layout = self:GetLayout(id)
	if not layout then error(format("LUIm: there is no layout %q", id), 2) end
	self.db:ResetProfile(false, true)
	Change(self.db.profile, self.Copy(layout.profile or {}))
	for _, module in ipairs(self.modules) do Change(module.db.profile, self.Copy(GetChanges(module, id))) end
	self.db.profile.layout = id
end

--- Give a module the settings of the layout that was installed last, or else the default ones. Nothing else in the profile changes.
---@param module LUImModule
function LUIm:ResetModule(module)
	module.db:ResetProfile(false, true)
	Change(module.db.profile, self.Copy(GetChanges(module, self.db.profile.layout or "")))
	if module.enabled and module.OnProfileChanged then self.Call(module.OnProfileChanged, module) end
	self.callbacks:Fire("OptionsChanged")
end

--- What the modules need on the screen. A module tells it with `info.getAreas(add, settings)`: it calls `add(title, left, bottom, right, top)`
--- in units of UIParent from the bottom left, and leaves out what has no place. What stands beside another module gets the settings of that one
--- with the third argument, `getSettings(module)`.
---@param isWanted fun(module: LUImModule): boolean
---@param getSettings fun(module: LUImModule): table
---@return table[] areas @ {title, left, bottom, right, top}
function LUIm:GetAreas(isWanted, getSettings)
	local areas = {}
	local function Add(title, left, bottom, right, top)
		if left then areas[#areas + 1] = {title = title, left = left, bottom = bottom, right = right, top = top} end
	end
	for _, module in ipairs(self.modules) do
		if module.info.getAreas and isWanted(module) then self.Call(module.info.getAreas, Add, getSettings(module), getSettings) end
	end
	return areas
end
