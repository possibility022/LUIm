-- Run from the repository root with Lua 5.1: all items, on all characters. The client forgets the bank when it is closed and takes the bags away for a loading screen.
local passed = 0
local function Check(value, why) assert(value, why) passed = passed + 1 end
local Load, Bags = dofile("tests/fixtures/addon.lua"), dofile("tests/fixtures/bags.lua")
local SWORD, HELM, BREAD, ORE, TOOTH, RUBY = 1, 2, 4, 6, 7, 11
local CHARACTER, ACCOUNT = 0, 2
local OWN = "Player - Realm"

local function Start(options)
	options.files = false
	local game = Load(options)
	game.forever = options.forever
	local env, ui = game.env, game.ui
	local client = Bags.Client(game, {combined = true})
	client.now, client.worn, client.tabs, client.locked, client.counts, client.linked = 1000, {}, {[CHARACTER] = {}, [ACCOUNT] = {}}, {}, {}, {}
	client.bags[0][1], client.bags[0][2], client.bags[0][3] = {id = BREAD, count = 3}, {id = BREAD, count = 4}, {id = ORE, count = 20}
	client.worn[1] = HELM
	if options.realm then env.GetRealmName = function() return options.realm end end
	if options.name then env.UnitNameUnmodified = function() return options.name end env.UnitName = env.UnitNameUnmodified end
	env.GetServerTime = function() return client.now end
	env.date = function(form, time) return time and "day " .. time or os.date(form) end
	env.GetInventoryItemID = function(_, slot) return client.worn[slot] == "secret" and game.SECRET or client.worn[slot] end
	env.C_Item.GetItemCount = function(id, bank, _, _, account)
		local counts = client.counts[id] or {0, 0, 0}
		if counts == "secret" then return game.SECRET end
		return counts[1] + (bank and counts[2] or 0) + (account and counts[3] or 0)
	end
	env.IsModifiedClick = function() return client.shift == true end
	env.HandleModifiedItemClick = function(link) client.linked[#client.linked + 1] = link return true end
	env.GameTooltip.SetHyperlink = function(self, link)
		self:ClearLines()
		self:AddLine(link)
		for _, func in ipairs(game.tooltipCalls.after[0]) do func(self, {id = Bags.GetId(link)}) end
	end
	env.Enum.BankType = {Character = CHARACTER, Guild = 1, Account = ACCOUNT}
	env.Enum.PlayerInteractionType = {Banker = 8}
	env.C_PlayerInteractionManager = {IsInteractingWithNpcOfType = function(kind) return kind == 8 and client.visiting == true end}
	env.C_Bank = {
		CanViewBank = function(kind) return kind ~= ACCOUNT or options.warband ~= false end, -- most tests have a warband in both clients
		FetchPurchasedBankTabData = function(kind) return client.tabs[kind] end,
		FetchBankLockedReason = function(kind) return client.locked[kind] end,
		FetchDepositedMoney = function() return client.shared or 0 end,
	}
	if options.others then client.addons.BetterBags = true end
	local vault = {}
	function client.Buy(kind, bag, content)
		table.insert(client.tabs[kind], {ID = bag, name = "", icon = 1})
		content.size, content.family = content.size or 10, 0
		vault[bag] = content
		return content
	end
	function client.Open()
		for bag, content in pairs(vault) do client.bags[bag] = content end
		ui.Fire("BANKFRAME_OPENED")
	end
	-- Nobody knows for sure whether the client still has the items when it says that the bank is closed.
	function client.Close(late)
		if late then ui.Fire("BANKFRAME_CLOSED") end
		for bag in pairs(vault) do client.bags[bag] = nil end
		if not late then ui.Fire("BANKFRAME_CLOSED") end
	end
	function client.Wait(seconds) for _ = 1, seconds or 10 do client.now = client.now + 1 ui.Update(1) end end
	function client.Lines(id, tooltip)
		tooltip = tooltip or env.GameTooltip
		tooltip.lines = {}
		for _, func in ipairs(game.tooltipCalls.after[0]) do func(tooltip, id) end
		return table.concat(tooltip.lines, "; ")
	end
	if options.prepare then options.prepare(client, game) end
	game.LoadAddon()
	game.Login()
	ui.Fire("PLAYER_ENTERING_WORLD")
	local Storage = game.LUIm:GetModule("Storage")
	return game, client, Storage
end

local function Write(contents)
	if not contents then return "unknown" end
	local list = {}
	for key, count in pairs(contents) do list[#list + 1] = tostring(key) .. "x" .. count end
	table.sort(list)
	return table.concat(list, " ")
end
local function Texts(list)
	local texts = {}
	for i, item in ipairs(list) do texts[i] = type(item) == "table" and item.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or tostring(item) end
	return table.concat(texts, ", ")
end
local function Shown(bags)
	local names = {}
	for _, section in ipairs(bags.window.sections) do
		for _, item in ipairs(section.items) do
			local button = bags.GetButton(item)
			assert(button and button:IsVisible() and bags.GetItemOf(button) == item, "a button is not shown")
			if item.link then names[#names + 1] = item.name .. (item.count > 1 and " x" .. item.count or "") end
		end
	end
	return table.concat(names, ", ")
end
-- The lines of the list of what was found elsewhere, or nothing if it is folded.
local function Found(bags)
	local list = bags.window.list
	if not list or not list:IsVisible() then return end
	local rows, texts = {}, {}
	for _, child in ipairs({list.scroll.child:GetChildren()}) do
		if child.entry and child:IsVisible() then rows[#rows + 1] = child end
	end
	table.sort(rows, function(a, b) return a:GetTop() > b:GetTop() end)
	for i, row in ipairs(rows) do texts[i] = row.name:GetText() .. " " .. row.count:GetText() .. " " .. row.where:GetText() end
	return table.concat(texts, "; "), rows
end
local function LuaCopy(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, part in pairs(value) do copy[key] = LuaCopy(part) end
	return copy
end

for _, forever in ipairs({true, false}) do
	-- ################################################################################################################
	-- ##### Links ####################################################################################################
	-- ################################################################################################################
	do
		local _, _, storage = Start({forever = forever})
		local function Link(text) return "|cffffffff|H" .. text .. "|h[Name]|h|r" end
		Check(storage.Pack(Link("item:210930::::::::80:71:::::::::")) == 210930, "nothing but the id is needed")
		Check(storage.Pack(Link("item:5:0:0:0:0:0:0:0:60:0")) == 5, "zeros are nothing either")
		Check(storage.Pack(Link("item:19019:803::::::1:60:3:::")) == "item:19019:803::::::1", "an enchanted one, without the level of who looks: " .. storage.Pack(Link("item:19019:803::::::1:60:3:::")))
		Check(storage.Pack(Link("item:5::::::40::60:71::13:2:1:2")) == storage.Pack(Link("item:5::::::40::70:72::13:2:1:2")), "the same item for a character of another level")
		Check(storage.Pack(Link("item:5::::::::60:71::13:2:1:2")) == "item:5::::::::::::13:2:1:2" or storage.Pack(Link("item:5::::::::60:71::13:2:1:2")):find("13:2:1:2$"), "with what makes it special")
		local pet, stone = Link("battlepet:39:1:3:158:10:12:0000000000000000:0"), Link("keystone:180653:375:10:0:0:0:0")
		Check(storage.Pack(pet) == pet and storage.GetItemID(pet) == 82800 and storage.Pack(stone) == stone and storage.GetItemID(stone) == 180653, "pets and keystones keep their link")
		for _, wrong in ipairs({"", "item:", "junk", 0, -5, 0 / 0, math.huge, true, {}}) do Check(storage.GetItemID(wrong) == nil, "no item: " .. tostring(wrong)) end
	end

	-- ################################################################################################################
	-- ##### Remembering ##############################################################################################
	-- ################################################################################################################
	local saved
	do
		local game, client, storage = Start({forever = forever, others = true})
		local env, ui = game.env, game.ui
		Check(storage.enabled and storage:GetRecord(OWN) == nil, "nothing is saved at the login: the client may not have the items yet")
		client.Wait()
		Check(Write(storage:GetContents(OWN, "bags")) == "4x7 6x20" and storage:GetRecord(OWN).worn == nil and storage:GetCounts(HELM) == nil, "what is carried, but not what is worn, the same items added up, with another addon for bags on: "
			.. Write(storage:GetContents(OWN, "bags")))
		Check(storage:GetRecord(OWN).money == 1234567 and storage:GetRecord(OWN).class == "MAGE", "money and class")
		Check(storage:GetContents(OWN, "bank") == nil and Write(storage:GetContents("account", "bank")) == "unknown", "the bank is not known, which is not the same as empty")

		-- Changes, in a fight too.
		local told = 0
		game.LUIm.RegisterCallback(client, "StorageChanged", function() told = told + 1 end)
		client.reads = 0
		for _ = 1, 5 do ui.Fire("BAG_UPDATE", 0) ui.Update(0.5) end
		Check(client.reads == 0, "while things change nothing is read")
		client.bags[0][3] = nil
		client.Wait()
		Check(client.reads > 0 and client.reads < 30 and told == 1 and Write(storage:GetContents(OWN, "bags")) == "4x7", "sold or mailed: it is gone, after one look: " .. client.reads)
		client.reads, ui.combat = 0, true
		client.bags[0][3] = {id = RUBY}
		ui.Fire("BAG_UPDATE", 0) client.Wait() ui.Fire("BAG_UPDATE", 0) client.Wait()
		Check(client.reads == 0 and Write(storage:GetContents(OWN, "bags")) == "4x7", "not in a fight")
		game.EndCombat() client.Wait()
		Check(Write(storage:GetContents(OWN, "bags")) == "11x1 4x7", "after it")
		local ask = env.C_Container.GetContainerItemInfo
		for _, empty in ipairs({{itemID = 0}, {itemID = 0, hyperlink = "|Hitem:0::::::::5|h[]|h"}}) do
			env.C_Container.GetContainerItemInfo = function(bag, slot) if slot == 5 then return empty end return ask(bag, slot) end
			ui.Fire("BAG_UPDATE", 0)
			for _ = 1, 8 do client.Wait() end
			Check(Write(storage:GetContents(OWN, "bags")) == "11x1 4x7" and storage:GetCounts(0) == nil, "a place the client gives the item 0 for is empty")
		end
		env.C_Container.GetContainerItemInfo = ask
		client.bags[0][5] = {id = SWORD, link = game.SECRET}
		ui.Fire("BAG_UPDATE", 0) client.Wait()
		Check(Write(storage:GetContents(OWN, "bags")) == "11x1 4x7", "what is secret is not saved, and what was known stays")
		client.bags[0][5] = nil
		told = 0
		ui.Fire("BAG_UPDATE", 0) client.Wait()
		Check(told == 0, "nothing new, nobody is told")

		-- A loading screen: the client takes everything away and brings it back in pieces.
		local backpack = client.bags[0]
		client.bags[0] = {size = 6, family = 0}
		ui.Fire("BAG_UPDATE", 0)
		ui.Fire("LOADING_SCREEN_ENABLED")
		client.Wait()
		Check(Write(storage:GetContents(OWN, "bags")) == "11x1 4x7", "during a loading screen nothing is read")
		ui.Fire("PLAYER_LEAVING_WORLD") ui.Fire("PLAYER_ENTERING_WORLD") ui.Fire("LOADING_SCREEN_DISABLED")
		client.Wait(5)
		Check(Write(storage:GetContents(OWN, "bags")) == "11x1 4x7", "bags that are suddenly empty are not believed")
		client.bags[0] = {size = 0}
		client.Wait(5)
		Check(Write(storage:GetContents(OWN, "bags")) == "11x1 4x7", "and a character without a backpack never")
		client.bags[0] = backpack
		ui.Fire("BAG_UPDATE", 0) client.Wait()
		Check(Write(storage:GetContents(OWN, "bags")) == "11x1 4x7", "they are back")
		client.bags[0] = {size = 6, family = 0}
		ui.Fire("BAG_UPDATE", 0) client.Wait(3)
		Check(Write(storage:GetContents(OWN, "bags")) == "", "emptied before the eyes of LUIm they are empty at once")
		client.bags[0] = backpack
		ui.Fire("BAG_UPDATE", 0) client.Wait()

		-- An item the client does not know yet.
		backpack[4] = {id = SWORD, bare = true}
		ui.Fire("BAG_UPDATE", 0) client.Wait(2)
		Check(Write(storage:GetContents(OWN, "bags")) == "11x1 4x7" and client.asked[SWORD], "it is waited for")
		backpack[4].bare = nil
		client.Wait()
		Check(Write(storage:GetContents(OWN, "bags")) == "11x1 1x1 4x7", "and then saved")
		backpack[5] = {id = TOOTH, bare = true}
		ui.Fire("BAG_UPDATE", 0) client.Wait()
		Check(Write(storage:GetContents(OWN, "bags")) == "11x1 1x1 4x7 7x1", "but not forever: then the id has to do")
		backpack[4], backpack[5] = nil, nil
		ui.Fire("BAG_UPDATE", 0) client.Wait()

		-- The bank. The window of the game is not even there.
		Check(env.BankFrame == nil, "no window of the game is needed")
		client.Open() client.Wait() client.Close() client.Wait()
		Check(Write(storage:GetContents(OWN, "bank")) == "", "a bank without tabs was seen, and has nothing in it")
		storage:Forget(OWN) client.Wait()
		local one, two = client.Buy(CHARACTER, 6, {{id = SWORD}, {id = BREAD, count = 5}}), client.Buy(CHARACTER, 7, {{id = BREAD, count = 1}})
		local shared = client.Buy(ACCOUNT, 15, {{id = RUBY, count = 9}})
		client.shared = 77
		client.reads = 0
		client.Open()
		ui.Update(0)
		Check(client.reads == 30, "every place is read once: " .. client.reads)
		client.Close()
		Check(Write(storage:GetContents(OWN, "bank")) == "1x1 4x6" and Write(storage:GetContents("account", "bank")) == "11x9", "saved as soon as the bank closes: " .. Write(storage:GetContents(OWN, "bank")))
		Check(select(2, storage:GetContents(OWN, "bank")) == client.now and storage:GetRecord("account").money == 77, "with the time, and the money of the warband")
		client.Wait()
		Check(Write(storage:GetContents(OWN, "bank")) == "1x1 4x6" and Write(storage:GetContents(OWN, "bags")) == "11x1 4x7", "away from the bank it stays")

		client.Open() client.Wait()
		one[2] = nil
		client.reads = 0
		ui.Fire("BAG_UPDATE", 6) ui.Update(0)
		Check(client.reads == 10, "only the tab that has changed is read")
		client.Close()
		Check(Write(storage:GetContents(OWN, "bank")) == "1x1 4x1", "taken out in the last moment")
		client.Open() client.Wait()
		two[1] = nil
		ui.Fire("BAG_UPDATE", 7) ui.Update(0)
		client.shared = 99
		ui.Fire("ACCOUNT_MONEY") ui.Update(0)
		ui.combat = true
		client.Close()
		Check(Write(storage:GetContents(OWN, "bank")) == "1x1 4x1", "in a fight nothing is saved")
		game.EndCombat()
		Check(Write(storage:GetContents(OWN, "bank")) == "1x1" and storage:GetRecord("account").money == 99, "but nothing is lost")
		client.Wait()

		-- A bank that does not tell what is in it.
		one[1] = nil
		client.Open() ui.Update(0)
		for _ = 1, 10 do ui.Fire("BAG_UPDATE", 7) ui.Update(0) end
		client.Close()
		Check(Write(storage:GetContents(OWN, "bank")) == "1x1", "a tab that is suddenly empty is not believed at once, however often another one changes")
		client.Open() client.Wait() client.Close()
		Check(Write(storage:GetContents(OWN, "bank")) == "", "it is when it stays so")
		one[1] = {id = SWORD}
		client.Open() client.Wait() client.Close()
		client.locked[CHARACTER], client.locked[ACCOUNT], shared[1] = 1, 1, nil
		client.Open() client.Wait() client.Close()
		Check(Write(storage:GetContents(OWN, "bank")) == "1x1" and Write(storage:GetContents("account", "bank")) == "11x9", "a locked bank says nothing")
		client.locked = {}
		local tabs = client.tabs
		for _, answer in ipairs({{}, game.SECRET}) do
			client.tabs = {[CHARACTER] = answer, [ACCOUNT] = answer}
			client.Open() client.Wait() client.Close()
			Check(Write(storage:GetContents(OWN, "bank")) == "1x1", "neither does one without its tabs")
		end
		client.tabs, shared[1] = tabs, {id = RUBY, count = 9}
		one[1] = {id = SWORD, link = game.SECRET}
		client.Open() client.Wait() client.Close()
		Check(Write(storage:GetContents(OWN, "bank")) == "1x1", "or one with a secret")
		one[1] = {id = SWORD}

		-- Forgotten during a visit, and changed while something else is waited for.
		client.Open() client.Wait()
		storage:Forget(OWN)
		two[2] = {id = HELM}
		ui.Fire("BAG_UPDATE", 7) client.Wait()
		Check(Write(storage:GetContents(OWN, "bank")) == "1x1 2x1", "forgotten at the bank, all of it is read again: " .. Write(storage:GetContents(OWN, "bank")))
		two[3] = {id = ORE, bare = true}
		ui.Fire("BAG_UPDATE", 7) ui.Update(0)
		one[2] = {id = RUBY}
		ui.Fire("BAG_UPDATE", 6) ui.Update(0)
		client.Close()
		Check(Write(storage:GetContents(OWN, "bank")) == "11x1 1x1 2x1", "the other tab is not held up: " .. Write(storage:GetContents(OWN, "bank")))
		one[2], two[2], two[3] = nil, nil, nil
		client.Open() client.Wait() client.Close()

		-- Changes in the last moment.
		client.Open() client.Wait()
		one[3] = {id = ORE, count = 2}
		ui.Fire("BAG_UPDATE", 6)
		client.Close(true)
		Check(Write(storage:GetContents(OWN, "bank")) == "1x1 6x2", "laid in as the bank closes: " .. Write(storage:GetContents(OWN, "bank")))
		client.Open() client.Wait()
		ui.Fire("BAG_UPDATE", 6)
		local kept = {one[1], one[3]}
		one[1], one[3] = nil, nil
		client.Close(true)
		Check(Write(storage:GetContents(OWN, "bank")) == "1x1 6x2", "what the client has taken away already is not saved as empty")
		one[1] = kept[1]
		client.Open() client.Wait()
		local mail = backpack[1]
		backpack[1] = nil
		ui.Fire("BAG_UPDATE", 0) client.Close()
		ui.Fire("PLAYER_LEAVING_WORLD")
		Check(Write(storage:GetContents(OWN, "bags")) == "11x1 4x4", "mailed right before the logout: " .. Write(storage:GetContents(OWN, "bags")))
		ui.Fire("PLAYER_ENTERING_WORLD")
		client.bags[0] = {size = 6, family = 0, {id = ORE}}
		ui.Fire("BAG_UPDATE", 0) ui.Fire("PLAYER_LEAVING_WORLD")
		Check(Write(storage:GetContents(OWN, "bags")) == "11x1 4x4", "bags that are still on their way are not saved")
		backpack[1], client.bags[0] = mail, backpack
		ui.Fire("PLAYER_ENTERING_WORLD") client.Wait()

		-- A visit that is not saved yet survives that somebody else is forgotten.
		storage:Save("Old - Realm", "bags", {[BREAD] = 1})
		client.Open() client.Wait()
		one[2] = {id = RUBY}
		ui.Fire("BAG_UPDATE", 6) ui.Update(0)
		ui.combat = true
		client.Close()
		storage:Forget("Old - Realm")
		game.EndCombat()
		Check(Write(storage:GetContents(OWN, "bank")) == "11x1 1x1", "the visit counts: " .. Write(storage:GetContents(OWN, "bank")))
		one[2] = nil
		client.Open() client.Wait()

		-- Turned off and on during a visit.
		one[2] = {id = HELM}
		ui.Fire("BAG_UPDATE", 6) ui.Update(0)
		told = 0
		storage.db.profile.remember = false
		storage:Update()
		Check(told == 1 and Write(storage:GetContents(OWN, "bank")) == "1x1 2x1", "what was read is saved, and everybody hears of it")
		one[2] = nil
		client.visiting = true
		storage.db.profile.remember = true
		storage:Update() client.Wait()
		client.visiting = nil
		Check(Write(storage:GetContents(OWN, "bank")) == "1x1", "a bank that is open already is read")
		client.Close() client.Wait()

		-- Turned off.
		storage.db.profile.remember = false
		storage:Update()
		client.reads = 0
		backpack[1] = nil
		ui.Fire("BAG_UPDATE", 0) client.Open() client.Wait() client.Close()
		Check(client.reads == 0 and Write(storage:GetContents(OWN, "bags")) == "11x1 4x7", "nothing is read, and what is known stays")
		storage.db.profile.remember = true
		storage:Update() client.Wait()
		Check(Write(storage:GetContents(OWN, "bags")) == "11x1 4x4", "on again")
		storage:SetEnabled(false)
		client.reads, backpack[1] = 0, {id = BREAD, count = 3}
		ui.Fire("BAG_UPDATE", 0) client.Wait()
		Check(client.reads == 0 and client.Lines({id = BREAD}) == "", "the module is off")
		storage:SetEnabled(true) client.Wait()

		-- Profiles.
		local db = game.LUIm.db
		db:SetProfile("Other") db:CopyProfile("Default") db:ResetProfile() db:SetProfile("Default") db:DeleteProfile("Other") db:ResetProfile()
		client.Wait()
		Check(Write(storage:GetContents(OWN, "bags")) == "11x1 4x7" and Write(storage:GetContents("account", "bank")) == "11x9", "profiles have nothing to do with it")
		ui.Fire("PLAYER_LOGOUT")
		saved = env.LUImDB
		local own = saved.namespaces.Storage.global
		Check(own.characters[OWN].bank[6][SWORD] == 1 and own.account.bank[15][RUBY] == 9, "it is in the part for the account")
		local text = {}
		for name in pairs(saved.namespaces.Storage.profiles or {}) do text[#text + 1] = name end
		for _, name in ipairs(text) do Check(not (saved.namespaces.Storage.profiles[name] or {}).characters, "not in a profile") end
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	end

	-- ################################################################################################################
	-- ##### Two Characters ###########################################################################################
	-- ################################################################################################################
	do
		local game, client, storage = Start({forever = forever, savedVariables = LuaCopy(saved), realm = "Elsewhere"})
		local env, ui = game.env, game.ui
		client.bags[0] = {size = 6, family = 0, {id = BREAD, count = 1}}
		client.Wait()
		local TWIN = "Player - Elsewhere"
		Check(storage:GetOwn() == TWIN and Texts(storage:GetCharacters()) == TWIN .. ", " .. OWN, "the same name on two realms are two characters: " .. Texts(storage:GetCharacters()))
		Check(storage:GetName(OWN) == OWN and Write(storage:GetContents(OWN, "bags")) == "11x1 4x7" and Write(storage:GetContents(TWIN, "bags")) == "4x1", "which keep their own")
		Check(Write(storage:GetContents("account", "bank")) == "11x9", "the bank of the warband is there once")

		-- Numbers.
		client.counts[BREAD], client.counts[RUBY] = {1, 10, 0}, {0, 0, 9}
		Check(client.Lines({id = BREAD}) == "Carried | 1; In the bank | 10; Player - Realm | 7; Together | 18", "who has some: " .. client.Lines({id = BREAD}))
		Check(client.Lines({id = RUBY}) == "In the warband bank | 9; Player - Realm | 1; Together | 10", "no line for zero, and the warband counts once: " .. client.Lines({id = RUBY}))
		client.counts[ORE] = {2, 0, 0}
		Check(client.Lines({id = ORE}) == "Carried | 2" and client.Lines({id = 12}) == "", "one line needs no sum, nothing no line")
		-- The game counts what is worn as well.
		client.counts[HELM], client.worn[11], client.worn[12] = {1, 0, 0}, TOOTH, TOOTH
		client.counts[TOOTH] = {5, 2, 0}
		Check(client.Lines({id = HELM}) == "" and client.Lines({id = TOOTH}) == "Carried | 3; In the bank | 2; Together | 5", "what is worn does not count: " .. client.Lines({id = TOOTH}))
		client.worn[11] = "secret"
		Check(client.Lines({id = TOOTH}):find("Carried | 4", 1, true), "nor does a secret do harm")
		client.counts[TOOTH], client.worn[11], client.worn[12] = nil, nil, nil
		for _, data in ipairs({game.SECRET, {}, {id = game.SECRET}, {id = "5"}, {id = 0}, {id = 82800}}) do Check(client.Lines(data) == "", "nothing without an item") end
		Check(client.Lines(nil) == "", "nor without data")
		client.counts[BREAD] = "secret"
		Check(client.Lines({id = BREAD}) == "Player - Realm | 7", "secret numbers are left out")
		client.counts[BREAD] = {1, 10, 0}
		Check(client.Lines({id = BREAD}, env.ItemRefTooltip) ~= "" and client.Lines({id = BREAD}, env.ShoppingTooltip1) == "", "not in the tooltips to compare with")
		local settings = storage.db.profile
		settings.own = false
		Check(client.Lines({id = BREAD}) == "Player - Realm | 7", "only the others")
		settings.own, settings.others = true, false
		Check(client.Lines({id = BREAD}) == "Carried | 1; In the bank | 10; Together | 11", "only the own")
		settings.own = false
		Check(client.Lines({id = BREAD}) == "", "none")
		settings.own, settings.others = true, true
		for i = 1, 12 do storage:Save("Extra" .. i .. " - Realm", "bags", {[TOOTH] = i}) end
		storage:Tell()
		local lines = client.Lines({id = TOOTH})
		Check(select(2, lines:gsub(";", "")) == 9 and lines:find("^Extra12 | 12; Extra11 | 11") and lines:find("4 other characters | 10; Together | 78", 1, true), "many characters are cut short: " .. lines)
		local rows = {}
		for _, row in ipairs(Bags.FindRows(storage:CreateSections(), "Numbers in the tooltip")) do rows[row.name] = row end
		for most, wanted in pairs({[1] = 3, [10] = 12, [11] = 13, [20] = 13}) do
			rows["Lines for characters"].set(most)
			lines = client.Lines({id = TOOTH})
			Check(select(2, lines:gsub(";", "")) + 1 == wanted and lines:find("Together | 78", 1, true), most .. " characters have a line: " .. lines)
		end
		rows["All together"].set(false)
		Check(not client.Lines({id = TOOTH}):find("Together"), "without the sum")
		game.LUIm.db:SetProfile("Other")
		Check(select(2, client.Lines({id = TOOTH}):gsub(";", "")) == 9, "another profile has its own")
		game.LUIm.db:SetProfile("Default")
		Check(select(2, client.Lines({id = TOOTH}):gsub(";", "")) == 11, "and back")
		storage:SetEnabled(false)
		rows["All together"].set(true)
		Check(client.Lines({id = TOOTH}) == "", "turned off there are none")
		storage:SetEnabled(true)
		rows["Lines for characters"].set(8)
		client.Wait() -- until it has read the bags again
		for i = 1, 12 do storage:Forget("Extra" .. i .. " - Realm") end
		Check(client.Lines({id = TOOTH}) == "" and storage:GetRecord("Extra1 - Realm") == nil, "forgotten, also in the numbers")

		-- The window of the bags shows it, with LUIm's bags on. The own bags are the real ones.
		local bags = game.LUIm:GetModule("Bags")
		local function Next() ui.Update(0) end
		local function Slash(text) env.SlashCmdList.LUIM(text) Next() end
		local function Click(slot) ui.Click(bags.GetButton(bags:GetPlace(0, slot))) return client.used[#client.used] == "0:" .. slot end
		-- Whether a button of the game can be hit anywhere.
		local function Real()
			local count = 0
			for _, button in ipairs(client.buttons) do if button:IsVisible() then count = count + 1 end end
			return count
		end
		Check(bags.taken and not bags.open, "the bags of LUIm are on")
		env.ToggleAllBags() Next()
		local window = bags.window
		Check(bags:IsOwn() and Shown(bags) == "Bread" and window.title:GetText() == "Bags" and window.status:GetText():find("free$"), "the key opens the own bags, as ever: " .. window.status:GetText())
		Check(Click(1), "with the buttons of the game")
		Check(window.choice.frame:IsVisible() and window.places.selected == "bags" and Texts(window.places.tabs) == "Bags, Bank", "and a line with the places: " .. Texts(window.places.tabs))
		Check(Texts(window.choice.items()) == TWIN .. ", " .. OWN .. ", Warband bank", "whom one can choose: " .. Texts(window.choice.items()))
		Bags.CheckWindow(Check, game, window, bags.db.profile)
		local height, left, top = window.frame:GetHeight(), window.places.frame:GetLeft(), window.places.frame:GetTop()
		local tools = #window.tools
		Check(tools == 4 and window.tools[3]:IsVisible(), "the buttons at the top")

		window.places.onSelect("bank")
		Check(window.remembered.empty:GetText():find("Nothing is known yet", 1, true) and window.status:GetText() == "" and Real() == 0, "a bank that was never opened, and no button of the game")
		Check(not window.tools[3]:IsVisible() and window.tools[2]:GetLeft() - window.tools[4]:GetLeft() == window.tools[1]:GetLeft() - window.tools[2]:GetLeft(), "what cannot be seen cannot be tidied, and no gap is left")
		window.choice.options.onChange(OWN)
		Check(bags.place == "bank" and Shown(bags) == "Zweihänder" and window.remembered.empty:GetText() == "" and window.status:GetText():find("^as of day %d+$"),
			"the bank of another character, with the time; the tab stays: " .. window.status:GetText())
		Check(window.remembered.view:GetAlpha() < 1 and window.title:GetText() == "Bank" and window.money:GetText():find("123", 1, true), "paler, and with its money")
		Check(math.abs(window.places.frame:GetLeft() - left) < 0.01 and math.abs(window.places.frame:GetTop() - math.max(top, top + 240 - window.main.height)) < 0.01, "the places stay under the mouse")
		bags.db.profile.columns = 14
		bags:Update()
		Check(window.columns == 14 and window.frame:GetWidth() == 14 * 41 - 5 + 20, "it follows the settings at once")
		bags.db.profile.columns = 8
		bags:Update()
		window.choice.options.onChange("account")
		Check(Shown(bags) == "Ruby x9" and #window.places.tabs == 1 and window.title:GetText() == "Warband bank", "the bank of the warband")
		window.choice.options.onChange(OWN)
		Check(bags.place == "bank" and window.places.selected == "bank" and Shown(bags) == "Zweihänder" and #window.places.tabs == 2, "back at a character its place is still the one chosen last")
		window.places.onSelect("bags")
		Check(Shown(bags) == "Bread x7, Ruby", "its bags: " .. Shown(bags))
		Bags.CheckWindow(Check, game, window, bags.db.profile)

		-- Its buttons are plain ones.
		local button = bags.GetButton(window.sections[1].items[1])
		Check(button.kind == "Button" and button.Cooldown == nil, "no button of the game")
		ui.Enter(button)
		Check(env.GameTooltip:IsShown() and env.GameTooltip.lines[1] == Bags.Link(BREAD) and table.concat(env.GameTooltip.lines, ";"):find("Together | 18", 1, true), "it has a tooltip, with the numbers")
		ui.Leave(button)
		Check(not env.GameTooltip:IsShown(), "gone with the mouse")
		local used = #client.used
		ui.Click(button)
		Check(#client.used == used and #client.linked == 0, "a click does nothing")
		client.shift = true
		ui.Click(button)
		Check(client.linked[1] == Bags.Link(BREAD), "but links it")
		client.shift = false
		ui.Click(window.tools[4])
		Check(window.marking, "favorites can be marked here too")
		for _, child in ipairs({window.content:GetChildren()}) do if child.star and child:IsVisible() and child.id == RUBY then ui.Click(child) break end end
		Check(bags.IsFavorite(RUBY), "by their kind")
		bags.SetFavorite(RUBY, false)
		ui.Click(window.tools[4])

		-- Meanwhile the own bags change. They are not read before they are shown.
		client.reads = 0
		client.bags[0][4] = {id = ORE, count = 2}
		ui.combat = true
		ui.Fire("BAG_UPDATE", 0) ui.Fire("ITEM_LOCK_CHANGED", 0, 4) ui.Fire("BAG_UPDATE_COOLDOWN") ui.Fire("PLAYER_MONEY") Next()
		Check(client.reads == 0 and Shown(bags) == "Bread x7, Ruby" and window.money:GetText():find("123", 1, true), "nothing is read for what is not shown")
		window.choice.options.onChange(TWIN)
		Check(bags:IsOwn() and Shown(bags):find("Copper Ore x2", 1, true) and Real() > 0 and window.tools[3]:IsVisible(), "back in a fight, the own bags are up to date: " .. Shown(bags))
		Check(Click(1) and Click(4), "and every click finds its place")
		window.places.onSelect("bank")
		Check(Real() == 0 and window.remembered.empty:GetText() ~= "" and Shown(bags) == "", "away and back again")
		window.places.onSelect("bags")
		Check(Click(4) and Click(1) and window.title:GetText() == "Bags", "the buttons can be used as before")
		game.EndCombat()

		-- Whoever opens the bags gets the own ones.
		window.choice.options.onChange(OWN)
		env.ToggleAllBags() Next()
		Check(not window.frame:IsVisible(), "the key closes")
		env.ToggleAllBags() Next()
		Check(bags:IsOwn() and Shown(bags):find("Copper Ore x2", 1, true), "and opens with the own bags, whatever was there before")
		window.choice.options.onChange(OWN)
		local mail = {}
		env.OpenAllBags(mail) Next()
		Check(window.frame:IsVisible() and bags:IsOwn(), "a mailbox needs them too")
		window.choice.options.onChange(OWN)
		env.CloseAllBags(mail) Next()
		Check(window.frame:IsVisible() and bags.owner == OWN, "it leaves, and nothing changes")
		window.choice.options.onChange(TWIN)

		-- The search. What is here is lit up at once, and what is elsewhere counted shortly after the last letter.
		local function Dark()
			local names = {}
			for _, section in ipairs(window.sections) do
				for _, item in ipairs(section.items) do
					for _, region in ipairs(bags.GetButton(item).regions) do if region.subLevel == 7 and region.shown and item.link then names[#names + 1] = item.name end end
				end
			end
			return table.concat(names, ", ")
		end
		local function More()
			for _, child in ipairs({window.frame:GetChildren()}) do
				if child.text and child.text.GetText and child:IsVisible() and (child.text:GetText() or ""):find("^%+") then return child, child.text:GetText() end
			end
		end
		local function Wait() client.Wait(2) end
		local settings = bags.db.profile
		settings.columns = 12
		bags:Update()
		Check(not More(), "no number without a search")
		window.input:Focus()
		ui.Type("bread")
		Check(Dark() == "Copper Ore" and not More(), "typing: " .. Dark())
		Wait()
		local more, text = More()
		Check(text == "+7 elsewhere" and not Found(bags), "the stacks are added up, and the list is folded: " .. tostring(text))
		Check(more:GetLeft() >= window.input.frame:GetRight() and more:GetRight() <= window.money:GetLeft(), "between the search and the money")
		Check(ui.GetTarget(window.frame, more:GetLeft() + 2, more:GetBottom() + 5) == more, "where it gets the click")
		ui.Click(more)
		local found, rows = Found(bags)
		Check(found == "Bread 7 Player - Realm, Bags" and window.list.status:GetText() == "1 found", "a click unfolds the list: " .. tostring(found))
		Check(window.list:GetRight() <= window.frame:GetLeft() or window.list:GetLeft() >= window.frame:GetRight(), "beside the window")
		Check(Shown(bags):find("Bread", 1, true) and Real() > 0, "the own bags stay")
		ui.Click(more)
		Check(not Found(bags), "another one folds it")
		settings.searchCount = "places"
		bags:Update()
		Check(select(2, More()) == "+1 elsewhere", "or the places are counted: " .. select(2, More()))
		settings.searchCount = "items"
		window:Search("ruby") Wait()
		Check(select(2, More()) == "+10 elsewhere", "all characters and the warband: " .. select(2, More()))
		ui.Click(more)
		found, rows = Found(bags)
		Check(found == "Ruby 1 Player - Realm, Bags; Ruby 9 Warband bank", "the list: " .. found)
		ui.Enter(rows[1])
		Check(env.GameTooltip:IsShown(), "with a tooltip")
		ui.Leave(rows[1])
		client.shift = true
		ui.Click(rows[1])
		Check(#client.linked == 2 and bags:IsOwn(), "and a link")
		client.shift = false
		settings.folded.crafting = true
		ui.Click(rows[1])
		Check(bags.owner == OWN and bags.place == "bags" and Shown(bags) == "Bread x7, Ruby" and not Found(bags) and window.search == "ruby", "a click goes to the place and folds the list")
		Check(select(2, More()) == "+9 elsewhere" and Dark() == "Bread", "the search goes on: " .. select(2, More()))
		local spot, folded = window.spot, settings.folded
		Check(not folded.crafting and spot:IsVisible() and spot:GetLeft() == bags.GetButton(window.sections[2].items[1]):GetLeft(), "the item is lit up, also in a group that was folded")
		folded.crafting = true
		bags:Refresh(true)
		Check(folded.crafting, "which can be folded again")
		folded.crafting = nil
		window.places.onSelect("bank")
		Check(not spot:IsVisible(), "until something else is shown")
		window.places.onSelect("bags")
		window:Search("bread") Wait()
		Check(select(2, More()) == "+1 elsewhere", "from here the own bags are elsewhere: " .. select(2, More()))
		ui.Click(more)
		found, rows = Found(bags)
		ui.Click(rows[1])
		Check(bags:IsOwn() and spot:IsVisible() and spot:GetLeft() == bags.GetButton(bags:GetPlace(0, 1)):GetLeft() and Click(1), "to the own bags, with buttons that work")
		window:Search("nothing like that") Wait()
		Check(not More() and not Found(bags) and not spot:IsVisible(), "nothing anywhere, no number")

		-- What counts.
		window:Search("iron") Wait()
		Check(not More(), "what is worn is not searched")
		storage:Save(TWIN, "bank", {[HELM] = 1}, 6) storage:Save(OWN, "bags", {[HELM] = 1, [BREAD] = 7, [RUBY] = 1}) storage:GetRecord(TWIN).bankSeen = 5
		storage:Tell() Wait()
		Check(select(2, More()) == "+2 elsewhere", "both have one: " .. select(2, More()))
		settings.searchOthers = false
		bags:Update()
		Check(select(2, More()) == "+1 elsewhere", "without the others")
		settings.searchOthers = true
		window:Search("ruby") Wait()
		settings.searchBanks = false
		bags:Update()
		Check(select(2, More()) == "+1 elsewhere", "without the banks")
		settings.searchBanks, settings.searchUnfold = true, "auto"
		bags:Update()
		Check(Found(bags), "the list unfolds by itself where there is nothing")
		window:Search("bread") Wait()
		Check(More() and not Found(bags), "but not if there is something here")
		window:Search("ruby") Wait()
		ui.Click(more)
		Check(not Found(bags), "it can be folded")
		settings.searchElsewhere = false
		bags:Update()
		Check(not More() and not Found(bags) and Dark() ~= "", "turned off only the window is searched")
		settings.searchElsewhere, settings.searchUnfold = true, "click"
		-- Where an item is can be read in full, with the longest names and every size of the font.
		local LONG = "Abcdefghijkl - Conquest of the Horde"
		storage:Save(LONG, "bank", {[RUBY] = 12345}, 6) storage:GetRecord(LONG).bankSeen = 5
		storage:Save("Abcdefghijkl - Realm", "bags", {[BREAD] = 1})
		storage:Tell()
		bags.unfolded = true
		for size = 8, 20 do
			settings.fontSize = size
			bags:Update()
			local _, lines = Found(bags)
			local line = lines[1]
			Check(line.where:GetText() == LONG .. ", Bank" and line.where:GetUnboundedStringWidth() <= line.where:GetRight() - line.where:GetLeft(), "font size " .. size .. ": it says where: " .. line.where:GetText())
			Check(line.where:GetTop() <= line.name:GetBottom() and line.where:GetBottom() >= line:GetBottom() and line.name:GetTop() <= line:GetTop() and line.name:GetRight() <= line.count:GetLeft(), "below the name, in its row")
			Check(lines[2]:GetTop() == line:GetBottom(), "one row below the other")
		end
		storage:Forget(LONG) storage:Forget("Abcdefghijkl - Realm")
		settings.fontSize, bags.unfolded = 12, nil
		-- The narrowest window: the number alone, and nothing on anything else.
		settings.columns, settings.size, settings.space = 6, 24, 2
		window:Search("bread")
		bags:Update() Wait()
		more, text = More()
		Check(text == "+7" and more:GetRight() <= window.frame:GetRight() and (not window.money:IsVisible() or more:GetRight() <= window.money:GetLeft()), "a narrow window: " .. text)
		window:Search("") Wait()
		Check(window.money:IsVisible() and not More(), "the money is back")
		settings.columns, settings.size, settings.space = 8, 36, 5
		bags:Update()

		-- It follows, and closes.
		window.choice.options.onChange(OWN)
		window:Search("bread") Wait()
		client.bags[0][2] = {id = BREAD, count = 5}
		ui.Fire("BAG_UPDATE", 0) client.Wait()
		Check(select(2, More()) == "+6 elsewhere", "it follows what changes: " .. select(2, More()))
		env.CloseAllBags() Next()
		Check(not bags.open and window.search == "" and not Found(bags), "closed, nothing is left of the search")

		-- The command.
		Slash("items")
		Check(bags.open and bags:IsOwn() and Real() > 0 and ui.Focus() == window.input.box, "the command opens the window, ready to type")
		ui.Type("ore")
		Check(window.search == "ore", "and one can type")
		window.input:ClearFocus()
		ui.Escape() Next()
		Check(not window.frame:IsVisible() and not bags.open, "Escape closes it")
		Slash("items Iron helm")
		client.Wait(1)
		Check(window.input:GetText() == "Iron helm" and Found(bags) == "Iron Helm 1 Player - Elsewhere, Bank; Iron Helm 1 Player - Realm, Bags", "with a text it searches, and the list is there: " .. tostring(Found(bags)))
		env.ToggleAllBags() Next()
		Check(not bags.open, "the key closes that too")
		env.ToggleAllBags() Next()
		Check(bags.open and not Found(bags) and not bags.unfolded, "and opens a window without it")
		Slash("items nowhere") Wait()
		Check(Found(bags) == "" and window.list.empty:GetText() == "Nothing found.", "nothing found is said to whoever asked for the list")
		Slash("items Iron helm") Wait()
		window.choice.options.onChange(OWN)
		window.places.onSelect("bags")
		storage:Forget(OWN)
		Check(bags:IsOwn() and storage:GetName(TWIN) == "Player" and Real() > 0 and window.title:GetText() == "Bags" and Shown(bags):find("Bread", 1, true), "forgotten while it is shown, the own bags are there")
		window.places.onSelect("bank")
		storage:SetEnabled(false)
		Check(bags.open and bags:IsOwn() and not window.choice.frame:IsVisible() and not window.places.frame:IsVisible() and not More() and not Found(bags) and window.strip == 0,
			"without the module the window has the own bags, and no line")
		env.CloseAllBags() Next()
		Slash("items")
		Check(not bags.open and game.printed[#game.printed]:find("turned off", 1, true), "and the command says why it does not open")
		env.ToggleAllBags() Next()
		Check(bags.open and window.strip == 0 and height > window.frame:GetHeight(), "the bags are as they were before there was anything else")
		storage:SetEnabled(true)
		Check(window.choice.frame:IsVisible() and window.strip > 0, "on again while they are open")
		client.Wait()
		storage:ForgetAll()
		Check(Texts(window.choice.items()) == "Player, Warband bank", "everything is forgotten")
		Check(client.Lines({id = RUBY}) == "In the warband bank | 9", "what the game counts stays")
		client.Wait()
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	end

	-- ################################################################################################################
	-- ##### Without the Bags of LUIm #################################################################################
	-- ################################################################################################################
	for _, reason in ipairs({"another addon", "turned off"}) do
		local game, client, storage = Start({forever = forever, savedVariables = LuaCopy(saved), realm = "Elsewhere", others = reason == "another addon"})
		local env, ui, bags = game.env, game.ui, game.LUIm:GetModule("Bags")
		if reason == "turned off" then bags:SetEnabled(false) end
		client.Wait()
		Check(not bags.taken, reason .. ": the bags of the game are not LUIm's")
		local made, reads = #client.buttons, client.reads
		env.ToggleAllBags() ui.Update(0)
		Check(not bags.open, "the key opens the other ones")
		env.ToggleAllBags() ui.Update(0)
		ui.combat = true
		env.SlashCmdList.LUIM("items") ui.Update(0)
		local window = bags.window
		Check(bags.open and window.frame:IsVisible() and Shown(bags) == "Bread x7, Copper Ore x20" and window.status:GetText():find("^as of day"), "the command opens the window with the remembered bags: " .. Shown(bags))
		ui.combat = false
		for _, button in ipairs(client.buttons) do Check(not button:IsVisible(), "no button of the game") end
		Check(#client.buttons == made and not window.tools[3]:IsVisible(), "none is made, and nothing can be tidied")
		ui.Fire("BAG_UPDATE", 0) ui.Fire("ITEM_LOCK_CHANGED", 0, 1) ui.Fire("BAG_UPDATE_COOLDOWN") ui.Update(0)
		Check(client.reads == reads, "it does not read the bags")
		window.choice.options.onChange(OWN)
		window.places.onSelect("bank")
		Check(Shown(bags) == "Zweihänder", "the other places are there")
		window:Search("ruby") client.Wait(2)
		bags.unfolded = true
		bags:CountElsewhere()
		Check(Found(bags) == "Ruby 1 Player - Realm, Bags; Ruby 9 Warband bank", "and the search: " .. Found(bags))
		game.LUIm.callbacks:Fire("ColorsChanged")
		bags.db.profile.size = 40
		game.LUIm.db:SetProfile("Other")
		Check(bags.GetButton(window.sections[1].items[1]):GetWidth() == 36, "it follows another profile")
		game.LUIm.db:SetProfile("Default")
		ui.Click(window.tools[1])
		Check(not bags.open and not window.frame:IsVisible(), "the X closes it")
		env.SlashCmdList.LUIM("items") ui.Update(0)
		Check(#client.buttons == made, "out of a fight no button of the game is made either")
		window.input:ClearFocus()
		ui.Escape()
		Check(not bags.open, "and Escape")
		env.SlashCmdList.LUIM("items") ui.Update(0)
		storage:SetEnabled(false)
		Check(not bags.open, "it closes with the module: there is nothing left to show")
		storage:SetEnabled(true)
		env.SlashCmdList.LUIM("items") ui.Update(0)
		client.addons.BetterBags = nil
		if reason == "turned off" then bags:SetEnabled(true) else bags:UpdateGame() end
		ui.Update(0) ui.Update(0)
		Check(bags.taken and not bags.open, "LUIm's bags come on: it closes")
		env.ToggleAllBags() ui.Update(0)
		Check(bags:IsOwn() and bags.GetButton(bags:GetPlace(0, 1)):IsVisible(), "and opens with the real ones")
		ui.Click(bags.GetButton(bags:GetPlace(0, 1)))
		Check(client.used[#client.used] == "0:1", "that can be used")
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	end

	-- ################################################################################################################
	-- ##### Damaged ##################################################################################################
	-- ################################################################################################################
	for _, damage in ipairs({"text", 5, {characters = "text", account = 7}, {characters = {[5] = {}, [OWN] = "text", ["A - B"] = {bags = 5, worn = {[BREAD] = "many", [ORE] = -3, x = 4, [RUBY] = 0 / 0, [HELM] = 1},
		bank = {x = {}, [6] = 4, [7] = {[BREAD] = 2}}, class = {}, money = "all", seen = {}, bankSeen = "yesterday"}, NoRealm = {bags = {["item:4:1"] = 1}}}, account = {bank = "x", money = {}}, old = true}}) do
		local game, client, storage = Start({forever = forever, savedVariables = {namespaces = {Storage = {global = damage}}}})
		client.Wait()
		Check(Write(storage:GetContents(OWN, "bags")) == "4x7 6x20", "a damaged file: what can be read again is there")
		if type(damage) == "table" and damage.old then
			Check(storage:GetRecord("A - B").worn == nil and storage:GetCounts(HELM) == nil and storage:GetContents("A - B", "bags") == nil and Write(storage:GetContents("A - B", "bank")) == "4x2", "what is whole is kept, except for what is worn")
			Check(client.Lines({id = BREAD}):find("A | 2", 1, true) and client.Lines({id = BREAD}):find("NoRealm | 1", 1, true), "and counted: " .. client.Lines({id = BREAD}))
		end
		local bags = game.LUIm:GetModule("Bags")
		bags:Find() bags:ShowPlace("NoRealm", "bank") bags:Find("bread") client.Wait(3)
		game.LUIm.Options:Toggle()
		Check(game.LUIm.Options.window:OpenPage("module:Storage"), "the page opens")
		game.ui.Fire("PLAYER_LOGOUT")
		Check(type(game.env.LUImDB.namespaces.Storage.global) == "table" and game.env.LUImDB.namespaces.Storage.global.characters[OWN], "and is saved")
		Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
	end

	-- ################################################################################################################
	-- ##### Thousands ################################################################################################
	-- ################################################################################################################
	do
		local characters, FIRST, KINDS = {}, 1000, 4000
		for id = FIRST, FIRST + KINDS - 1 do Bags.ITEMS[id] = {"Thing " .. id, 7, 0, "", 1, 1, 1} end
		for i = 1, 10 do
			local bank = {}
			for id = FIRST + i * 300, FIRST + i * 300 + 900 do bank[id] = 1 end
			characters["Hoarder" .. i .. " - Realm"] = {class = "MAGE", seen = 5, bags = {}, bank = {[6] = bank}, bankSeen = 5}
		end
		local game, client, storage = Start({forever = forever, savedVariables = {namespaces = {Storage = {global = {characters = characters}}}}})
		local clock, most = os.clock, 0
		local function Measure(func, ...)
			local before = clock()
			func(...)
			most = math.max(most, clock() - before)
		end
		client.Wait()
		client.unloaded[2000], client.unloaded[2001] = true, true
		local described, ask = 0, game.env.C_Item.GetItemInfo
		game.env.C_Item.GetItemInfo = function(...) described = described + 1 return ask(...) end
		local bags = game.LUIm:GetModule("Bags")
		client.reads = 0
		game.env.ToggleAllBags() game.ui.Update(0)
		Check(described < 10 and client.reads < 20, "the bags open without a look at all of it: " .. described)
		client.reads = 0
		bags:Find("t")
		local window = bags.window
		local pieces, largest = 0, 0
		while window.list.empty:GetText():find("being read", 1, true) do
			described = 0
			game.ui.Update(0)
			pieces, largest = pieces + 1, math.max(largest, described)
			assert(pieces < 100, "it does not end")
		end
		Check(pieces > 10 and largest <= 250, "the names are asked for in pieces: " .. pieces .. " of " .. largest)
		described = 0
		Check(client.reads == 0, "no bag is read for it")
		for _, text in ipairs({"t", "th", "thing", "thing 20", "thing 2000", "nothing"}) do
			Measure(function() window:Search(text) bags:CountElsewhere() end)
		end
		Check(described == 0, "typing asks the game for nothing")
		Check(most < 0.25, "and does not take long: " .. most)
		local counted, Count = 0, bags.DrawElsewhere
		client.Wait(1)
		bags.DrawElsewhere = function(...) counted = counted + 1 return Count(...) end
		for _, text in ipairs({"t", "th", "thi", "thin", "thing"}) do window:Search(text) game.ui.Update(0.1) end
		Check(counted == 0, "nothing is counted while the player types")
		client.Wait(1)
		Check(counted == 1, "but once after the last letter: " .. counted)
		bags.DrawElsewhere = nil
		bags.DrawElsewhere = Count
		local _, rows = Found(bags)
		Check(#rows == 100 and window.list.status:GetText():find("^100 of %d+$"), "only so many rows are made: " .. #rows)
		Check(rows[1]:GetHeight() == 36 and rows[1]:GetRight() <= window.list.scroll.bar:GetLeft() and window.list:GetHeight() < 410, "beside the bar")
		window.list.scroll:ScrollTo(1500)
		storage:Tell()
		Check(window.list.scroll:GetOffset() == 1500 and #select(2, Found(bags)) == 100, "the list stays where it is when something changes: " .. window.list.scroll:GetOffset())
		window:Search("thing 2000") client.Wait(1)
		Check(Found(bags) == "" and client.asked[2000], "a name that is not there yet")
		client.unloaded = {}
		client.reads = 0
		game.ui.Fire("GET_ITEM_INFO_RECEIVED", 2000, true) client.Wait(1)
		Check(Found(bags):find("^Thing 2000 1 Hoarder1") and client.reads == 0, "comes later, and no bag is read for it: " .. Found(bags))
		game.env.CloseAllBags() game.ui.Update(0)
		game.ui.Fire("GET_ITEM_INFO_RECEIVED", 2001, true)
		bags:Find("thing 2001") client.Wait(1)
		Check(Found(bags):find("^Thing 2001 1 Hoarder1"), "also one that came while the window was closed: " .. Found(bags))
		-- A bank with a thousand kinds is scrolled, and the window stays on the screen.
		bags:ShowPlace("Hoarder1 - Realm", "bank")
		Check(window.scroll and window.scroll:GetRange() > 1000 and window.frame:GetHeight() <= game.env.UIParent:GetHeight() and window.frame:GetTop() <= game.env.UIParent:GetHeight() + 0.01, "a large bank is scrolled")
		bags:ShowPlace("Hoarder1 - Realm", "bank", FIRST + 1200)
		Check(window.scroll:GetOffset() > 0 and window.spot:IsVisible() and window.spot:GetTop() <= window.view:GetTop() and window.spot:GetBottom() >= window.view:GetBottom(), "to the item that was chosen")
		described = 0
		client.Lines({id = 2000})
		Check(described == 0, "a tooltip looks at one item")
		Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
		for id = FIRST, FIRST + KINDS - 1 do Bags.ITEMS[id] = nil end
	end

	-- ################################################################################################################
	-- ##### Without a Warband ########################################################################################
	-- ################################################################################################################
	-- As it is in Forever: the kind of bank exists in the lists of the client, but there is none. An empty one may be saved from an earlier version.
	if forever then
		local game, client, storage = Start({forever = true, warband = false, savedVariables = {namespaces = {Storage = {global = {account = {bankSeen = 5, bank = {}}, characters = {}}}}}})
		client.Buy(CHARACTER, 6, {{id = SWORD}})
		client.Open() client.Wait(3) client.Close() client.Wait(1)
		Check(storage:GetRecord("account").bankSeen == 5 and next(storage:GetRecord("account").bank) == nil, "nothing is read for it")
		local bags = game.LUIm:GetModule("Bags")
		bags:Find()
		Check(Texts(bags.window.choice.items()) == "Player", "nobody chooses it: " .. Texts(bags.window.choice.items()))
		client.counts[RUBY] = {1, 0, 9}
		Check(client.Lines({id = RUBY}) == "Carried | 1", "no line in the tooltip: " .. client.Lines({id = RUBY}))
		local function Collect(value, found, done)
			if type(value) == "string" then found[#found + 1] = value
			elseif type(value) == "table" and not done[value] then
				done[value] = true
				for key, part in pairs(value) do
					if type(part) == "function" and (key == "name" or key == "text" or key == "desc" or key == "confirm" or key == "hidden") then part = part() end
					Collect(part, found, done)
				end
			end
			return found
		end
		local texts = table.concat(Collect({storage:CreateSections(), bags:CreateSections()}, {}, {}), " "):lower()
		Check(texts:find("forget everything", 1, true) and not texts:find("warband", 1, true), "the page does not say the word")
		Check(#game.ui.errors == 0, "no errors: " .. tostring(game.ui.errors[1]))
	else
		-- Retail has one, also where the client says no because there is no banker.
		local game, _, storage = Start({forever = false, warband = false})
		game.LUIm:GetModule("Bags"):Find()
		Check(Texts(game.LUIm:GetModule("Bags").window.choice.items()) == "Player, Warband bank" and game.LUIm:GetModule("Bank"):HasWarbandBank(), "Retail always offers it")
	end

	-- ################################################################################################################
	-- ##### Settings #################################################################################################
	-- ################################################################################################################
	do
		local game, client, storage = Start({forever = forever, savedVariables = {namespaces = {Storage = {global = {characters = {["Anna - Realm"] = {seen = 5, class = "MAGE", bags = {[BREAD] = 1}}}}}}}})
		local ui, LUIm = game.ui, game.LUIm
		client.Wait()
		LUIm.Options:Toggle()
		local window = LUIm.Options.window
		window:OpenPage("module:Storage")
		ui.Update(1)
		local function Rows()
			local rows = {}
			for _, block in ipairs(window.pages.view.blocks) do
				for _, entry in ipairs(block.entries) do
					if entry.row and entry.row.buttons and entry.row.buttons[1].label:GetText() == "Forget" and entry.row.frame:IsVisible() then rows[#rows + 1] = entry.row end
				end
			end
			return rows
		end
		local function Press(text)
			for _, button in ipairs(LUIm.UI.Dialog.buttons) do
				if button.frame:IsShown() and button.label:GetText() == text then ui.Click(button.frame) ui.Update(1) return end
			end
			error("no button " .. text)
		end
		Check(#Rows() == 2 and Rows()[2].nameText:find("Anna - Realm  |cff999999day 5, bank: never|r", 1, true), "the known characters with their dates: " .. #Rows())
		ui.Click(Rows()[2].buttons[1].frame) ui.Update(1)
		Check(storage:GetRecord("Anna - Realm"), "forgetting asks first")
		Press("OK")
		Check(not storage:GetRecord("Anna - Realm") and #Rows() == 1, "and then it is gone, on the page too")
		local all
		for _, section in ipairs(storage:CreateSections()) do
			for _, row in ipairs(section.rows) do
				if row.kind == "slider" then
					row.set(row.min) row.set(row.max)
				elseif row.kind == "toggle" then
					row.set(not row.get()) row.set(not row.get())
				elseif row.kind == "dropdown" then
					for _, item in ipairs(type(row.items) == "function" and row.items() or row.items) do row.set(item.value) end
				elseif row.kind == "buttons" and row.buttons[1].text == "Forget All" then
					all = row.buttons[1]
				end
			end
		end
		Check(all and all.confirm, "forgetting everybody asks as well")
		all.onClick()
		Check(#storage:GetCharacters() == 0, "nobody is known")
		client.Wait()
		Check(#storage:GetCharacters() == 1, "but the character in play soon is again")

		storage:OpenRecord("account")
		client.Buy(ACCOUNT, 15, {{id = RUBY}})
		client.Open() client.Wait(3) client.Close() client.Wait(1)
		Check(#Rows() == 2, "the bank of the warband can be forgotten as soon as it is known: " .. #Rows())

		-- The line with the character and the places in every width, from as small as it can be: beside each other if there is room, and nothing on anything else.
		local bags = LUIm:GetModule("Bags")
		bags:Find()
		local profile, item, lines = bags.db.profile, bags.window, {}
		local function Apart(a, b, why)
			Check(a:GetRight() <= b:GetLeft() + 0.01 or b:GetRight() <= a:GetLeft() + 0.01 or a:GetBottom() >= b:GetTop() - 0.01 or b:GetBottom() >= a:GetTop() - 0.01, why)
		end
		for _, size in ipairs({24, 36, 48, 56}) do
			for columns = 6, 24, 3 do
				profile.columns, profile.size, profile.space = columns, size, 2
				for _, owner in ipairs({storage:GetOwn(), "account"}) do
					for _, place in ipairs(owner == "account" and {"bank"} or {"bags", "bank"}) do
						bags:Update()
						bags:ShowPlace(owner, place)
						local why = columns .. " of " .. size .. ", " .. owner .. " " .. place
						local parts = {item.choice.frame}
						for _, tool in ipairs(item.tools) do if tool:IsVisible() then parts[#parts + 1] = tool end end
						for i = 1, #item.places.tabs do parts[#parts + 1] = item.places.buttons[i].label end
						if item.title:IsVisible() then parts[#parts + 1] = item.title end
						if item.status:IsVisible() and item.status:GetText() ~= "" then parts[#parts + 1] = item.status end
						Check(item.places:GetNaturalWidth() <= item.places.frame:GetWidth() + 0.01, why .. ": no place is cut off: " .. item.places:GetNaturalWidth() .. " " .. item.places.frame:GetWidth())
						for i, part in ipairs(parts) do
							Check(part:GetLeft() >= item.frame:GetLeft() + 9 and part:GetRight() <= item.frame:GetRight() - 9 and part:GetTop() <= item.frame:GetTop(), why .. ": in the window")
							Check(part:GetBottom() >= item.view:GetTop() - 0.01, why .. ": above the items")
							for other = i + 1, #parts do Apart(part, parts[other], why .. ": nothing on anything else") end
						end
						local count = item.places.frame:GetTop() > item.choice.frame:GetBottom() and 1 or 2
						lines[count], lines[columns .. "/" .. size] = true, lines[columns .. "/" .. size] or count
						Check(lines[columns .. "/" .. size] == count, why .. ": nothing jumps when the character changes")
						Check(item.view:GetTop() >= item.frame:GetTop() - (count == 1 and 80 or 110), why .. ": no empty line")
					end
				end
			end
		end
		Check(lines[1] and lines[2], "both forms were there")
		item.seen = "as of today"
		ui.Enter(item.choice.frame)
		Check(table.concat(game.env.GameTooltip.lines, ";") == "as of today", "the time is in the tooltip of the menu too")
		ui.Leave(item.choice.frame)

		-- The settings of the search do what they say, also while the window is closed.
		local found = false
		for _, open in ipairs({true, false}) do
			if not open then bags:Close() ui.Update(0) end
			for _, section in ipairs(bags:CreateSections()) do
				if section.title == "Search elsewhere" then
					Check(section.note() ~= "off", "it is on")
					found = true
					for _, row in ipairs(section.rows) do
						Check(not row.disabled(), row.name .. " can be set")
						for _, choice in ipairs(row.items or {{value = false}, {value = true}}) do
							row.set(choice.value)
							Check(row.get() == choice.value, row.name)
						end
					end
				end
			end
		end

		Check(found, "the section is there")
		storage:SetEnabled(false)
		for _, section in ipairs(bags:CreateSections()) do
			if section.title == "Search elsewhere" then
				Check(section.fold() and section.note():find("All Items", 1, true) and section.rows[1].disabled() and section.rows[2].disabled(), "without the module it is folded and says why")
			end
		end
		storage:SetEnabled(true) ui.Update(0)

		-- Its entry on the dock is gone. Whoever had it in an arrangement keeps the rest of it.
		Check(not LUIm:GetModule("Dock").entriesById.storage, "no entry on the dock")
		Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
	end
end

-- ####################################################################################################################
-- ##### Values Nobody Planned For ####################################################################################
-- ####################################################################################################################
for _, screen in ipairs({{1920, 1080}, {1024, 768}}) do
	local bags, long = {}, "Maximilianusmaximus Vonunddazuhinterwald - Sehrlangerrealmname"
	for id = 1, 12 do bags[id] = id * 1000 end
	local characters = {}
	for i = 1, 8 do characters[long .. i] = {seen = 5, class = "MAGE", money = 1234567890, bags = LuaCopy(bags), bank = {[3] = LuaCopy(bags)}, bankSeen = 5} end
	local game, client, storage = Start({forever = true, width = screen[1], height = screen[2], savedVariables = {namespaces = {Storage = {global = {characters = characters}}}},
		prepare = function(client) for slot = 1, 60 do client.bags[0][slot] = {id = slot % 12 + 1, count = 200} end client.bags[0].size = 60 client.money = 1234567890 end})
	local ui, module, settings = game.ui, game.LUIm:GetModule("Bags"), nil
	settings = module.db.profile
	dofile("tests/fixtures/sweep.lua")(ui, Check, storage:CreateSections(), function() return {} end, function(why)
		Check(type(client.Lines({id = BREAD})) == "string", why)
	end)
	Check(#ui.errors == 0, "the tooltip: " .. tostring(ui.errors[1]))
	module:Find("a")
	client.Wait(3)
	local window = module.window
	for _, columns in ipairs({6, 24}) do
		for _, size in ipairs({24, 56}) do
			for _, fontSize in ipairs({8, 20}) do
				for _, own in ipairs({true, false}) do
					local why = ("%d icons of %d, font %d, %s"):format(columns, size, fontSize, own and "own" or "another")
					settings.columns, settings.size, settings.space, settings.fontSize = columns, size, size == 24 and 2 or 16, fontSize
					settings.free = "all"
					module:ShowPlace(own and OWN or long .. 7, "bags")
					module.unfolded = true
					module:Update()
					Bags.CheckLayout(Check, game, window, why)
					local more = Found(module)
					Check(more ~= nil, why .. ": something is found elsewhere")
					local list = window.list
					if list and list:IsShown() then Check(list:GetHeight() * window.scale <= game.env.UIParent:GetHeight(), why .. ": the list is not higher than the screen") end
					for _, child in ipairs({window.frame:GetChildren()}) do
						if child.text and not child.info and child:IsVisible() and (child.text:GetText() or ""):find("^%+") then
							Check(child:GetLeft() >= window.input.frame:GetRight() and child:GetRight() <= window.frame:GetRight(), why .. ": the number is in the window")
							if window.money:IsShown() then Check(child:GetRight() <= window.money:GetLeft(), why .. ": and not on the money") end
						end
					end
				end
			end
		end
	end
	Check(#ui.errors == 0, "no errors: " .. tostring(ui.errors[1]))
end

print("Storage checks passed: " .. passed)
