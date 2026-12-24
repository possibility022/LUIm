--- The numbers in the tooltip of an item: how many the player carries and has in the bank, and which other characters have some.
---
--- For the character in play the game counts, which it can everywhere. It counts what is worn too, which is taken off again. For the others there is one look into the index of storage.lua.

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bank = LUIm:GetModule("Bank") ---@type LUImBank
local Storage = LUIm:GetModule("Storage") ---@type LUImStorage

local canaccesstable, ipairs, issecretvalue, max, pairs, sort, type = canaccesstable, ipairs, issecretvalue, math.max, pairs, table.sort, type

local GRAY = 0.6

-- The characters behind the lines of the last item. The game writes the tooltip under the mouse again and again.
local last = {}

local function GetOthers(id)
	if last.id == id and last.revision == Storage.revision then return last end
	last = {id = id, revision = Storage.revision}
	local own = Storage:GetOwn()
	for owner, count in pairs(Storage:GetCounts(id) or {}) do
		if owner ~= own and owner ~= Storage.ACCOUNT then last[#last + 1] = {owner = owner, name = Storage:GetName(owner), count = count} end
	end
	sort(last, function(a, b)
		if a.count ~= b.count then return a.count > b.count end
		return a.owner < b.owner
	end)
	return last
end

local function Ask(id, bank, account)
	local count = _G.C_Item.GetItemCount(id, bank, false, bank, account)
	if issecretvalue(count) or type(count) ~= "number" then return end
	return count
end

local LAST_WORN = 19

-- Also the tools of professions on Retail: they come behind the rest, before the bags.
local function GetLastWorn()
	local ask = _G.C_Container.ContainerIDToInventoryID
	local first = type(ask) == "function" and ask(1)
	return type(first) == "number" and max(LAST_WORN, first - 1) or LAST_WORN
end

local function CountWorn(id)
	local count = 0
	for slot = 1, GetLastWorn() do
		local worn = _G.GetInventoryItemID("player", slot)
		if not issecretvalue(worn) and worn == id then count = count + 1 end
	end
	return count
end

local lines, sum = 0, 0 -- of the tooltip that is being written

local function Add(tooltip, title, count, r, g, b)
	if not count or count <= 0 then return end
	lines, sum = lines + 1, sum + count
	tooltip:AddDoubleLine(title, LUIm.WriteNumber(count), r or GRAY, g or GRAY, b or GRAY, 1, 1, 1)
end

local function GetItem(data)
	if issecretvalue(data) or type(data) ~= "table" or not canaccesstable(data) then return end
	local id = data.id
	if issecretvalue(id) or type(id) ~= "number" or id <= 0 or id == Storage.CAGE then return end
	return id
end

local function AddNumbers(tooltip, data)
	if not Storage.enabled or tooltip ~= _G.GameTooltip and tooltip ~= _G.ItemRefTooltip then return end
	local settings = Storage.db.profile
	if not settings.own and not settings.others then return end
	local id = GetItem(data)
	if not id then return end
	lines, sum = 0, 0
	if settings.own then
		local carried = Ask(id, false, false)
		if carried then
			local bank, account = Ask(id, true, false), Bank:HasWarbandBank() and Ask(id, false, true)
			Add(tooltip, L["Carried"], carried > 0 and carried - CountWorn(id))
			Add(tooltip, L["In the bank"], bank and bank - carried)
			Add(tooltip, L["In the warband bank"], account and account - carried)
		end
	end
	if settings.others then
		local others, most = GetOthers(id), settings.most
		local rest, more = 0, 0
		for i, other in ipairs(others) do
			if i <= most or #others == most + 1 then -- the last one alone takes no more room than a line for the rest
				Add(tooltip, other.name, other.count, Storage:GetNameColor(other.owner))
			else
				rest, more = rest + other.count, more + 1
			end
		end
		if more > 0 then Add(tooltip, L["%d other characters"]:format(more), rest) end
	end
	if lines > 1 and settings.together then Add(tooltip, L["Together"], sum, 1, 1, 1) end
end

local hooked = false

function Storage:HookTooltip()
	local processor = _G.TooltipDataProcessor
	if hooked or not processor or type(_G.C_Item.GetItemCount) ~= "function" then return end
	hooked = true
	processor.AddTooltipPostCall(_G.Enum.TooltipDataType.Item, AddNumbers)
end
