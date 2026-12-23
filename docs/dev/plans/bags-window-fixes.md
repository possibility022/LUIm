# Plan: corrections for the window of the bags

**Status (2026-12-23): written, not confirmed in the game.** What was built is at the end. The plan it corrects: [one-items-window.md](one-items-window.md).

## The tab with the worn items

**Seen and wanted:** the tab "Worn", which shows what a character wears, is not needed at all. Remove it.

**Decided by the owner (2026-12-23):** the worn items go away entirely. What a character wears does not need to show up in the search
either, nor in the tooltips.

**Notes from reading the code:** the places are `Bags.PLACES` in `modules/bags/places.lua`; `modules/storage/` reads, saves and counts
the worn items.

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

## As it was built

- **Worn items** are gone: no tab, not in the search, not saved. What was saved about them before is dropped when the file is read. The tooltip counts what is in the bags: the
  game counts the worn ones too, so LUIm takes them off again. The setting "Worn items" of the search is gone.
- **The list of what was found** has two lines for each item: its name and number, and below it, over the whole width, the character and the place. The list gets wider with a
  larger font. The longest names with their realm fit in every size of the font; a test checks it. Text was chosen over icons, because it needs no explaining.
- **Favorites** are in a group of their own in the bags by default, which stands first. The group was there before, but turned off. It can still be turned off, and then a favorite
  stays in its usual group. The star, the texts of its tooltips and the rule that LUIm never sells one are as before. The bank keeps its setting, which is off: the
  owner spoke of the bags.

To check in the game:

- `/luim items` and the bags have two tabs, Bags and Bank. The tooltip of something you wear says nothing about it unless there is another one in the bags.
- Search for something that several characters have and click on the number: where it is can be read in full.
- The star, then a click on an item: it moves to "Favorites" as soon as the mouse has left the items. Using it from there works, also in a fight.
