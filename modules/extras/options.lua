--- The page "Extras" in the settings window.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Extras = LUIm:GetModule("Extras") ---@type LUImExtras

local function Row(kind, name, key, row)
	row.kind, row.name = kind, name
	row.get = function() return Extras.db.profile[key] end
	row.set = function(value)
		Extras.db.profile[key] = value
		Extras:Update()
	end
	return row
end

local function IsOff(key) return function() return not Extras.db.profile[key] end end
local function HasOther() return Extras:HasNiceDamage() end
local function IsOffOrOther(key) return function() return HasOther() or not Extras.db.profile[key] end end

-- A font can be gone together with the addon that brought it.
local function FontRow(name, on, key)
	return Row("dropdown", name, key, {items = function() return LUIm:GetMediaItems("font") end, disabled = IsOffOrOther(on)})
end
local function MissingRow(on, key)
	return {
		kind = "text", text = function() return L["The font \"%s\" is not there any more. The one of the game is used."]:format(Extras.db.profile[key]) end,
		hidden = function() return IsOffOrOther(on)() or Extras:GetFont(key) ~= nil end,
	}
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
	return {title = L["Things to use"], note = L["Settings of the game, for all profiles. LUIm changes them only when you choose something here."], rows = {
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
		{title = L["Invite by a word"], rows = {
			Row("toggle", L["Invite by a word"], "invite", {desc = L["Whoever whispers the word to you is invited to your group, while you are alone or may invite. Nobody gets an answer."]}),
			Row("input", L["The word"], "inviteWord", {maxLetters = 30, disabled = IsOff("invite"),
				desc = L["It has to stand in the message by itself. Large and small letters are the same. Without a word nobody is invited."]}),
			Row("toggle", L["Only friends and guild members"], "inviteKnown", {disabled = IsOff("invite"), desc = L["Turned off, anybody can invite themselves with the word."]}),
		}},
		{title = L["Messages"], rows = {
			Row("toggle", L["Hide error messages"], "hideErrors", {desc = L["The red texts in the middle of the screen, such as \"Not enough mana\" or \"Inventory is full\", and what your character says to them."]}),
			Row("toggle", L["Only in fights"], "errorsInFight", {disabled = IsOff("hideErrors"), desc = L["Outside of fights you still see \"Inventory is full\" and the like."]}),
			Row("toggle", L["Hide messages about talents"], "hideTalents", {
				desc = L["The lines in the chat about learned and unlearned spells, of which there are many when talents change. Those about a spell from a trainer are the same, so they are hidden too."]}),
		}},
		{title = L["Windows of the game"], rows = {
			Row("slider", L["Scale"], "windowScale", {min = 0.5, max = 1.5, step = 0.05, percent = true,
				desc = L["For the character, spells, mail, quests, vendors and most other windows, but not for the map. No window gets larger than the screen. It changes outside of fights only."]}),
		}},
		{title = L["Numbers above enemies"], note = L["A new font shows after you have logged out and in again."], rows = {
			{kind = "text", hidden = function() return not HasOther() end,
				text = L["The addon NiceDamage takes care of the numbers and of the scrolling text. LUIm leaves both alone while it is on."]},
			Row("toggle", L["Change the numbers"], "numbers", {disabled = HasOther, desc = L["Turned off, everything is again as it was before."]}),
			FontRow(L["Font"], "numbers", "numbersFont"),
			MissingRow("numbers", "numbersFont"),
			Row("slider", L["Size"], "numbersScale", {min = 0.25, max = 5, step = 0.05, percent = true, disabled = IsOffOrOther("numbers")}),
			Row("slider", L["Gravity"], "numbersGravity", {min = -10, max = 10, step = 0.5, disabled = IsOffOrOther("numbers"),
				desc = L["How fast the numbers fall. 0.5 is usual."]}),
			Row("slider", L["Duration"], "numbersDuration", {min = 0.1, max = 3, step = 0.05, disabled = IsOffOrOther("numbers"), desc = L["How long the numbers stay. 1 is usual."]}),
		}},
		{title = L["Scrolling text"], note = L["The text of the interface about what happens to you. It is turned on in the settings of the game."], rows = {
			Row("toggle", L["Change the font"], "scrolling", {disabled = HasOther}),
			FontRow(L["Font"], "scrolling", "scrollingFont"),
			MissingRow("scrolling", "scrollingFont"),
		}},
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
