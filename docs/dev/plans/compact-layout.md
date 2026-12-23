# Plan: corrections for the layout "Compact"

**Status (2026-12-23): reported by the owner, not started.** Details marked "proposed" are approved.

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

## 2. Open: the middle of the screen

Found while looking into this. The owner is being asked whether it is to be corrected as well. **Do not change it before the answer is here.**

- **Player and target:** both are 250 wide, at `x = -230` and `x = 235`. The middle between them is 2.5 to the right. With -235 for the player everything mirrors,
  also the focus and the target of the target at -465 and 465.
- **Bartender4, a fault of LUIm:** setting it up with "Current" raises the space between the buttons to 5 but leaves the upper left corner of a bar where it was. A row of twelve that had
  no space before becomes 55 wider, all of it to the right. In the owner's profile that is 28.5 off the middle, while it was 1 before. A bar should keep its middle, or the edge
  of the screen it stands at, when its space changes. A copy that is set up already has to be thought of, without moving a bar twice.

## To check in the game

- A long cast of the player and one of the target at the same time: same size, same height, the same distance from the middle.
- Channeled spells, interrupted ones, and one inside a vehicle.
