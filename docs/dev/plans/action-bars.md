# Plan: where the bars of Bartender4 stand

**Status (2026-12-22): planned, no code is written.** The arrangement was chosen by the owner, the steps are proposed. Do not start
before the owner says so.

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

## The arrangement

Chosen by the owner on 2026-12-22 from a drawing in the chat: C, "few bars", with columns that are always visible.

| Bars | Place |
|---|---|
| 1, 6 | two rows of 12 in the middle at the bottom, from 5 to 100 above the edge |
| 5, 13, 3, 4 | four columns of 12 at the right edge, 195 wide together, below the minimap |
| Pet, stances | **not beside the rows** (the owner). Proposed: one thin line above them, buttons of 30, pet at the left and stances at the right |

Which bar goes into which column is proposed. The thin line fits between the rows and the cast bar, from 107 to 137 above the edge.

Not chosen: A, three rows and three columns as now; B, three rows with blocks of 3 x 4 on both sides and one column at the right.

## Steps

1. A table of places for each layout of the installer, in the file that sets up Bartender4. Bars keep their numbers, so the spells and
   keys on them do not change.
2. The page of the installer offers "space and skin" and "places" separately.
3. Move the frames for bosses and the arena to the left of the four columns, about 200 from the edge.
4. **In the game**, both clients: every class with stances or a pet, a vehicle, a boss, a small screen, another UI scale.

## Limits

- The drawing assumed a screen of 1920 x 1080 units. Resolution and UI scale of the owner are not in the saved settings and have to be checked.
- Places are fixed numbers in Bartender4. The columns are 595 high and always there: on a low screen they reach the frames of a large raid at the bottom
  right, and the damage meter has to stand to the left of them or below. Check both.
- Only outside of combat.
