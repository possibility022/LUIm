# Plan: the look of the damage meter

**Status (2026-12-23): steps 1, 3 and 4 are written** (`modules/damagemeter/`). Step 2 is left out and waits for the owner, see there; step 5 is
open. The look was chosen by the owner, who then approved the steps. The meter must keep working, see [scrolling combat text](combat-text.md).

## Goal

The damage meter of the game looks like the owner's Details in Retail 9.0, and fits the rest of LUIm. LUIm does not count anything itself.

## The model: Details in Retail 9.0

From the saved settings (skin "Minimalistic", one window): 310 x 158, at the bottom right (251 from the right edge, 9 from the bottom), locked.
Bars 15.7 high and 1 apart in the color of the class, black at 15 % behind them. Prototype 14.6, white with a thin black outline; "1. Name" at
the left, total and per second at the right, no percentage, no icons, no scroll bar.

## The look

Chosen by the owner on 2026-12-22 from drawings in the chat: look D, "thin lines", with the neon line of the [tooltip](tooltip.md). **All of it can
be changed in the settings of LUIm** (the owner's wish).

One entry is 23 high: the text at the top, below it a line of 3 px in the color of the class with a small glow, as long as the damage. Behind the
line runs a dark one (black, 35 %) over the whole width. "1. Name" at the left in the color of the class, the numbers at the right in white,
Prototype 16 with a thin black outline.

| Setting | Default | Choices |
|---|---|---|
| Neon line, in the accent | top, chosen | top, bottom, both, none |
| Title with the time, the list and the buttons | only under the mouse, chosen | always, under the mouse |
| Height of an entry | 23, chosen | 15 to 40, limits of the game |
| Space between the entries | 6, chosen | 2 to 10, limits of the game |
| Background | black, 30 %, chosen | 0 to 100 % |
| Numbers | total and per second, as in Details | total; with per second; with the percentage as well |
| Icons | off, as in Details | on, off |

Not chosen: full bars, half transparent bars with a bright left edge, and bars that fade out. Six entries need about 174, more than the 158 of the
old window; the game scrolls the rest, and its window can be made up to 400 high.

The place of the title stays free while it is hidden, so that the bars do not jump.

## What the game offers

Read in the interface code of the game; the same in Retail and Forever.

- `Blizzard_DamageMeter`, up to three windows. On or off is the CVar `damageMeterEnabled`, which the dock already switches.
- Settings in the Edit Mode: size of the window, height and spacing of the bars, text size, icons, colors of the classes, numbers, background,
  visibility. They are part of a layout of the Edit Mode.
- `C_EditMode.GetLayouts`, `SaveLayouts` and `SetActiveLayout` are open to addons by the documentation. Not tried.
- One of its styles, `Enum.DamageMeterStyle.Thin`, already puts the bar below the text. It is the base for look D; the bar only has to become 3 px
  high. The Edit Mode offers this style too.
- The values are secret in combat. The class of a player never is.

## Steps

1. **Module `modules/damagemeter/`**, when `Blizzard_DamageMeter` is loaded: background, neon line, title under the mouse, texture and font of
   the bars. LUIm draws these itself. The game keeps filling, sorting and scrolling the bars.
2. **Try first: style, height, spacing, numbers and icons.** They belong to the game. LUIm writes them into a layout of the Edit Mode of its own, a copy of
   the one in use with a name that starts with `LUIm`; the layouts of the player are never changed (as in rule 3). Out of combat only, and
   when the player lets go of a slider, not at each step. Do not call `DamageMeter:SetBarHeight()` and the like: that writes into the
   tables of the game and can taint them. If the way through the layout does not work, ask the owner; the page then links to the Edit Mode.

   **Decided by the owner and built (2026-12-23), not tried in the game:** the second of the two ways below, see [follow-ups.md](follow-ups.md). By the documentation of the game `EDIT_MODE_LAYOUTS_UPDATED` is sent synchronously. When an addon
   calls `SetActiveLayout`, the Edit Mode would therefore take over the layout for all its frames in the addon's name: action bars, unit frames and
   the meter itself, whose code then may not calculate with secret values any more. That is the damage that `SetBarHeight()` would do, only wider.
   The simulator does nothing at these calls, so it could not show more. Two ways were left:
   - LUIm makes the text of a layout with `C_EditMode.ConvertLayoutInfoToString`, a copy of the one in use with other values for the meter, and the
     player pastes it into "Import" of the Edit Mode. The game does the rest itself, so nothing can be tainted. This is what comes if the other way does harm.
   - LUIm saves the layout itself and reloads the interface at once. Whether the layout is kept, and whether the moment before the reload does harm,
     only the game can show.

   The settings page also says what to set in the Edit Mode and what the values are now. Neither the thin style of the game nor its setting for
   icons is needed: LUIm arranges the text, the line and the icon itself.
3. **The window for one player** and the second and third window get the same look.
4. **Settings page** with the table above, and the layouts of the installer.
5. **In the game**, both clients: a fight alone and in a group, all kinds of lists, resizing, the switch in the dock, no taint errors.

## Limits

- Hook the functions of the game, never replace them, and write nothing into its tables. Points and sizes in the window can be secret: do not
  calculate with them.
- Bars are reused while scrolling, so each one is styled once and must not depend on whom it shows.
- The code of ElvUI is "all rights reserved" and Details has its own license: ideas only, copy nothing.

## Settings, round 1 (2026-12-24)

The first of the [three rounds](settings-rounds.md): what a player sees of the damage meter and cannot change, compared with Details in the owner's old settings and Forever Meter 1.18.2. Every default is as it was. Checked offline and in the simulator
only.

| Element | Can be changed | Missing | Done |
|---|---|---|---|
| Place, size, height of an entry, space, numbers, icons of the game, when it is seen | in the Edit Mode of the game, some with the button "Set up the Edit Mode" | | left to the game: see `modules/damagemeter/editmode.lua` |
| Background, neon line | yes | color of the background | next round, for all panels together, if wanted |
| Title | always or under the mouse; now its size, 8 to 18 | without the buttons | size built |
| Names | font, size; now in the color of the class or white | outline; without the number in front | color built. The outline: next round. The number is written by the game |
| Numbers on the right | with the names | a size and color of their own | next round, if wanted |
| Line of an entry | now its thickness (1 to 12), its texture, the glow, and how dark the line behind it is | the color, for those who want all alike | built; one color: next round |
| Window for one player | as above | how dark it is at least | left: it opens above other things |
| Own entry | nothing | a mark | next round: it is only known by the name, or while the game lays it over the list |
| Sound or color for a high place, reset by itself, columns | | | left: they need the values, which are secret in a fight, or change a setting of the meter |

How it works:

- A thick line is cut down where an entry is too low: the text keeps at least 8. The line of 3 that LUIm has by default fits everywhere.
- "Plain" is the texture of before, in the full color. The textures of LUIm and SharedMedia are darker.
- Everything is done with methods of the frames, as before. Nothing is read from an entry.

To check in the game: a thick line with a texture in a fight and while scrolling, also of the own entry at the edge of the list; a title of 18 beside its buttons; turned off, the bars have their
picture back.

## Settings, round 2 (2026-12-24)

By the [rules of order and naming](settings-rounds.md#round-2-rules-of-order-and-naming). Every setting is still there, under the same saved key and with the same default. Each section has "Reset" while
something in it was changed. Not tried in the game.

- "Font" is in "Window" now, because the title has it too. "Size of the title" is "Font size of the title", "Size of the text" is "Font size".
- "Dark line behind it" is "Background", in the section "Line of an entry".
- "Window" begins with the title and ends with background and neon line, as everywhere.
- "Edit Mode" stays as it was: its height, space and numbers are settings of the game, so "Reset" leaves them alone.

To check in the game: "Reset" of each section while the meter is open, outside of a fight and in one.

## Settings, round 3 (2026-12-24)

Does it hold with values nobody planned for? Tried offline: every setting with its smallest and its largest value, and all of them at once, with entries of 15 and of 40 and the text of the game at 150 %; then the module off, which has
to give everything back. `tests/damagemeter.lua`, "Values Nobody Planned For", keeps doing it. **Not tried in the game.** No key, default or range on the page has changed.

| What was tried | What was wrong | Now |
|---|---|---|
| "Neon line" at the bottom, or at both ends, in the picture of the installer | the lower line was missing | it is there |

To check in the game: a font of 24 and a line of 12 with the lowest entries; a title of 18.
