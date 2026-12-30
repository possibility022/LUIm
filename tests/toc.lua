-- Run from the repository root with Lua 5.1: LUIm.toc lists every file, and every listed file exists.
local passed = 0
local function Check(value, why) assert(value, why); passed = passed + 1 end

local function ReadFile(path)
	local file = io.open(path, "rb")
	if not file then return end
	local content = file:read("*a"):gsub("\r", "")
	file:close()
	return content
end

-- Names as they are on the disk: Windows finds a file whatever its case, the package is made on Linux.
local onDisk = {}
local windows = package.config:sub(1, 1) == "\\"
local listing = assert(io.popen(windows and "dir /s /b /a-d core installer modules options ui libs 2>nul" or "find core installer modules options ui libs -type f 2>/dev/null"))
for line in listing:lines() do
	local path = line:gsub("\r", ""):gsub("\\", "/")
	if windows then
		-- dir prints whole paths; the folder is the last one of these names that the file is found under.
		for start in path:gmatch("()/%w") do
			local rest = path:sub(start + 1)
			if rest:find("^core/") or rest:find("^installer/") or rest:find("^modules/") or rest:find("^options/") or rest:find("^ui/") or rest:find("^libs/") then onDisk[rest] = true end
		end
	else
		onDisk[path] = true
	end
end
listing:close()

local toc = assert(ReadFile("LUIm.toc"), "LUIm.toc exists")
Check(toc:find("## Interface: 120107, 16001\n", 1, true), "both clients are declared")
Check(toc:find("## SavedVariables: LUImDB\n", 1, true), "the settings are saved in LUImDB")
Check(toc:find("\n## Version: @project%-version@\n"), "the packager fills in the version")
Check(not toc:find("## Author") and not toc:find("## X%-Curse%-Project%-ID"), "no author and no project id before the owner gives them")

local listed = {}
local function Add(path, from)
	Check(onDisk[path], path .. ", listed in " .. from .. ", does not exist (or its case differs)")
	Check(not listed[path], path .. " is listed twice")
	listed[path] = true
	if not path:find("%.xml$") then return end
	local folder = path:match("^(.*/)")
	for file in ReadFile(path):gmatch('<%a+ file="([^"]+)"') do Add(folder .. file:gsub("\\", "/"), path) end
end
for line in toc:gmatch("[^\n]+") do
	if not line:find("^#") then
		Check(#line < 1024 and not line:find("/") and not line:find("^%s") and not line:find("%s$"), "a clean line: " .. line)
		Add((line:gsub("\\", "/")), "LUIm.toc")
	end
end
local count = 0
for path in pairs(onDisk) do
	if path:find("%.lua$") and not path:find("^libs/") then
		Check(listed[path], path .. " is not listed in LUIm.toc or ui/ui.xml")
		count = count + 1
	end
end
Check(count > 20, "the files were found")

for _, library in ipairs({"LibStub", "CallbackHandler%-1%.0", "AceDB%-3%.0", "LibSharedMedia%-3%.0", "oUF", "LibActionButton%-1%.0"}) do
	Check(ReadFile(".pkgmeta"):find("\n  libs/" .. library .. ":\n"), "the packager fetches " .. library)
end

local required = toc:match("\n## Dependencies: ([^\n]+)\n")
Check(required == "SharedMedia", "the game does not load LUIm without SharedMedia, in the spelling of its folder")
Check(ReadFile(".pkgmeta"):find("\nrequired%-dependencies:\n  %- " .. required:lower() .. "\n"), "and the package says so")

local pkgmeta = ReadFile(".pkgmeta")
Check(pkgmeta:find("\nmanual%-changelog:\n  filename: CHANGELOG%.md\n  markup%-type: markdown\n"), "the changelog is uploaded as Markdown")

-- The workflow of GitHub: least rights, actions at a commit, every push to main gets a tag, and only a tag is released.
local workflow = assert(ReadFile(".github/workflows/build.yml"), "there is a workflow")
Check(workflow:find("\npermissions:\n  contents: read\n"), "the workflow may only read")
local actions = 0
for action in workflow:gmatch("uses: ([^\n]+)") do
	local commit = action:match("^[%w%-]+/[%w%-]+@(%x+) # v[%d%.]+$")
	Check(commit and #commit == 40, "an action at a commit, with its version: " .. action)
	actions = actions + 1
end
Check(actions >= 2, "the actions were found")
local test = workflow:match("\n  test:\n(.-)\n  tag:\n")
Check(test and not test:find(": write"), "the tests may only read")
local tag = workflow:match("\n  tag:\n(.-)\n  release:\n")
Check(tag and tag:find("\n?    if: github%.ref == 'refs/heads/main'\n") and tag:find("\n    needs: test\n"), "a version for every push to main, after the tests")
Check(tag:find('gh workflow run build.yml --repo "$GITHUB_REPOSITORY" --ref "$tag"', 1, true) and workflow:find("\n  workflow_dispatch:\n"), "and its release is started")
local release = workflow:match("\n  release:\n(.*)$")
Check(release and release:find("\n?    if: startsWith%(github%.ref, 'refs/tags/'%)\n") and release:find("\n    needs: test\n"), "a release only for a tag, after the tests")
Check(release:find("BigWigsMods/packager@", 1, true) and select(2, workflow:gsub("BigWigsMods/packager@", "")) == 1, "only the release runs the packager")
Check(release:find("CF_API_TOKEN: ${{ secrets.CF_API_TOKEN }}", 1, true), "the token is a secret of the repository")
Check(release:find("GITHUB_OAUTH: ${{ github.token }}", 1, true) and release:find("\n      contents: write\n"), "a release of GitHub with the zip, for WowUp")

print("TOC checks passed: " .. passed)
