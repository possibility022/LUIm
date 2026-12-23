# Plan: small frames of the game

**Status (2026-12-23): planned, no code is written.** The owner wants them in the look of LUIm; the details are proposed and approved. The old LUI had
them in its modules "Mirror Bar" and "UI Elements".

## Timers: breath, fatigue, feign death

The game shows bars for the breath under water, fatigue in deep water and feigned death of hunters. The old LUI called them mirror bars; the owner chose
that LUIm has them as well.

- Bars of LUIm (`LUIm:CreateBar`, soft shadow), about 250 x 20, name at the left and time at the right, one color for each kind, movable.
- **Try first:** changing the look of the game's bars. Only otherwise draw own ones and hide those of the game.
- No timer of LUIm's own: a status bar can run by itself, or an `OnUpdate` only while a bar is visible.

## Places and look of other frames

| Frame | What it is | Plan |
|---|---|---|
| `QueueStatusButton` | the eye of the group finder | look of LUIm, movable; the owner had moved it |
| `UIWidgetTopCenterContainerFrame` | objectives of a zone or battleground, at the top center | movable: it can be behind the dock |
| `UIWidgetBelowMinimapContainerFrame` | bars for capturing points | movable, below the minimap by default |
| `GroupLootContainer` | rolling for loot | movable; left alone when XLoot is on |

- Turned off, everything goes back to its place. LUIm leaves alone what the Edit Mode of the client moves.
- Contents of these widgets are not touched, only their place. Outside of combat only.

## Steps

1. Timers. 2. A shared list of frames with their places, moved with `LUIm:CreateMover`. 3. The look of the eye. 4. Settings page and layouts.
5. **In the game**: diving, a hunter, a queue, a battleground, a roll for loot, `/reload` in a fight.
