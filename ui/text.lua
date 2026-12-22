--- Comparing texts the way a player expects: without regard to case and accents, also outside of ASCII.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI

local char, pairs = string.char, pairs

-- A letter and everything that counts as the same letter in a search.
local SAME = {
	a = "ÀÁÂÃÄÅàáâãäåĀāĂăĄą", ae = "Ææ", c = "ÇçĆćĈĉĊċČč", d = "ÐðĎďĐđ", e = "ÈÉÊËèéêëĒēĔĕĖėĘęĚě",
	g = "ĜĝĞğĠġĢģ", h = "ĤĥĦħ", i = "ÌÍÎÏìíîïĨĩĪīĬĭĮįİı", j = "Ĵĵ", k = "Ķķ", l = "ĹĺĻļĽľĿŀŁł",
	n = "ÑñŃńŅņŇň", o = "ÒÓÔÕÖØòóôõöøŌōŎŏŐő", oe = "Œœ", r = "ŔŕŖŗŘř", s = "ŚśŜŝŞşŠš", ss = "ß",
	t = "ŢţŤťŦŧ", u = "ÙÚÛÜùúûüŨũŪūŬŭŮůŰűŲų", w = "Ŵŵ", y = "ÝýÿŶŷŸ", z = "ŹźŻżŽž",
	["е"] = "Ёё",
}

local TWO_BYTES = "[\194-\223][\128-\191]"
local fold = {}
for letter, same in pairs(SAME) do
	for other in same:gmatch(TWO_BYTES) do fold[other] = letter end
end
-- Cyrillic capitals: А to П and Р to Я.
for i = 0, 15 do
	fold[char(208, 144 + i)] = char(208, 176 + i)
	fold[char(208, 160 + i)] = char(209, 128 + i)
end

-- ####################################################################################################################
-- ##### Folding ######################################################################################################
-- ####################################################################################################################

--- A text in the form used for searching: "Żółty" and "zolty" become the same.
---@param text string
---@return string
function UI:Fold(text)
	text = text:lower()
	if not text:find("[\194-\223]") then return text end
	return (text:gsub(TWO_BYTES, fold))
end
