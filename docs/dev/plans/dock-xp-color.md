# Plan: the color of the experience bar

**Status (2026-12-24): a choice is written, not tried in the game.** The dock has "Color of experience": its own (the default, as before) or the accent. The rested part and
the line about it in the tooltip follow. The bars for honor and reputation stay as they are. **Open:** the owner has not said yet which of the two should be the default. The code:
`modules/dock/progress.lua`, `experienceColor`.

**Seen:** after a change in the color settings of LUIm all other controls change color, but the experience bar of the dock apparently does not.

**Wanted:** the experience bar follows the color the owner sets for the interface.

**Notes from reading the code, not checked in the game:**

- The bar and its rested part do not use the accent. They have a color of their own, `Experience` (Colors, tab "Other"), purple by default.
- `Dock:OnColorsChanged` calls `RefreshProgress`, so a change of `Experience` itself shows at once. A test checks it.
- So the likely cause is that the owner changed the accent ("General", or the class color), which the bar never follows.

**Open, ask the owner:** which setting was changed; whether the bar always takes the accent or the player chooses between the accent and
`Experience`; and whether the bars for honor and reputation stay as they are.
