# Plan: where the bars of Bartender4 stand

**Status (2026-12-23): steps 1 to 3 are written, nothing was tried in the game.** Step 4 is open, see "To check in the game". The installer offers several arrangements
to choose from, one of them the present one: the owner's decision of 2026-12-23. Before that only one was planned, C below. "As built" says what differs
from the plan.

## Goal

The installer places the bars of Bartender4 so that they fit the frames of LUIm, on the same copy of the profile as in [icons.md](icons.md).

## How it is now

From the saved settings of the owner in Forever. Buttons are 45 wide, the space between them is 0.

| Bars | Place |
|---|---|
| 1, 6, 5 | three rows of 12 in the middle at the bottom, from about 23 to 159 above the edge |
| 13, 3, 4 | three columns of 12 at the right edge |
| 2 | off |
| Pet, stances | left of the rows; near the middle of the screen |
| Menu and bags | off, the dock has them |

## What the space of 5 changes

- A row becomes 595 wide instead of 540, and three rows 145 high instead of 135. At their present place they would reach the cast bar of the
  player (from 155 above the edge in the layout "LUI"), so they start at 5 instead of 23.
- A column becomes 595 high. Three of them cover the places of the frames for bosses (already today) and come close to the raid frames.
- The layout "Compact" has the frames of player and target much lower, with auras below them. Three rows do not fit under them. Whether two do has to
  be checked; otherwise it needs places of its own.

## The arrangements to choose from

The player picks one on the page of the installer. The first is the owner's demand, C was the owner's choice from a drawing on 2026-12-22, A and B
are the other two of that drawing. The names are proposed.

| Name | Bars | Pet, stances |
|---|---|---|
| **Current** (the default) | every bar stays where the player has it | stay too |
| **Few bars** (C) | 1, 6: two rows of 12 in the middle at the bottom, from 5 to 100 above the edge; 5, 13, 3, 4: four columns of 12 at the right edge, 195 wide together, below the minimap, always visible | one thin line above the rows, from 107 to 137 above the edge; buttons of 30, pet at the left and stances at the right |
| **Rows and columns** (A) | 1, 6, 5: three rows of 12 in the middle at the bottom, starting at 5; 13, 3, 4: three columns of 12 at the right edge | the thin line above the rows, if it fits below the cast bar |
| **Blocks** (B) | 1, 6, 5: three rows in the middle; blocks of 3 x 4 on both sides; one column at the right | as above |

- **"Current" moves nothing**, whatever the player has. The space of 5 makes bars larger, so bars that touch today would overlap: the page says so and
  leaves the space as it is with "Current", unless the player turns it on.
- Each arrangement has a small picture on the page, as the layouts of LUIm have, and one sentence about what it is for.
- An arrangement that does not fit the screen or the chosen layout of LUIm says so before it is installed.
- Which bar goes into which column or block is proposed.
- Going back: choose the old profile in Bartender4, or "Current" before installing. Once another one was installed, "Current" means the places in the copy;
  the page has to say how to get back to the player's own.

## Steps

1. A list of arrangements, each with its places for each layout of the installer, in the file that sets up Bartender4. Another one is one more
   entry. Bars keep their numbers, so the spells and keys on them do not change.
2. The page of the installer offers "space and skin" and "places" separately; "places" is the choice between the arrangements.
3. With "Few bars" the frames for bosses and the arena move to the left of the four columns, about 200 from the edge. With the others only when
   columns would cover them.
4. **In the game**, both clients: every class with stances or a pet, a vehicle, a boss, a small screen, another UI scale.

## Limits

- The drawing assumed a screen of 1920 x 1080 units. Resolution and UI scale of the owner are not in the saved settings and have to be checked.
- Places are fixed numbers in Bartender4. The columns are 595 high and always there: on a low screen they reach the frames of a large raid at the bottom
  right, and the damage meter has to stand to the left of them or below. Check both.
- Only outside of combat.

## As built

- `installer/bartender.lua` has the list `ARRANGEMENTS`, `tests/bars.lua` measures every one with both layouts on both clients at 1920 x 1080. The page is still in
  `installer/addons.lua`. "Current" is the default, and with it and without the space Bartender4 is not touched at all.
