-- Tries every setting of a page with its smallest and its largest value, or with everything it can be, the way a player does it: one after the
-- other, and then all at once. Nothing may be an error, and nothing that can be seen may have less than no size.
--   local Sweep = dofile("tests/fixtures/sweep.lua")
--   Sweep(ui, Check, sections, regions, more)
--     sections  of a settings page
--     regions   a function that returns the frames to look at by name
--     more      called with a description after everything was set at once, for what else has to be true
-- The settings stay as the last round leaves them. Not a test itself.
return function(ui, Check, sections, regions, more)
	local function CheckSizes(why)
		local function Look(region, path)
			if not region.shown then return end
			if #region.points > 0 then
				local width, height = region:GetWidth(), region:GetHeight()
				Check(width >= -0.001 and height >= -0.001, ("%s: %s is %s x %s"):format(why, path, tostring(width), tostring(height)))
			end
			for _, list in ipairs({region.children, region.regions}) do
				for i, child in ipairs(list) do Look(child, path .. " " .. i) end
			end
		end
		for name, region in pairs(regions()) do Look(region, name) end
		Check(#ui.errors == 0, why .. ": " .. tostring(ui.errors[1]))
	end
	local function GetValues(row)
		if row.kind == "slider" then return {row.min, row.max} end
		if row.kind == "toggle" then return {false, true} end
		local values = {}
		if row.kind == "dropdown" then
			for i, item in ipairs(type(row.items) == "function" and row.items() or row.items) do values[i] = item.value end
		end
		return values
	end

	local rows = {}
	for _, section in ipairs(sections) do
		for _, row in ipairs(section.rows) do
			if row.set and #GetValues(row) > 0 then rows[#rows + 1] = row end
		end
	end
	Check(#rows > 0, "there are settings")
	for _, row in ipairs(rows) do
		local old = row.get()
		if old ~= nil then
			for _, value in ipairs(GetValues(row)) do
				row.set(value)
				ui.Update(0)
				CheckSizes(("%s = %s"):format(row.name, tostring(value)))
			end
			row.set(old)
			ui.Update(0)
		end
	end
	for _, on in ipairs({false, true}) do
		for which, words in ipairs({"the smallest values", "the largest values"}) do
			for _, row in ipairs(rows) do
				if row.kind == "toggle" then row.set(on) elseif row.kind == "slider" and row.get() ~= nil then row.set(GetValues(row)[which]) end
			end
			ui.Update(0)
			local why = words .. (on and " with everything on" or "")
			CheckSizes(why)
			if more then more(why) end
		end
	end
end
