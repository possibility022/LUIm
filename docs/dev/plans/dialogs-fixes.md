# Plan: the window for characters and quests

**Status (2026-12-24): built, not tried in the game.** What changed is at the end. The owner finds the window more interesting than the
game's, with these faults:

- **Long quests:** with a long text the player has to scroll to see the rewards. The game's window shows everything at once.
  Wanted: the rewards are seen without scrolling.
- **The reward to choose or get** is marked poorly. Wanted: it stands out clearly.
- **Money and experience** as rewards have no icon. Wanted: icons for both.

## What changed

- **The rewards have an area of their own** between the text and the buttons, and do not scroll. It has a tint and a line at its left in the accent, and headings in the accent.
- **A long quest makes the window higher**, as far as the screen allows, so that mostly nothing has to be scrolled at all. "Higher for long quests" in the settings turns that off; the
  buttons are then at the same place on every page again, and the text scrolls above the rewards. Talks never change the height.
- When there is little room the rewards are drawn in lower rows with small icons. Checked for the lowest screens of the client (768 high, also 620 and with a scale of 125 %) with six rewards to
  choose from, two others, money and experience. Only when a window is scaled so far that the screen has no room for rewards and three lines of text, the rewards follow the text.
- **Rewards to choose from** have an edge in the accent, the one under the mouse a brighter one. The chosen one is filled with the accent and has a tick on its picture.
- **Money, experience, honor and skill points** are fields like the items, with the pictures the game uses for them. What has no picture of its own (a title, reputation, artifact power) stays
  a line of text.

## To check in the game

- A new quest with a long text: everything is seen at once, or only the text scrolls. Accepting, going on and completing: the buttons may be lower on a long page than on the one before.
- Handing in a quest with a choice: the edges, the tick, keys 1 to 9, tooltips. An item the player cannot use is red.
- Money and experience: the pictures, in Forever and in Retail. A quest that gives honor or skill points.
- Dragging the window by the area of the rewards; a window near the lower edge of the screen moves up for a long quest and back after it.
