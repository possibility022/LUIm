# Plan: corrections for the window of the bags

**Status (2026-12-23): reported by the owner from the game, not started.** The plan it corrects: [one-items-window.md](one-items-window.md).

## The tab with the worn items

**Seen and wanted:** the tab "Worn", which shows what a character wears, is not needed at all. Remove it.

**Notes from reading the code:** the places are `Bags.PLACES` in `modules/bags/places.lua`. The owner spoke of the tab only, so keep
reading and saving the worn items for the tooltips and the search unless the owner says otherwise. The search then has to show a worn item
without a tab to go to.

## The list of what was found elsewhere

**Seen:** after a click on the number of results in other places, the field that says where an item is is too narrow and cuts the text
off.

**Wanted:** where each item is can be read in full. The owner is open to icons or something of that kind.

**Decided by the owner (2026-12-23):** the agent who builds it chooses what works best.

**Notes from reading the code, not checked in the game:** `modules/bags/elsewhere.lua` gives the column `where` a fixed width of 118 in a
list 400 wide, without wrapping, and writes the name of the character and the name of the place into it.

## Favorites get a section of their own

**Seen:** the button for favorites does not work well for the owner, because what it means gets mixed up.

**Wanted:** a favorite is still never sold by itself, and it also leaves its usual group and moves into a group of its own in the bags.

**Notes from reading the code, not checked in the game:** the marks are in `modules/bags/favorites.lua` (`Bags.IsFavorite`, callback
`FavoritesChanged`), the groups of the bags in `modules/bags/groups.lua`.
