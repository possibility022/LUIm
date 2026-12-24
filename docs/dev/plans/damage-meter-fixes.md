# Plan: something stays behind while the damage meter is scrolled

**Status (2026-12-24): reported by the owner from the game, not started.**

**Seen:** while scrolling, the bar of the player's own character stays in place, which is right. Another element stays there with
it and does not go away at once, only when scrolled further.

**Wanted:** find out what that element is and why it stays. Nothing but the player's own bar stays.

**Not known:** whether it comes from the look of LUIm (`modules/damagemeter/entries.lua`) or from the game. Compare with LUIm's
look of the meter turned off.
