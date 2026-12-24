--- The page "Modules" with a switch for every module, and the pages of the modules themselves.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local ipairs, type = ipairs, type

local function CreateSwitch(module, name)
	return {
		kind = "toggle", name = name, desc = module.info.desc,
		get = function() return module:IsWanted() end,
		set = function(enabled) module:SetEnabled(enabled) end,
	}
end

function LUIm.Options.CreateModulesPage()
	return {
		id = "modules", title = L["Modules"], desc = L["Turn the parts of LUIm on and off."],
		sections = function()
			local rows = {}
			for i, module in ipairs(LUIm.modules) do rows[i] = CreateSwitch(module, module.info.title) end
			return {{rows = rows}}
		end,
	}
end

local function CreateResetSection(module)
	return {rows = {{kind = "buttons", buttons = {{
		text = L["Reset This Module"], style = "Danger", tooltip = L["The settings on this page and on the ones below it. A single section has its own link, once something in it was changed."],
		confirm = L["Reset all settings of \"%s\" to those of the installed layout? Its place and its lists are lost too. This cannot be undone."]:format(module.info.title),
		onClick = function() LUIm:ResetModule(module) end,
	}}}}}
end

--- The page of a module that has options: its switch, then its own sections, and a button that resets it.
---@param module LUImModule
function LUIm.Options.CreateModulePage(module)
	local info = module.info
	return {
		id = "module:" .. module.name, title = info.title, desc = info.desc,
		children = info.pages and info.pages(module),
		sections = function()
			local sections = {{rows = {CreateSwitch(module, L["Enabled"])}}}
			local own = info.options
			if type(own) == "function" then own = own(module) end
			for _, section in ipairs(own) do sections[#sections + 1] = section end
			if info.defaults and info.defaults.profile then sections[#sections + 1] = CreateResetSection(module) end
			return sections
		end,
	}
end
