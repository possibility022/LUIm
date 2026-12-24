# Plan: the bar with information at the minimap

**Status (2026-12-23): written, not tried in the game**, see "As it was built" at the end. It changes where the second bar of [dock-info.md](dock-info.md) starts.

**Seen:** the bar below the dock with money, frames per second and saved instances does not fit there at all.

**Wanted:**

- For now the bar is at the minimap.
- It can still be moved, as it can now.
- The settings, or the installer, offer several ready-made arrangements of this bar to choose from.

At first none of three proposals suited the owner (under the minimap, on the dock, shown only under the mouse); after other ideas
they settled on the minimap for now.

**Decided by the owner (2026-12-23):** by default the bar is below the minimap. Above the minimap is one more arrangement to choose.

**Suggestion of the agent who wrote this, approved by the owner:**

- At the minimap the bar is as wide as the map and goes with it when the map is moved or resized.
- Further arrangements next to these two: a thin line at the top edge of the screen; below the dock as now; off.

## As it was built

- Page "Information" of the dock, tab "Places", section "Position of the bar", row "Place", for each bar: below the minimap (the default), above it, a line at the top of the screen, below the dock, a place
  of its own, off. In the installer there is nothing to choose: the settings offer all of it, and dragging still works. "Off" keeps the entries of the bar.
- **Saved arrangements stay.** Only who never changed the bars gets the new default. A bar that followed the dock is saved with `to = "dock"` from now on.
- **At the map** the bar is exactly as wide as the map, in as many rows as its entries need. If there is no room on the chosen side, it is on the other one. The minimap module tells with
  the callback `MinimapChanged` and `Map:GetArea()` where the map is. Without the minimap of LUIm the bar is below the dock, as before.
- **The line** is 16 high, as wide as the screen and lies below everything else. Its entries are beside the dock, on the left because the game has its buffs on the right.
- **Moved for it:** the columns of the arrangements for Bartender4 with the layout "LUI" begin 32 lower and have a scale of 0.89 in place of 0.95, because the bar needs the space below
  the map and the raid frames are below the columns. Bars that are installed already stay where they are until an arrangement is installed again. The default
  place for bars of capturing (only used when the player turns it on) is 32 further from the map.

To check in the game:

- The bar below the map from the login on, with every value; the size of the map changed, the map dragged, `/reload`, also in a fight (there it is at the dock until the end).
- Gold with many digits: does it still look right, in one row or in two? The font at the UI scale in use.
- "Above the minimap" with the layout "Compact"; "Line at the top": is it thin enough, is anything of the game in the way? With the menu for groups in the upper left corner.
- With columns of action bars that were installed before: at a height of 1080 the bar covers their upper end in the layout "LUI". Installing the arrangement again helps.
