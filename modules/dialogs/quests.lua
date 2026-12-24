--- What is on the pages of a quest: a new one, one that still needs something, and the reward.
---
--- What a quest gives or needs may not be loaded when its page comes. Then the page is read again when the client says so.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L
local Bags = LUIm:GetModule("Bags") ---@type LUImBags
local Dialogs = LUIm:GetModule("Dialogs") ---@type LUImDialogs

local ipairs, issecretvalue, select, table, tostring, type = ipairs, issecretvalue, select, table, tostring, type

---@class LUImDialogItem
---@field kind "choice"|"reward"|"required" @ as the client names the lists
---@field index number @ in that list
---@field object "item"|"currency"|"spell"|"other" @ other: money, experience and the like, without a tooltip
---@field name string
---@field icon string|number|nil
---@field quality number?
---@field count number?
---@field have number? @ of something the quest needs
---@field usable boolean
---@field id number?
---@field link string?
---@field number number? @ the key for it
---@field offered boolean? @ one of several the player chooses from now
---@field chosen boolean?
---@field best boolean? @ the most valuable one
---@field onClick function?

-- Some of these are not in every client.
local function Ask(owner, name, ...)
	local func = owner and owner[name]
	if type(func) == "function" then return func(...) end
end

-- A number of the client that may be missing.
local function Number(value) return type(value) == "number" and not issecretvalue(value) and value or 0 end

-- ####################################################################################################################
-- ##### Items ########################################################################################################
-- ####################################################################################################################

local function ReadItem(page, kind, index)
	local name, icon, count, quality, usable, id = _G.GetQuestItemInfo(kind, index)
	if id and (name == nil or name == "") then
		page.missing[id] = true
		Ask(_G.C_Item, "RequestLoadItemDataByID", id)
	end
	return {kind = kind, index = index, object = "item", name = name or "", icon = icon, count = count, quality = quality, usable = usable ~= false, id = id,
		link = _G.GetQuestItemLink(kind, index)}
end

local function ReadCurrency(kind, index, info)
	if not info then return end
	return {kind = kind, index = index, object = "currency", name = info.name, icon = info.texture, count = info.totalRewardAmount or info.requiredAmount,
		quality = info.quality, usable = true, id = info.currencyID}
end

local CURRENCY = 1 -- what GetQuestItemInfoLootType says then

