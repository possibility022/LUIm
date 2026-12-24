# Plan: something stays behind while the damage meter is scrolled

**Status (2026-12-24): found and corrected, not tried in the game.** What it was is at the end.

**Seen:** while scrolling, the bar of the player's own character stays in place, which is right. Another element stays there with
it and does not go away at once, only when scrolled further.

**Wanted:** find out what that element is and why it stays. Nothing but the player's own bar stays.

**Not known:** whether it comes from the look of LUIm (`modules/damagemeter/entries.lua`) or from the game. Compare with LUIm's
look of the meter turned off.

## What it was

The element is the colored line of the player **below** the own bar, and faintly that player's name. Both sides have a part in it:

- While the own entry is not in sight, the game lays another one over the first or the last entry of the list, and puts it 4 beyond the edge. That suits the thick bars of the game.
- In the look of LUIm the line of an entry is at its very bottom, exactly in the 4 that stay free. One turn of the wheel moves the list by whole entries, so the line stood
  there until the next turn. The dark ground of the own entry also let 15 % of the name below through.

It was seen in the simulator with 14 players and the sizes LUIm writes into the Edit Mode. By its code the game leaves the same 4 free with LUIm's look turned
  off, where only the lower edge of a bar should be seen; that was not looked at.

## What changed

The own entry ends with the list and so covers one entry exactly, and its ground is solid black (`modules/damagemeter/entries.lua`). LUIm sets only its points, right after the game does. Without the
module it is where the game puts it.

## To check in the game

- In a group with more players than fit, scroll past the own bar, downwards and upwards: only the own bar stays, no line and no text below it.
- The same during a fight, with no error from the meter.
