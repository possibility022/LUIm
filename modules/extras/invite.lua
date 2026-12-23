--- Whoever whispers a chosen word is invited to the group, by default only friends and members of the guild. Nobody gets an answer.
---
--- Whispers are secret in some fights and instances, and so can be whether the player leads the group: then nothing happens. C_PartyInfo.InviteUnit and
--- C_BattleNet.InviteFriend are not protected in either client. When the group would become a raid, the game itself asks the player first.

---@class LUIm
local LUIm = select(2, ...)
local Extras = LUIm:GetModule("Extras") ---@type LUImExtras
local UI = LUIm.UI

local issecretvalue, type = issecretvalue, type

local function Has(space, name) return space ~= nil and type(space[name]) == "function" end

-- A value the client may keep secret, or nil.
local function Readable(value)
	if issecretvalue(value) then return nil end
	return value
end

local function IsAsking(text)
	text = Readable(text)
	return type(text) == "string" and LUIm.HasWord(UI:Fold(text), UI:Fold(Extras.db.profile.inviteWord:trim()))
end

local function CanInvite()
	return not _G.IsInGroup() or Readable(_G.UnitIsGroupLeader("player")) == true or Readable(_G.UnitIsGroupAssistant("player")) == true
end

local function IsInOwnGroup(guid)
	return Has(_G.C_PartyInfo, "IsGUIDInGroup") and Readable(_G.C_PartyInfo.IsGUIDInGroup(guid)) == true
end

local function IsKnown(guid)
	if Has(_G.C_FriendList, "IsFriend") and Readable(_G.C_FriendList.IsFriend(guid)) then return true end
	if type(_G.IsGuildMember) == "function" and Readable(_G.IsGuildMember(guid)) then return true end
	local account = Has(_G.C_BattleNet, "GetAccountInfoByGUID") and _G.C_BattleNet.GetAccountInfoByGUID(guid)
	return account and Readable(account.isFriend) == true
end

function Extras:OnWhisper(_, text, name, _, _, _, flags, _, _, _, _, _, guid)
	if flags == "GM" or not IsAsking(text) or not CanInvite() then return end
	name, guid = Readable(name), Readable(guid)
	if type(name) ~= "string" or name == "" then return end
	local hasGuid = type(guid) == "string" and guid ~= ""
	if self.db.profile.inviteKnown and not (hasGuid and IsKnown(guid)) then return end
	if hasGuid and IsInOwnGroup(guid) then return end
	_G.C_PartyInfo.InviteUnit(name)
end

-- Only friends whisper this way. They may be in another game or in another version of this one.
function Extras:OnBattleNetWhisper(_, text, _, _, _, _, _, _, _, _, _, _, _, id)
	id = Readable(id)
	if not id or not IsAsking(text) or not CanInvite() then return end
	local account = _G.C_BattleNet.GetAccountInfoByID(id)
	local game = account and Readable(account.isFriend) and account.gameAccountInfo
	if not game or not Readable(game.isOnline) then return end
	if Readable(game.clientProgram) ~= _G.BNET_CLIENT_WOW or Readable(game.wowProjectID) ~= _G.WOW_PROJECT_ID then return end
	local guid, number = Readable(game.playerGuid), Readable(game.gameAccountID)
	if not number or guid and IsInOwnGroup(guid) then return end
	_G.C_BattleNet.InviteFriend(number)
end

Extras:AddPart(function(self)
	local on = self:IsOn("invite") and self.db.profile.inviteWord:trim() ~= ""
	if on and Has(_G.C_PartyInfo, "InviteUnit") then self:RegisterEvent("CHAT_MSG_WHISPER", "OnWhisper") else self:UnregisterEvent("CHAT_MSG_WHISPER") end
	if on and Has(_G.C_BattleNet, "InviteFriend") and Has(_G.C_BattleNet, "GetAccountInfoByID") then
		self:RegisterEvent("CHAT_MSG_BN_WHISPER", "OnBattleNetWhisper")
	else
		self:UnregisterEvent("CHAT_MSG_BN_WHISPER")
	end
end)
