# Plan: the minimap

**Status (2026-12-22): steps 1, 2, 3 and 5 are written** (`modules/minimap/`). Step 4 is a plan of its own,
[addon-buttons.md](addon-buttons.md), step 6 is open. The look was chosen by the owner, who then approved the steps. What has to be checked
in the game is in [project-context.md](../project-context.md).

## Goal

A square minimap that looks like the rest of LUIm, without the parts of the game around it and without buttons of addons. Those
move to a panel of the dock, see [addon-buttons.md](addon-buttons.md).

## How it is now

The minimap of the old LUI, from the saved settings of the owner in Forever (2026-11-19):

- Square, 1.2 times the size of the game's, near the bottom right corner. In Retail 9.0 it was there too.
- The colored corner pieces of LUI are turned off (`ShowTextures = false`).
- The name of the zone and the coordinates are always shown, font size 11. In Retail 9.0 the coordinates were off.
- Right click opens the tracking menu. The clock of the game is hidden; the dock of LUIm has one.
- Several installed addons have a button at the minimap.

## The look

Chosen by the owner on 2026-12-22 from a drawing in the chat, not from a picture of the game: variant C, "neon corners". The numbers are
pixels of that drawing; check them in the game.

| Part | Value |
|---|---|
| Map | square, 250 wide |
| Edge and shadow | 1 px, black, with the soft shadow of the unit frames |
| Corner pieces | an angle at each corner, 44 long and 2 thick, 6 outside of the map, in the accent with a glow |
| Texts | the zone at the top, the coordinates at the bottom right, on the map; only while the mouse is over it |
| Buttons of addons | none (changed by the owner on 2026-12-22); they are in the dock |
| Mail | bottom left, always shown while there is mail |

The corner pieces are a new form of those of LUI, which the owner had turned off there. They are drawn for LUIm by `tools/textures.lua`, and
an option turns them off.

Not chosen: A, only the map, and B, a strip with the texts above the map.

## Steps

1. **Module `modules/minimap/`:** square mask, size and place, edge and shadow from `core/style.lua`, zoom with the mouse wheel. Turning it off
   brings everything of the game back.
2. **Texts:** the zone from the events `ZONE_CHANGED`, `ZONE_CHANGED_INDOORS` and `ZONE_CHANGED_NEW_AREA`; the coordinates by a timer, see below.
3. **Signs of the game:** mail, crafting orders, difficulty of the instance and the button of the expansion get places on the map. The eye of
   the group finder stays where the dock left it. The tracking menu opens with a right click.
4. **Buttons of addons:** the panel of the dock takes them, a part of its own.
5. **Settings page and layouts** of the installer.
6. **In the game**, Forever first: pings, tracking, mail, zoom, `/reload` in combat, Edit Mode, a dungeon, turning the module off.

## Exception from the rules, allowed by the owner on 2026-12-22

The game has no event for the coordinates, so they are read by a timer, although `AGENTS.md` does not allow polling: a few times a second, and
only while the mouse is over the map. The timer stops when the mouse leaves.

## How it is built

- The map moves into a frame of LUIm, as in the old LUI, and `MinimapCluster` is hidden. With it go the clock, the calendar, the tracking
  button, the menu for addons and, in Forever, the sign for day and night and the coordinates of the game. The way of the old LUI was
  chosen because the cluster lays out its parts itself and Edit Mode scales the map inside of it.
- Mail and crafting orders are at the bottom left, the difficulty at the top left, the button of the expansion at the top right. The game puts
  them back now and then; hooks place them again and remember where the game wants them. Forever has no sign for the difficulty.
- The tracking menu is the one of the game's button, opened under the mouse by an area that takes only right clicks.
- Buttons of addons keep their distance to the edge when the size changes, see `core/mapbuttons.lua`. Nothing else of other addons is touched here.

## Limits

- LUIm does not set the global `GetMinimapShape`, with which addons ask for the shape of the map: `AGENTS.md` does not allow it, and with the
  buttons in the dock it is not needed. If the dock is off, they stand in a circle around the square map.
- The game takes a ping only within the circle that fits into the square, not in its corners.
- A map that another addon has moved already is left alone; LUIm says so in the chat.
- `Minimap` must not be clicked by code of LUIm: a ping is protected. Left clicks go through to the game.
- Size and place change only outside of combat.
- In instances the game gives no coordinates; the text is empty then.
- The minimap of the old LUI and the one of LUIm must not both be on.
- The code of ElvUI is "all rights reserved": read it, copy nothing.

## Settings, round 1 (2026-12-24)

The first of the [three rounds](settings-rounds.md): what a player sees of the minimap and cannot change, compared with the old LUI. Every default is as it was. Checked offline
and in the simulator only.

| Element | Can be changed | Missing | Done |
|---|---|---|---|
| Size, place | yes | | |
| Neon corners | on or off | their size | next round, if wanted |
| Edge and shadow | nothing | | left: the look of LUIm |
| Name of the zone | on or off; now also without the mouse, and in the color of the area (own faction, other one, contested, sanctuary) | its place | built; places: next round |
| Coordinates | on or off; now 0 to 2 decimals | without the mouse, as the old LUI had it | decimals built. The rest is a question for the owner, see below |
| Size of the texts | yes | font, outline | next round |
| Signs: mail, difficulty, expansion | now their size, all together | their corners, hiding one | size built; the rest: next round |
| Buttons of addons | in the [dock](dock-info.md) | | |
| Zoom | the mouse wheel | going back by itself after a while | left out: the game keeps the state of its zoom buttons itself, and it would be wrong after a zoom of ours |

The colors are "Good", "Bad", "Neutral" and "Sanctuary" of the page "Colors". Without the mouse nothing runs: the name of the zone has events.

**Question for the owner:** the old LUI showed the coordinates all the time. The game has no event for them, so they would have to be asked for five times a second, or once a second
while the character moves. So far that is only allowed while the mouse is over the map.

To check in the game: the name of the zone after a login, a loading screen and in a city; its color in contested areas; the signs at 50 % and 200 %, with mail and in a dungeon.

## Settings, round 2 (2026-12-24)

By the [rules of order and naming](settings-rounds.md#round-2-rules-of-order-and-naming). Every setting is still there, under the same saved key and with the same default. Each section has "Reset" while
something in it was changed. Not tried in the game.

- "Size of the signs" is now "Scale of the signs", because it is in percent.
- "Reset Position" is now "Reset" in the heading of "Position".

To check in the game: "Reset" of the position while the map is unlocked, and with the layout "Compact"; a change in a fight still waits for its end.

## Settings, round 3 (2026-12-24)

Does it hold with values nobody planned for? Tried offline on both clients: every setting with its smallest and its largest value, all of them at once, and every size of the map with every scale of the signs, size of the font and number of
decimals. `tests/minimap.lua`, "Values Nobody Planned For", keeps doing it. **Not tried in the game.** No key, default or range has changed.

| What was tried | What was wrong | Now |
|---|---|---|
| Large signs on a small map | difficulty, button of the expansion and letter lay on each other | only as large as there is room for: 200% needs a map of 164 |
| Large signs, name of the zone | the name ran through them | it begins beside them, however large they are |
| Name of the zone on a small map | three or four letters were left between the signs | it has room for a usual name. There it goes over the signs, and is not larger than the map allows |
| Coordinates with a large font on a small map | ran over the letter for mail and out of the map | only as large as there is room for |
| A profile from a text with a map smaller than the slider allows | the signs would have had no size | the size has to be 120 to 400 |

To check in the game: a map of 120 with the signs at 200%, in a dungeon and with mail; the longest name of a zone there; coordinates with two decimals and a font of 24.
