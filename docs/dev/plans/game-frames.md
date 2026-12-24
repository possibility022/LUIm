# Plan: small frames of the game

**Status (2026-12-23): written, not tried in the game** (`modules/gameframes/`). The owner wants them in the look of LUIm; the details are proposed and
approved. The old LUI had them in its modules "Mirror Bar" and "UI Elements". "As it was built" below says what is different or was found.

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

## As it was built

Read in the code of both clients (Forever, and Retail 12.1.5 and 12.1.7), not tried in the game.

- **Timers:** the bars of the game with another size, texture, color and font, and the time that is left written on them. `MirrorTimerContainer` is a system of
  the Edit Mode in both clients, so LUIm does not move it. The colors are on the page "Colors". No `OnUpdate`: the text follows the value of the bar.
- **The eye:** a dark square with the edge of the icons behind it. `QueueStatusButton` is a system of the Edit Mode in Forever and in Retail 12.1.7, so LUIm
  does not move it either. Animations, glow and clicks are those of the game.
- **Objectives at the top center:** at a place of LUIm by default, below the dock and its second bar. The game places this frame once and never again.
- **Bars for capturing and rolls for loot:** can have a place of their own, but stay where the game has them by default. There the list of quests makes room for
  the bars, and the rolls are above the action bars. Both are managed by a container of the game. LUIm takes them out after the game has put them in, with a hook
  on `UpdateFrame` of the container; it calls no function of the game and writes none of its fields.
- What appears during a fight stands where the game puts it. The bars for capturing move after the fight. A roll stays until the next one, so that its buttons
  do not jump away under the mouse.
- Left alone: rolls while `XLoot_Group` is loaded, whatever the module "UI Elements" of LUI moves, and any frame a later client gives to its Edit Mode.

**Limits.** Only the game can lay out its containers again; calling that from LUIm would taint. So timers that run while their size is changed, and a bar for
capturing that is given back while it is shown, are arranged anew the next time something there changes.

**For the owner to decide:**

- Timers start 100 below the top edge, and the objectives now 82 below it: both at once overlap. Move the timers in the Edit Mode, or the objectives elsewhere?
- Should bars for capturing and rolls also move during a fight? The plan says outside of combat only.
- Should bars for capturing and rolls have a place of LUIm by default?

**To check in the game:** diving, fatigue and a hunter's feigned death (look, time, several at once, a new size); the timers and the eye in the Edit Mode; a
queue, with the eye when a group is found; a battleground, with the score below the dock; a place with bars for capturing, with and without a place of their own,
and the list of quests beside it; a roll for loot, with and without a place of its own, in a fight and outside; hiding the interface (Alt-Z) and showing it again; a vehicle;
`/reload` in a fight; the module turned off; no "action blocked" in any of it.

## Settings, round 1 (2026-12-24)

The first of the [three rounds](settings-rounds.md): what a player sees of the small frames of the game and cannot change, compared with the old LUI. Every default is as it was. Checked offline and in the simulator
only.

| Element | Can be changed | Missing | Done |
|---|---|---|---|
| Bars for breath, fatigue and feigned death | size, font size, colors; now the texture | space between them, a background of its own | texture built; the space: next round. The place is in the Edit Mode |
| Button of the group finder | look on or off | | nothing: size and place are in the Edit Mode |
| Time below the buffs | font, size; now the outline | color | outline built. The game writes the color |
| Objectives, bars for capturing, rolls for loot | place; now the scale, 50 to 200 % | texture and colors of the bars and windows | scale built. The look: left, the game draws them |
| Window for tickets (in the old LUI) | nothing | its place | left: hardly ever seen |

How it works:

- The scale needs a place of its own: LUIm only changes a frame that it has taken out of the container of the game. At 100 % the scale of a frame is never touched. It waits for the end of a
  fight, and is 1 again when the frame is given back.
- The place to drag, the edge of the screen and the areas in the installer follow the scale.

To check in the game: the bars for capturing and a roll for loot at 150 %, also when they appear in a fight; turned off, they have their size back; no "action blocked".
