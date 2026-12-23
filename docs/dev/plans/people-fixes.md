# Plan: corrections for friends and guild, and clicks on the dock

**Status (2026-12-23): built, not tried in the game.** Details marked "proposed" are approved. Code: `modules/dock/people.lua`, `modules/dock/panel.lua`.

As built, and what is known about the causes:

- **Rows:** the cause is likely, not proven; the client does not say what it does with the mouse over a link. Now the rows are asked with `IsMouseOver` whenever anything is left,
  scrolled or drawn, so it no longer depends on that.
- **Names:** proven by Blizzard's code as far as that goes. A comment in its new friends list says that the names of Battle.net friends are protected texts (`|K...|k`) and cannot be measured with
  `GetUnboundedStringWidth`, which LUIm used. The game sets the width to 0 and asks how wide the text has become; LUIm does the same now. Whether that gives the right value in the
  owner's client is to be seen, so the least widths and the question for cut off texts are there too. The space that is left over goes to the name first, then to the last column.
- **Clicks:** `split` and `used` of an entry, see the top of `modules/dock/bars.lua`. With lists that open by a click the protected button has an empty `*type1`, so the left button does nothing
  protected, and what follows every click (`PostClick`) opens the list. The settings change this at the end of a fight.
- **Pulsing:** the third value of `value`, `"slow"` or `"fast"`. Only `"fast"` brings a bar that is only there under the mouse. The figure of the game counts as low even above the limit.
  The settings are on the page of the dock.
- **Left out, because the game has no button that opens just that:** gold, mail, saved instances (`RaidFrameRaidInfoButton` is a part of the window for raids and shows nothing without it). For
  currencies there is only a tab of the character window, which is another button in each client and hidden without currencies; it stays without a click too.
- `QuickJoinToastButton` does more than open the friends list: while it shows a message about a group, its click opens the list of groups instead. When another addon hides this button (Prat has a
  setting for it), the game stops taking clicks for it. Whether the click of LUIm still arrives then only the game can show.

## 1. Rows of the guild do not light up evenly

With the mouse in the middle of a row some rows stay dark; near the upper or lower edge they light up. It is not the same for all rows.

Likely, not proven: the texts of a row are links in a frame of Blizzard's template (`InlineHyperlinkFrameTemplate`). Over a link the client may tell the row that the mouse has left it, or tell the link instead. The
middle of a row is where the text is, and rows differ in how much text they have. Our `OnEnter` and `OnLeave` only follow the row.

- The row is lit as long as the mouse is anywhere on it, over a link or not. `OnHyperlinkEnter` and `OnHyperlinkLeave` are free for this (they are set to nil today);
  **`OnHyperlinkClick` stays Blizzard's**, see the head of the file. When something is left, ask `IsMouseOver` instead of believing the event.
- Only one row is lit at a time, also when the mouse is moved fast, while the list is scrolled, and when it is drawn anew under the mouse.
- The panel must not close while the mouse is over a link.

## 2. The list of friends is too narrow and cuts off the names

Seen with few friends, when nobody is in the game itself. The width comes from measuring every name (`MeasureColumns`). Names of Battle.net friends are texts the client protects and only
replaces when it draws them, so measuring them may give too little. The first measuring may also come before the font is ready, see `modules/dock/bars.lua`. Find out what can be found out.

- Proposed: a least width for the panel of about 300 and for the names of about 150, whatever was measured. After the rows are filled, ask the texts whether they are
  cut off (`IsTruncated`) and widen the column, up to its limit; what is still cut off then is really too long.
- The sum of the columns fits the panel: no empty strip at the right and nothing beyond the edge.
- The same for the guild, which shares the panel.

## 3. A click on an icon of the dock opens the window of the game

Decided by the owner: a click on these entries opens Blizzard's own window. The list still opens under the mouse.

- With the way that [bags-dock-fixes.md](bags-dock-fixes.md), part 2, builds for the bags: a protected button that clicks the button of the game. No function call that opens a window from LUIm's code.
- **Friends:** the button of the game that opens the friends list (`QuickJoinToastButton` calls `ToggleFriendsFrame`; look whether it is there in both clients, and what else its click does). **Guild:** `GuildMicroButton`.
- Proposed, where the client has a fitting button: durability opens the character. Money, saved instances, mail and the others only if there is a button that opens just that; otherwise they stay as
  they are. No workaround: report what has no button.
- When the lists are set to open by a click, the left button opens the list and the right one the window of the game. The tooltip or the hint in the panel says it.
- After the window was opened, the panel closes, so that it does not lie over it.

## 4. Low durability pulses

The owner wants to notice it when items are about to break. The entry `durability` in `modules/dock/info.lua` turns red below 30 percent today and does no more.

- **Low** (below the limit, or `GetInventoryAlertStatus` answers 1 for a slot, which is when the game shows its figure in yellow): icon and number pulse slowly and softly between full and about
  40 percent opacity.
- **Broken** (0 percent, or that function answers 2): faster and in red. As long as it is so, no end by itself; it ends as soon as the items are repaired or taken off.
- An `AnimationGroup` on the cell, only while it is needed and seen, no `OnUpdate`. It works in a fight. A cell on a bar that is only there under the mouse: the bar shows itself while
  something is broken, proposed, if that is simple; otherwise it pulses when it is seen.
- Settings: pulsing on or off (on), and the limit from 10 to 50 percent (30), which is also the one for the color. Events: `UPDATE_INVENTORY_ALERTS` in addition.
- The figure of the game stays as it is. Make the pulsing something any entry can ask for, for example a third value of `value`.
- Tests: above and below the limit, broken, repaired, turned off, the entry taken off the dock while it pulses.

## To check in the game

- Move slowly and fast over every row of the guild, also after scrolling: exactly the row under the mouse is lit. A click still whispers, Alt and a click invites.
- The names of all friends can be read, with none, one and many of them online.
- With "Open the lists by a click": left opens and closes the list, right opens the window, also in a fight.
- The click on friends with the button beside the chat hidden, for example by Prat.
- A click on friends, guild and durability, before and after a fight. No "action blocked", also when using something in the opened window.
- Durability below the limit pulses slowly, a broken item faster, and both stop at once after the repair.
