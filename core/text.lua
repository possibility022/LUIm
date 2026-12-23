--- Numbers and money as texts, and words in a text.

---@class LUIm
local LUIm = select(2, ...)

local floor, format, tostring, type = math.floor, string.format, tostring, type

local COPPER_PER_SILVER, COPPER_PER_GOLD = 100, 10000

---@param value number
---@return string
function LUIm.WriteNumber(value)
	if type(_G.BreakUpLargeNumbers) == "function" then return _G.BreakUpLargeNumbers(value) end
	return tostring(value)
end

---@param money number @ in copper
---@param short boolean? @ only what matters: gold, or else silver and copper
---@return string
function LUIm.WriteMoney(money, short)
	local gold, silver, copper = floor(money / COPPER_PER_GOLD), floor(money / COPPER_PER_SILVER) % 100, money % 100
	local goldSign, silverSign, copperSign = _G.GOLD_AMOUNT_SYMBOL or "g", _G.SILVER_AMOUNT_SYMBOL or "s", _G.COPPER_AMOUNT_SYMBOL or "c"
	if gold > 0 then
		local text = LUIm.WriteNumber(gold) .. goldSign
		return short and text or format("%s %d%s %d%s", text, silver, silverSign, copper, copperSign)
	end
	if silver > 0 then return format("%d%s %d%s", silver, silverSign, copper, copperSign) end
	return copper .. copperSign
end

--- Whether a word, or several, stand in a text by themselves. Both in the form for searching, see UI:Fold.
---@param text string
---@param word string
---@return boolean
function LUIm.HasWord(text, word)
	if word == "" then return false end
	local from, to = text:find(word, 1, true)
	while from do
		if not text:sub(from - 1, from - 1):find("[%w\128-\255]") and not text:sub(to + 1, to + 1):find("[%w\128-\255]") then return true end
		from, to = text:find(word, from + 1, true)
	end
	return false
end