- (Since 2026-12-23 it is 0.89 with the layout "LUI", see [dock-info-bar.md](dock-info-bar.md).) **Columns have a scale of 0.95**, so they are 565 high and four are 185 wide. At full size they do not fit between the minimap (816 above the edge) and the numbers
  above the raid (240). "Blocks" has 0.95 everywhere, so that the left block stays clear of the chat at its usual place.
- **Compact has places of its own**: two rows at a scale of 0.75 fit below the frames, and columns stand above the minimap. The third bar is a block of 3 x 4 between
  the frames of player and target. The right block is beside the auras of the target, so the two blocks are not symmetrical. Only the first line of the auras of the
  target counts; more lines would reach the rows.
- The line for pet and stances does not fit between three rows and the cast bar. With A they are in two rows beside the bars, with B above the blocks.
- In the middle are bars 1, 6 and 5. In B the left block is 13, the right one 3, the column 4.
- The bars in an arrangement are turned on, also one that was always hidden. The number of buttons, spells, keys, fading (except the columns of C) and all other
  conditions stay. Spells fly out upwards from rows and to the left from columns.
- **Bosses and arena** move by the width of the columns, and only if those would cover them. LUIm remembers the place from before. It comes back with another arrangement,
  and also when Bartender4 changes to a profile without one; a frame that was moved by hand meanwhile stays. After another layout they move again.
- A copy that is there is used again. If it has an arrangement while the player is back on the old profile, "Current" takes the places of the old profile into the
  copy: it means the bars the player sees.
- In the simulator for Forever the real Bartender4 put its buttons exactly where the tests expect them, with all arrangements in the layout "LUI".
- The page works out what would overlap: bars, LUIm's frames, and as far as they are shown the chat, the damage meter and the list of quests. It names it for "Install" and
  for "Set up only these addons", because only the first one replaces the settings of LUIm. It can be installed all the same.
- Bars that are not in the arrangement, the bags and the menu of Bartender4 stay where they are. Action bars among them are part of the check.

## Questions for the owner

- The list of quests of the game is at its default place below the minimap, where the columns go. Answered by [quests.md](quests.md): the list of LUIm leaves room for them.
  The one of the game, which is shown now and then, still has to be moved in the Edit Mode.
- Are 0.95 for columns and 0.75 for the rows of Compact good to read and to click?

## To check in the game

- Both clients, each arrangement with both layouts: do the bars stand as in the picture, also after `/reload`? Change from one to another, then back to the old profile in Bartender4.
- Bosses, and in Retail arena enemies, stand left of the columns, and go back with the old profile.
- Every class with stances or a pet; a vehicle; a raid; many auras on the target with Compact.
- A small screen and another UI scale: does the page name what does not fit?
- A change of the specialization, if Bartender4 has a profile for each one.

## Settings, round 1 (2026-12-24)

The first of the [three rounds](settings-rounds.md): what a player sees of the action bars and cannot change, compared with Bartender4 4.19.3 and the old LUI, which had no bars of its own. Every default is as it was. Checked offline and in the simulator
only: nothing was changed.

LUIm has no action bars. What it adds is the arrangement in the installer and the look through Masque, so most of it is changed in those addons.

| Element | Can be changed | Missing | Done |
|---|---|---|---|
| Place, scale, rows, fading, number of buttons | in Bartender4; arrangements in the installer | | left to Bartender4: LUIm changes a copy of its profile, only when the player installs it (rule 3) |
| Space between the buttons | 5 or as it is, in the installer; any other in Bartender4 | other values in the installer | left: the arrangements are measured for 5 |
| Edge, picture and shadow of a button | what is cut off the picture, on the page "General", and the accent | thickness of the edge and shadow | a question for the owner already, see [icons.md](icons.md) |
| Keys, names of macros, numbers on a button | in Bartender4 | the font of LUIm there | next round: look whether a copy of the profile can have it |
| Which bar stands where in an arrangement | nothing | a choice for each place | next round, if somebody wants it; Bartender4 can do it afterwards |
| Size of an arrangement | nothing | a slider | belongs to the round over the installer, with its check of what overlaps |

Nothing was built: every setting that is worth its place is in Bartender4, or belongs to the installer, which has its own turn in this round.
