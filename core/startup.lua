--- What happens when, while the game starts. The last file of core/.

---@type string
local addonName, LUIm = ...

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, name)
	if event == "PLAYER_LOGIN" then
		self:UnregisterEvent(event)
		LUIm:StartModules()
		LUIm.Call(LUIm.Installer.Start, LUIm.Installer)
	elseif name == addonName then
		self:UnregisterEvent(event)
		LUIm:OpenDatabase()
		LUIm:OpenModuleDatabases()
		LUIm.callbacks:Fire("ColorsChanged")
	end
end)
