--- The play button of the addon Spoken, which reads quests aloud. Spoken puts its own ones on the entries of the game's list, where they cannot be seen
--- while LUIm draws the list. Only its public functions are called, and only when it is there.

---@class LUIm
local LUIm = select(2, ...)
local Quests = LUIm:GetModule("Quests") ---@type LUImQuests

local ipairs, type = ipairs, type

local PLACE = "tracker" -- as Spoken calls the list of quests in its settings

local function GetSpoken()
	local spoken = _G.Spoken
	if type(spoken) ~= "table" then return end
	for _, name in ipairs({"Supports", "HasStory", "PlayStory", "StopStory", "IsPlayingStory"}) do
		if type(spoken[name]) ~= "function" then return end
	end
	return spoken
end

--- Whether this quest can be heard, and the player wants a button for that.
---@param entry LUImQuestEntry
---@return boolean
function Quests.HasStory(entry)
	local spoken = entry.kind == "quest" and Quests.db.profile.spoken and GetSpoken()
	if not spoken or not spoken:Supports("story:quest") then return false end
	if type(spoken.ShowsPlayButtons) == "function" and not spoken:ShowsPlayButtons(PLACE) then return false end
	return spoken:HasStory("quest", entry.id) == true
end

---@param entry LUImQuestEntry
---@return boolean
function Quests.IsPlaying(entry)
	local spoken = GetSpoken()
	return spoken ~= nil and spoken:IsPlayingStory("quest", entry.id) == true
end

---@param entry LUImQuestEntry
function Quests.TogglePlaying(entry)
	local spoken = GetSpoken()
	if not spoken then return end
	if spoken:IsPlayingStory("quest", entry.id) then spoken:StopStory("quest", entry.id) else spoken:PlayStory("quest", entry.id) end
end

local handles = {}

--- Follow what Spoken does while the module is on.
---@param listen boolean
function Quests:ListenToSpoken(listen)
	local spoken = _G.Spoken
	if type(spoken) ~= "table" or type(spoken.RegisterCallback) ~= "function" or type(spoken.UnregisterCallback) ~= "function" then return end
	if listen and #handles == 0 then
		for _, event in ipairs({"AUDIO_CHANGED", "PART_SWITCHED", "PLAY_BUTTONS_SWITCHED"}) do
			handles[#handles + 1] = spoken:RegisterCallback(event, function() self:Refresh() end)
		end
	elseif not listen then
		for i = #handles, 1, -1 do
			spoken:UnregisterCallback(handles[i])
			handles[i] = nil
		end
	end
end
