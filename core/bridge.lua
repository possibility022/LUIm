--- Connects the UI toolkit to LUIm. The toolkit knows nothing about its host: everything it needs is passed in here.

---@class LUIm
local LUIm = select(2, ...)
local UI = LUIm.UI

LUIm.RegisterCallback(UI, "ColorsChanged", function() UI:SetAccent(LUIm:GetAccent()) end)

UI.Gallery:SetMedia({
	fonts = function() return LUIm:GetMediaItems("font") end,
	textures = function() return LUIm:GetMediaItems("statusbar") end,
})
