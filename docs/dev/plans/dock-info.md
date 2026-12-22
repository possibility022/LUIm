# Plan: information in the dock and on a second bar

**Status (2026-12-22): planned, no code is written.** What it should do was decided by the owner, the defaults and the steps are proposed. Do not
start before the owner says so.

## Goal

Everything the top bar of the old LUI showed is there again, and as much as possible can be configured (the owner, 2026-12-22):

- Every entry can be turned on or off.
- Entries can be moved to a **second bar**, which the player can drag to another place.
- All of it is set in the settings of LUIm.

## The entries

From `modules/infotext/` of the old LUI; for reading only. "Used" is from the saved settings of the owner in Forever; an entry that was not turned
off counts as used.

| Entry | Shows | Used | Default place (proposed) |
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

The old LUI also showed texts of other addons (Questie, Prat, XLoot). They come last, see the [buttons of addons](addon-buttons.md). Money of other
characters needs saved data of its own and comes later.

## The look (proposed)

- Each entry is a narrow cell with an icon and a value in the accent, like friends and guild. Low durability is orange.
- The second bar has the surface of the dock and is only there when it has entries. It is as wide as they need, and starts below the dock and
  its bars for experience.

## Settings

- For each entry: off, dock or second bar; and its order.
- For the second bar: size, lock, and a button that puts it back.

## Steps

1. **`modules/dock/info.lua`:** a list of entries with `id`, icon, `available()`, value, tooltip, click and events, like the switches in
   `features.lua`. An entry that is off registers no events. Friends and guild use the same list.
2. **The second bar:** take the dragging of the dock and use it for both. Neither bar is protected, but moving is only for outside of combat.
3. **Settings** in the page of the dock.
4. **The rest of the entries**, one after the other; talents, loot and sets only where the client has them.
5. **In the game**, both clients: each entry, many entries at once, dragging, a small screen, a fight, `/reload`.

## Limits

- Both sides of the dock are equally wide because the clock is in the middle, so each entry in the dock counts twice. The settings should say so when
  the dock gets wider than the screen.
- Events wherever there are some. Frames, latency and move speed have none: a timer each second, only while the entry is shown. This is an
  exception from "no polling" for entries the player turned on. Measuring the memory costs a lot: only when the tooltip opens, and
  not in combat.
- Move speed can be secret in combat: then the cell shows a dash. Check every value with `issecretvalue`.
- Start after the bars for experience in `modules/dock/` are committed.
