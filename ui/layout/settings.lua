--- Windows filled from a description: groups of pages, pages of sections, sections of settings. Nothing is built before
--- the player opens it.

-- ####################################################################################################################
-- ##### Setup and Locals #############################################################################################
-- ####################################################################################################################

local _, ns = ...
local UI = ns.UI
local Rows = UI.Rows

local error, format, ipairs, setmetatable, tostring, type = error, string.format, ipairs, setmetatable, tostring, type

-- The pages of a window live in window.pages:
--   records  {[id] = record}, order  the same as a list, view  the UIPage all of them share
--   current  the record shown now, level  the record whose children the sidebar lists, nil for the top
-- A record is {page, parent?, group?, tab?, offsets = {[tab] = position}, sections = {[tab] = list}, last? = child record}.

---@class UIWindow
local Window = UI.Window

-- Records of pages without tabs use this in place of the tab's id.
local NO_TAB = {}

-- ####################################################################################################################
-- ##### Description ##################################################################################################
-- ####################################################################################################################

--- Create a window for settings. Takes the options of UI:CreateWindow, with `groups` in place of `nav`.
--- `search = false` leaves out the search field.
---@param options table
---@return UIWindow
function UI:CreateSettingsWindow(options)
	local window
	local own = setmetatable({nav = {}, onSelect = function(id)
		window:ChoosePage(id)
		if options.onSelect then options.onSelect(id, window) end
	end}, {__index = options})
	window = self:CreateWindow(own)
	window:SetPages(options.groups or {})
	if options.search ~= false then window:ShowSearch(true) end
	return window
end

-- Children are pages, or groups of pages when they need headings.
local function Groups(list)
	if list[1] and list[1].pages then return list end
	return {{pages = list}}
end

-- The groups of pages under a page, nil when there is not one page in them.
local function ChildGroups(page)
	if not page.children then return end
	local groups = Groups(page.children)
	for _, group in ipairs(groups) do
		if group.pages[1] then return groups, group.pages[1] end
	end
end