local function ReadChoices(page)
	local list = {}
	for i = 1, _G.GetNumQuestChoices() do
		local isCurrency = Ask(_G, "GetQuestItemInfoLootType", "choice", i) == CURRENCY
		list[#list + 1] = isCurrency and ReadCurrency("choice", i, Ask(_G.C_QuestOffer, "GetQuestRewardCurrencyInfo", "choice", i)) or ReadItem(page, "choice", i)
	end
	return list
end

local ON_PICKUP, FOR_QUEST = 1, 4 -- how an item binds; it cannot be sold in the auction house then

-- What all of it is worth, or nothing while that is not known.
local function GetValue(item)
	if item.object ~= "item" or not item.link then return end
	local bind = select(14, _G.C_Item.GetItemInfo(item.link))
	local info = {link = item.link, id = item.id, count = item.count, bound = bind == ON_PICKUP or bind == FOR_QUEST}
	Bags:DescribeItem(info)
	if not info.loaded then return end
	return (Bags:GetPrice(info) or 0) * Number(item.count)
end

-- Only when all of them are known, and there is one: a wrong mark would be worse than none.
local function MarkBest(page, items)
	local best, most
	for _, item in ipairs(items) do
		local value = GetValue(item)
		if not value then
			if item.id and item.object == "item" then page.missing[item.id] = true end
			return
		end
		if not most or value > most then
			best, most = item, value
		elseif value == most then
			best = nil
		end
	end
	if best then best.best = true end
end

-- ####################################################################################################################
-- ##### Rewards ######################################################################################################
-- ####################################################################################################################

local ICONS = "Interface\\Icons\\"

local function CreateOther(name, icon) return {kind = "reward", index = 0, object = "other", name = name, icon = icon, usable = true} end

---@param money number @ in copper
local function CreateMoney(money)
	return CreateOther(LUIm.WriteMoney(money), ICONS .. (money >= 10000 and "INV_Misc_Coin_01" or money >= 100 and "INV_Misc_Coin_03" or "INV_Misc_Coin_05"))
end

---@param experience number
local function CreateExperience(experience) return CreateOther(L["%s experience"]:format(LUIm.WriteNumber(experience)), ICONS .. "XP_Icon") end

-- What is no item but has a picture: money, experience, honor and skill points.
local function ReadOthers()
	local list = {}
	local money, experience, honor = Number(_G.GetRewardMoney()), Number(_G.GetRewardXP()), Number(Ask(_G, "GetRewardHonor"))
	if money > 0 then list[1] = CreateMoney(money) end
	if experience > 0 then list[#list + 1] = CreateExperience(experience) end
	if honor > 0 then
		local side = _G.UnitFactionGroup("player") == "Horde" and "Horde" or "Alliance"
		list[#list + 1] = CreateOther(L["%s honor"]:format(LUIm.WriteNumber(honor)), ICONS .. "PVPCurrency-Honor-" .. side)
	end
	local skill, icon, points = Ask(_G, "GetRewardSkillPoints")
	if Number(points) > 0 then list[#list + 1] = CreateOther(L["%s skill points"]:format(points) .. (skill and " (" .. skill .. ")" or ""), icon) end
	return list
end

-- And what has none, in one line.
local function WriteOthers()
	local list = {}
	local power = Number((Ask(_G, "GetRewardArtifactXP")))
	if power > 0 then list[1] = L["%s artifact power"]:format(LUIm.WriteNumber(power)) end
	local title = Ask(_G, "GetRewardTitle")
	if type(title) == "string" and title ~= "" then list[#list + 1] = L["Title: %s"]:format(title) end
	for _, faction in ipairs(Ask(_G.C_QuestOffer, "GetQuestOfferMajorFactionReputationRewards") or {}) do
		local data = Ask(_G.C_MajorFactions, "GetMajorFactionData", faction.factionID)
		if data then list[#list + 1] = L["%s reputation with %s"]:format(tostring(faction.rewardAmount), data.name) end
	end
	return table.concat(list, "   ")
end

local function ReadSpells(quest)
	local list = {}
	for i, id in ipairs(Ask(_G.C_QuestInfoSystem, "GetQuestRewardSpells", quest) or {}) do
		local info = id > 0 and Ask(_G.C_QuestInfoSystem, "GetQuestRewardSpellInfo", quest, id)
		if info and info.texture then list[#list + 1] = {kind = "reward", index = i, object = "spell", name = info.name, icon = info.texture, usable = true, id = id} end
	end
	return list
end

---@param page LUImDialogPage
---@param visit LUImDialogVisit
---@param chooses boolean @ the player can choose now
local function AddRewards(page, visit, chooses)
	local quest = _G.GetQuestID()
	if not chooses and Ask(_G.C_QuestLog, "ShouldShowQuestRewards", quest) == false then return end
	local choices, fixed = ReadChoices(page), {}
	for i = 1, _G.GetNumQuestRewards() do fixed[i] = ReadItem(page, "reward", i) end
	for i, info in ipairs(Ask(_G.C_QuestInfoSystem, "GetQuestRewardCurrencies", quest) or {}) do fixed[#fixed + 1] = ReadCurrency("reward", i, info) end
	for _, list in ipairs({ReadSpells(quest), ReadOthers()}) do
		for _, item in ipairs(list) do fixed[#fixed + 1] = item end
	end
	local others = WriteOthers()

	if #choices + #fixed == 0 and others == "" then return end
	page:BeginRewards()
	if #choices > 1 then
		page:AddText(chooses and L["Choose your reward"] or L["One of these rewards"], "reward")
		if Dialogs.db.profile.value then MarkBest(page, choices) end
		for i, item in ipairs(choices) do
			item.offered, item.chosen = chooses, chooses and visit.chosen == i
			if chooses then
				item.onClick = function()
					if not Dialogs:IsCurrent(visit) then return end
					visit.chosen = i
					LUIm.PlaySound("IG_MAINMENU_OPTION_CHECKBOX_ON")
					Dialogs:Refresh()
				end
				item.number = page:AddTarget(item.onClick)
			end
		end
		page:AddItems(choices)
	elseif choices[1] then
		table.insert(fixed, 1, choices[1])
	end
	if #fixed > 0 or others ~= "" then page:AddText(#choices > 1 and L["You also get"] or L["Rewards"], "reward") end
	page:AddItems(fixed)
	page:AddText(others)
end

-- ####################################################################################################################
-- ##### New Quest ####################################################################################################
-- ####################################################################################################################

local function CreateDecline(text)
	return {text = text, onClick = function()
		LUIm.PlaySound("IG_QUEST_CANCEL")
		Dialogs:Leave()
	end}
end

function Dialogs.builders:detail(visit)
	local page = Dialogs.CreatePage(true)
	page.title = _G.GetTitleText()
	page:AddText(_G.GetQuestText())
	local objective = _G.GetObjectiveText()
	if issecretvalue(objective) or objective and objective ~= "" then page:AddText(_G.QUEST_OBJECTIVES or L["Objectives"], "head") end
	page:AddText(objective)
	local group, money = Number(Ask(_G, "GetSuggestedGroupSize")), Number(Ask(_G.C_QuestLog, "GetRequiredMoney"))
	if group > 0 then page:AddText(L["Suggested number of players: %d"]:format(group), "soft") end
	if money > 0 then page:AddText(L["Needs %s"]:format(LUIm.WriteMoney(money)), money > Number(_G.GetMoney()) and "warning" or "soft") end
	AddRewards(page, visit, false)

	local function Accept()
		-- What the game has accepted already only wants to be seen.
		if visit.auto and type(_G.AcknowledgeAutoAcceptQuest) == "function" then _G.AcknowledgeAutoAcceptQuest() else _G.AcceptQuest() end
	end
	page.main = {text = _G.ACCEPT or L["Accept"], enabled = true, onClick = function()
		if not self:IsCurrent(visit) then return end
		if not _G.QuestFlagsPVP() then return Accept() end
		self:Ask(visit, L["Accept a quest for PvP?"], L["With this quest other players can attack you."], page.main.text, Accept)
	end}
	if not visit.auto then page.other = CreateDecline(_G.DECLINE or L["Decline"]) end
	return page
end

-- ####################################################################################################################
-- ##### In Progress ##################################################################################################
-- ####################################################################################################################

function Dialogs.builders:progress(visit)
	local page = Dialogs.CreatePage(true)
	page.title = _G.GetTitleText()
	page:AddText(_G.GetProgressText())
	local needed = {}
	if not Ask(_G.C_QuestOffer, "GetHideRequiredItems") then
		for i = 1, _G.GetNumQuestItems() do
			if Number(Ask(_G, "IsQuestItemHidden", i)) == 0 then
				local item = ReadItem(page, "required", i)
				if item.id then item.have = _G.C_Item.GetItemCount(item.id) end
				needed[#needed + 1] = item
			end
		end
	end
	for i = 1, Number(Ask(_G, "GetNumQuestCurrencies")) do needed[#needed + 1] = ReadCurrency("required", i, Ask(_G.C_QuestOffer, "GetQuestRequiredCurrencyInfo", i)) end
	local money = Number(_G.GetQuestMoneyToGet())
	if #needed > 0 or money > 0 then page:AddText(L["Needed"], "head") end
	page:AddItems(needed)
	if money > 0 then page:AddText(LUIm.WriteMoney(money), money > Number(_G.GetMoney()) and "warning" or nil) end

	page.main = {text = _G.CONTINUE or L["Continue"], enabled = _G.IsQuestCompletable() == true, onClick = function()
		if self:IsCurrent(visit) then _G.CompleteQuest() end
	end}
	page.other = CreateDecline(_G.CANCEL or L["Cancel"])
	return page
end

-- ####################################################################################################################
-- ##### Reward #######################################################################################################
-- ####################################################################################################################

function Dialogs.builders:reward(visit)
	local page = Dialogs.CreatePage(true)
	page.title = _G.GetTitleText()
	page:AddText(_G.GetRewardText())
	-- A single one is no choice.
	local count = _G.GetNumQuestChoices()
	if count == 1 then visit.chosen = 1 end
	AddRewards(page, visit, true)

	local function Complete() _G.GetQuestReward(visit.chosen or 0) end
	page.main = {text = _G.COMPLETE_QUEST or L["Complete"], enabled = count == 0 or visit.chosen ~= nil, onClick = function()
		if not self:IsCurrent(visit) or count > 0 and not visit.chosen then return end
		local money = Number(_G.GetQuestMoneyToGet())
		if money == 0 then return Complete() end
		self:Ask(visit, L["Pay for this quest?"], L["Completing it costs %s."]:format(LUIm.WriteMoney(money)), L["Pay"], Complete)
	end}
	page.other = CreateDecline(_G.CANCEL or L["Cancel"])
	return page
end

-- ####################################################################################################################
-- ##### Example ######################################################################################################
-- ####################################################################################################################

local EXAMPLE_ICONS = {"Interface\\Icons\\INV_Sword_27", "Interface\\Icons\\INV_Chest_Cloth_17", "Interface\\Icons\\INV_Misc_Bag_10"}

--- A page without anybody who talks, to see the settings on.
function Dialogs.builders:example(visit)
	local page = Dialogs.CreatePage(true)
	page.title = L["An example"]
	page:AddText(L["This is how characters talk to you. The text is large and light, with space between the lines, and only the text scrolls when there is more of it. The buttons are always at the same place."])
	page:AddRow({text = L["An answer that leads to a quest"], icon = "Interface\\GossipFrame\\AvailableQuestIcon", onClick = function() end})
	page:AddRow({text = L["Another answer"], icon = 132053, onClick = function() end})
	page:BeginRewards()
	page:AddText(L["Choose your reward"], "reward")
	local items = {}
	for i, name in ipairs({L["A sword"], L["A robe"], L["A bag"]}) do
		local item = {kind = "choice", index = i, object = "none", name = name, icon = EXAMPLE_ICONS[i], quality = i, count = 1, usable = true, offered = true, chosen = visit.chosen == i,
			best = i == 2 and Dialogs.db.profile.value}
		item.onClick = function()
			visit.chosen = i
			Dialogs:Refresh()
		end
		item.number = page:AddTarget(item.onClick)
		items[i] = item
	end
	page:AddItems(items)
	page:AddText(L["You also get"], "reward")
	page:AddItems({CreateMoney(1250), CreateExperience(450)})
	page.main = {text = _G.ACCEPT or L["Accept"], enabled = visit.chosen ~= nil, onClick = function() Dialogs:Leave() end}
	page.other = {text = _G.CLOSE or L["Close"], onClick = function() Dialogs:Leave() end}
	return page
end
