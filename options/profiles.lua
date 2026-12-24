--- The page "Profiles".

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local Sharing = LUIm.Sharing

local concat, ipairs, sort = table.concat, ipairs, table.sort

local MAX_LETTERS = Sharing.LONGEST_NAME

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

local function Tell(title, text) LUIm.UI:ShowDialog(LUIm.Options.window, {title = title, text = text}) end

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
				-- Or one that is there already would be used, with all its settings.
				local problem = Sharing.CheckName(name)
				if problem then return Tell(L["New Profile"], problem) end
				LUIm.db:SetProfile(name)
			end},
		},
	})
end

-- ####################################################################################################################
-- ##### Export and Import ############################################################################################
-- ####################################################################################################################

local function Export()
	local text, problem = Sharing.Export()
	if not text then return Tell(L["Export"], problem) end
	LUIm.UI:ShowDialog(LUIm.Options.window, {
		title = L["Export"], text = L["Copy this text with Ctrl+C. It has the settings of the profile \"%s\"."]:format(Current()),
		area = {value = text}, buttons = {{text = L["Done"], style = "Primary"}},
	})
end

-- What the player has pasted, what was found in it or what is wrong with it, and the choices for the new profile.
local import = {text = "", name = "", trusted = false}

local function SetImport(text)
	import.text, import.name, import.trusted, import.content, import.problem = text, "", false, nil, nil
	if text:trim() == "" then return end
	import.content, import.problem = Sharing.Read(text)
	if import.content then import.name = Sharing.GetFreeName(import.content.name) end
end

local function Describe()
	local content = import.content
	if not content then return import.problem or "" end
	local modules = Sharing.GetModules(content)
	local lines = {
		content.name and L["The profile \"%s\"."]:format(content.name) or L["A profile without a name."],
		content.version and L["Made with LUIm %s."]:format(content.version) or L["Made with an unknown version of LUIm."],
		L["Modules that are on: %s."]:format(#modules > 0 and concat(modules, ", ") or L["none"]),
	}
	if content.trades then
		lines[#lines + 1] = L["It also has settings for what LUIm sells, repairs and buys by itself, or for whom it invites to a group. They are left out unless you want them. Only take them over from somebody you trust."]
	end
	return concat(lines, "\n")
end

local function Create(use)
	local name = import.name:trim()
	local problem = Sharing.Create(import.content, name, import.trusted)
	if problem then return Tell(L["Import"], problem) end
	SetImport("")
	if use then LUIm.db:SetProfile(name) end
	LUIm.Options.window:RefreshPage()
end

local function AskToImport()
	local problem = Sharing.CheckName(import.name)
	if problem then return Tell(L["Import"], problem) end
	LUIm.UI:ShowDialog(LUIm.Options.window, {
		title = L["Import"], text = L["Make the new profile \"%s\" from this text? Your other profiles stay as they are."]:format(import.name:trim()),
		buttons = {
			{text = L["Cancel"]},
			{text = L["Only Make It"], onClick = function() Create(false) end},
			{text = L["Make and Use It"], style = "Primary", onClick = function() Create(true) end},
		},
	})
end

local function HasNoSharing() return not Sharing.IsAvailable() end
local function HasNoContent() return import.content == nil end

local function CreateExportSection()
	return {
		title = L["Export"], hidden = HasNoSharing,
		note = L["The current profile as a text, for another account or for somebody else, without other addons."],
		rows = {{kind = "buttons", buttons = {{text = L["Show the Text"], onClick = Export}}}},
	}
end

local function CreateImportSection()
	return {
		title = L["Import"], hidden = HasNoSharing, note = L["Makes a new profile from such a text."],
		rows = {
			{
				kind = "textarea", help = L["Paste the text here with Ctrl+V."], maxLetters = Sharing.LONGEST_TEXT + 1, -- one more, so that it is noticed
				get = function() return import.text end, set = SetImport,
			},
			-- The area keeps what was pasted as soon as the mouse is pressed anywhere else, so this button has little to do itself.
			{kind = "buttons", buttons = {{text = L["Read the Text"], onClick = function()
				if import.text:trim() == "" then import.problem = L["Paste a text first."] end
				LUIm.Options.window:RefreshPage()
			end}}},
			{kind = "text", text = Describe, hidden = function() return not import.content and not import.problem end},
			{
				kind = "input", name = L["Name of the new profile"], maxLetters = MAX_LETTERS, hidden = HasNoContent,
				get = function() return import.name end, set = function(name) import.name = name end,
			},
			{
				kind = "toggle", name = L["What LUIm does by itself"], desc = L["Take over these settings too: selling, repairing and buying with the lists of items, and inviting by a word."],
				hidden = function() return HasNoContent() or not import.content.trades end,
				get = function() return import.trusted end, set = function(trusted) import.trusted = trusted end,
			},
			{kind = "buttons", hidden = HasNoContent, buttons = {{text = L["Import"], style = "Primary", onClick = AskToImport}}},
		},
	}
end

-- ####################################################################################################################
-- ##### Page #########################################################################################################
-- ####################################################################################################################

function LUIm.Options.CreateProfilesPage()
	return {
		id = "profiles", title = L["Profiles"], desc = L["A profile holds all settings. Every character can use its own, or share one."],
		sections = {
			{title = L["Current profile"], rows = {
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
			{title = L["Other profiles"], rows = {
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
			CreateExportSection(),
			CreateImportSection(),
		},
	}
end
