-- luacheck config for LUIm. Run it through tests/run.ps1, or `luacheck .` from the repo root.
-- The WoW API has thousands of globals, so reading undefined globals (113) is
-- allowed. Writing globals (111/112) is still reported: a stray global leaks into
-- the shared UI environment and can cause taint or clash with other addons.
std = "lua51"
max_line_length = false
exclude_files = {
	"libs/",
	".release/",    -- what the packager builds
	"reference/",   -- saved variables of the owner, not in git
	".claude/worktrees/", -- agent worktrees are separate checkouts
	"tests/",       -- fixtures define WoW globals on purpose
	".luacheckrc",
}
ignore = {
	"113",          -- accessing an undefined (WoW API) global
	"212",          -- unused argument (callbacks have fixed signatures)
	"213",          -- unused loop variable
	"542",          -- empty if branch
	"61.",          -- whitespace
	"42.", "43.",   -- shadowing
}

-- Globals LUIm may write: its own, and the table of chat commands.
globals = {
	"LUIm",
	"LUImDB",
	"SLASH_LUIM1",
	"SlashCmdList",
}

-- WoW's extensions to the standard library.
read_globals = {
	string = { fields = { "split", "trim", "join" } },
	table = { fields = { "wipe", "unpack" } },
}
