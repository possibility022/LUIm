# Plan: corrections for the dock

**Status (2026-12-22): open, nothing is fixed yet.** Found by the owner in Forever, with version `70e026a`. More can be added here.

## 1. Entries show no value

**What happens:** free bag slots and durability on the dock, gold and saved instances on the second bar show only their icon. The place of the value
stays empty, without a dash. With the mouse over them the tooltip appears and has the right information. Frames and latency show their value.

**What should happen:** each of them always shows its value beside the icon, from the login on, without the mouse.

**What is known**, from the code of `modules/dock/bars.lua`:

- The values can be read, or the tooltips would be wrong too. A value that cannot be read would show as a dash.
- The one entry that works is written again every second, by the timer. The four others are written after events only.
- `ReadValue` calls `SetText` only when the value is another one than before. A text that did not appear the first time therefore stays away, also
  when the mouse comes and the entry is read again.

**Likely cause, not confirmed:** the first `SetText` happens while the cell is being made, before it has a size and a place, and maybe before the font is
loaded. The client then does not draw the text. The simulator shows the values, so it cannot confirm this.

**To do:**

1. Find the cause; look at what differs from the labels of the switches and the clock, which do appear.
2. Fix it for all entries, also those that are off by default, and for friends and guild, which use the same cells. No timer that writes
   everything again.
3. Add a check to `tests/dock_info.lua`.
4. **In the game**, Forever first: the values after the login, after `/reload`, after turning an entry off and on, after moving it to another bar, and after a
   change of the value (loot, repair, a new saved instance).
