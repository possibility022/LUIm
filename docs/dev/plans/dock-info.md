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
