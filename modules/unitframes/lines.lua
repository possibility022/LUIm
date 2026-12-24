--- Lines between a frame and the one it belongs to: from the target to its target, from the player to the focus and so on.
---
---      [ target ]
---             |
---             `----[ target of target ]----o

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

---@class LUIm
local LUIm = select(2, ...)
local UnitFrames = LUIm:GetModule("UnitFrames") ---@type LUImUnitFrames

local abs, ipairs, pairs = math.abs, ipairs, pairs

local THICKNESS, DOT = 2, 6

-- The unit a single frame belongs to. Those with a parent in the list of units belong to that.
local BELONGS = {targettarget = "target", targettargettarget = "targettarget", focus = "player", focustarget = "focus"}

-- ####################################################################################################################
-- ##### Geometry #####################################################################################################
-- ####################################################################################################################

local LEFT = {LEFT = 0, TOPLEFT = 0, BOTTOMLEFT = 0, RIGHT = 1, TOPRIGHT = 1, BOTTOMRIGHT = 1}
local BOTTOM = {BOTTOM = 0, BOTTOMLEFT = 0, BOTTOMRIGHT = 0, TOP = 1, TOPLEFT = 1, TOPRIGHT = 1}

-- Left, bottom, width and height of the frame at the other end, seen from the lower left corner of this one.
local function GetOther(frame)
	local key, settings = frame.key, frame.settings
	local parent = UnitFrames.unitInfo[key].parent
	local other = UnitFrames.db.profile.units[parent or BELONGS[key]]
	local width, height = other.width, UnitFrames.GetHeight(other)
	if parent then
		-- The frames in a group are scaled together, those of bosses each for itself.
		if not UnitFrames.unitInfo[key].suffix then width, height = width * other.scale / settings.scale, height * other.scale / settings.scale end
		-- Worked out, because the frames of a group have no place while nobody is in it.
		local corner, to = settings.point, settings.relativePoint
		local x = (LEFT[to] or 0.5) * width + settings.x - (LEFT[corner] or 0.5) * settings.width
		local y = (BOTTOM[to] or 0.5) * height + settings.y - (BOTTOM[corner] or 0.5) * UnitFrames.GetHeight(settings)
		return -x, -y, width, height
	end
	local target = UnitFrames.frames[BELONGS[key]]
	target = target and target[1]
	if not target or not target:GetLeft() or not frame:GetLeft() then return end
	local ratio = target:GetEffectiveScale() / frame:GetEffectiveScale()
	return target:GetLeft() * ratio - frame:GetLeft(), target:GetBottom() * ratio - frame:GetBottom(), width * ratio, height * ratio
end

local function Draw(line, frame, x, y, width, height)
	line:ClearAllPoints()
	line:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", x, y)
	line:SetSize(width, height)
	line:Show()
end

-- ####################################################################################################################
-- ##### Lines ########################################################################################################
-- ####################################################################################################################

local function UpdateLine(frame)
	local lines = frame.lines
	if lines then for _, line in pairs(lines) do line:Hide() end end
	if not frame.settings.line then return end
	local left, bottom, width, height = GetOther(frame)
	if not left then return end

	local own, inset = frame:GetWidth(), width / 6
	local right = left + width
	-- The line leaves the other frame a little inside of its edge and comes to the side of this one.
	local start, near, far, direction
	if right - inset < 0 then
		start, near, far, direction = right - inset, 0, own, 1
	elseif left + inset > own then
		start, near, far, direction = left + inset, own, 0, -1
	else
		return -- one above the other: there is no room for a line
	end
	if not lines then
		lines = {}
		for _, name in ipairs({"across", "up", "tail", "dot"}) do
			lines[name] = frame:CreateTexture(nil, "BACKGROUND")
			lines[name]:SetColorTexture(0, 0, 0, 1)
		end
		frame.lines = lines
	end

	local middle = frame:GetHeight() / 2 - THICKNESS / 2
	local top = bottom + height
	if middle >= bottom and middle <= top then
		start = direction == 1 and right or left -- side by side: straight across
	else
		local from, to = middle, bottom
		if middle > top then from, to = top, middle + THICKNESS end
		Draw(lines.up, frame, start - THICKNESS / 2, from, THICKNESS, to - from)
	end
	Draw(lines.across, frame, direction == 1 and start or near, middle, abs(near - start), THICKNESS)
	-- The same length once more on the other side, with a dot at its end.
	local length = abs(near - start)
	Draw(lines.tail, frame, direction == 1 and far or far - length, middle, length, THICKNESS)
	Draw(lines.dot, frame, far + direction * length - DOT / 2, middle + THICKNESS / 2 - DOT / 2, DOT, DOT)
end

--- Draw all lines anew, after frames have moved.
function UnitFrames:UpdateLines()
	for key, frames in pairs(self.frames) do
		if self.db.profile.units[key].line ~= nil and self:IsUnitWanted(key) then
			for _, frame in ipairs(frames) do UpdateLine(frame) end
		end
	end
end
