# Plan: the minimap

**Status (2026-12-22): planned, no code is written.** The look was chosen by the owner, the steps are proposed, and one question is
open (below). Do not start before the owner says so.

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

## To be decided by the owner

- **Coordinates:** the game has no event for them. The owner wants them (2026-12-22), but has not yet agreed to
  the timer they need, against the rule of no polling. Proposed: a few times a second, and only while the mouse is over the map, because
  they are not visible otherwise.

## Limits

- LUIm does not set the global `GetMinimapShape`, with which addons ask for the shape of the map: `AGENTS.md` does not allow it, and with the
  buttons in the dock it is not needed. If the dock is off, they stand in a circle around the square map.
- The old LUI takes the minimap out of the game's frame (`MinimapCluster`), which Edit Mode moves. Whether LUIm does the same or leaves it
  in there has to be tried, with an eye on taint; ask the owner if only a workaround is left.
- `Minimap` must not be clicked by code of LUIm: a ping is protected. Left clicks go through to the game.
- Size and place change only outside of combat.
- In instances the game gives no coordinates; the text is empty then.
- The minimap of the old LUI and the one of LUIm must not both be on.
- The code of ElvUI is "all rights reserved": read it, copy nothing.
