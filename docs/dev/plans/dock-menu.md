# The menu apart from the dock

Asked for by the owner on 2026-12-30: the buttons of the game's menu, left of the clock, can be taken off the dock, in both shapes, and put anywhere, for example
in a corner or upright at an edge, so that the dock has fewer icons. It is a module of its own that can also be joined with the dock.

## Built (2026-12-30), not tried in the game

- Module "Menu" (`modules/menu/`), by default on the dock as before. "A bar of its own" takes the buttons off; the bar starts at the top left below the handle of the group menu, is dragged while
  unlocked, snaps to the edges, and is a row or a column (by default a column at the left and right edge). Scale and background of its own.
- While the menu is not on the dock, the switches go to its side of the clock and the dock is narrower. Without entries on the dock the switches are split.
- A bar of its own works while the dock is off. A menu that is "on the dock" is gone with the dock, and the menu of the game is back.
- "Hide the game's menu" moved from the dock to this module; a saved choice is taken over.
- Not part of "Arrange with the mouse" of the dock: it has its own lock.

- The buttons of other addons are part of the menu (2026-12-30): a button before the settings opens their panel, on the dock and on the bar of its own. It is no entry of the dock
  any more; a saved arrangement is cleaned, and "off" there is taken over as "Enabled" off. Their settings are on the page of the menu, still saved with the dock.

## To check in the game, both clients

- The panel of the buttons of addons from the dock and from a bar of its own, as a row and as a column; a fight; a button that an addon made by itself.

- Every button of the bar of its own opens its window, in a fight too, without "action blocked".
- Dragging to corners and edges; the column at the left and right edge; after `/reload` it is where it was.
- Turning "A bar of its own" on and off in a fight: it changes after the fight.
- `/reload` in a fight: the bar is there, its buttons work after the fight.
- Notices of the game about talents point at the icon, also on the bar of its own.
- The top left with the arrow and its strip: nothing of the game in the way.
