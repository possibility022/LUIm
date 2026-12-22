--- The search of a settings window: a field in the sidebar and a page of working settings from everywhere.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Rows = UI.Rows
-- A setting with an error in it says so on its page; the search only passes over it.
local Peek = Rows.Peek

local concat, format, ipairs, pcall, tostring, type = table.concat, string.format, ipairs, pcall, tostring, type

-- More rows than this tell a player nothing; a longer text narrows them down.
local LIMIT = 60

---@class UIWindow
local Window = UI.Window

-- ####################################################################################################################
-- ##### Index ########################################################################################################
-- ####################################################################################################################

-- What of a row can be searched. Rows without a name say it with their buttons; plain texts are not settings.
local function RowText(spec)
	if type(spec) ~= "table" or spec.kind == "text" then return end
	local parts = {tostring(Peek(spec.name) or ""), tostring(Peek(spec.desc) or "")}
	for _, action in ipairs(spec.buttons or {}) do parts[#parts + 1] = tostring(Peek(action.text) or "") end
	local keywords = spec.keywords
	parts[#parts + 1] = type(keywords) == "table" and concat(keywords, " ") or keywords
	local text = concat(parts, "\n")
	return text:find("%S") and text
end

-- Where a page is: "Unitframes > Player > Size".
local function PathOf(record, tab)
	local path = record.page.title
	while record.parent do
		record = record.parent
		path = record.page.title .. " > " .. path
	end
	return tab and path .. " > " .. tab.text or path
end

-- Every setting of the window, in the order of the sidebar: {places = {{record, tab, title, entries = {{spec, section, text}}}}}
local function BuildIndex(window)
	local index = {}
	local function AddPlace(record, tab)
		local title = PathOf(record, tab)
		local place = {record = record, tab = tab and tab.id, title = title, entries = {}}
		for _, section in ipairs(window:GetSections(record, tab and tab.id or record.tab)) do
			local around = title .. "\n" .. tostring(Peek(section.title) or "")
			for _, spec in ipairs(section.rows or {}) do
				local ok, text = pcall(RowText, spec)
				if ok and text then
					place.entries[#place.entries + 1] = {spec = spec, section = section, text = UI:Fold(around .. "\n" .. text)}
				end
			end
		end
		if #place.entries > 0 then index[#index + 1] = place end
	end
	for _, record in ipairs(window.pages.order) do
		if record.page.tabs then
			for _, tab in ipairs(record.page.tabs) do AddPlace(record, tab) end
		elseif record.page.sections then
			AddPlace(record)
		end
	end
	return index
end

local function Matches(text, words)
	for _, word in ipairs(words) do
		if not text:find(word, 1, true) then return false end
	end
	return true
end

-- The settings with every word of the query, as sections for a page.
local function Find(window, index, query)
	local words = {}
	for word in UI:Fold(query):gmatch("%S+") do words[#words + 1] = word end
	local sections, count = {}, 0
	for _, place in ipairs(index) do
		-- Every heading of a page keeps its settings together: a page may have a "Size" under several of them.
		local home, rows
		for _, entry in ipairs(place.entries) do
			if Matches(entry.text, words) and not (Peek(entry.section.hidden) or Peek(entry.spec.hidden)) then
				count = count + 1
				if count <= LIMIT then
					if entry.section ~= home then
						home, rows = entry.section, {}
						local source, found = home, rows
						local heading = tostring(Peek(source.title) or "")
						sections[#sections + 1] = {
							title = heading ~= "" and place.title .. " > " .. heading or place.title, rows = found,
							-- The heading the setting is under may hide it.
							hidden = function() return Peek(source.hidden) end,
							action = {text = UI:String("Open"), onClick = function()
								window:OpenPage(place.record.page.id, place.tab, found[1])
								for i = 2, #found do window.pages.view:Flash(found[i]) end
							end},
						}
					end
					rows[#rows + 1] = entry.spec
				end
			end
		end
	end
	return sections, count
end

-- ####################################################################################################################
-- ##### Field ########################################################################################################
-- ####################################################################################################################

--- Show or hide the search field of the sidebar.
---@param shown boolean
function Window:ShowSearch(shown)
	if shown and not self.search then
		self.searchWait = 0
		self.search = UI:CreateInput(self.searchHost, {
			icon = "search", help = UI:String("Search"),
			onChange = function()
				-- Only the last letter of a quick series searches, and none once the search was ended.
				self.searchWait = self.searchWait + 1
				local mine = self.searchWait
				C_Timer.After(UI:Token("Time", "SearchDelay"), function()
					if mine == self.searchWait then self:Search(self.search:GetText()) end
				end)
			end,
			onEnter = function() self:Search(self.search:GetText()) end,
			onEscape = function() self:StopSearch() end,
		})
		self.search.frame:SetPoint("TOPLEFT", self.searchHost, "TOPLEFT", 0, 0)
		self.searchHost:SetScript("OnSizeChanged", function() self:FitSearch() end)
	end
	self:ShowSearchHost(shown)
	if shown then self:FitSearch() else self:StopSearch() end
end

function Window:FitSearch()
	local width = self.searchHost:GetWidth()
	if width ~= self.search.width then self.search:SetWidth(width) end
end

-- ####################################################################################################################
-- ##### Results ######################################################################################################
-- ####################################################################################################################

---@return boolean
function Window:IsSearching()
	return self.results ~= nil
end

-- The page the player sees: the results or the open page.
function Window:ActiveView()
	return self.results and self.pages.resultView or self.pages.view
end

--- Show every setting that has all the words of a text; an empty text goes back to the page and leaves the field alone.
---@param query string
function Window:Search(query)
	if not self.open then return end
	query = query:trim()
	local pages = self.pages
	if query == "" then
		if not self.results then return end
		if pages.current then return self:ShowRecord(pages.current, true) end
		return self:CloseResults()
	end
	if self.results and self.results.query == query then return end
	if not self.results then
		self:SaveOffset()
		-- Names and lists may be others the next time, so the index lasts for one search.
		self.results = {index = BuildIndex(self)}
		if not pages.resultView then
			pages.resultView = UI:CreatePage(self.content)
			pages.resultView.frame:SetAllPoints(self.content)
			pages.resultView.dialogOwner = self
		end
		pages.view.frame:Hide()
		self:SetTabs(nil)
		self.unmarked = true
		self:Mark(self.selected)
		UI:PushEscape(pages, function() self:StopSearch() end)
	end
	local results = self.results
	results.query = query
	local sections, count = Find(self, results.index, query)
	local text = count == 1 and UI:String("1 setting") or format(UI:String("%d settings"), count)
	if count > LIMIT then text = format(UI:String("The first %d of %d settings"), LIMIT, count) end
	self:SetHeader(UI:String("Search"), text)
	pages.resultView.emptyText = UI:String("Nothing found. Fewer or shorter words find more.")
	pages.resultView:SetSections(sections)
	pages.resultView.frame:Show()
end

--- End the search and show the page that was open before.
function Window:StopSearch()
	local searching = self:IsSearching()
	self:EndSearch()
	if searching and self.pages.current then self:ShowRecord(self.pages.current) end
end

-- End the search and empty its field; whoever calls this shows a page.
function Window:EndSearch()
	if self.search then
		self.searchWait = self.searchWait + 1
		self.search:SetValue("", true)
		self.search:ClearFocus()
	end
	self:CloseResults()
end

-- Let go of the rows of the results.
function Window:CloseResults()
	if not self.results then return end
	local pages = self.pages
	self.results = nil
	self.unmarked = nil
	pages.shown = nil
	UI:ReleaseEscape(pages)
	pages.resultView.frame:Hide()
	pages.resultView:SetSections({})
	pages.view.frame:Show()
end
