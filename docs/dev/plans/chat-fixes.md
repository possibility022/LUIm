# Plan: corrections for the chat

**Status (2026-12-23): the speech bubbles are written, not confirmed in the game. The delay of the tabs is the game's own and stays. The place of the
chat is left out: a question for the owner.** See the end. The plan it corrects: [chat.md](chat.md).

## The tabs appear late

**Seen:** with the mouse over the place of the tabs they appear only after a moment, not at once. The owner wonders whether the hidden
box to type into, which lies in the same place, is the reason.

**Wanted:** the tabs appear at once.

**Notes from reading the code, not checked in the game:**

- `modules/chat/tabs.lua` adds no delay: it follows the alpha the game gives the tabs. The delay is probably the game's own, which waits a
  moment (`CHAT_TAB_SHOW_DELAY`) before it fades the tabs in. Check this in the code of the client first, and whether the box plays a part.
- Do not write that global: the code of the game reads it, so it would be tainted.

**Decided by the owner (2026-12-23):** if the delay is the game's own, it stays as it is. No workaround here.

## The chat stands away from the edge

**Seen:** the chat is a bit away from the edge of the screen. The owner did not know whether that is meant to be so.

**Wanted:**

- By default the chat sits at the bottom edge of the screen, and on the left only as far from the edge as it takes to see the buttons beside
  it: the chat channels, social, the menu, the emotes and whatever else is there.
- A setting of the module decides it. It may also put the chat fully into the lower left corner, even if it then covers some of the buttons.
- Perhaps in the installer as well.

**Notes from reading the code, not checked in the game:**

- LUIm does not place the chat: the Edit Mode of the game does, and [chat.md](chat.md) says LUIm does not move it. This request changes that.
- The game probably keeps room beside and below the window (its clamp insets), so that it cannot be dragged into the corner by hand.
- `modules/damagemeter/editmode.lua` is the pattern there is for writing into a layout of LUIm in the Edit Mode, on a click and with a reload.
- If the only way is a workaround (rule 6), ask the owner first.

**Decided by the owner (2026-12-23):** by default the chat is at the bottom edge, with the buttons beside it in sight. This replaces the
earlier wish for the very corner as the default.

## The font of the chat and of the speech bubbles

**Seen:** the font of the chat is good, but might be one size smaller. In the speech bubbles it is definitely too big: with the short
word "thanks" the last letter goes to a second line.

**Wanted:**

- Smaller text in the speech bubbles, so that a short word stays on one line.
- Perhaps the chat one size smaller.

**Notes from reading the code, not checked in the game:**

- LUIm does not touch the speech bubbles: no code here sets their font or their size. Find out first where it comes from: the game
  itself, Prat (it has a part for bubbles) or another addon.
- The wrapped last letter may not be the size alone: the width of a bubble may not fit the font in it.
- The size of the chat text is the one of the game, set for each window with a right click on its tab. LUIm only changes the face
  (`modules/chat/chat.lua`), and its face, Noto Sans SemiCondensed Bold, may look bigger than the one of the game.
- If the game offers no clean way to change the bubbles, rule 6 of `AGENTS.md` applies.

**Open:** whether the smaller size of the chat should be done by LUIm, or whether the setting of the game is enough.

## What was found and built

Read in the code of the client (branch `forever`) and of Prat, not tried in the game.

### The tabs

The delay is the game's own and stays, as decided. `FCF_OnUpdate` waits until the mouse has rested over the chat for 0.2 seconds without moving, and then fades the tabs in within
0.15 seconds. The hidden box to type into has no part in it: the game compares the place of the mouse with the edges of the window and does not ask what lies there.

### The place: left out, a question for the owner

No way to do it cleanly was found:

- The main window belongs to the Edit Mode. Its `SetPoint` and `ClearAllPoints` are functions of the game that write into tables of the Edit Mode. Called by LUIm they would taint them.
  The game would also put the window back at the next change of a layout.
- The game also keeps the window 32 from the left and from the bottom edge, for the buttons on the left and for the box that is below the text in its own look. This is why
  it cannot be dragged into the corner. Even a layout with another place would be pushed back by this, unless LUIm changes that distance too (`SetClampRectInsets`), again after
  every change of the Edit Mode.

**Question:** may LUIm write the place of the chat into its own layout of the Edit Mode, on a click and with a reload as for the damage meter, and set the
distance to 0 by itself? That is two exceptions, and nobody has tried whether the second one holds.

Without LUIm: in the Edit Mode the chat can be dragged down to 32 from the bottom edge. The presets of the game in Forever have it at 145.

### The speech bubbles

- It is Prat. Its part "Bubbles" writes them in the font of the main chat window, which is the one of LUIm, in a size of its own: 14, while the game has 13 in its own font. The game has
  made the bubble for its own font. So the last letter probably has no room; the widths were not measured.
- **Built:** when the installer sets Prat up, the copy of the profile gets the size 11, unless another one was chosen. The page of the chat says that the size is
  set in Prat. LUIm itself does not touch the bubbles.
- In the owner's game the profile "LUIm Default" of Prat already has 11, probably set by hand. A character with another profile of Prat still has 14.

The size of the chat text was not changed, see "Open" above.

To check in the game:

- A short word such as "thanks" in a speech bubble stays on one line, with size 11.
- The page "Other Addons" of the installer with Prat for a character that still uses "Default": afterwards the bubbles are smaller.
