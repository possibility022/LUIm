# Plan: information in the dock and on bars of their own

**Status (2026-12-22): steps 1 to 5 are written** (`info.lua`, `bars.lua`, `arrange.lua` and `options.lua` in `modules/dock/`), step 6 is open.
What it should do, the defaults and how the bars are arranged with the mouse were decided by the owner, who then approved the steps. What has to be
checked in the game is in [project-context.md](../project-context.md). Friends, guild and the buttons of addons are plans of their own. Left out for
now: texts of other addons, money of other characters, and clicks that open a window of the game, because that would taint it.

## Goal

Everything the top bar of the old LUI showed is there again, and as much as possible can be configured (the owner, 2026-12-22):

- Every entry can be turned on or off.
- Entries can be moved to a **second bar**, which the player can drag to another place.
- The dock can be **divided**: some entries go to the left edge of the screen, for example, and stand there in a column.
- All of it is set in the settings of LUIm.

## The entries

From `modules/infotext/` of the old LUI; for reading only. "Used" is from the saved settings of the owner in Forever; an entry that was not turned
off counts as used.

| Entry | Shows | Used | Default place |
|---|---|---|---|
| Friends, guild | numbers and lists | yes | dock, [chosen](friends-guild.md) |
| Clock | time | yes | dock, always in the middle |
| Bags | free space | yes | dock |
| Durability | the lowest value; all in the tooltip | yes | dock |
| Gold | money; this session in the tooltip | yes (off in Retail 9.0) | second bar |
| FPS | frames and latency | yes | second bar |
| Instances | number of saved ones; list in the tooltip | yes | second bar |
| Mail | number, or new mail | yes | off, the [minimap](minimap.md) shows it |
| Move speed | percent | yes | off |
| Memory | memory of the addons | yes | off |
| Currencies, talents and loot, equipment set | | mostly off | off |

The owner accepted these places on 2026-12-22.

The old LUI also showed texts of other addons (Questie, Prat, XLoot). They come last, see the [buttons of addons](addon-buttons.md). Money of other
characters needs saved data of its own and comes later.

## The look (proposed)

- Each entry is a narrow cell with an icon and a value in the accent, like friends and guild. Low durability is orange.
- Every bar has the surface of the dock, is as large as its entries need, and is gone when it has none. By default there is one, below the dock and
  its bars for experience.

## How others do it

Looked up on 2026-12-22, from their pages on CurseForge and the code of ElvUI; ideas only.

- **Bazooka, Arcana (once ChocolateBar), Titan Panel:** whole bars at the top or bottom. In Bazooka a bar can also be free, and things are
  moved with the mouse.
- **ElvUI and DTBars2:** any number of panels, each with a fixed number of slots, in a row or in a column; ElvUI can show a panel only under the mouse.
  What is in a slot is chosen from a list.
- **JulsanityUI DataBars:** for each bar a row or a column, automatic or fixed size, space between the entries.

## Arranging

The owner tried dragging, dividing and columns in a drawing in the chat and chose it on 2026-12-22. The settings of each bar are proposed.

The best of these together: bars as free as in ElvUI, but arranged with the mouse instead of lists.

- **"Arrange" in the settings**, like the unlocking of the dock now. Everything that can be moved is lit up; clicks do nothing else meanwhile.
- **Drag an entry** to another place on its bar, or to another bar. **Drop it on a free place** and it becomes a new bar. Dropping entries on each other
  joins them again. This is how the dock is divided.
- **Drag a bar** by its handle. Near an edge of the screen it snaps to it. At the left or right edge it becomes a column, elsewhere a row.
- **For each bar in the settings:** row, column or automatic; size; space between the entries; background; always visible or only under the mouse;
  lock; remove, which puts its entries back into the dock.
- **"Reset"** brings the default arrangement back. Every entry can be placed from the settings page as well, without the mouse.
- The menu of the game, the clock and the switches stay in the dock at first. The switches could be moved as one block later. The menu
  has protected buttons that cannot move in combat; it comes last, if at all.

## Steps

1. **`modules/dock/info.lua`:** a list of entries with `id`, icon, `available()`, value, tooltip, click and events, like the switches in
   `features.lua`. An entry that is off registers no events. Friends and guild use the same list.
2. **`modules/dock/bars.lua`:** the bars from the saved arrangement: a list of bars with place, direction and the `id`s of their entries. The dock is the
   first one. An `id` that the client does not know is kept, but not shown.
3. **Arranging with the mouse**, from the dragging of the dock. Outside of combat; a fight ends it.
4. **Settings** in the page of the dock.
5. **The rest of the entries**, one after the other; talents, loot and sets only where the client has them.
6. **In the game**, both clients: each entry, many bars, all edges, a small screen, another UI scale, a fight, `/reload`.

