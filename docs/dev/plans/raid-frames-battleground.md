# Plan: the raid frames on a battleground

**Status (2026-12-23): reported by the owner from the game, not started.**

**Seen:** on a battleground the unit frames of LUIm for the group are not there. Instead the raid bar and the groups of the game are.

**Wanted:** there the unit frames of LUIm are seen, in place of that bar of the game.

**Notes from reading the code and the owner's saved settings, not checked in the game:**

- The likely cause: the layout "Compact" turns the raid frames off (`raid = {enabled = false}` in `modules/unitframes/layouts.lua`), and
  the owner's profile has them off. A battleground is a raid, so the party frames hide too (from six players on).
- With the raid frames off, LUIm does not spawn them and so leaves the ones of the game alone (`modules/unitframes/groups.lua`).
- Turning on the raid frames in the settings should show them at once. Their place in "Compact" has never been chosen.
- The game's raid manager, the bar at the left edge, is another thing: [the menu for groups](raid-menu.md), step 3, plans to hide it.

**Open, ask the owner:** which bar of the game they mean (they spoke of one on the right and of one on the left), where the raid frames
of LUIm shall stand, and whether "Compact" shall have them on.
