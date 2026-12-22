# Plan: where the bars of Bartender4 stand

**Status (2026-12-23): planned, no code is written.** The installer offers several arrangements to choose from, one of them the present one: the
owner's decision of 2026-12-23. Before that only one was planned, C below. The steps are proposed and approved.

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
