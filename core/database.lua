--- The saved settings: an AceDB database with profiles. Every module has a namespace of its own in it (see modules.lua).

---@class LUIm
local LUIm = select(2, ...)

local ipairs = ipairs

-- Each file of core/ adds the settings it owns.
LUIm.defaults = {profile = {}}

--- Read the saved settings. All characters share the profile "Default" until the player chooses another.
function LUIm:OpenDatabase()
	self.isNew = _G.LUImDB == nil -- nobody has made any settings yet
	self.db = LibStub("AceDB-3.0"):New("LUImDB", self.defaults, true)
	for _, event in ipairs({"OnProfileChanged", "OnProfileCopied", "OnProfileReset"}) do
		self.db.RegisterCallback(self, event, "ApplyProfile")
	end
end

--- Bring everything in line with the current profile.
function LUIm:ApplyProfile()
	self.callbacks:Fire("ColorsChanged")
	self:UpdateIcons()
	self:UpdateFonts()
	self:UpdateModules(true)
	self.callbacks:Fire("ProfileChanged")
end
