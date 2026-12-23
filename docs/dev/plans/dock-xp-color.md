# Plan: the color of the experience bar

**Status (2026-12-23): reported by the owner from the game, not started.** The code: `modules/dock/progress.lua`.

**Seen:** after a change in the color settings of LUIm all other controls change color, but the experience bar of the dock apparently does not.

**Wanted:** the experience bar follows the color the owner sets for the interface.

**Notes from reading the code, not checked in the game:**

- The bar and its rested part do not use the accent. They have a color of their own, `Experience` (Colors, tab "Other"), purple by default.
- `Dock:OnColorsChanged` calls `RefreshProgress`, so a change of `Experience` itself should show at once. Check that it does.
- So the likely cause is that the owner changed the accent ("General", or the class color), which the bar never follows.

**Open, ask the owner:** which setting was changed; whether the bar always takes the accent or the player chooses between the accent and
`Experience`; and whether the bars for honor and reputation stay as they are.