## Limits

- Both sides of the dock are equally wide because the clock is in the middle, so each entry in the dock counts twice. The settings should say so when
  the dock gets wider than the screen.
- Events wherever there are some. Frames, latency and move speed have none: a timer each second, only while the entry is shown. This is an
  exception from "no polling" for entries the player turned on. Measuring the memory costs a lot: only when the tooltip opens, and
  not in combat.
- Move speed can be secret in combat: then the cell shows a dash. Check every value with `issecretvalue`.
- Start after the bars for experience in `modules/dock/` are committed.

## Settings, round 1 (2026-12-24)

The first of the [three rounds](settings-rounds.md): what a player sees of the dock and cannot change, compared with the old LUI. This table is for all of `modules/dock/`: the
bar, its entries, the bars for experience, the lists of people and the panel with the buttons of addons. Every default is as it was. Checked offline and in the simulator only.

| Element | Can be changed | Missing | Done |
|---|---|---|---|
| Background of the dock and the other bars | now 0 to 100 % | opacity of the panels that open | built; with less of it the edge and the shadow get fainter too. The panels: next round |
| Menu icons | the menu of the game hidden or not | single ones left out | next round |
| Clock | now 12 or 24 hours, and which time, whatever the game says | size of the text, a tooltip with realm and local time | built; the rest: next round |
| Switches | now which ones there are, and with or without their names | their order | built. What a switch has hidden comes back when it is taken off. The order: next round |
| Entries | on, off, bar and place; now the color of the values, accent or white | without icons; icons in the accent | color built; icons: next round |
| Gold | now with silver and copper | | built |
| Frames and latency | now one of the two alone | latency of the connection at home, which the tooltip has | built; home: next round, if wanted |
| Durability | pulse and limit | | |
| Friends and guild | mouse or click, notes, ranks, other games; now the order of the guild and how many rows a list has | "3 / 120" on the dock, the column with the place, size of the text | built; the rest: next round |
| Buttons of addons | mouse or click, which addons, the size of the icons and the number of rows; since 2026-12-30 icons or a list with names, spacing, padding, size of the names | own entries, such as a command of an addon without a button | built. Own entries: the game has no function to run a command, so the owner decides |
| Bars for experience, reputation, honor | strip, line or off, hide the game's; now each of the three, height, percent, numbers or no text, size of the text, color of experience | texture, a strip above the dock | built; the texture: next round |

How it works:

- `switchesOff` has the ids that are not wanted, so a switch that comes later is there by itself. The same goes for `buttonsOut`.
- With all three bars turned off the game shows its own again, although "Hide the game's bars" is on.
- The strip has no text when it is lower than 6, and its text is never larger than the strip is high.

To check in the game:

- The strip with a height of 4, 16 and 24, below the dock and with a bar that follows the dock.
- Turning the switches "Chat" and "Group" off while the chat and the frames are hidden: both come back.
- The clock with the time of the realm and of the computer, when those differ.
- The panel with the buttons of addons at the smallest and largest size, with buttons that addons made themselves.
- The list with names: tooltip, left and right click on a name, also for a button that its addon made by itself, and a menu that opens at a button.

## Settings, round 2 (2026-12-24)

