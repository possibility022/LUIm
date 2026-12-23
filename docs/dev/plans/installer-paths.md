# Plan: the steps of the installer, and a short or a full way through it

**Status (2026-12-23): written, not tried in the game.** What was built is at the end.

**Wanted:** the installer goes in steps, one after another, with a preview of how things will look.

**Decided by the owner (2026-12-23):** one installer, not two. On the first screen the player chooses "Quick" or "Step by step".
"Quick" shows only the few most important pages, "Step by step" shows all of them. They are the same pages, so that every change is
made once.

## What is there today

The installer is a window with pages (`installer/pages.lua`), and the picture of a layout is drawn from what the modules tell
(`drawLayout`).

## Suggestion, approved by the owner (2026-12-23)

- "Quick": the layout with its preview, the other addons, done. Everything else gets the defaults.
- "Step by step": the same pages and one more for every module, each with its preview. It only asks what changes the look or the
  feel; every setting stays in the settings window.

## What was built

- The first page, "Welcome", has the choice between "Quick" and "Step by Step". "Next" and "Back" go through the pages, and the list at the left jumps to any of them.
  "Install" is on the last page only, which says what it will do: layout, modules that are off, other addons, settings of the game.
- "Quick": layout with its preview, other addons, the last page. "Step by Step": all pages, and one for every module after the page "Modules". They are the same pages
  (`quick = true` in `Installer:AddPage`). `installer/installer.lua` has the ways, `installer/steps.lua` the pages of the modules and the last one.
- The page of a module has a switch, a picture of the screen with this module in front, and two to four choices from `info.choices` of the module. The picture follows them at once.
  Windows such as the bags are only drawn there (`info.drawPreview`), about as large as they will be. The page of a module that is off is skipped.
- Nothing is written before "Install". Going back to "Quick" forgets what was chosen on the pages it does not have.
- "Quick" still sets the text of the chat to size 12 the first time, as [the chat in the installer](installer-chat.md) says. The last page shows it.
- Fixed on the way: a module that was off was turned on again by installing a layout, although the page "Modules" showed it as off. It stays off now, in both ways.

Not in the pictures: fonts and the size of texts, icons in the damage meter, tabs of the chat. A picture is too small for them.

To check in the game:

- Both ways to the end, also with `/luim install` in a profile with settings, which asks before it replaces them.
- Whether the pictures look right on the wide screen, and whether the choices are the ones that matter.
- After "Install" the choices from "Step by Step" are there, for example the size of the minimap, the texture of the bars and the raid frames.
