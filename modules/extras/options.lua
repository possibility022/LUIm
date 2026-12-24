--- The page "Extras" in the settings window.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Extras = LUIm:GetModule("Extras") ---@type LUImExtras

local rows = LUIm.CreateRows({module = Extras, update = function() Extras:Update() end})

local function HasOther() return Extras:HasNiceDamage() end

-- A font can be gone together with the addon that brought it.
local function MissingRow(on, key)
	return {
		kind = "text", text = function() return L["The font \"%s\" is not there any more. The one of the game is used."]:format(Extras.db.profile[key]) end,
		hidden = function() return HasOther() or not Extras.db.profile[on] or Extras:GetFont(key) ~= nil end,
	}
end

-- A part that is left to the addon NiceDamage while that is on.
local function CreateNumberPart(title, note, list)
	local section = rows.CreatePart(title, list, {isOff = HasOther, note = note})
	local Describe = section.note
	section.note = function() return HasOther() and L["off, the addon NiceDamage takes care of it"] or Describe() end
	return section
end

local function MarkRow(kind, name, desc)
	return {
		kind = "dropdown", name = name, desc = desc, items = function() return Extras:GetMarkItems(kind) end,
		hidden = function() return not Extras:HasMarks(kind) end,
		get = function() return Extras:GetMark(kind) end,
		set = function(id) if id ~= "other" then Extras:SetMark(kind, id) end end,
	}
end

local function CreateMarkSection()
	return {title = L["Things to use"], note = L["Settings of the game, for all profiles. LUIm changes them only when you choose something."], rows = {
		MarkRow("glow", L["Glow"], L["How the game marks things to use and to loot. \"Outline\" is the setting \"Outline Mode\" in the graphics options of the game. \"Sparkles\" turns it off and lets them sparkle like loot instead."]),
		MarkRow("icon", L["Icon above the nearest one"], L["The game shows an icon above what the key for interacting would use. At first it does so only with a gamepad."]),
		{kind = "buttons", hidden = function() return not Extras:HasMarks("glow") and not Extras:HasMarks("icon") end, buttons = {{
			text = L["Back to How It Was"], tooltip = L["Brings back what the game had before LUIm changed it for the first time."],
			disabled = function() return not Extras:HasOldMarks() end, onClick = function() Extras:RestoreMarks() end,
		}}},
	}}
end

function Extras:CreateSections()
	return {
		rows.CreatePart(L["Invite by a word"], {
			rows.Toggle(L["Enabled"], "invite", {desc = L["Whoever whispers the word to you is invited to your group, while you are alone or may invite. Nobody gets an answer."]}),
			rows.Input(L["Word"], "inviteWord", {maxLetters = 30, desc = L["It has to stand in the message by itself. Large and small letters are the same. Without a word nobody is invited."]}),
			rows.Toggle(L["Only friends and guild members"], "inviteKnown", {desc = L["Turned off, anybody can invite themselves with the word."]}),
		}),
		LUIm.CreateSection(L["Messages"], {
			rows.Toggle(L["Hide error messages"], "hideErrors", {desc = L["The red texts in the middle of the screen, such as \"Not enough mana\" or \"Inventory is full\", and what your character says to them."]}),
			rows.Toggle(L["Only in fights"], "errorsInFight", {disabled = function() return not self.db.profile.hideErrors end,
				desc = L["Outside of fights you still see \"Inventory is full\" and the like."]}),
			rows.Toggle(L["Hide messages about talents"], "hideTalents", {
				desc = L["The lines in the chat about learned and unlearned spells, of which there are many when talents change. Those about a spell from a trainer are the same, so they are hidden too."]}),
		}),
		LUIm.CreateSection(L["Windows of the game"], {
			rows.Scale("windowScale", {desc = L["For the character, spells, mail, quests, vendors and most other windows, but not for the map. No window gets larger than the screen. It changes outside of fights only."]}),
		}),
		CreateNumberPart(L["Numbers above enemies"], nil, {
			rows.Toggle(L["Enabled"], "numbers", {desc = L["Turned off, everything is again as it was before."]}),
			rows.Percent(L["Scale"], "numbersScale", 0.25, 5),
			rows.Font("numbersFont", {desc = L["A new font shows after you have logged out and in again."]}),
			MissingRow("numbers", "numbersFont"),
			rows.Slider(L["Gravity"], "numbersGravity", -10, 10, {step = 0.5, desc = L["How fast the numbers fall. 0.5 is usual."]}),
			rows.Slider(L["Duration"], "numbersDuration", 0.1, 3, {step = 0.05, desc = L["How long the numbers stay. 1 is usual."]}),
		}),
		CreateNumberPart(L["Scrolling text"], L["What happens to you, as text of the interface. It is turned on in the settings of the game."], {
			rows.Toggle(L["Enabled"], "scrolling", {desc = L["Another font for it. The settings of the game decide whether the text is there."]}),
			rows.Font("scrollingFont"),
			MissingRow("scrolling", "scrollingFont"),
		}),
		CreateMarkSection(),
	}
end

-- What the installer asks for, and its picture, see installer/steps.lua.
Extras.info.choices = {
	{kind = "toggle", key = "hideErrors", name = L["Hide error messages"], desc = L["The red texts in the middle of the screen, such as \"Not enough mana\" or \"Inventory is full\", and what your character says to them."]},
	{kind = "toggle", key = "hideTalents", name = L["Hide messages about talents"], desc = L["The lines in the chat about learned and unlearned spells, of which there are many when talents change."]},
}
-- The error messages, where the game shows them.
function Extras.info.drawPreview(canvas, settings)
	if settings.hideErrors then return end
	for i, length in ipairs({0.16, 0.12}) do
		local line = canvas:Box(1, 1, 0.1, 0.1)
		line:SetSize(canvas:GetWidth() * length, 3)
		line:SetPoint("TOP", canvas, "TOP", 0, -canvas:GetHeight() * (0.14 + i * 0.03))
	end
end
