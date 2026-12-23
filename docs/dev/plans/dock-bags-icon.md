# Plan: one icon for the bags on the dock

**Status (2026-12-23): written, not confirmed in the game.**

**Seen:** the dock has two icons that open the bags: "Bags" among the buttons of the menu (`modules/dock/menu.lua`) and "Free bag slots"
among the entries with information (`modules/dock/info.lua`).

**Wanted:** one icon that shows and does everything.

**Suggestion, approved:** keep "Free bag slots", which has the number, the list of the bags in its
tooltip and the same click, and take "Bags" out of the menu. A player who has turned that entry off still needs a way to the bags.

## As it was built

- "Free bag slots" stays as it is, on whatever bar the player has put it. The menu has the button "Bags" only while that entry is turned off, or where the client cannot
  count the places. The arrangement that is saved is not changed.
- Turned on or off in a fight, the menu follows at its end, because its buttons are protected.

To check in the game:

- One icon for the bags on the dock, with the number, and a click opens and closes the bags.
- "Free bag slots" turned off on the page "Information" of the dock: "Bags" is back in the menu, before the gear, and works. Turned on again: it is gone from the menu.
