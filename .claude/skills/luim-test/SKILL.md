---
name: luim-test
description: Run LUIm's offline checks (LuaJIT tests + luacheck) and the simulator preview. Use after every code change, before a deploy, and when fixing a bug (to add a regression check).
---

# luim-test

From the repo root:

```powershell
.\tests\run.ps1                  # all tests\*.lua + luacheck
.\tests\run.ps1 modules colors   # only the named tests + luacheck
```

- One line per test, then luacheck. Exit code 1 means something failed; the output is printed below `FAIL`.
- "libs/... is missing": run `.\tools\libs.ps1` once.
- Expected: every test passes, luacheck reports `0 warnings / 0 errors`.

## Preview (needs wow-ui-sim and `tools\local.psd1`)

```powershell
.\tools\preview.ps1 -Errors                                          # errors that name LUIm, and others
.\tools\preview.ps1 -OutFile shot.png -ExecLua '<Lua>'               # screenshot after running some Lua
```

The simulator reports a wrong physical screen size, which drops lines that are one pixel wide. To see the settings window as
it is, correct that first and skip the fade:

```lua
GetPhysicalScreenSize = function() return 1365, 768 end LUIm.UI:RefreshTheme()
SlashCmdList.LUIM("") local w = LUIm.Options.window
LUIm.UI.Tween:Stop(w) w.frame:SetAlpha(1) w:OpenPage("colors")
```

Look at the picture; that a file was written proves nothing. Never pass `--window-size` to the simulator: it opens a modal
error dialog.

## What this does not cover

Taint, combat lockdown, secret values, looks and speed in the real client. Say what has to be checked in the game.

## Fixing a bug

Add a `Check(condition, "why")` to the closest `tests\*.lua`, and see it fail without the fix.
