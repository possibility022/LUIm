# Plan: corrections for the layout "Compact"

**Status (2026-12-23): built, not tried in the game.** Details marked "proposed" are approved.

As built:

- A profile is brought up to date by `UnitFrames:UpdateProfile` (`modules/unitframes/layouts.lua`) when it is first used, marked with `mirrored` in the settings of the module. The place of the
  frame and the cast bar are looked at separately. A frame whose height or tie was changed counts as moved, even with the old `x = -230`.
- The arrangement is called "Three full rows" (`id = "full"`). The six bars get exactly the values from the owner's profile; the bars for the pet and stances have no place in it and stay where they are.
  In "LUI" it has the same three rows and columns as "Rows and columns".
- **What overlaps, and was not moved:** on a screen that is 1080 units high the three columns end about 100 lower than the upper edge of the minimap, and the auras of the target hang over the
  two upper rows. At 1440 units nothing overlaps. At 1200 (a UI scale of 0.64 at 1440 pixels) the columns do by about 40 and the lower line of auras by 5. The page of the installer says it before.
- A bar keeps its middle, or the edge of the screen when it is closer to that than 10 or than half of what it grows. Bars with a place from a version of Bartender4 that is
  older than its own conversion are left alone. "Current" used on a copy with an arrangement takes the old space along, so those bars keep their middle too.

## Questions for the owner

- The columns were 55 shorter before the space came, and grew only down. With the middle kept they would stand 27.5 higher (`y = 289`): at 1200 units they would then reach 13 over the minimap instead of 40, at `y = 302` not at all. Should they move?
- The pet bar of the owner's profile (`BOTTOM`, `x = -653`, `y = 34`) reaches over the frame of the pet in "Compact" (`x = -442`). Is that seen in the game, and should one of them move?

## 1. The cast bar of the player mirrors the one of the target

Decided by the owner: the cast bar of the player is no longer a slim bar above the player's frame. It is exactly like the one of the target, only at the left side of the
screen: the same size, the same height on the screen, everything else the same too.

- In `UnitFrames.info.layouts.compact` (`modules/unitframes/layouts.lua`) the player has `width = 250, height = 20, icon = false, x = -230, y = -340`. The target has only a place:
  `x = 390, y = -120` from the middle of the screen, and with it the usual 360 x 33 with an icon. So the player gets `x = -390, y = -120` and nothing else of its own.
- The icon stands to the left of the bar, as at the target. What only the player has, the part for the latency, stays.
- Look for what is in the way there: `getAreas`, `drawLayout`, the arrangements of the bars, the tooltip, the chat. The layout "LUI" does not change.
- **Profiles that are there already** keep their saved values, so the owner would see nothing of this. Proposed: once per profile, when its layout is `compact` and the cast bar of the
  player still has exactly the old values, it gets the new ones. Whoever changed something keeps it.
- Tests: size, texts and icon are equal, the places mirror each other; the change of a saved profile, and that one with other values stays.

## 2. The settings of the owner become part of the layout

The owner arranged the bars in the game and wants LUIm to take over what is set there now. Read from the saved settings on 2026-12-23, 11:12. **Their profile has these values already: do not
change a saved profile for this part.**

- **Bars 1, 6 and 5** are three full rows in the middle, 50 apart: `BOTTOM`, `x = -301.5`, `y = 50.5`, `100.5`, `150.5` in the settings of Bartender4, scale 1, space 5. In the terms of
  `installer/bartender.lua` that is about `Row(-297.5, 48.5, 1)`, `Row(-297.5, 98.5, 1)`, `Row(-297.5, 148.5, 1)`.
- **Bars 13, 3 and 4** are columns at the right edge as before: `RIGHT`, `x = -143`, `-96`, `-49`, `y = 261.5`, twelve rows. The other bars were not touched.
- Proposed: an arrangement of its own for the installer with exactly these places, for the layout `compact` ("Three full rows", bars in their full size). For `lui` it has places too, or the
  installer says that it is made for Compact. `tests/bars.lua` checks that nothing overlaps; if something does, report it and do not move the owner's bars.
- **Bags** in `compact`: `x = -615`, `y = 217` (the point as it is). **Damage meter** in `compact`: `neon = "none"`.

## 3. A bar keeps its middle when its space changes

A fault of LUIm in `installer/bartender.lua`: setting up Bartender4 with "Current" raises the space between the buttons to 5 but leaves the upper left corner of a bar where it was. A row of twelve that
had no space before becomes 55 wider, all of it to the right. The owner has corrected it by hand in their profile.

- A bar keeps its middle, or the edge of the screen it stands at, when its space changes. Down as well as across.
- Only when the space really changes, so that nothing moves the second time. A bar without a saved place is left alone.

## 4. Player and target mirror each other

Both are 250 wide, at `x = -230` and `x = 235`, so the middle between them is 2.5 to the right. With -235 for the player everything mirrors, also the focus and the target of the target at -465 and 465.
Decided by the owner: the player goes to -235 in `compact`. A saved profile with that layout and exactly the old `x = -230` gets the new value once, together with the change of the cast bar
in part 1; whoever moved the frame keeps their place. Correct the comments that name the space between the frames, and look at what is tied to the player.

## To check in the game

- A long cast of the player and one of the target at the same time: same size, same height, the same distance from the middle.
- Channeled spells, interrupted ones, and one inside a vehicle.
