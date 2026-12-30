-- Run from the repository root with Lua 5.1: the entries with information on the dock and on bars of their own.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end
local Load = dofile("tests/fixtures/addon.lua")

local function Near(a, b) return math.abs(a - b) < 0.01 end
local function Middling(a, b) return math.abs(a - b) <= 0.51 end -- a bar in the middle is put on whole pixels
local DASH = "\226\128\147"

-- What the client knows about the character. Tests change it and fire the event the game would.
local function Client(game, options)
	local env = game.env
	local client = {
		bags = {[0] = {16, 4, 0}, {14, 10, 0}, {8, 8, 1}}, -- slots, free, family
		durability = {[1] = {50, 100}, [16] = {29, 90}, [18] = {80, 80}},
		money = 1234567, frames = 61.7, home = 20, world = 43, speed = 0, run = 7, instances = {}, raidRequests = 0,
		memory = {2048, 512, 100}, measured = 0, currencies = {}, sets = {}, spec = 1, lootSpec = 0, used = {}, time = 0,
	}
	env.Enum.BagIndex = {ReagentBag = 5}
	env.C_Container = {
		GetContainerNumSlots = function(bag) return client.bags[bag] and client.bags[bag][1] or 0 end,
		GetContainerNumFreeSlots = function(bag) if client.bags[bag] then return client.bags[bag][2], client.bags[bag][3] end return 0 end,
		GetBagName = function(bag) return bag == 1 and "Netherweave Bag" or "" end,
	}
	env.BACKPACK_TOOLTIP = "Backpack"
	env.GetInventoryItemDurability = function(slot) if client.durability[slot] then return client.durability[slot][1], client.durability[slot][2] end end
	env.HEADSLOT = "Head"
	env.GetMoney = function() return client.money end
	env.GetFramerate = function() return client.frames end
	env.GetNetStats = function() return 1.5, 0.5, client.home, client.world end
	env.GetTime = function() return client.time end
	env.RequestRaidInfo = function() client.raidRequests = client.raidRequests + 1 end
	env.GetNumSavedInstances = function() return #client.instances end
	env.GetSavedInstanceInfo = function(i) return unpack(client.instances[i], 1, 12) end
	env.SecondsToTime = function(seconds) return seconds .. " s" end
	env.HasNewMail = function() return client.mail end
	env.GetInboxNumItems = function() return 3, 60 end
	env.GetLatestThreeSenders = function() return "Anna", "Auction House" end
	env.GetUnitSpeed = function() return client.speed, client.run end
	env.UpdateAddOnMemoryUsage = function() client.measured = client.measured + 1 end
	env.GetAddOnMemoryUsage = function(i) return client.memory[i] end
	env.C_AddOns.GetNumAddOns = function() return #client.memory end
	env.C_AddOns.IsAddOnLoaded = function(i) return i ~= 3 end
	env.C_AddOns.GetAddOnInfo = function(i) return "Addon" .. i, i == 1 and "First" or nil end
	env.C_CurrencyInfo = {GetBackpackCurrencyInfo = function(i) return client.currencies[i] end}
	env.UnitClass = function() return "Mage", "MAGE", 8 end
	env.C_SpecializationInfo = {
		IsSpecSelectionEnabled = options.forever and function() return false end or nil, -- Retail does not have it
		GetSpecialization = function() return client.spec end,
		GetSpecializationInfo = function(i) return 60 + i, ({"Arcane", "Fire", "Frost"})[i] or "" end,
		GetNumSpecializationsForClassID = function() return 3 end,
		SetSpecialization = function(i) client.used[#client.used + 1] = "spec " .. i end,
	}
	env.HasLootSpecializations = function() return true end
	env.GetLootSpecialization = function() return client.lootSpec end
	env.SetLootSpecialization = function(id) client.used[#client.used + 1] = "loot " .. id end
	env.GetSpecializationInfoByID = function(id) return id, "spec " .. id end
	env.C_EquipmentSet = {
		CanUseEquipmentSets = function() return client.noSets ~= true end,
		GetEquipmentSetIDs = function()
			local ids = {}
			for id in ipairs(client.sets) do ids[id] = id end
			return ids
		end,
		GetEquipmentSetInfo = function(id) return client.sets[id][1], 0, id, client.sets[id][2] end,
		UseEquipmentSet = function(id) client.used[#client.used + 1] = "set " .. id end,
	}
	env.MenuUtil = {CreateContextMenu = function(_, fill)
		client.menu = {}
		local root = {CreateTitle = function(_, text) client.menuTitle = text end}
		function root:CreateRadio(text, isChosen, choose) client.menu[#client.menu + 1] = {text = text, isChosen = isChosen, choose = choose} end
		fill(nil, root)
	end}
	env.C_EventUtils = {IsEventValid = function(event) return event ~= options.unknownEvent end}
	return client
end

local function Start(options)
	options = options or {}
	local game = Load(options)
	local client = Client(game, options)
	if options.prepare then options.prepare(game, client) end
	game.Login()
	game.ui.Update(0)
	return game, game.LUIm:GetModule("Dock"), client
end

-- The entries of a bar as they are seen, from its start to its end.
local function List(dock, index)
	local ids = {}
	local frame = dock.bars[index]
	if frame and frame:IsVisible() then
		for i, cell in ipairs(frame.cells) do
			ids[i] = cell.info.id
			assert(cell:IsVisible() and cell.parent == frame, "every entry is on its bar")
		end
	end
	return table.concat(ids, " ")
end
local function Saved(game) return game.env.LUImDB.namespaces and game.env.LUImDB.namespaces.Dock.profiles.Default end
local function Text(dock, id) return dock.entryCells[id].label:GetText() end
local function Events(entry)
	local count = 0
	for _ in pairs(entry.frame and entry.frame.events or {}) do count = count + 1 end
	return count
end
local function StartCombat(game)
	game.ui.Fire("PLAYER_REGEN_DISABLED")
	game.ui.combat = true
end
local function EndCombat(game)
	game.EndCombat()
	game.ui.Update(0)
end
-- Cells without gaps, inside their bar, and the bar as large as they are.
local function CheckBar(dock, index, column, why)
	local frame = dock.bars[index]
	local space = frame.settings.space
	local x, y, widest = 0, 0, 0
	local scale = frame:GetScale()
	for _, cell in ipairs(frame.cells) do
		Check(Near(cell:GetLeft() - frame:GetLeft(), x) and Near(frame:GetTop() - cell:GetTop(), y) and Near(cell:GetHeight(), 26), why .. ": in a line")
		Check(cell.label == nil or cell.label:GetUnboundedStringWidth() <= cell:GetWidth() - 28, why .. ": the value fits")
		widest = math.max(widest, cell:GetWidth())
		if column then y = y + 26 + space else x = x + cell:GetWidth() + space end
	end
	local width, height = column and widest or x - space, column and y - space or 26
	Check(Near(frame:GetWidth(), width) and Near(frame:GetHeight(), height), why .. ": as large as its entries: " .. frame:GetWidth() .. " " .. frame:GetHeight())
	Check(frame:GetLeft() >= -0.01 and frame:GetRight() * scale <= dock.frame.parent:GetWidth() + 0.01 and frame:GetBottom() >= -0.01
		and frame:GetTop() * scale <= dock.frame.parent:GetHeight() + 0.01, why .. ": on the screen")
end

-- ##### Defaults #####################################################################################################
for _, forever in ipairs({false, true}) do
	local game, dock, client = Start({forever = forever})
	local ui, env = game.ui, game.env
	local screen, height = env.UIParent:GetWidth(), env.UIParent:GetHeight()
	Check(List(dock, 1) == "bags durability" and List(dock, 2) == "gold performance instances" and #dock.bars == 2, "the default places: " .. List(dock, 1) .. ", " .. List(dock, 2))
	Check(not Saved(game) or not Saved(game).arrangement, "nothing is saved for them")

	-- Both sides of the dock are equally wide, with the entries at the right end.
	local frame, clock = dock.frame, dock.clock
	Check(Near(clock:GetLeft() - frame:GetLeft(), frame:GetRight() - clock:GetRight()) and Near(clock:GetLeft() + 33, screen / 2), "the clock stays in the middle")
	local group, bags, durability = dock.switches.group, dock.entryCells.bags, dock.entryCells.durability
	Check(Near(group:GetRight(), bags:GetLeft()) and Near(bags:GetRight(), durability:GetLeft()) and Near(durability:GetRight(), frame:GetRight()), "entries behind the switches")
	Check(group:GetWidth() >= 72, "which keep their size")
	CheckBar(dock, 2, false, "the second bar")
	local bar = dock.bars[2]
	Check(Middling(bar:GetLeft() + bar:GetWidth() / 2, screen / 2) and Near(bar:GetTop(), frame:GetBottom() - 6), "below the dock")
	Check(not bar.protected and not frame.protected, "nothing protected")

	-- ##### Values ###################################################################################################
	Check(Text(dock, "bags") == "14", "free slots without the bag for one kind of things: " .. Text(dock, "bags"))
	ui.Enter(bags)
	local lines = table.concat(env.GameTooltip.lines, "\n")
	Check(lines == "Free bag slots\nBackpack | 4 / 16\nNetherweave Bag | 10 / 14\nBag 2 | 8 / 8", "all bags in the tooltip: " .. lines)
	client.bags[0][2] = 3
	ui.Fire("BAG_UPDATE_DELAYED")
	Check(Text(dock, "bags") == "13" and env.GameTooltip.lines[2] == "Backpack | 3 / 16", "both follow the event")
	ui.Leave(bags)
	Check(not env.GameTooltip:IsShown() and not bags.hover:IsShown(), "gone with the mouse")
	local r, g, b = game.LUIm:GetAccent()
	Check(bags.label.textColor[1] == r and bags.label.textColor[2] == g and bags.label.textColor[3] == b, "in the accent")
	client.bags[0][2], client.bags[1][2], client.bags[5] = 0, 0, {36, 20, 0} -- the bag for reagents may not say that it is one
	ui.Fire("BAG_UPDATE_DELAYED")
	Check(Text(dock, "bags") == "0" and bags.label.textColor[2] == 0.55, "full bags are orange")

	Check(Text(dock, "durability") == "32%", "the lowest item: " .. Text(dock, "durability"))
	Check(durability.label.textColor[1] == r, "in the accent")
	client.durability[16][1] = 26
	ui.Fire("UPDATE_INVENTORY_DURABILITY")
	Check(Text(dock, "durability") == "28%" and durability.label.textColor[1] == 1 and durability.label.textColor[2] == 0.55, "low durability is orange")
	ui.Enter(durability)
	Check(env.GameTooltip.lines[2] == "Head | 50%" and #env.GameTooltip.lines == 4, "every item in the tooltip")
	ui.Leave(durability)
	client.durability = {}
	ui.Fire("UPDATE_INVENTORY_DURABILITY")
	Check(Text(dock, "durability") == DASH, "nothing that wears out")

	Check(Text(dock, "gold") == "123g", "only gold: " .. Text(dock, "gold"))
	local gold = dock.entryCells.gold
	local width = gold:GetWidth()
	client.money = client.money + 99990000
	ui.Fire("PLAYER_MONEY")
	Check(Text(dock, "gold") == "10122g" and gold:GetWidth() > width, "the bar grows with the value")
	CheckBar(dock, 2, false, "grown")
	client.money = client.money - 150
	ui.Fire("PLAYER_MONEY")
	client.money = client.money + 5
	ui.Fire("PLAYER_ENTERING_WORLD")
	client.money = client.money - 5
	ui.Fire("PLAYER_ENTERING_WORLD")
	ui.Enter(gold)
	lines = table.concat(env.GameTooltip.lines, "\n")
	Check(lines:find("Money | 10122g 44s 17c", 1, true) and lines:find("Earned | 9999g 0s 0c", 1, true) and lines:find("Spent | 1s 50c", 1, true)
		and lines:find("Profit | 9998g 98s 50c", 1, true), "this session: " .. lines)
	ui.Leave(gold)
	client.money = 7
	ui.Fire("PLAYER_MONEY")
	Check(Text(dock, "gold") == "7c", "without gold the rest")

	local performance = dock.entriesById.performance
	Check(Text(dock, "performance") == "61 fps  43 ms" and not performance.frame, "frames and latency, without events: " .. Text(dock, "performance"))
	client.frames = 30
	ui.Update(0.5)
	Check(Text(dock, "performance") == "61 fps  43 ms", "not all the time")
	ui.Update(0.6)
	Check(Text(dock, "performance") == "30 fps  43 ms", "but every second")

	Check(client.raidRequests == 1 and Text(dock, "instances") == "0", "the server is asked once")
	client.instances = {{"Zul'Gurub", 1, 500, 3, true, false, 0, true, 20, "20 Player", 10, 4}, {"Old", 2, 0, 1, false, false, 0, true, 20, "", 1, 0}, {"Ahn'Qiraj", 3, 900, 1, false, true, 0, true, 20, "", 0, 0}}
	ui.Fire("UPDATE_INSTANCE_INFO")
	Check(Text(dock, "instances") == "2", "those that count")
	client.time = 5
	ui.Enter(dock.entryCells.instances)
	Check(client.raidRequests == 1 and env.GameTooltip.lines[2] == "Ahn'Qiraj | 900 s" and env.GameTooltip.lines[3] == "Zul'Gurub (20 Player)  4/10 | 500 s", "for how long, by name")
	ui.Leave(dock.entryCells.instances)
	client.time = 20
	ui.Enter(dock.entryCells.instances)
	Check(client.raidRequests == 2, "asked again when the tooltip opens, not too often")
	ui.Leave(dock.entryCells.instances)

	-- Nothing is read, asked or listened to for what is off.
	for _, id in ipairs({"mail", "speed", "memory", "currencies", "talents", "loot", "sets"}) do
		local entry = dock.entriesById[id]
		Check(entry and not entry.running and not entry.frame and not dock.entryCells[id], id .. " is off and costs nothing")
		Check(dock:IsEntryAvailable(entry) == not (forever and (id == "talents" or id == "loot")), id .. ": only where the client has it")
	end
	Check(#ui.errors == 0, ui.errors[1])

	-- ##### Off and on again #########################################################################################
	local events = Events(dock.entriesById.gold)
	dock:MoveEntry("gold", "off")
	Check(events == 2 and Events(dock.entriesById.gold) == 0 and not gold:IsVisible() and List(dock, 2) == "performance instances", "turned off, nothing is listened to")
	client.money = 500000
	ui.Fire("PLAYER_MONEY")
	Check(Text(dock, "gold") == "7c", "really")
	dock:MoveEntry("gold", 2)
	Check(Text(dock, "gold") == "50g" and List(dock, 2) == "performance instances gold" and dock.entryCells.gold == gold, "back at the end, with the same frame")
	Check(dock.entriesById.gold.earned == 99990000, "what happened meanwhile does not count")
	dock:MoveEntry("performance", "off")
	client.frames = 99
	ui.Update(1.1)
	ui.Update(1.1)
	Check(Text(dock, "performance") == "30 fps  43 ms", "without it there is no timer")

	-- The other entries.
	dock:MoveEntry("mail", 1)
	Check(Text(dock, "mail") == DASH and List(dock, 1) == "bags durability mail", "nothing is known about the mail")
	client.mail = true
	ui.Fire("UPDATE_PENDING_MAIL")
	ui.Enter(dock.entryCells.mail)
	Check(Text(dock, "mail") == "New" and env.GameTooltip.lines[3] == "Anna", "new mail, and from whom")
	ui.Leave(dock.entryCells.mail)
	client.mail = false
	ui.Fire("MAIL_INBOX_UPDATE")
	Check(Text(dock, "mail") == "60", "the number of letters in the mailbox")

	dock:MoveEntry("speed", 2)
	Check(Text(dock, "speed") == "100%", "standing still: how fast one would run")
	client.speed = 14
	ui.Update(1.1)
	Check(Text(dock, "speed") == "200%", "riding")
	client.speed = game.SECRET
	ui.Update(1.1)
	Check(Text(dock, "speed") == DASH and #ui.errors == 0, "a secret is a dash")
	client.speed, client.run = 0, game.SECRET
	ui.Update(1.1)
	Check(Text(dock, "speed") == DASH and #ui.errors == 0, "also this one")

	dock:MoveEntry("memory", 2)
	local memory = dock.entryCells.memory
	ui.Update(5)
	Check(Text(dock, "memory") == DASH and client.measured == 0, "the memory is not measured by itself")
	StartCombat(game)
	ui.Enter(memory)
	Check(client.measured == 0 and env.GameTooltip.lines[2]:find("Not measured"), "nor in combat")
	ui.Leave(memory)
	EndCombat(game)
	ui.Enter(memory)
	Check(client.measured == 1 and Text(dock, "memory") == "2.5 MB" and env.GameTooltip.lines[2] == "First | 2.0 MB" and env.GameTooltip.lines[3] == "Addon2 | 512 KB",
		"only when the tooltip opens: " .. Text(dock, "memory"))
	ui.Fire("BAG_UPDATE_DELAYED")
	ui.Update(5)
	Check(client.measured == 1, "once")
	ui.Leave(memory)

	dock:MoveEntry("currencies", 2)
	Check(Text(dock, "currencies") == DASH, "no currency is chosen")
	client.currencies = {{name = "Badge", quantity = 12}, {name = "Mark", quantity = 3}}
	ui.Enter(dock.entryCells.currencies)
	Check(Text(dock, "currencies") == "|T:0|t 12  |T:0|t 3" and env.GameTooltip.lines[3] == "Mark | 3", "looked up again under the mouse: " .. Text(dock, "currencies"))
	ui.Leave(dock.entryCells.currencies)

	dock:MoveEntry("sets", 2)
	client.sets = {{"Tank", false}, {"Damage", true}}
	ui.Fire("EQUIPMENT_SETS_CHANGED")
	Check(Text(dock, "sets") == "Damage", "the set that is worn")
	ui.Click(dock.entryCells.sets)
	Check(#client.menu == 2 and client.menu[2].isChosen() and not client.menu[1].isChosen(), "a menu of the sets")
	client.menu[1].choose()
	Check(client.used[1] == "set 1", "one of them is put on")
	StartCombat(game)
	client.menu = nil
	ui.Click(dock.entryCells.sets)
	Check(not client.menu, "no menu in combat")
	EndCombat(game)
	if not forever then
		dock:MoveEntry("talents", 2)
		dock:MoveEntry("loot", 2)
		Check(Text(dock, "talents") == "Arcane" and Text(dock, "loot") == "Arcane", "loot for the one in use")
		client.lootSpec, client.spec = 62, 3
		ui.Fire("PLAYER_LOOT_SPEC_UPDATED")
		ui.Fire("PLAYER_SPECIALIZATION_CHANGED", "player")
		Check(Text(dock, "talents") == "Frost" and Text(dock, "loot") == "spec 62", "both follow")
		client.used = {}
		ui.Click(dock.entryCells.talents)
		client.menu[2].choose()
		ui.Click(dock.entryCells.loot)
		client.menu[1].choose()
		client.menu[4].choose()
		client.spec = 5
		ui.Fire("PLAYER_SPECIALIZATION_CHANGED", "player")
		Check(Text(dock, "talents") == DASH, "a new character has none yet")
		client.spec = 3
		Check(table.concat(client.used, ",") == "spec 2,loot 0,loot 63", "menus for both: " .. table.concat(client.used, ","))
	end
	CheckBar(dock, 2, false, "many entries")

	-- ##### Off, combat, profiles ####################################################################################
	local shown = List(dock, 2)
	dock:SetEnabled(false)
	Check(not dock.bars[2]:IsVisible(), "without the dock there are no bars")
	for _, entry in ipairs(dock.entries) do Check(not entry.running and Events(entry) == 0, entry.id .. " stopped with the module") end
	StartCombat(game)
	dock:SetEnabled(true)
	Check(List(dock, 2) == shown and dock.entriesById.gold.running, "turned on in combat, all are there at once")
	dock:SetEnabled(false)
	Check(not dock.bars[2]:IsVisible() and not dock.entriesById.gold.running, "and off")
	EndCombat(game)
	Check(not dock.bars[2]:IsVisible(), "off it stays")
	dock:SetEnabled(true)
	ui.Update(0)
	Check(List(dock, 2) == shown, "and on again")

	-- On the dock a wider value waits for the end of a fight, elsewhere it does not.
	dock:MoveEntry("gold", 1)
	StartCombat(game)
	local before = dock.frame:GetWidth()
	client.money = 99999999990000
	ui.Fire("PLAYER_MONEY")
	Check(Near(dock.frame:GetWidth(), before) and Text(dock, "gold") == "9999999999g", "the dock keeps its form in combat")
	Check(dock.entryCells.gold.label:GetRight() <= dock.entryCells.gold:GetRight(), "the value stays inside")
	EndCombat(game)
	Check(dock.entryCells.gold:GetWidth() >= dock.entryCells.gold.label:GetUnboundedStringWidth() + 26, "then it has room")
	Check(Near(clock:GetLeft() + 33, screen / 2) and Near(clock:GetLeft() - frame:GetLeft(), frame:GetRight() - clock:GetRight()), "and the clock is in the middle")

	game.LUIm.db:SetProfile("Other")
	ui.Update(0)
	Check(List(dock, 1) == "bags durability" and List(dock, 2) == "gold performance instances", "another profile has the defaults")
	game.LUIm.db:SetProfile("Default")
	ui.Update(0)
	Check(List(dock, 1) == "bags durability mail gold", "and back")
	Check(height > 0 and #ui.errors == 0, ui.errors[1])
end

-- ##### Arranging without the mouse ##################################################################################
do
	local game, dock = Start()
	local ui, env = game.ui, game.env
	local screen, height = env.UIParent:GetWidth(), env.UIParent:GetHeight()
	dock:MoveEntry("durability", 2, "performance")
	Check(List(dock, 1) == "bags" and List(dock, 2) == "gold durability performance instances", "in front of another entry")
	dock:ShiftEntry("durability", -1)
	Check(List(dock, 2) == "durability gold performance instances", "one earlier")
	dock:ShiftEntry("durability", -1)
	Check(List(dock, 2) == "durability gold performance instances", "the first one stays")
	dock:ShiftEntry("performance", 1)
	Check(List(dock, 2) == "durability gold instances performance", "one later")
	local saved = Saved(game).arrangement
	Check(#saved.bars == 2 and saved.bars[1].entries[1] == "bags" and saved.bars[2].entries[1] == "durability", "it is saved")

	-- New bars stand below each other until they get a place.
	dock:MoveEntry("bags", "new")
	Check(List(dock, 1) == "" or #dock.bars[1].cells == 0, "nothing is left on the dock")
	Check(List(dock, 3) == "bags" and Near(dock.bars[3]:GetTop(), dock.bars[2]:GetBottom() - 6), "a new bar below the last one")
	dock.db.profile.x, dock.db.profile.y = 100, -height
	dock:Update()
	Check(Near(dock.bars[2]:GetBottom(), dock.frame:GetTop() + 6) and Near(dock.bars[3]:GetBottom(), dock.bars[2]:GetTop() + 6), "above a dock at the bottom of the screen")
	Check(Middling(dock.bars[2]:GetLeft() + dock.bars[2]:GetWidth() / 2, screen / 2 + 100), "and with it to the side")
	dock.db.profile.x, dock.db.profile.y = 0, -6
	dock:Update()

	-- Places, rows and columns.
	dock:SetBarPlace(3, "x", -200)
	Check(dock.bars[3].settings.follow == false and Middling(dock.bars[3]:GetLeft() + dock.bars[3]:GetWidth() / 2, screen / 2 - 200), "a place of its own")
	local top = dock.bars[3]:GetTop()
	Check(Near(top, dock.bars[2]:GetBottom() - 6), "at the height it had")
	for _, case in ipairs({
		{"LEFT", 0, 0, true}, {"RIGHT", 0, 100, true}, {"TOPLEFT", 0, 0, true}, {"BOTTOMRIGHT", 0, 0, true}, {"LEFT", 1, 0, false}, {"TOP", 0, 0, false}, {"CENTER", 0, 0, false},
	}) do
		local bar = dock:GetArrangement().bars[2]
		bar.follow, bar.point, bar.x, bar.y = false, case[1], case[2], case[3]
		dock:Update()
		CheckBar(dock, 2, case[4], case[1] .. " " .. case[2])
		Check((dock.bars[2].column == true) == case[4], "a column only at the edge: " .. case[1])
		dock:SetBar(2, "direction", "row")
		CheckBar(dock, 2, false, "always a row")
		dock:SetBar(2, "direction", "column")
		dock:SetBar(2, "space", 7)
		CheckBar(dock, 2, true, "always a column")
		dock:SetBar(2, "size", 1.5)
		CheckBar(dock, 2, true, "larger")
		Check(dock.bars[2]:GetScale() == 1.5, "in its size")
		dock:SetBar(2, "direction", "auto")
		dock:SetBar(2, "space", 0)
		dock:SetBar(2, "size", 1)
	end
	-- In the middle too, both edges are on whole pixels.
	for _, value in ipairs({1, 2, 3, 4}) do
		dock:SetBarPlace(2, "x", value)
		dock.entryCells.gold.label:SetText(("0"):rep(value))
		dock.entryCells.gold.need = 50 + value
		dock:ArrangeBars()
		local pixels = dock.bars[2]:GetLeft() / game.LUIm.UI.Pixel:Unit(env.UIParent)
		Check(math.abs(pixels - math.floor(pixels + 0.5)) < 0.001, "on a whole pixel: " .. pixels)
	end
	dock.entryCells.gold.value = nil
	dock:SetBarPlace(2, "x", 99999)
	CheckBar(dock, 2, false, "never off the screen")
	dock:SetBar(2, "background", false)
	Check(not dock.bars[2].backdrop:IsShown() and not dock.bars[2].outline[1]:IsShown(), "without a background")

	dock:RemoveBar(2)
	Check(List(dock, 1) == "durability gold instances performance" and List(dock, 2) == "bags" and not (dock.bars[3] and dock.bars[3]:IsVisible()), "removed, its entries go to the dock: " .. List(dock, 1))
	dock:RemoveBar(1)
	Check(List(dock, 1) == "durability gold instances performance", "the dock cannot be removed")
	dock:MoveEntry("bags", 1)
	Check(#dock:GetArrangement().bars == 1 and not dock.bars[2]:IsVisible(), "a bar without entries is gone")
	dock:ResetArrangement()
	Check(List(dock, 1) == "bags durability" and List(dock, 2) == "gold performance instances" and not dock.db.profile.arrangement, "reset")

	-- Only under the mouse: then the timer rests as well.
	dock:SetBar(2, "hover", true)
	local bar = dock.bars[2]
	Check(bar:GetAlpha() == 0 and bar:IsShown() and dock:GetArrangement().bars[2].hover, "invisible, but there")
	env.GetFramerate = function() return 11 end
	ui.Update(1.1)
	Check(Text(dock, "performance"):find("^61"), "nothing is measured for nobody")
	ui.Enter(bar)
	Check(bar:GetAlpha() == 1 and Text(dock, "performance"):find("^11"), "visible under the mouse, up to date")
	ui.Leave(bar)
	ui.Enter(dock.entryCells.gold)
	Check(bar:GetAlpha() == 1 and env.GameTooltip:IsShown(), "also over an entry")
	ui.Leave(dock.entryCells.gold)
	Check(bar:GetAlpha() == 0, "and gone again")
	ui.Update(1.1)
	Check(#ui.errors == 0, ui.errors[1])
end

-- ##### Saved settings ###############################################################################################
do
	local function StartWith(dockSettings, options)
		options = options or {}
		options.savedVariables = {profileKeys = {}, profiles = {Default = {}}, namespaces = {Dock = {profiles = {Default = dockSettings}}}}
		return Start(options)
	end
	-- The settings from before the entries.
	local game, dock = StartWith({x = -200, y = -300, scale = 1.2, progressStyle = "inside"})
	Check(dock.frame:GetScale() == 1.2 and Near((dock.clock:GetLeft() + 33) * 1.2, game.env.UIParent:GetWidth() / 2 - 200), "the dock is where it was")
	Check(List(dock, 1) == "bags durability" and dock.db.profile.progressStyle == "inside", "with the new entries")
	Check(dock.bars[2]:GetScale() == 1.2 and Near(dock.bars[2]:GetTop(), dock.frame:GetBottom() - 6 / 1.2), "and the bar below it in its scale")

	-- Unknown ids, new entries, missing fields.
	local arrangement = {bars = {{entries = {"future", "bags"}}, {entries = {"other", "gold"}, point = "LEFT", x = 0, y = 0}}, off = {performance = true}}
	game, dock = StartWith({arrangement = arrangement}, {prepare = function(g)
		g.LUIm:GetModule("Dock"):AddEntry({id = "panel", title = "Panel", icon = "menu", place = "dock",
			enter = function(self, cell) self.inside = cell end, leave = function(self) self.inside = nil end})
	end})
	Check(List(dock, 1) == "bags durability panel" and List(dock, 2) == "gold" and List(dock, 3) == "instances", "what is new goes to its default place: " .. List(dock, 1) .. ", " .. List(dock, 2) .. ", " .. List(dock, 3))
	Check(not dock.entriesById.performance.running, "what was turned off stays off")
	dock:MoveEntry("gold", 1)
	local bars = dock.db.profile.arrangement.bars
	Check(bars[1].entries[1] == "future" and bars[2].entries[1] == "other" and #bars == 3, "unknown entries are kept")
	Check(dock.bars[2]:IsShown() == false and List(dock, 3) == "instances", "but not shown")

	-- "All Items" had an entry once. Saved arrangements with it still work, also where it was alone on a bar.
	do
		local old = {bars = {{entries = {"bags", "storage", "durability"}}, {entries = {"storage"}, point = "LEFT", x = 0, y = 0}, {entries = {"gold"}, point = "RIGHT", x = 0, y = 0}}, off = {}}
		local oldGame, oldDock = StartWith({arrangement = old})
		Check(List(oldDock, 1):find("^bags durability") and List(oldDock, 3):find("^gold"), "the others stay where they were: " .. List(oldDock, 1) .. ", " .. List(oldDock, 3))
		Check(not oldDock.bars[2]:IsShown(), "a bar with nothing else is not shown")
		oldDock:SetArranging(true)
		oldDock:MoveEntry("gold", 1)
		oldDock:SetArranging(false)
		Check(old.bars[1].entries[2] == "storage" and #oldDock.db.profile.arrangement.bars == 3, "and nothing of the arrangement is lost")
		Check(#oldGame.ui.errors == 0, "no errors: " .. tostring(oldGame.ui.errors[1]))
	end

	-- An entry that opens a panel: only an icon, at the right end of the dock.
	dock:MoveEntry("gold", "off")
	local panel = dock.entryCells.panel
	Check(not panel.label and Near(panel:GetRight(), dock.frame:GetRight()) and Near(panel:GetWidth(), 28), "an icon at the right end")
	game.ui.Enter(panel)
	Check(dock.entriesById.panel.inside == panel and not game.env.GameTooltip:IsShown(), "it opens something of its own instead of a tooltip")
	game.ui.Leave(panel)
	Check(not dock.entriesById.panel.inside and #game.ui.errors == 0, "and hears when the mouse has left")
end

-- An error of one entry and an event the client does not have harm nobody else.
do
	local game, dock = Start({unknownEvent = "BAG_UPDATE_DELAYED", prepare = function(g)
		local module = g.LUIm:GetModule("Dock")
		module:AddEntry({id = "broken", title = "Broken", icon = "menu", place = "dock", value = function() error("broken value") end})
		module:AddEntry({id = "worse", title = "Worse", icon = "menu", place = "dock", available = function() error("broken question") end})
	end})
	Check(List(dock, 1) == "bags durability broken" and Text(dock, "broken") == DASH, "the others are there")
	Check(not dock.entriesById.bags.frame.events.BAG_UPDATE_DELAYED, "unknown events are left out")
	Check(#game.ui.errors > 0 and game.ui.errors[1]:find("broken"), "and it is reported")
end

-- The bars for experience and so on are made when they are turned on, and the bar that follows the dock makes room.
do
	local game, dock = Start({savedVariables = {profileKeys = {}, profiles = {Default = {}}, namespaces = {Dock = {profiles = {Default = {progressStyle = "off"}}}}},
		prepare = function(g)
			g.env.UnitXP, g.env.UnitXPMax, g.env.GetXPExhaustion, g.env.IsXPUserDisabled = function() return 5 end, function() return 10 end, function() end, function() end
			g.env.UnitLevel = function() return 5 end
			g.env.GameRulesUtil = {CanShowExperienceBar = function() return true end}
		end})
	Check(not dock.progress and Near(dock.bars[2]:GetTop(), dock.frame:GetBottom() - 6), "right below the dock")
	local depths = {}
	for _, style in ipairs({"below", "inside", "below", "off"}) do
		dock.db.profile.progressStyle = style
		dock:Update()
		depths[#depths + 1] = dock:GetProgressDepth()
		Check(dock.progress:IsShown() == (style ~= "off") and Near(dock.bars[2]:GetTop(), dock.frame:GetBottom() - dock:GetProgressDepth() - 6), "below the new bars: " .. style)
	end
	Check(depths[1] > depths[2] and depths[2] > depths[4], "each has its own depth")
	Check(#game.ui.errors == 0, game.ui.errors[1])
end

-- Every text the dock makes, given to `change` before it is used.
local function WatchTexts(game, change)
	local dock = game.LUIm:GetModule("Dock")
	local create = dock.CreateText
	dock.CreateText = function(parent)
		local text = create(parent)
		change(text)
		return text
	end
end

-- Values are written when their cell has its place and its size, not before: the client may leave out a text that was written earlier. For
-- every entry the client has, on the dock and on another bar.
for _, forever in ipairs({false, true}) do
	local early, writes = {}, {}
	local game, dock = Start({forever = forever, prepare = function(game)
		local addon = game.LUIm:GetModule("Dock")
		for _, entry in ipairs(addon.entries) do
			-- What friends, guild and buttons of addons need of the client is in the tests of their own.
			if entry.place == "off" then entry.place = "bar" end
			if entry.id == "friends" or entry.id == "guild" then entry.available, entry.number, entry.ask = nil, function() return 3 end, function() end end
		end
		WatchTexts(game, function(text)
			local set = text.SetText
			text.SetText = function(self, value)
				local left, cell = self:GetLeft(), self.parent
				early[self] = not left or self:GetRight() <= left or cell:GetWidth() < 26 + #tostring(value) or nil
				writes[self] = (writes[self] or 0) + 1
				set(self, value)
			end
		end)
	end})
	local count = 0
	local function CheckTexts(why)
		count = 0
		for id, cell in pairs(dock.entryCells) do
			if cell.label then
				count = count + 1
				Check(cell.label:GetText() == cell.value and cell.value ~= nil and not early[cell.label], why .. ", " .. id .. ": written when it has its place")
			end
		end
	end
	CheckTexts("at the login")
	Check(count == (forever and 12 or 14) and dock.entryCells.friends.label and dock.entryCells.guild.label, "all of them: " .. count)
	local gold = dock.entryCells.gold
	local before = writes[gold.label]
	game.ui.Fire("PLAYER_MONEY")
	Check(writes[gold.label] == before, "not again for an event without a change")
	game.ui.Fire("PLAYER_ENTERING_WORLD")
	Check(writes[gold.label] > before, "but with the whole dock, like the switches")
	CheckTexts("after the login")
	dock:MoveEntry("gold", "off")
	dock:MoveEntry("gold", 1)
	dock:MoveEntry("bags", "new")
	CheckTexts("moved")
	Check(#game.ui.errors == 0, game.ui.errors[1])
end

-- A font that is not ready at the login measures nothing. The next time everything is arranged the cells get their width.
do
	local ready = false
	local game, dock = Start({prepare = function(game)
		WatchTexts(game, function(text)
			local measure = text.GetUnboundedStringWidth
			text.GetUnboundedStringWidth = function(self) return ready and measure(self) or 0 end
		end)
	end})
	ready = true
	game.ui.Fire("PLAYER_ENTERING_WORLD")
	CheckBar(dock, 2, false, "after the font is there")
	for _, cell in ipairs(dock.frame.cells) do
		Check(not cell.label or cell.label:GetUnboundedStringWidth() <= cell:GetWidth() - 28, "also on the dock: " .. cell.info.id)
	end
end

-- An error while a value is measured is made up for with the next event.
do
	local broken = false
	local game, dock, client = Start({prepare = function(game)
		WatchTexts(game, function(text)
			local measure = text.GetUnboundedStringWidth
			text.GetUnboundedStringWidth = function(self) return broken and error("no width") or measure(self) end
		end)
	end})
	local cell = dock.entryCells.gold
	broken = true
	client.money = 123456780000
	Check(not pcall(dock.RefreshEntry, dock, dock.entriesById.gold), "an error")
	broken = false
	dock:RefreshEntry(dock.entriesById.gold)
	CheckBar(dock, 2, false, "after an error")
	Check(Text(dock, "gold") == "12345678g" and cell.need >= cell.label:GetUnboundedStringWidth() + 26, "it has its width")
end

-- Without switches the entries share the space beside the clock.
do
	local game, dock = Start()
	for _, feature in ipairs(dock.features) do feature.available = function() return false end end
	for _, id in ipairs({"gold", "performance", "instances"}) do dock:MoveEntry(id, 1) end
	dock:MoveEntry("speed", 1)
	local cells, frame = dock.frame.cells, dock.frame
	Check(Near(cells[1]:GetLeft(), dock.clock:GetRight()) and Near(cells[#cells]:GetRight(), frame:GetRight()) and not cells[1].separator:IsShown(), "from the clock to the end")
	Check(#game.ui.errors == 0, game.ui.errors[1])
end

-- A login in combat.
do
	local game, dock = Start({prepare = function(g) g.ui.combat = true end})
	Check(List(dock, 1) == "bags durability" and List(dock, 2) == "gold performance instances" and Text(dock, "bags") == "14", "all are there")
	EndCombat(game)
	Check(List(dock, 2) == "gold performance instances" and #game.ui.errors == 0, "also afterwards")
end

-- ##### The entry that opens the bags ################################################################################
for _, forever in ipairs({false, true}) do
	local clicks, rule = 0, nil
	local game, dock, client = Start({forever = forever, prepare = function(game)
		local env = game.env
		local button = env.CreateFrame("Button", "MainMenuBarBackpackButton", env.UIParent)
		button:SetScript("OnClick", function() clicks = clicks + 1 end)
		env.MicroButtonTooltipText = function(text, action) return text .. " (" .. action .. ")" end
		env.Enum.GameRule = {BagsUIDisabled = 7}
		env.C_GameRules = {IsGameRuleActive = function(asked) return asked == rule end}
	end})
	local ui, env = game.ui, game.env
	local cell = dock.entryCells.bags
	local function Edges(region)
		local scale = region:GetEffectiveScale()
		return region:GetLeft() * scale, region:GetBottom() * scale, region:GetRight() * scale, region:GetTop() * scale
	end
	-- The button is exactly above the entry, and neither parent nor anchor of the bar: that would protect the bar.
	local function CheckButton(why)
		local button, bar = cell.button, cell.bar
		Check(button and button:IsVisible() and cell:IsVisible(), why .. ": there is a button")
		local a, b = {Edges(button)}, {Edges(cell)}
		for i = 1, 4 do Check(Near(a[i], b[i]), why .. ": exactly above the entry: " .. a[i] .. " " .. b[i]) end
		Check(button:GetFrameLevel() > cell:GetFrameLevel() and button:GetAttribute("clickbutton") == env.MainMenuBarBackpackButton, why .. ": above it, for the button of the game")
		Check(button.protected and not bar.protected and not cell.protected and not dock.frame.protected, why .. ": nothing else is protected")
		local before = clicks
		ui.Click(button)
		Check(clicks == before + 1, why .. ": a click arrives")
	end
	-- The menu has the bags too, but only while the entry is nowhere.
	local function InMenu()
		for _, shown in ipairs(dock.menu) do
			if shown.entry.id == "bags" then return dock.menuButtons.bags:IsVisible() and dock.menuButtons.bags:GetAttribute("clickbutton") == env.MainMenuBarBackpackButton end
		end
		Check(not dock.menuButtons.bags or not dock.menuButtons.bags:IsVisible(), "no button without an icon")
		return false
	end
	Check(not InMenu(), "one icon for the bags, not two")
	CheckButton("on the dock")
	ui.Enter(cell.button)
	local lines = env.GameTooltip.lines
	Check(cell.hover:IsShown() and lines[1] == "Free bag slots (TOGGLEBACKPACK)" and lines[#lines] == "Click to open or close the bags.", "the tooltip says the key and what a click does: " .. table.concat(lines, ", "))
	ui.Leave(cell.button)
	Check(not cell.hover:IsShown() and not env.GameTooltip:IsShown(), "gone with the mouse")

	-- On another bar: a row, a column, with a size of its own, moved.
	dock:MoveEntry("bags", 2)
	CheckButton("on the second bar")
	Check(not InMenu(), "nor is it in the menu while it is on another bar")
	Check(cell.button:GetParent() ~= dock.holder, "it is no longer on the dock")
	dock:SetBar(2, "size", 1.3)
	CheckButton("larger")
	dock:SetBar(2, "direction", "column")
	CheckButton("a column")
	dock:MoveBar(2, 300, 300)
	CheckButton("moved")
	dock:SetBar(2, "hover", true)
	Check(dock.bars[2]:GetAlpha() == 0, "only there under the mouse")
	cell.button.hovered = true
	ui.Enter(cell.button)
	cell.hovered = true
	cell:GetScript("OnEnter")(cell)
	Check(dock.bars[2]:GetAlpha() == 1, "the button brings it back")
	cell.hovered = nil
	ui.Leave(cell.button)
	dock:SetBar(2, "hover", false)
	dock:MoveEntry("bags", "new")
	dock:MoveEntry("gold", 3)
	CheckButton("on a third bar, which follows the dock")

	-- In a fight the bar with the button stays exactly as it is; the others go on.
	local left, width = dock.bars[3]:GetLeft(), dock.bars[3]:GetWidth()
	StartCombat(game)
	client.money = 999999990000
	dock:RefreshEntry(dock.entriesById.gold)
	Check(dock.bars[3]:GetLeft() == left and dock.bars[3]:GetWidth() == width, "a longer value does not move the button away")
	CheckButton("in a fight")
	EndCombat(game)
	Check(dock.bars[3]:GetWidth() > width, "afterwards there is room for it")
	CheckButton("after the fight")

	-- Turned off in a fight: what takes clicks can still be seen, and goes with the end of the fight.
	StartCombat(game)
	dock:SetEnabled(false)
	Check(cell.button:IsVisible() == dock.bars[3]:IsVisible() and dock.bars[3]:GetAlpha() == 1 and not dock.bars[2]:IsVisible(), "no button without something to see")
	EndCombat(game)
	Check(not cell.button:IsVisible() and not dock.bars[3]:IsVisible(), "both are gone")
	dock:SetEnabled(true) ui.Update(0)
	CheckButton("on again")

	-- Any entry can name a button of the game, also a second one on the same bar.
	local other = env.CreateFrame("Button", "SomethingMicroButton", env.UIParent)
	local opened = 0
	other:SetScript("OnClick", function() opened = opened + 1 end)
	dock.entriesById.gold.native = function() return other end
	dock:Update()
	CheckButton("beside another one")
	local gold = dock.entryCells.gold
	Check(gold.button ~= cell.button and Near(gold.button:GetWidth(), gold:GetWidth()) and Near(gold.button:GetTop(), gold:GetTop()), "a button of its own")
	ui.Click(gold.button)
	Check(opened == 1 and dock:IsClickable(dock.entriesById.gold), "which clicks what the entry names")
	dock.entriesById.gold.native = nil
	dock:Update()
	Check(not gold.button:IsVisible(), "and goes with it")

	-- On a bar that is off.
	dock:SetBarTo(3, "off")
	Check(not cell:IsVisible() and InMenu(), "with a bar that is off the bags are in the menu too")
	dock:SetBarTo(3, "dock")
	Check(not InMenu(), "and no longer when it is back")
	CheckButton("on the bar that is back")

	-- Off, and without bags.
	dock:MoveEntry("bags", "off")
	Check(not cell.button:IsVisible() and not cell:IsVisible(), "an entry that is off leaves no button")
	Check(InMenu(), "but then the bags are in the menu")
	local before = clicks
	ui.Click(dock.menuButtons.bags)
	Check(clicks == before + 1, "where a click opens them")
	game.LUIm.db:SetProfile("Other") ui.Update(0)
	Check(not InMenu() and cell:IsVisible(), "another profile has the entry")
	game.LUIm.db:SetProfile("Default") ui.Update(0)
	Check(InMenu() and not cell:IsVisible() and dock.db.profile.arrangement.off.bags, "what was saved stays")
	StartCombat(game)
	dock:MoveEntry("bags", 1)
	Check(InMenu(), "in a fight the menu stays as it is")
	EndCombat(game)
	Check(not InMenu(), "and follows afterwards")
	CheckButton("back on the dock")
	local ask = env.C_Container.GetContainerNumFreeSlots
	env.C_Container.GetContainerNumFreeSlots = nil
	dock:Update()
	Check(InMenu() and not cell:IsVisible(), "a client that cannot count them has the button in the menu")
	env.C_Container.GetContainerNumFreeSlots = ask
	dock:Update()
	rule = 7
	dock:Update()
	Check(cell:IsVisible() and not cell.button:IsVisible(), "where the game has no bags there is nothing to click")
	ui.Enter(cell)
	Check(env.GameTooltip.lines[1] == "Free bag slots" and not table.concat(env.GameTooltip.lines, ";"):find("Click", 1, true), "and the tooltip does not say so")
	Check(#ui.errors == 0, ui.errors[1])
end

-- ##### Low durability pulses ########################################################################################
do
	local alerts = {}
	local game, dock, client = Start({prepare = function(game)
		game.env.GetInventoryAlertStatus = function(i) return alerts[i] or 0 end
	end})
	local ui = game.ui
	local cell, entry = dock.entryCells.durability, dock.entriesById.durability
	local bad, orange = game.LUIm:GetColor("Bad"), select(2, game.LUIm:GetColor("Warning"))
	local function Set(percent, alert, event)
		client.durability[16] = {percent, 100}
		alerts[9] = alert
		ui.Fire(event or "UPDATE_INVENTORY_DURABILITY")
	end
	local function IsPulsing(which) return cell.fades and cell.fades.group:IsPlaying() and dock.entryCells[which or "durability"].pulsing or nil end
	Check(Text(dock, "durability") == "32%" and not cell.fades, "above the limit there is not even an animation")
	Set(30)
	Check(not IsPulsing(), "the limit itself is not low")
	Set(29)
	Check(IsPulsing() == "slow" and cell.label.textColor[2] == orange and cell.icon.color[2] == orange, "below it: slowly, icon and number in orange")
	local fades = cell.animations.list
	Check(cell.animations.looping == "BOUNCE" and #fades == 2 and fades[1].target == cell.icon and fades[2].target == cell.label and fades[1].fromAlpha == 1
		and fades[1].toAlpha == 0.4, "between full and 40 percent")
	local slow = fades[1].duration
	Set(1)
	client.durability[16] = {1, 250}
	ui.Fire("UPDATE_INVENTORY_DURABILITY")
	Check(Text(dock, "durability") == "1%" and IsPulsing() == "slow", "the last bit is not broken")
	Set(0)
	Check(IsPulsing() == "fast" and fades[1].duration < slow / 2 and fades[2].duration == fades[1].duration, "broken: faster")
	Check(cell.label.textColor[1] == bad and cell.icon.color[1] == bad, "and in red")
	StartCombat(game)
	Set(100)
	Check(not IsPulsing() and cell.icon.color[1] == 0.68 and #cell.animations.list == 2, "repaired: over at once, also in a fight")
	Set(100, 1, "UPDATE_INVENTORY_ALERTS")
	Check(IsPulsing() == "slow" and cell.label.textColor[2] == orange, "the game shows its yellow figure")
	Set(100, 2, "UPDATE_INVENTORY_ALERTS")
	Check(IsPulsing() == "fast", "and the red one")
	Set(100, game.SECRET, "UPDATE_INVENTORY_ALERTS")
	Check(not IsPulsing(), "what is secret says nothing")
	EndCombat(game)
	Set(0)
	client.durability[16] = nil
	ui.Fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
	Check(not IsPulsing() and Text(dock, "durability") == "50%", "taken off")

	-- The settings.
	local page = dock:CreateDurabilitySection().rows
	Set(45)
	Check(not IsPulsing(), "fine with 30")
	page[1].set(50)
	Check(IsPulsing() == "slow" and page[1].get() == 50, "a higher limit")
	page[2].set(false)
	Check(not IsPulsing() and cell.label.textColor[2] == orange and cell.icon.color[1] == 0.68, "turned off: only the color is left")
	Set(0)
	Check(not IsPulsing() and cell.label.textColor[1] == bad, "also when broken")
	page[2].set(true)
	Check(IsPulsing() == "fast", "on again")

	-- It runs only where it is seen.
	dock:MoveEntry("durability", "off")
	Check(not IsPulsing() and not cell:IsVisible(), "the entry is gone")
	dock:MoveEntry("durability", 1)
	Check(IsPulsing() == "fast", "and back")
	dock.frame:Hide()
	Check(not IsPulsing(), "hidden")
	dock.frame:Show()
	Check(IsPulsing() == "fast", "shown")
	dock:SetEnabled(false)
	page[1].set(30)
	Check(not IsPulsing(), "the dock is off")
	dock:SetEnabled(true) ui.Update(0)
	Check(IsPulsing() == "fast", "the dock is on")

	-- A bar that is only there under the mouse.
	dock:MoveEntry("durability", 2)
	dock:SetBar(2, "hover", true)
	Check(dock.bars[2]:GetAlpha() == 1 and IsPulsing() == "fast", "something broken brings it")
	Set(20)
	Check(dock.bars[2]:GetAlpha() == 0 and not IsPulsing(), "something low does not")
	ui.Enter(cell)
	Check(dock.bars[2]:GetAlpha() == 1 and IsPulsing() == "slow", "but pulses when it is seen")
	ui.Leave(cell)
	Check(dock.bars[2]:GetAlpha() == 0 and not IsPulsing(), "until the mouse is gone")
	StartCombat(game)
	Set(0)
	Check(dock.bars[2]:GetAlpha() == 1 and IsPulsing() == "fast", "in a fight too")
	Set(90)
	Check(dock.bars[2]:GetAlpha() == 0 and not IsPulsing(), "and it goes")
	EndCombat(game)
	dock.entriesById.gold.value = function() return "1", nil, "slow" end
	dock:SetBar(2, "hover", false)
	Check(dock.entryCells.gold.pulsing == "slow", "any entry can ask for it")
	Check(entry.running and #ui.errors == 0, ui.errors[1])
end

-- ##### Durability opens the character ###############################################################################
do
	local clicks = 0
	local game, dock = Start({prepare = function(game)
		game.env.CreateFrame("Button", "CharacterMicroButton", game.env.UIParent):SetScript("OnClick", function() clicks = clicks + 1 end)
	end})
	local cell = dock.entryCells.durability
	Check(dock:IsClickable(cell.info), "a button of the game")
	game.ui.Click(cell.button)
	game.ui.Click(cell.button, "RightButton")
	Check(clicks == 2, "every click opens or closes the window")
	game.ui.Enter(cell.button)
	Check(game.env.GameTooltip.lines[#game.env.GameTooltip.lines] == "Click to open or close the character window.", "the tooltip says it")
	Check(#game.ui.errors == 0, game.ui.errors[1])
end

-- ##### Arranging with the mouse #####################################################################################
do
	local game, dock = Start()
	local ui, env = game.ui, game.env
	local screen, height = env.UIParent:GetWidth(), env.UIParent:GetHeight()
	local function Drag(id, x, y, keep)
		local cover = dock.entryCells[id].cover
		ui.cursor = {500, 500}
		ui.Run(cover, "OnDragStart")
		ui.cursor = {x, y}
		ui.Update(0.01)
		if not keep then ui.Run(cover, "OnDragStop") end
	end
	local function Middle(region)
		local scale = region:GetEffectiveScale()
		return (region:GetLeft() + region:GetWidth() / 2) * scale, (region:GetBottom() + region:GetHeight() / 2) * scale
	end

	Check(not dock.blocker and not dock.entryCells.bags.cover, "nothing is made in advance")
	dock:SetArranging(true)
	for _, cell in pairs(dock.entryCells) do Check(cell.cover:IsVisible() and cell.cover:GetFrameStrata() == "HIGH", "every entry is lit up") end
	Check(dock.blocker:IsVisible() and dock.blocker.done:GetLeft() == dock.clock:GetLeft(), "the dock is covered, with a way out at the clock")
	Check(not dock.overlay, "it is locked, so it stays where it is")
	local handle = dock.bars[2].handle
	Check(handle.mover:IsVisible() and Near(handle:GetRight(), dock.bars[2]:GetLeft()) and handle.mover.text:GetText() == "1", "the other bar has a handle")
	Check(not dock.db.profile.arrangement and not dock.db.profile.unlocked, "that is not saved")
	for _, frame in ipairs(ui.frames) do Check(not frame:GetScript("OnUpdate") or not frame:IsVisible() or frame.name ~= "LUImDockGhost", "nothing is watched") end

	-- Within a bar.
	local x, y = Middle(dock.entryCells.gold)
	Drag("instances", x - 5, y, true)
	local ghost = env.LUImDockGhost
	Check(ghost:IsVisible() and ghost.label:GetText() == "0" and ghost:GetScript("OnUpdate"), "a copy goes with the mouse")
	local gx, gy = Middle(ghost)
	Check(Near(gx, x - 5) and Near(gy, y), "right under it")
	ui.Run(dock.entryCells.instances.cover, "OnDragStop")
	Check(List(dock, 2) == "instances gold performance" and not ghost:IsShown() and not ghost:GetScript("OnUpdate"), "dropped in front of another entry: " .. List(dock, 2))
	x, y = Middle(dock.entryCells.performance)
	Drag("instances", x + 5, y)
	Check(List(dock, 2) == "gold performance instances", "behind the last one")
	Drag("performance", Middle(dock.entryCells.performance))
	Check(List(dock, 2) == "gold performance instances", "dropped where it was")

	-- To the dock and back.
	x, y = Middle(dock.entryCells.durability)
	Drag("gold", x - 5, y)
	Check(List(dock, 1) == "bags gold durability" and List(dock, 2) == "performance instances", "onto the dock")
	Drag("gold", dock.switches.group:GetLeft() + 5, y)
	Check(List(dock, 1) == "gold bags durability", "over the switches it is the first one")
	Check(dock.entryCells.gold.cover:IsVisible(), "still lit up")

	-- To a free place.
	Drag("gold", 700, 400)
	Check(List(dock, 3) == "gold" and dock.bars[3].handle.mover:IsVisible(), "a new bar")
	local bx, by = Middle(dock.bars[3])
	Check(math.abs(bx - 700) < 1 and math.abs(by - 400) < 1 and not dock.bars[3].column, "under the mouse: " .. bx .. " " .. by)
	Drag("bags", bx + 5, by)
	Check(List(dock, 3) == "gold bags", "joined")
	Drag("bags", 5, 300)
	Check(List(dock, 4) == "bags" and dock.bars[4].column and Near(dock.bars[4]:GetLeft(), 0), "at the edge it is a column")
	bx, by = Middle(dock.bars[4])
	Drag("gold", bx, by + 5)
	Check(#dock:GetArrangement().bars == 3 and List(dock, 3) == "gold bags" and dock.bars[3].column, "dropped above another entry: the bar left behind is gone")
	Check(not dock.bars[4]:IsVisible(), "really")
	CheckBar(dock, 3, true, "a column")

	-- An entry alone on its bar takes it along.
	dock:SetBar(3, "space", 9)
	Drag("bags", 800, 300)
	dock:SetBar(4, "space", 5)
	Drag("bags", 900, 200)
	Check(#dock:GetArrangement().bars == 4 and dock.bars[4].settings.space == 5 and math.abs(Middle(dock.bars[4]) - 900) < 1, "with its settings")

	dock:SetBar(4, "locked", true)
	Drag("bags", 700, 250)
	Check(dock.bars[4].settings.space == 0 and not dock.bars[4].settings.locked and math.abs(Middle(dock.bars[4]) - 700) < 1, "but not a locked one: the entry gets another bar")

	-- A bar by its handle.
	local bar = dock.bars[2]
	handle = bar.handle
	local function DragBar(x, y)
		local fromX, fromY = Middle(bar)
		ui.cursor = {500, 500}
		ui.Run(handle.mover, "OnDragStart")
		ui.cursor = {500 + x - fromX, 500 + y - fromY}
		ui.Update(0.01)
	end
	DragBar(600, 350)
	bx, by = Middle(bar)
	Check(math.abs(bx - 600) < 1 and math.abs(by - 350) < 1 and bar.settings.follow == false and handle.mover:GetScript("OnUpdate"), "dragged")
	local width = bar:GetWidth()
	ui.cursor = {ui.cursor[1] - 600 + width / 2 + 10, ui.cursor[2]}
	ui.Update(0.01)
	Check(bar.column and Near(bar:GetLeft(), 0) and bar.settings.point == "LEFT" and bar.settings.x == 0, "near the edge it snaps and stands upright")
	Check(Near(handle:GetBottom(), bar:GetTop()), "with the handle above it")
	local again = bar:GetBottom()
	ui.Update(0.01)
	Check(bar.column and Near(bar:GetBottom(), again), "and stays like that")
	ui.cursor = {ui.cursor[1] + 20, ui.cursor[2]}
	ui.Update(0.01)
	Check(not bar.column and Near(bar:GetWidth(), width), "away from it, it is a row again")
	ui.cursor = {9000, 9000}
	ui.Update(0.01)
	Check(bar.column and Near(bar:GetRight(), screen) and Near(bar:GetTop(), height) and bar.settings.point == "TOPRIGHT", "in the corner")
	Check(Near(handle:GetTop(), bar:GetBottom()), "the handle is where there is room")
	ui.Run(handle.mover, "OnDragStop")
	Check(not handle.mover:GetScript("OnUpdate"), "no longer watched")
	dock:SetBar(2, "locked", true)
	Check(not handle.mover:IsShown() and dock.entryCells.performance.cover:IsVisible(), "a locked bar has no handle")
	dock:SetBar(2, "locked", false)
	dock:SetBar(2, "hover", true)
	Check(bar:GetAlpha() == 1, "all bars are visible meanwhile")

	-- The dock can be dragged by its menu when it is unlocked.
	dock.db.profile.unlocked = true
	dock:Update()
	Check(dock.overlay:IsVisible() and Near(dock.overlay:GetRight(), dock.clock:GetLeft()) and dock.overlay:GetFrameLevel() > dock.blocker:GetFrameLevel(), "the cover of the dock leaves the entries free")
	ui.Click(dock.blocker.done)
	Check(not dock.arranging and not dock.blocker:IsShown() and not handle.mover:IsShown() and not dock.entryCells.bags.cover:IsShown(), "done")
	Check(bar:GetAlpha() == 0 and Near(dock.overlay:GetRight(), dock.frame:GetRight()), "everything is as before")
	dock.db.profile.unlocked = false
	dock:Update()

	-- A fight ends it, also in the middle of a drag.
	dock:SetArranging(true)
	local places = List(dock, 1) .. List(dock, 3)
	Drag("durability", 400, 400, true)
	StartCombat(game)
	Check(not dock.arranging and not ghost:IsShown() and List(dock, 1) .. List(dock, 3) == places, "nothing is dropped")
	Check(not dock.blocker:IsShown(), "nothing is covered")
	ui.Update(0.01)
	Check(dock:SetArranging(true) == false and not dock.arranging, "it cannot start in a fight")
	EndCombat(game)
	Check(not dock.arranging and not dock.blocker:IsShown(), "nor does it come back")

	dock:SetArranging(true)
	dock:SetEnabled(false)
	Check(not dock.arranging and not dock.bars[2]:IsVisible(), "it ends with the module")
	Check(dock:SetArranging(true) == false, "and cannot start without it")
	dock:SetEnabled(true)
	ui.Update(0)
	Check(#ui.errors == 0, ui.errors[1])
end

-- ##### The page in the settings #####################################################################################
do
	local game, dock = Start()
	local ui, LUIm = game.ui, game.LUIm
	LUIm.Options:Toggle()
	ui.Update(1)
	local window = LUIm.Options.window
	Check(window:OpenPage("dock:information") and #ui.errors == 0, "the page opens: " .. tostring(ui.errors[1]))
	Check(window:OpenPage("dock:information", "content") and #ui.errors == 0, "and its other tab: " .. tostring(ui.errors[1]))
	Check(window:OpenPage("dock:information", "places"), "and the first one again")
	local sections = dock:CreatePages()[1].tabs[1].sections()
	local function Row(name)
		for _, section in ipairs(sections) do
			for _, row in ipairs(section.rows) do if row.name == name then return row end end
		end
		error("there is no row " .. name, 2)
	end
	local function Press(text)
		for _, section in ipairs(sections) do
			for _, row in ipairs(section.rows) do
				for _, button in ipairs(row.buttons or {}) do if button.text == text then return button.onClick() end end
			end
		end
		error("there is no button " .. text, 2)
	end
	local function Items(row)
		local texts = {}
		for i, item in ipairs(row.items()) do texts[i] = item.text end
		return table.concat(texts, ",")
	end
	Check(#sections[2].rows == #dock.entries, "a row for every entry")
	local reset, look, place = sections[1].action, sections[3].action, sections[4].action
	Check(reset.hidden() and look.hidden() and place.hidden() and not dock.db.profile.arrangement, "there is nothing to set back")
	Check(Row("Gold").get() == 2 and Row("Mail").get() == "off" and Items(Row("Gold")) == "Dock,Bar 1,New bar,Off", "where it is")
	Row("Gold").set("new")
	Check(List(dock, 3) == "gold" and Row("Gold").get() == 3 and Items(Row("Gold")) == "Dock,Bar 1,Bar 2,New bar,Off", "a new bar")
	Row("Gold").set("off")
	Check(#dock:GetArrangement().bars == 2 and Row("Gold").get() == "off", "off")
	Row("Mail").set(1)
	Check(List(dock, 1) == "bags durability mail", "on")
	Check(Row("Bar").get() == 2 and Items(Row("Order")) == "Frames and latency,Saved instances", "the bar and its entries")
	Row("Order").set("instances")
	Press("Earlier")
	Check(List(dock, 2) == "instances performance" and Row("Order").get() == "instances", "the order")
	Press("Later")
	Check(List(dock, 2) == "performance instances", "and back")
	Row("Bar").set(1)
	Check(Row("Direction").hidden() and Items(Row("Order")) == "Free bag slots,Durability,Mail", "the dock has only an order")
	Row("Bar").set(2)
	Check(not Row("Direction").hidden() and Row("Place").get() == "below" and Near(Row("Vertical").get(), -38), "without the map, the place it has below the dock: " .. Row("Vertical").get())
	Row("Place").set("free")
	Check(Row("Place").get() == "free" and Row("Vertical").get() == -38 and Row("Horizontal").get() == 0, "it stays there")
	Row("Vertical").set(-300)
	Check(Near(dock.bars[2]:GetTop(), game.env.UIParent:GetHeight() - 300), "moved by a number")
	Check(not place.hidden() and look.hidden(), "it can be set back")
	place.onClick()
	Check(Row("Place").get() == "below" and Near(Row("Vertical").get(), -38) and place.hidden() and not reset.hidden(), "to where such a bar is at first")
	Row("Vertical").set(-300)
	Row("Place").set("dock")
	Check(Near(Row("Vertical").get(), -38) and Saved(game).arrangement.bars[2].to == "dock", "and follows again")
	Row("Place").set("off")
	Check(not dock.bars[2]:IsVisible() and not dock.entriesById.performance.running and Items(Row("Bar")) == "Dock,Bar 1 (off)", "off, and it says so")
	Check(Items(Row("Order")) == "Frames and latency,Saved instances", "its entries are kept")
	Row("Place").set("below")
	Check(List(dock, 2) == "performance instances", "and come back")
	for _, change in ipairs({{"Direction", "column"}, {"Scale", 1.2}, {"Spacing", 3}, {"Background", false}, {"Only under the mouse", true}, {"Lock position", true}}) do
		Row(change[1]).set(change[2])
		Check(Row(change[1]).get() == change[2], change[1])
	end
	look.onClick()
	Check(look.hidden() and Row("Direction").get() == "auto" and Row("Scale").get() == 1 and Row("Background").get() and Row("Lock position").get(), "the look goes back, the place has its own link")
	Check(List(dock, 2) == "performance instances", "and the entries stay")
	Row("Bar").set(1)
	Check(look.hidden() and place.hidden() and Row("Place").hidden() and Row("Lock position").hidden(), "the dock has its place on its own page")
	Row("Bar").set(2)
	Row("Arrange with the mouse").set(true)
	Check(dock.arranging and Row("Arrange with the mouse").get(), "arranging starts here")
	Row("Arrange with the mouse").set(false)
	Press("Remove Bar")
	Check(#dock:GetArrangement().bars == 1 and Row("Bar").get() == 1, "without the bar the dock is chosen")

	-- Too wide for the screen.
	local note = sections[1].rows[2].text
	Check(note():find("equally wide"), "why the dock gets wide")
	dock.db.profile.scale = 2
	dock:Update()
	Check(note():find("wider than the screen"), "and that it is too wide")
	dock.db.profile.scale = 1
	reset.onClick()
	Check(reset.hidden() and List(dock, 1) == "bags durability" and List(dock, 2) == "gold performance instances", "reset")

	-- With the module off the settings can still be changed.
	dock:SetEnabled(false)
	Row("Gold").set(1)
	Row("Bar").set(2)
	Row("Horizontal").set(40)
	Check(Row("Arrange with the mouse").disabled() and Row("Gold").get() == 1 and not dock.bars[2]:IsVisible(), "nothing is shown")
	dock:SetEnabled(true)
	ui.Update(0)
	Check(List(dock, 1) == "bags durability gold" and List(dock, 2) == "performance instances", "it counts when it is on again")
	window:RefreshPage()
	Check(#ui.errors == 0, ui.errors[1])
end
do
	-- Never turned on in this session.
	local game, dock = Start({savedVariables = {profileKeys = {}, profiles = {Default = {modules = {Dock = false}}}}})
	Check(not dock.enabled and not dock.bars, "there is no dock")
	game.LUIm.Options:Toggle()
	game.ui.Update(1)
	game.LUIm.Options.window:OpenPage("dock:information")
	dock:MoveEntry("gold", "new")
	dock:SetBarPlace(3, "x", 10)
	dock:SetBar(3, "size", 2)
	Check(#game.ui.errors == 0, game.ui.errors[1])
	dock:SetEnabled(true)
	Check(List(dock, 3) == "gold" and dock.bars[3]:GetScale() == 2, "the settings count later")
end

-- ##### Beside the Map ###############################################################################################
-- The map of LUIm with a stand-in for the one of the game; the real one is in tests/minimap.lua.
local function AddMap(game, changes)
	local map = game.LUIm:GetModule("Minimap")
	for key, value in pairs(changes or {}) do map.db.profile[key] = value end
	map.taken = true
	game.LUIm.callbacks:Fire("MinimapChanged")
	return map
end
-- Rows without gaps, each as wide as the bar, and nothing cut off.
local function CheckRows(dock, index, width, rows, why)
	local frame = dock.bars[index]
	local scale, space, y, right = frame:GetScale(), frame.settings.space, 0, nil
	local count = 0
	for i, cell in ipairs(frame.cells) do
		if right and Near(right, frame:GetRight()) then y, right = y + 26 + space, nil end
		if not right then count = count + 1 end
		Check(Near(cell:GetLeft(), right and right + space or frame:GetLeft()) and Near(frame:GetTop() - cell:GetTop(), y), why .. ": in its place, " .. i)
		Check(cell:GetWidth() >= cell.need - 0.01 or Near(cell:GetWidth(), frame:GetWidth()), why .. ": wide enough")
		Check(cell.separator:IsShown() == (right ~= nil), why .. ": lines only between them")
		right = cell:GetRight()
	end
	Check(Near(right, frame:GetRight()) and count == rows and Near(frame:GetHeight(), y + 26), why .. ": all rows are full: " .. count)
	Check(Near(frame:GetWidth() * scale, width), why .. ": as wide as the map: " .. frame:GetWidth() * scale)
end
do
	local game, dock = Start()
	local ui, LUIm = game.ui, game.LUIm
	local screen, height = game.env.UIParent:GetWidth(), game.env.UIParent:GetHeight()
	local map = AddMap(game)
	local bar = dock.bars[2]
	Check(not Saved(game).arrangement, "by default, nothing is saved")
	CheckRows(dock, 2, 250, 1, "below the map")
	Check(Middling(bar:GetRight(), screen - 8) and Middling(bar:GetTop(), height - 258 - 12), "below its neon corners")
	map.db.profile.corners = false
	LUIm.callbacks:Fire("MinimapChanged")
	Check(Middling(bar:GetTop(), height - 258 - 6), "without them nearer")
	AddMap(game, {size = 170, corners = true})
	CheckRows(dock, 2, 170, 2, "a small map")
	dock.db.profile.scale = 1.3
	dock:Update()
	CheckRows(dock, 2, 170, 3, "a scale")
	dock.db.profile.scale = 1
	dock:SetBar(2, "space", 4)
	CheckRows(dock, 2, 170, 2, "with space")
	dock:SetBar(2, "space", 0)
	dock:SetBar(2, "direction", "column")
	CheckRows(dock, 2, 170, 3, "as a column")
	dock:SetBar(2, "direction", "auto")

	-- The side.
	AddMap(game, {size = 250})
	dock:SetBarTo(2, "above")
	Check(Middling(bar:GetTop(), height - 270), "no room above a map at the top: " .. bar:GetTop())
	AddMap(game, {point = "BOTTOMRIGHT", x = -35, y = 48})
	Check(Middling(bar:GetBottom(), 48 + 250 + 12) and Middling(bar:GetRight(), screen - 35), "above it")
	dock:SetBarTo(2, "below")
	Check(Middling(bar:GetTop(), 48 - 12), "below it")
	AddMap(game, {y = 20})
	Check(Middling(bar:GetBottom(), 20 + 250 + 12), "no room below")
	AddMap(game, {point = "CENTER", x = 0, y = 0})
	dock:MoveEntry("gold", "new")
	dock:SetBarTo(3, "below")
	Check(Middling(bar:GetTop(), height / 2 - 125 - 12) and Middling(dock.bars[3]:GetTop(), bar:GetBottom() - 6), "two of them")

	-- What it takes on the screen, with the map where a layout puts it.
	local function Area(layout)
		local found
		for _, area in ipairs(LUIm:GetAreas(function(module) return module == dock end, function(module)
			return layout and LUIm:GetLayoutSettings(module, layout) or module.db.profile
		end)) do found = found or area.right - area.left == 250 and area end
		return found
	end
	Check(Middling(Area().top, height / 2 - 137) and Middling(Area("compact").top, 36) and Middling(Area("lui").right, screen - 8), "what it needs: " .. Area("compact").top)

	-- Without the map it goes to the dock; one that was saved for the dock never leaves it.
	map.taken = false
	LUIm.callbacks:Fire("MinimapChanged")
	Check(Near(bar:GetTop(), dock.frame:GetBottom() - 6), "without the map")
	CheckBar(dock, 2, false, "without the map")
	Check(#ui.errors == 0, ui.errors[1])
end
do
	local game, dock = Start({savedVariables = {profileKeys = {}, namespaces = {Dock = {profiles = {Default = {arrangement = {
		bars = {{entries = {"bags"}}, {entries = {"gold"}, follow = true}, {entries = {"mail"}, follow = false, point = "CENTER", x = 5, y = 7}}, off = {}}}}}}}})
	AddMap(game)
	Check(Near(dock.bars[2]:GetTop(), dock.frame:GetBottom() - 6) and dock:GetArrangement().bars[2].to == "dock", "a saved bar stays at the dock")
	Check(Middling(dock.bars[3]:GetTop(), game.env.UIParent:GetHeight() / 2 + 7 + 13), "or at its own place")
	Check(List(dock, 2):find("^gold") and #dock.bars == 3, "and entries that are new there go to it")
end

-- ##### A Line at the Top ############################################################################################
do
	local game, dock = Start()
	local ui, screen, height = game.ui, game.env.UIParent:GetWidth(), game.env.UIParent:GetHeight()
	local bar = dock.bars[2]
	local cells = bar.cells
	local function CheckLine(why)
		cells = bar.cells
		Check(Near(bar:GetWidth(), screen) and Near(bar:GetHeight(), 16) and Near(bar:GetTop(), height) and Near(bar:GetLeft(), 0), why .. ": along the top")
		for i, cell in ipairs(cells) do
			Check(Near(cell:GetHeight(), 16) and Near(cell:GetWidth(), cell.need) and (i == 1 or Near(cell:GetLeft(), cells[i - 1]:GetRight())), why .. ": in a row")
		end
	end
	dock:SetBarTo(2, "top")
	CheckLine("at the top")
	Check(bar:GetFrameStrata() == "BACKGROUND" and cells[3]:GetRight() <= dock.frame:GetLeft() - 5 and cells[1]:GetLeft() >= 0, "beside the dock")
	AddMap(game, {size = 400, point = "TOPLEFT", x = 20})
	Check(cells[1]:GetLeft() >= dock.frame:GetRight() + 5 and cells[3]:GetRight() <= screen, "on its other side if the map is there")
	dock.db.profile.y = -200
	dock:Place()
	CheckLine("alone")
	Check(math.abs(cells[1]:GetLeft() + cells[3]:GetRight() - screen) <= 2, "in the middle if the dock is not there")
	-- It can still be dragged away.
	dock:SetArranging(true)
	Check(bar.handle.mover:IsVisible() and Near(bar.handle:GetRight(), cells[1]:GetLeft()), "a handle before its entries")
	local x, y = bar.handle.mover.get()
	Check(math.abs(x - screen / 2) <= 1 and Near(y, height - 8), "it is dragged by their middle")
	dock:MoveBar(2, 600, 300)
	Check(Near(bar:GetHeight(), 26) and bar:GetFrameStrata() == "MEDIUM" and bar:GetWidth() < 400 and dock:GetArrangement().bars[2].follow == false, "a usual bar again")
	dock:SetArranging(false)
	dock:SetBarTo(2, "top")
	dock:SetBarPlace(2, "y", -50)
	Check(math.abs(bar:GetLeft() + bar:GetWidth() / 2 - screen / 2) <= 1 and Middling(bar:GetTop(), height - 50), "a place by a number")
	Check(#ui.errors == 0, ui.errors[1])
end

-- ##### Arranging in Rows ############################################################################################
do
	local game, dock = Start()
	AddMap(game, {size = 170, point = "CENTER", x = 0, y = 0})
	dock:SetArranging(true)
	local ui, cells = game.ui, dock.bars[2].cells
	local function DropAt(cell, x, y)
		ui.cursor = {x, y}
		cell.cover:GetScript("OnDragStart")(cell.cover)
		cell.cover:GetScript("OnDragStop")(cell.cover)
	end
	local second = cells[2]
	Check(second:GetTop() < cells[1]:GetBottom() + 0.01, "the second entry is in the second row")
	DropAt(cells[3], second:GetLeft() + 1, second:GetBottom() + 13)
	Check(List(dock, 2) == "gold instances performance", "to the start of the second row: " .. List(dock, 2))
	cells = dock.bars[2].cells
	DropAt(cells[3], cells[1]:GetLeft() + 1, cells[1]:GetTop() + 2)
	Check(List(dock, 2) == "performance gold instances", "to the start of the first one, a little above it: " .. List(dock, 2))
	Check(#ui.errors == 0, ui.errors[1])
end

-- ##### Content ######################################################################################################
do
	local game, dock, client = Start()
	local ui, LUIm = game.ui, game.LUIm
	local rows = {}
	for _, section in ipairs(dock:CreatePages()[1].tabs[2].sections()) do
		if section.title == "Values" then
			for _, row in ipairs(section.rows) do rows[row.name] = row end
		end
	end
	local function Color(id) return dock.entryCells[id].label.textColor end
	Check(Near(Color("gold")[1], (LUIm:GetAccent())) and Text(dock, "performance") == "61 fps  43 ms", "in the accent, both numbers: " .. Text(dock, "performance"))
	client.durability[1][1] = 5
	ui.Fire("UPDATE_INVENTORY_DURABILITY")
	ui.Update(0)
	local warning = Color("durability")[1]
	rows["Color"].set("white")
	Check(Color("gold")[1] == 1 and Color("gold")[2] == 1 and Color("gold")[3] == 1, "white")
	Check(Color("durability")[1] == warning and Color("durability")[2] < 1, "a warning keeps its color")
	local short, width = Text(dock, "gold"), dock.entryCells.performance:GetWidth()
	rows["Gold with silver and copper"].set(true)
	Check(Text(dock, "gold") == LUIm.WriteMoney(1234567) and Text(dock, "gold") ~= short, "all of the money: " .. Text(dock, "gold"))
	CheckBar(dock, 2, false, "with more text")
	rows["Frames and latency"].set("frames")
	Check(Text(dock, "performance") == "61 fps" and dock.entryCells.performance:GetWidth() < width, "only the frames, in a narrower cell")
	rows["Frames and latency"].set("latency")
	Check(Text(dock, "performance") == "43 ms", "only the latency")
	CheckBar(dock, 2, false, "with less text")

	LUIm.db:SetProfile("Other")
	ui.Update(0)
	Check(Text(dock, "performance") == "61 fps  43 ms" and Text(dock, "gold") == short and Near(Color("gold")[1], (LUIm:GetAccent())), "another profile")
	dock:SetEnabled(false)
	rows["Frames and latency"].set("frames")
	dock:SetEnabled(true)
	ui.Update(0)
	Check(Text(dock, "performance") == "61 fps" and #ui.errors == 0, "chosen while the dock was off: " .. tostring(ui.errors[1]))
end

-- ##### Values Nobody Planned For ####################################################################################
-- All bars on the screen, and what is on them inside of them.
local function CheckOnScreen(game, dock, why)
	local screen, height = game.env.UIParent:GetWidth(), game.env.UIParent:GetHeight()
	for index, frame in ipairs(dock.bars) do
		if frame:IsVisible() then
			local scale = frame:GetScale()
			Check(frame:GetLeft() * scale >= -0.51 and frame:GetRight() * scale <= screen + 0.51 and frame:GetBottom() * scale >= -0.51
				and frame:GetTop() * scale <= height + 0.51, ("%s: bar %d is on the screen: %.0f to %.0f, %.0f to %.0f"):format(why, index, frame:GetLeft() * scale, frame:GetRight() * scale,
				frame:GetBottom() * scale, frame:GetTop() * scale))
			for _, cell in ipairs(frame.cells) do
				Check(cell:GetLeft() >= frame:GetLeft() - 0.01 and cell:GetRight() <= frame:GetRight() + 0.01 and cell:GetBottom() >= frame:GetBottom() - 0.01,
					why .. ": " .. cell.info.id .. " is on its bar " .. index)
				Check(cell:GetWidth() >= cell.need - 0.02, ("%s: %s has room for its value: %.1f of %.1f"):format(why, cell.info.id, cell:GetWidth(), cell.need))
			end
		end
	end
end
for _, forever in ipairs({false, true}) do
	local game, dock = Start({forever = forever})
	local map = AddMap(game)
	local ui, Sweep = game.ui, dofile("tests/fixtures/sweep.lua")
	local function Regions()
		local list = {}
		for i, frame in ipairs(dock.bars) do list["bar " .. i] = frame end
		return list
	end
	local function More(why) CheckOnScreen(game, dock, why) end
	Sweep(ui, Check, dock:CreateSections(), Regions, More)
	dock.db.profile.scale = 1
	dock.db.profile.x, dock.db.profile.y = 0, -6
	local tabs = dock:CreatePages()[1].tabs
	Sweep(ui, Check, tabs[2].sections(), Regions, More)
	Sweep(ui, Check, tabs[1].sections(), Regions, More)
	dock:SetArranging(false)

	-- Many entries on one bar, in every way it can stand there.
	dock:ResetArrangement()
	for _, entry in ipairs(dock.entries) do
		if dock:IsEntryAvailable(entry) then dock:MoveEntry(entry.id, 2) end
	end
	Check(#dock.bars[2].cells > 9, "nearly all of them: " .. #dock.bars[2].cells)
	for _, size in ipairs({120, 400}) do
		AddMap(game, {size = size})
		for _, scale in ipairs({0.5, 1, 2}) do
			for _, own in ipairs({0.5, 2}) do
				for _, space in ipairs({0, 40}) do
					for _, to in ipairs({"below", "above", "top", "dock", "free"}) do
						for _, direction in ipairs({"row", "column"}) do
							dock.db.profile.scale = scale
							local bar = dock.db.profile.arrangement.bars[2]
							bar.size, bar.space, bar.direction, bar.to, bar.follow = own, space, direction, to, to ~= "free"
							bar.point, bar.x, bar.y = "LEFT", 0, 0
							dock:Update()
							More(("map %d, scale %.1f x %.1f, space %d, %s, %s"):format(size, scale, own, space, to, direction))
						end
					end
				end
			end
		end
	end
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	map.db.profile.size = 250
end

-- A dock that would be wider than the screen is smaller, together with the buttons above its icons.
do
	local game, dock = Start()
	for _, entry in ipairs(dock.entries) do
		if dock:IsEntryAvailable(entry) then dock:MoveEntry(entry.id, 1) end
	end
	dock.db.profile.scale = 2
	dock:Update()
	local screen = game.env.UIParent:GetWidth()
	Check(dock.frame:GetScale() < 2 and Near(dock.frame:GetWidth() * dock.frame:GetScale(), screen) and dock.holder:GetScale() == dock.frame:GetScale(), "as wide as the screen")
	local wide
	dock.info.getAreas(function(_, left, _, right) wide = wide or right - left end, dock.db.profile)
	Check(Near(wide, screen), "and the installer knows it")
	dock.db.profile.scale = 0.7
	dock:Update()
	Check(dock.frame:GetScale() == 0.7, "where there is room it has the scale of the player")
	dock.frame.scale = 0.7 - 1e-8 -- what the client makes of it
	Check(not dock:CreatePages()[1].tabs[1].sections()[1].rows[2].text():find("wider than the screen"), "and nothing is said about it")
end

-- Settings that do nothing right now cannot be changed.
do
	local game, dock = Start()
	local tabs = dock:CreatePages()[1].tabs
	local function Row(sections, name)
		for _, section in ipairs(sections) do
			for _, row in ipairs(section.rows) do if row.name == name then return row end end
		end
		error("there is no row " .. name)
	end
	local places, content, page = tabs[1].sections(), tabs[2].sections(), dock:CreateSections()
	Row(places, "Bar").set(2)
	local LOOK = {"Direction", "Scale", "Spacing", "Background", "Only under the mouse", "Lock position"}
	for _, name in ipairs(LOOK) do Check(not Row(places, name).disabled(), name .. " can be changed") end
	dock:SetBarTo(2, "top")
	Check(Row(places, "Direction").disabled() and not Row(places, "Spacing").disabled(), "a line at the top has no direction")
	Check(not Row(content, "Gold with silver and copper").disabled() and not Row(content, "Frames and latency").disabled(), "both can be seen")
	dock:SetBarTo(2, "off")
	for _, name in ipairs(LOOK) do Check(Row(places, name).disabled(), name .. " of a bar that is off") end
	Check(Row(content, "Gold with silver and copper").disabled() and Row(content, "Frames and latency").disabled(), "nor what the entries on it show")
	dock:SetBarTo(2, "dock")
	dock:MoveEntry("gold", "off")
	Check(Row(content, "Gold with silver and copper").disabled() and not Row(content, "Frames and latency").disabled(), "or an entry that is off")
	Check(not Row(page, "Names of the switches").disabled(), "switches have names")
	for _, feature in ipairs(dock.features) do dock.db.profile.switchesOff[feature.id] = true end
	Check(Row(page, "Names of the switches").disabled() and #game.ui.errors == 0, "but not when there are none")
end

print("Dock information checks passed: " .. passed)
