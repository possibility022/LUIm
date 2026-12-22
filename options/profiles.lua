--- The page "Profiles".

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local ipairs, sort = ipairs, table.sort

-- The longest name AceDB accepts.
local MAX_LETTERS = 50

local function Current() return LUIm.db:GetCurrentProfile() end

local function AllProfiles()
	local names = LUIm.db:GetProfiles()
	sort(names)
	return names
end

local function OtherProfiles()
	local others = {}
	for _, name in ipairs(AllProfiles()) do
		if name ~= Current() then others[#others + 1] = name end
	end
	return others
end

local function HasNoOthers() return #OtherProfiles() == 0 end

local function AskForName()
	LUIm.UI:ShowDialog(LUIm.Options.window, {
		title = L["New Profile"], text = L["The new profile starts with the default settings."],
		input = {help = L["Name"], maxLetters = MAX_LETTERS},
		buttons = {
			{text = L["Cancel"]},
			{text = L["Create"], style = "Primary", onClick = function(name)
				name = name:trim()
				-- The dialog stays open.
				if name == "" then return false end
				LUIm.db:SetProfile(name)
			end},
		},
	})
end

function LUIm.Options.CreateProfilesPage()
	return {
		id = "profiles", title = L["Profiles"], desc = L["A profile holds all settings. Every character can use its own, or share one."],
		sections = {
			{title = L["Current Profile"], rows = {
				{
					kind = "dropdown", name = L["Profile"], desc = L["The profile this character uses."], items = AllProfiles,
					get = Current,
					set = function(name) LUIm.db:SetProfile(name) end,
				},
				{kind = "buttons", buttons = {
					{text = L["New Profile"], onClick = AskForName},
					{
						text = L["Reset Profile"], style = "Danger", onClick = function() LUIm.db:ResetProfile() end,
						confirm = function() return L["Reset all settings of the profile \"%s\"?"]:format(Current()) end,
					},
				}},
			}},
			{title = L["Other Profiles"], rows = {
				{
					kind = "dropdown", name = L["Copy from"], desc = L["Replace the settings of the current profile with those of another one."],
					items = OtherProfiles, placeholder = L["Choose"], disabled = HasNoOthers,
					get = function() end,
					set = function(name) LUIm.db:CopyProfile(name) end,
					confirm = function(name)
						return L["Replace all settings of the profile \"%s\" with those of \"%s\"?"]:format(Current(), name)
					end,
				},
				{
					kind = "dropdown", name = L["Delete"], desc = L["Characters that used the deleted profile go back to \"Default\"."],
					items = OtherProfiles, placeholder = L["Choose"], disabled = HasNoOthers,
					get = function() end,
					set = function(name) LUIm.db:DeleteProfile(name) end,
					confirm = function(name) return L["Delete the profile \"%s\"? This cannot be undone."]:format(name) end,
					confirmStyle = "Danger",
				},
			}},
		},
	}
end
