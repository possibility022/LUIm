# Plan: corrections for the tooltip

**Status (2026-12-22): written, not tried in the game yet.** Found by the owner in Forever, with version `70e026a`. The decisions are the owner's; the
numbers and details were proposed and then approved. The module is described in [tooltip.md](tooltip.md).

## What the owner saw

The tooltip of a player, level 60, undead, rogue. The head shows level, name, class, race, health and guild. Below it the game's own lines follow: guild,
"Level 60 Undead (Player)", class, "Horde", "PvP". So the lines for the level and the class, which should be left out by their type, are not left
out in Forever.

## 1. Smaller

The tooltip of a unit is much too large. It becomes about a quarter smaller (chosen):

| Part | Now | New |
|---|---|---|
| Width for units | 290 | 220 |
| Square with the level; its font | 46; 22 | about 34; 17 |
| Name | 15 | 13 |
| Health bar; its numbers | 23; 15 | about 17; 12 |
| Space around and between | 10 | about 7 |

Written as in the table: square 34, bar 17, space 7. Only at the left and right it stays 10, so that the head and the lines of the game below it begin at
the same place. The race, the kind and the target have 11 in place of 12. The head is 84 high, not 125.

The health has to stay easy to read: numbers that were too small were what the owner disliked in the old LUI. The setting for the scale stays.

## 2. Nothing twice

Chosen: **guild and class leave the head** and stay only in the lines of the game below it. No comparing of texts, which would be a workaround.

- The row for the guild goes, so the head gets lower and the target moves up.
- The place below the name has the race of a player, see 3, or the kind of a creature, with Elite or Rare as now.
- **The line with the class must then not be left out any more in any client**, also where its type is known, or the class would be missing
  altogether. The same for the line with the guild.
  Written: the line of the type `UnitType` is left out for creatures only, whose kind is in the head. Which type the line with the class has in Retail is
  not known, so it stays for players, and for units of which the game does not say whether they are players.
- The level stays large in the head. The game's line with it is left out where its type allows that; in Forever it stays, which the owner accepted.
- Every piece of information that is left in the head keeps its fixed place.

## 3. Friend or enemy at a glance

Chosen: the race and the background, for players only.

- **Race** green for the player's own faction, red for the other one. Use the shared colors, not constants.
- **Background** slightly red for players of the other faction, black for all others. It must stay dark enough to read. A setting turns the
  background off; it is on by default.
- What counts is the faction, not whether somebody can be attacked. A player without a faction, or one whose faction cannot be read, keeps the gray race
  and the black background. The faction can be secret: check it with `issecretvalue` before it is compared.
- The background goes back to black for the next tooltip, whatever it is about.

Written: the colors "Good" and "Bad" of the settings, the background with 28 % of "Bad", and the setting "Mark the other faction".

## To check in the game

Forever first: players of both factions, creatures, elites, somebody without a guild, long names; that class and guild are there once; that the
background is black again for the next item or creature; a fight and a battleground.