local function AddRecords(pages, groups, parent)
	for _, group in ipairs(groups) do
		for _, page in ipairs(group.pages) do
			if page.id == nil or pages.records[page.id] then
				error(format("UI window: the page %q needs an id of its own", tostring(page.title)), 0)
			end
			local record = {page = page, parent = parent, group = group, offsets = {}, sections = {}}
			record.tab = page.tabs and page.tabs[1] and page.tabs[1].id or NO_TAB
			pages.records[page.id] = record
			pages.order[#pages.order + 1] = record
			local children = ChildGroups(page)
			if children then AddRecords(pages, children, record) end
		end
	end
end

--- Describe the pages of the window, or describe them anew: everything built so far is dropped. The page that is open stays
--- open if it is still there.
---   groups = {{title?, pages = {page...}}}
---   page   = {id, title, desc?, sections | tabs = {{id, text, sections}}, children = {page...}?, overview?}
--- `sections` is a list for UIPage:SetSections or a function returning one; it is called when the page is first opened.
---@param groups table[]
function Window:SetPages(groups)
	local old = self.pages
	local pages = {groups = groups, records = {}, order = {}}
	AddRecords(pages, groups)
	if old then
		self:EndSearch()
		pages.view = old.view
	else
		pages.view = UI:CreatePage(self.content)
		pages.view.frame:SetAllPoints(self.content)
		pages.view.dialogOwner = self
	end
	self.pages = pages
	local current = old and old.current
	local record = current and pages.records[current.page.id]
	if record then
		record.tab = self:HasTab(record, current.tab) and current.tab or record.tab
		record.offsets[record.tab] = pages.view.scroll:GetOffset()
		return self:ShowRecord(record)
	end
	self:ShowLevel(nil)
	if current then
		-- Nothing of the page that is gone may stay, also when there is no other.
		pages.view:SetSections({})
		self:SetHeader()
		self:SetTabs(nil)
	end
	-- A window that is open always shows a page; a closed one waits for Show.
	local first = self:IsShown() and self:FirstItem()
	if first then self:Select(first.id) end
end

--- The toolkit's texts are others now.
function Window:Translate()
	if self.search then self.search.help:SetText(UI:String("Search")) end
	local pages = self.pages
	if not pages then return end
	if pages.level then self:ShowLevel(pages.level) end
	if self.results then
		local query = self.results.query
		self.results.query = nil
		self:Search(query)
	end
end

function Window:HasTab(record, id)
	for _, tab in ipairs(record.page.tabs or {}) do
		if tab.id == id then return true end
	end
	return false
end

local function HasContent(record)
	return record.page.sections ~= nil or record.page.tabs ~= nil
end

-- The sections of a page or a tab, asked for once.
function Window:GetSections(record, tab)
	local list = record.sections[tab]
	if not list then
		local source = record.page.sections
		for _, entry in ipairs(record.page.tabs or {}) do
			if entry.id == tab then source = entry.sections end
		end
		list = Rows.Resolve(source)
		if type(list) ~= "table" then list = {} end
		record.sections[tab] = list
	end
	return list
end

-- ####################################################################################################################
-- ##### Sidebar ######################################################################################################
-- ####################################################################################################################

-- What the sidebar lists: the top level, or the pages under one page with the way back above them.
function Window:ListLevel(level)
	local nav = {}
	local groups = self.pages.groups
	if level then
		groups = ChildGroups(level.page)
		local back = {text = UI:String("Back"), icon = "back", onClick = function() self:LeaveLevel() end}
		nav[1] = {items = {back}}
		local first = {title = level.page.title, items = {}}
		if HasContent(level) then
			first.items[1] = {id = level.page.id, text = level.page.overview or UI:String("General")}
		end
		nav[2] = first
	end
	for i, group in ipairs(groups) do
		local target
		if level and i == 1 and not group.title then
			target = nav[2]
		else
			target = {title = group.title, items = {}}
			nav[#nav + 1] = target
		end
		for _, page in ipairs(group.pages) do
			target.items[#target.items + 1] = {id = page.id, text = page.title, arrow = ChildGroups(page) ~= nil}
		end
	end
	return nav
end

-- The entry of the current level that stands for a page: itself, or the one it is somewhere under.
local function EntryFor(record, level)
	while record and record.parent ~= level and record ~= level do record = record.parent end
	return record and record.page.id
end

function Window:ShowLevel(level, from)
	self.pages.level, self.pages.listed = level, true
	self.selected = EntryFor(self.pages.current, level)
	self:SetNav(self:ListLevel(level), from)
	self:Mark(self.selected)
end

-- The way back changes the list only; the page stays until another one is chosen.
function Window:LeaveLevel()
	local level = self.pages.level
	if level then self:ShowLevel(level.parent, -1) end
end

-- ####################################################################################################################
-- ##### Opening Pages ################################################################################################
-- ####################################################################################################################

-- An entry of the sidebar was chosen. One with pages under it leads to them, back to the one that was open last.
function Window:ChoosePage(id)
	local pages = self.pages
	local record = pages.records[id]
	while pages.level ~= record do
		local children, firstChild = ChildGroups(record.page)
		if not children then break end
		local target = record.last or (HasContent(record) and record) or pages.records[firstChild.id]
		if target == record then break end
		record = target
	end
	self:ShowRecord(record)
end

--- Open a page, wherever it is, and optionally one of its tabs and a setting on it.
---@param id any
---@param tab any?
---@param spec table? @ a row of the page: it is scrolled to and lit up
---@return boolean @ false when there is no such page
function Window:OpenPage(id, tab, spec)
	local record = self.pages.records[id]
	if not record then return false end
	if not HasContent(record) and ChildGroups(record.page) then
		self:ChoosePage(id)
		return true
	end
	if tab ~= nil and self:HasTab(record, tab) then
		self:SaveOffset()
		record.tab = tab
	end
	self:ShowRecord(record)
	if spec then self.pages.view:Reveal(spec) end
	return true
end

--- The page that is open.
---@return any id, any tab
function Window:GetPage()
	local record = self.pages.current
	if not record then return nil end
	return record.page.id, record.tab ~= NO_TAB and record.tab or nil
end

function Window:SaveOffset()
	local pages = self.pages
	local record = pages.shown
	if record then record.offsets[pages.shownTab] = pages.view.scroll:GetOffset() end
end

---@param keepField boolean? @ the player is still typing in the search field
function Window:ShowRecord(record, keepField)
	local pages = self.pages
	self:SaveOffset()
	if keepField then self:CloseResults() else self:EndSearch() end
	local leads = ChildGroups(record.page) ~= nil
	local level = leads and record or record.parent
	pages.current = record
	if record.parent then record.parent.last = record end
	if leads then record.last = record end
	if not pages.listed then
		self:ShowLevel(level)
	elseif level ~= pages.level then
		-- Into a list below the current one, or out of it.
		local deeper = level ~= nil and (pages.level == nil or level.parent == pages.level)
		self:ShowLevel(level, deeper and 1 or -1)
	else
		self:Mark(EntryFor(record, level))
	end
	self:SetHeader(record.page.title, Rows.Resolve(record.page.desc))
	self:SetTabs(record.page.tabs, record.tab, function(tab)
		self:SaveOffset()
		record.tab = tab
		self:ShowSections(record)
	end)
	self:RefreshFooter()
	self:ShowSections(record)
end

function Window:ShowSections(record)
	local pages = self.pages
	pages.shown, pages.shownTab = record, record.tab
	pages.view:SetSections(self:GetSections(record, record.tab))
	pages.view.scroll:ScrollTo(record.offsets[record.tab] or 0)
end

--- Show the current values, for changes made elsewhere.
function Window:RefreshPage()
	self:ActiveView():Refresh()
end

--- Whether the player is in the middle of something that describing the pages anew would interrupt: typing, dragging, choosing
--- a color or an entry of a menu, answering a question or searching.
---@return boolean
function Window:IsBusy()
	return UI:HasFocus(self.frame) or self:ActiveView():IsAdjusting() or UI.Menu:IsOpen() or UI.Dialog:IsShown() or self:IsSearching()
end

--- Every page asks for its sections again when it is opened next. What is open stays as it is; RebuildPage is for that.
function Window:ForgetSections()
	local current = self.pages.current
	for _, record in ipairs(self.pages.order) do
		record.sections = record == current and {[record.tab] = record.sections[record.tab]} or {}
	end
end

--- Ask for the sections of the open page again, for lists of settings that grew or shrank. The position stays.
function Window:RebuildPage()
	local record = self.pages.current
	if not record then return end
	record.sections = {}
	if self:IsSearching() then return end
	self:SaveOffset()
	self:ShowSections(record)
end
