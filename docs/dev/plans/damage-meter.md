# Plan: the look of the damage meter

**Status (2026-12-22): planned, no code is written.** The look was chosen by the owner, the steps are proposed. Do not start before the owner
says so. The meter must keep working, see [scrolling combat text](combat-text.md).

## Goal

The damage meter of the game looks like the owner's Details in Retail 9.0, and fits the rest of LUIm. LUIm does not count anything itself.

## The model: Details in Retail 9.0

From the saved settings (skin "Minimalistic", one window): 310 x 158, at the bottom right (251 from the right edge, 9 from the bottom), locked.
Bars 15.7 high and 1 apart in the color of the class, black at 15 % behind them. Prototype 14.6, white with a thin black outline; "1. Name" at
the left, total and per second at the right, no percentage, no icons, no scroll bar.

## The look

Chosen by the owner on 2026-12-22 from a drawing in the chat: variant C, "neon line", like the [tooltip](tooltip.md). **All of it can be changed in
the settings of LUIm** (the owner's wish).

| Setting | Default | Choices |
|---|---|---|
| Neon line, in the accent | top, chosen | top, bottom, both, none (proposed) |
| Title with the time, the list and the buttons | only under the mouse, chosen | always, under the mouse |
| Height of the bars | 16 | 15 to 40, limits of the game |
| Space between the bars | 2, the least the game allows (1 in the drawing) | 2 to 10 |
| Background | black, 30 % | 0 to 100 % |
| Numbers | total and per second | total; with per second; with the percentage as well |
| Icons | off | on, off |

The defaults without "chosen" come from the drawing and were not changed by the owner. Not chosen: A, like Details, and B, a panel like the chat.

The place of the title stays free while it is hidden, so that the bars do not jump.

## What the game offers

Read in the interface code of the game; the same in Retail and Forever.

- `Blizzard_DamageMeter`, up to three windows. On or off is the CVar `damageMeterEnabled`, which the dock already switches.
- Settings in the Edit Mode: size of the window, height and spacing of the bars, text size, icons, colors of the classes, numbers, background,
  visibility. They are part of a layout of the Edit Mode.
- `C_EditMode.GetLayouts`, `SaveLayouts` and `SetActiveLayout` are open to addons by the documentation. Not tried.
- The values are secret in combat. The class of a player never is.

## Steps

1. **Module `modules/damagemeter/`**, when `Blizzard_DamageMeter` is loaded: background, neon line, title under the mouse, texture and font of
   the bars. LUIm draws these itself. The game keeps filling, sorting and scrolling the bars.
2. **Try first: height, spacing, numbers and icons.** They belong to the game. LUIm writes them into a layout of the Edit Mode of its own, a copy of
   the one in use with a name that starts with `LUIm`; the layouts of the player are never changed (as in rule 3). Out of combat only, and
   when the player lets go of a slider, not at each step. Do not call `DamageMeter:SetBarHeight()` and the like: that writes into the
   tables of the game and can taint them. If the way through the layout does not work, ask the owner; the page then links to the Edit Mode.
3. **The window for one player** and the second and third window get the same look.
4. **Settings page** with the table above, and the layouts of the installer.
5. **In the game**, both clients: a fight alone and in a group, all kinds of lists, resizing, the switch in the dock, no taint errors.

## Limits

- Hook the functions of the game, never replace them, and write nothing into its tables. Points and sizes in the window can be secret: do not
  calculate with them.
- Bars are reused while scrolling, so each one is styled once and must not depend on whom it shows.
- The code of ElvUI is "all rights reserved" and Details has its own license: ideas only, copy nothing.
