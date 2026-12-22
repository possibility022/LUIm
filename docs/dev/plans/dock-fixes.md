# Plan: corrections for the dock

**Status (2026-12-22): changed, not confirmed in the game yet.** Found by the owner in Forever, with version `70e026a`. More can be added here.

## 1. Entries show no value

**What happens:** free bag slots and durability on the dock, gold and saved instances on the second bar show only their icon. The place of the value
stays empty, without a dash. With the mouse over them the tooltip appears and has the right information. Frames and latency show their value.

**What should happen:** each of them always shows its value beside the icon, from the login on, without the mouse.

**What is known**, from the code of `modules/dock/bars.lua`:

- The values can be read, or the tooltips would be wrong too. A value that cannot be read would show as a dash.
- The one entry that works is written again every second, by the timer. The four others are written after events only.
- `ReadValue` calls `SetText` only when the value is another one than before. A text that did not appear the first time therefore stays away, also
  when the mouse comes and the entry is read again.

**Likely cause, not confirmed**, because the simulator shows the values. Color, level, width and parent are ruled out: frames and latency use the same
code for them. What differs is only when a text is written, and how often. Two explanations fit everything that is known:

- The first `SetText` came while the cell had no size and no place, so the client did not draw the text and nothing wrote it again.
- The font was not ready at the login. The width was then measured as nothing, once and for all, and the cell left no room for the value.

The labels of the switches and the clock are in the same font, but they are written after they have their place, and measured and written again with
the whole dock, which happens once more when the player enters the world.

**What was changed:** the entries now do the same, all of them, also friends and guild. A hidden text measures the value; the label is written at the end of
`Dock:ArrangeBars`, when cells and bars have size and place. Whenever the dock is arranged, everything is measured and written anew; in between only
when a value changes. There is no new timer. `tests/dock_info.lua` checks the order and the font that comes late, and fails with the old code.

**To check in the game**, Forever first: the values after the login, after `/reload`, after turning an entry off and on, after moving it to another bar, and
after a change of the value (loot, repair, a new saved instance). If a value is still missing: does it appear when it changes?
