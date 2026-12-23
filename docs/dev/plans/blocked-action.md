# Plan: the game blocks an action of LUIm

**Status (2026-12-23): found in the errors saved by BugTabs in Forever, cause unknown. Set aside by the owner, who does not remember what they clicked: do nothing
about it for now.**

**Seen:** `ADDON BLOCKED: UNKNOWN()`, counted against LUIm: once on 2026-12-23 at 11:53, and three times at 15:02. BugTabs saved no stack
and nothing else, so the errors do not say which action it was or what the owner was doing.

**What it can mean:** something of LUIm has tainted a part of the game, which then may not do a protected thing. Candidates to look at,
none of them checked: the buttons of the items in the bags (`modules/bags/buttons.lua`), the buttons of the game on the dock
(`modules/dock/bars.lua`, `menu.lua`), the hidden bags and vendor window of the game.

**To find out:** ask the owner what they clicked when the game said that an addon was blocked. The command `/console taintLog 1` makes the
game write `Logs/taint.log`, which names the line; try it after the owner has a way to make the error again.

The other errors of LUIm in that file are old and fixed already: the unit frames and mana at login (2026-12-22), a page of the settings
without its title (2026-12-22), and the saving of places without an item (2026-12-23 in the morning).
