--- The look of the button of the group finder, the eye: the dark square with the edge of the icons behind it. The eye itself, its animations, its glow and
--- its clicks stay those of the game, and its place and size are set in the Edit Mode.

---@class LUIm
local LUIm = select(2, ...)
local GameFrames = LUIm:GetModule("GameFrames") ---@type LUImGameFrames

local CreateFrame = CreateFrame

local SIZE = 40 -- the eye is drawn 44 wide with some space around it, the button is 45 wide

local plate

local function IsWanted() return GameFrames.enabled and GameFrames.db.profile.eye end

local function CreatePlate(eye)
	-- It belongs to the eye, because the game puts that one level below the button whenever it appears, and what belongs to it goes along.
	plate = CreateFrame("Frame", nil, eye)
	plate:SetFrameLevel(eye:GetFrameLevel())
	plate:SetSize(SIZE, SIZE)
	plate:SetPoint("CENTER", eye, "CENTER", 0, 0)
	local surface = LUIm:CreateIcon(plate)
	surface:SetColorTexture(0.051, 0.067, 0.086)
	surface:SetDrawLayer("BORDER", 2) -- below the picture of the eye, which is on the same level
	plate.edge = LUIm:CreateIconEdge(plate)
end

function GameFrames:PaintEye()
	if plate then plate.edge:SetVertexColor(LUIm:GetAccent()) end
end

GameFrames:AddPart(function(self)
	local button = _G.QueueStatusButton
	local eye = button and button.Eye
	if not eye then return end
	if IsWanted() and not plate then CreatePlate(eye) end
	if not plate then return end
	plate:SetShown(IsWanted())
	self:PaintEye()
end)
