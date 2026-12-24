# Plan: the look of the tooltip

**Status (2026-12-22): steps 1 to 5 are written** (`modules/tooltip/`), step 6 is open. The layout and the look were chosen by the owner, who
then approved the steps. After the first try in the game the head became smaller and lost guild and class, see [tooltip-fixes.md](tooltip-fixes.md);
the numbers below are the new ones. What has to be checked in the game is in [project-context.md](../project-context.md).

## Goal

The tooltips of the game look like the rest of LUIm. What stands in them stays the work of the game and of other addons.

## How it is now

The tooltip of the old LUI, from the saved settings of the owner in Forever (2026-11-19). In Retail 9.0 it was off, and TipTac was used.

- Nearly the defaults: black background of 80 %, border of the game in gray (0.3 / 0.3 / 0.3).
- Health bar above the tooltip, 6 high, texture "Flat" (the owner's choice), in the color of the class or reaction, with numbers.
- Names of guilds in blue, the own guild in green.
- A fixed place on the right: anchor `RIGHT`, X -550, Y 330.

**What the owner did not like about it (2026-12-22):** with every character the information stood in a slightly different place, so that the
level was hard to find, and the numbers of the health were too small. The likely reason: the game makes a tooltip as wide as its longest line
and leaves out lines that are empty (guild, target), and LUI held it by the middle of its right edge, so it grew in three directions.

## Units always look the same (wanted by the owner)

The tooltip of a character or creature has a fixed layout; each piece of information always has the same place:

- **Fixed corner:** the top left corner stays where it is, a longer tooltip only grows down.
- **Fixed width** for units, whatever the texts are. Names that are too long are cut off or written smaller.
- **Fixed rows:** the level in a place of its own, the name, race or kind, health, target. A row without content stays empty.
- **Large numbers for the health**, on a bar of 17 high instead of 6.
- What the game or other addons add comes below, and cannot move the rest.

Items and spells keep the width that their text needs, but use the same corner.

How: LUIm draws these rows itself in a head of the tooltip. The lines of the game that say the same have to go then; `TooltipDataProcessor`
of the game lets addons skip lines, but whether that covers the level and the guild has to be tried. If it does not, ask the owner.

What came of it: the lines with the name, the level, the kind and "Corpse" have a type of their own and are left out. In Forever the game does not use
the one for the level, so that line stays there. The line with the guild has no type in any client. The owner decided that guild and class are not in the
head, only in the lines of the game.

## The look

Chosen by the owner on 2026-12-22 from a drawing in the chat, not from a picture of the game: variant C, "neon line". The numbers are pixels of
that drawing; check them in the game.

| Part | Value |
|---|---|
| Background | black, 80 % |
| Edge | 1 px, black; at the top a line of 2 px in the accent with a glow |
| Width for units | 220 |
| Level | large (17), in a square of 34 at the left of the name and the race |
| Name | 13, in the color of the class or reaction; items in the color of their quality |
| Health | a bar over the whole width in the color of the class or reaction; 12 for the percentage at the left and the health at the right |
| Race | green for the own faction, red for the other one, whose players also have a slightly red background |
| Below | target |

Not chosen: A, a calm panel without color, and B, an edge in the color of the class, the reaction or the quality.

## Steps

1. **Module `modules/tooltip/`:** background, edge and neon line for `GameTooltip`, the comparison and link tooltips and the others of the game.
   Turning it off brings the look of the game back.
2. **Neon line** from the same texture as the corners of the [minimap](minimap.md), in the accent; it follows `ColorsChanged`.
3. **Head for units** with the fixed rows and the health, see above.
4. **Place:** a fixed corner for tooltips that the game puts in its default corner; it can be moved. Those at a button stay there.
5. **Settings page and layouts** of the installer. Options: hide in combat for units, scale.
6. **In the game**, Forever first: units, items with comparison, spells, quests with rewards, the world map, all of it in a fight and in a
   dungeon, with TellMeWhen, Auctionator and others that add lines.

## Limits

- The size of a tooltip can be secret. Neither the backdrop functions of the game nor code of LUIm may calculate with it. LUI keeps the
  parts of the game's own border (`NineSlice`) and only changes their look; `LUIm:CreateBackdrop` uses anchors alone and may work too. To be tried.
- Scripts of the tooltip are only hooked, never replaced: LUI had errors with quest rewards from that.
- Name, class, reaction and health of a unit can be secret in combat. They go straight to the texts and the bar, without a calculation. The
  percentage needs `UnitHealthPercent` of the game.
- Tooltips for which `IsForbidden()` is true, such as the one of the shop, are left alone.
- The tooltips of the old LUI and of LUIm must not both be on.
- The code of ElvUI is "all rights reserved": read it, copy nothing.

## Settings, round 1 (2026-12-24)

The first of the [three rounds](settings-rounds.md): what a player sees of the tooltips and cannot change, compared with the old LUI. Every default is as it was. Checked offline
and in the simulator only.

| Element | Can be changed | Missing | Done |
|---|---|---|---|
| Place | yes; now also at the mouse | | built |
| Scale | yes | | |
| Background | red for the other faction; now 0 to 100 % | a color | opacity built; color: next round, if wanted |
| Neon line | now on or off | | built |
| Head of a unit | now its width, 180 to 400 | sizes of its texts | width built; sizes: next round |
| Bar with the health | now its texture | height, without the numbers | texture built; the rest: next round |
| Target | nothing | leaving the row out | next round: the lines of the game begin right below it |
| When it is shown | units hidden in combat; now also units on unit frames, and spells in combat | a key that shows them all the same | built; the key: next round |
| Texts of the game | nothing | font, size | left: they are the fonts of the game, which other windows use too |

How it works:

- At the mouse means the anchor of the game for that, set right after the game has chosen the default place. Tooltips with a place of their own, such as those of buttons, stay there.
- "Hide on unit frames" asks whose frame owns the tooltip, also for frames of the game and of other addons. The world and nameplates have none.
- "Hide spells in combat" is for spells, buttons of pets and macros, in the tooltip of the game only. Items and auras stay. Nothing about a spell is read.

To check in the game: a fight with "Hide spells in combat", with and without the addon TellMeWhen; "At the mouse" with units in the world, and with the unit frames; the width of 180
with long names; an open tooltip when a fight begins.

## Settings, round 2 (2026-12-24)

By the [rules of order and naming](settings-rounds.md#round-2-rules-of-order-and-naming). Every setting is still there, under the same saved key and with the same default. Each section has "Reset" while
something in it was changed. Not tried in the game.

- The new section "Visibility" has what hides tooltips: units in combat, spells in combat, on unit frames. They were in "Characters and creatures" and in "Spells", which is gone.
- "At the mouse" is still the first row of "Position", and the only one that can be changed while it is on. "Reset Position" is now "Reset" in the heading, and turns "At the mouse" off too.
- "Neon line" stays a switch: the saved value is yes or no, and the line is only at the top.

To check in the game: "At the mouse" on and off, and "Reset" of the position.

## Settings, round 3 (2026-12-24)

Does it hold with values nobody planned for? Tried offline: every setting with its smallest and its largest value, and all of them at once, with the tooltip of a creature open. `tests/tooltip.lua`, "Values Nobody Planned For", keeps
doing it. **Not tried in the game.** No key, default or range has changed.

| What was tried | What was wrong | Now |
|---|---|---|
| "Background" at 0% | the black edge stood around the text like an empty frame | it fades with the background; from 80% on, the default, it is as before |

Looked at and left: another width counts for the next tooltip of a character, not for the one that is open.

To check in the game: tooltips without a background, of a creature and of an item. The simulator still draws a dark surface behind the text; where it comes from was not found out. The frame is gone there.