By the [rules of order and naming](settings-rounds.md#round-2-rules-of-order-and-naming). Every setting is still there, under the same saved key and with the same default. Each section has "Reset" while
something in it was changed. Not tried in the game.

| Page | Before | Now |
|---|---|---|
| Dock, page "General" | nine sections | "Look", "Menu, clock and switches", "Progress bars", "Position" |
| | "Hide the game's menu" in "Look"; "Threat Meter" as a section of its own | both in "Menu, clock and switches"; the choice of the threat meter is there while there are two |
| | "Experience and reputation" | "Place"; the section is folded while it is "Off". In the installer "Place of the progress bars" |
| | "Reset Position" went to the defaults | "Reset" of the section, to the installed layout |
| "Information" | one page | two tabs, "Places" and "Content" |
| Tab "Places" | "Bars" with everything about a bar; "Size", "Space between the entries" | "Bars" (order and look) and "Position of the bar"; "Scale", "Spacing" |
| | a button that resets all entries and bars | "Reset" in the heading of "Arrange", which does the same; the look and the place of one bar have links of their own |
| Tab "Content" | durability, friends and guild, buttons of addons were on the first page | they are here, below "Values" (before: "Content"). While an entry is on no bar, its section is folded, locked, and says where to turn it on |
| | "Color of the values", "Rows of the lists", "Open the lists by a click", "Open the panel by a click", "Collect the buttons of addons" | "Color", "Rows", twice "Open by a click", "Enabled" |
| Ranges | position ±1500, and -1500 to 0 | ±2500 and ±1500 as everywhere; the dock never leaves the screen |

The place of a bar goes back to "Below the minimap" for the first one, and to "Below the dock" for the others. The link looks at what the bar follows, not at numbers from before.

To check in the game: both tabs of "Information"; "Reset" of a bar that was dragged away, and of "Arrange"; "Enabled" of the buttons of addons, off and on; the progress bars off and on.

## Settings, round 3 (2026-12-24)

Does it hold with values nobody planned for? Tried offline: every setting of all three pages with its smallest and its largest value, all of them at once with every switch on and off, nearly all entries on one bar in every place,
direction, spacing and scale at a map of 120 and of 400, the lists and the panel with the buttons at every scale, with 60 long names and with 90 buttons. `tests/dock_info.lua`, `tests/dock_people.lua` and
`tests/dock_buttons.lua`, "Values nobody planned for" or "The largest icons", keep doing it. **Not tried in the game.** No key, default or range has changed.

| What was tried | What was wrong | Now |
|---|---|---|
| Dock with a large scale, or with many entries | wider than the screen, both ends could not be reached | as large as the screen allows; the page "Information" says so |
| Another bar with a large scale, as a row, a column or a line at the top | longer than the screen | the same |
| Bar at a small map with a large scale or a long value | the value was cut off | the bar gets as much smaller as the widest entry needs, or all rows on a low screen |
| List of friends or guild at a large bar | wider than the screen; only one person at a time where there was little room | smaller, so that at least 5 rows fit |
| Panel with the buttons of addons: large icons, many rows | higher than the screen, or over its bar | smaller |
| A bar "Only under the mouse" with a list or the panel | the bar disappeared while the mouse was on the list, which hung at nothing | the bar stays until the list closes |
| "Direction" of a line at the top; all of the look of a bar that is off | did nothing | disabled |
| "Frames and latency", "Gold with silver and copper", and the sections of durability, friends and buttons, while their entry is off or on a bar that is off | did nothing | disabled |
| "Names of the switches" without any switch | did nothing | disabled |
| "Height", "Text", "Font size" and "Hide the game's bars" while experience, reputation and honor are all off | did nothing | disabled |

Looked at and left:

- Several bars with rows of their own on the same side of a small map can still lie on each other at the largest scales: each of them stays on the screen, and there is no room for all.
- The picture in the installer does not count the strip with the progress bars as part of the dock, as before.

To check in the game: the dock at 200%, and a click on an icon of its menu then; the bar at the minimap with a map of 120 and "Scale" of 200%; a list on a bar with "Only under the mouse".

## Several currencies (2026-12-30)

The game lets only as many currencies be shown on its backpack as fit on it (`BackpackTokenFrame:GetMaxTokensWatched`, at least one), and LUIm hides that backpack. So LUIm has a choice
of its own in `core/currencies.lua`: what the game shows, plus what is ticked in the settings, minus what is unticked there. The dock shows all of them, each with its icon when there are
several, and the window of the bags has them in a line above the search. A currency below a folded heading of the game's currency window is not offered: unfolding it would change the
game's list. **Not tried in the game.**

To check in the game, both clients: the choice in "Information", tab "Contents", and on the page "Bags"; the line in the bags, its tooltips, many currencies, another character's bags and
back; the dock with a row and a column; a change of "Show on Backpack" in the game.

## Review of 2026-12-25

Each correction has a check in `tests/dock_info.lua` or `tests/dock_people.lua` that fails with the old code. **Not tried in the game.**

| Where | What was wrong | Now |
|---|---|---|
| "Free bag slots" on a bar whose place is "Off" | the button for the bags was missing in the menu too, so the dock had none | it is in the menu while the entry cannot be seen |
| Friends or guild on such a bar | every event about the guild or the friends lists drew the whole dock again | nothing happens |

To check in the game: turn the bar with "Free bag slots" off and on again; the button for the bags goes to the menu and back.

## The whole row of friends and guild can be clicked (2026-12-30)

A click on a row opens a whisper wherever it lands, not only on a text. The click is still answered by Blizzard's code alone: a row is made from the template for links in a text, and its one link is a
see-through texture (`media/blank.tga`) as wide and high as the row, over the columns. Alt-click invites as before. **Not tried in the game.**

To check in the game, on both clients: a click on the empty space of a row, between the columns and at its ends opens a whisper, for a friend on Battle.net, a friend of the realm and a member of the
guild; the right button opens the menu of the player there; Shift-click as on a name in the chat; Alt-click invites; no error that an action was blocked afterwards.
