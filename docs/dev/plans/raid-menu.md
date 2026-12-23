# Plan: a menu for groups and raids

**Status (2026-12-23): written, not tried in the game** (`modules/raidmenu/`). "As it was built" below says what was found and what is different. The owner wants it apart from the dock, so that it can be dragged, visible only in a group and folded
to a small handle. The rest is proposed and approved.

## Goal

- **In a group or raid** a small handle is on the screen. A click unfolds the menu, another one folds it. Alone there is nothing.
- It can be dragged, with a lock, and remembers its place and whether it was folded.
- It has the look of LUIm: black background, neon line, icons as in [icons.md](icons.md).
- **It shows only what the player may do:** the rest is hidden, and it changes with the rank in the group.

| Part | Content |
|---|---|
| Marks for the target | the eight signs, and none |
| Marks on the ground | the eight colors, and remove all; where the client has them |
| Commands | ready check, roles, countdown, change between party and raid, everyone an assistant, leave |

Panels behind the raid frames, as LUI had them, are not wanted: the unit frames cover that.

## What is known

Marks are set with `SetRaidTarget`, marks on the ground with `PlaceRaidMarker` and `ClearRaidMarker`, the commands are in `C_PartyInfo`. The game's own raid manager
uses them. Which of them an addon may call, and when, has to be read in the documentation of the API; the secure buttons of the game have
types for marks.

## Steps

1. Read what is protected. What an addon may not do gets a secure button, or is left out.
2. **Module `modules/raidmenu/`:** handle, menu, rights, settings page, layouts.
3. An option to hide the game's raid manager at the left edge while this one is on.
4. **In the game**: alone, in a group, as leader and assistant, in a raid, joining and leaving in a fight, unfolding in a fight.

## Limits

- With secure buttons in it the menu cannot be shown, hidden, folded or moved by LUIm in combat, unless the secure drivers of the game can do it. Restricted
  code does not work in Forever, see `groups.lua`. If it cannot be unfolded in a fight, tell the owner.

## As it was built

Read in the code and the documentation of the game on 2026-12-23, the same in both clients; nothing was tried in the game.

| What | What the game allows | How it is done |
|---|---|---|
| Signs for the target, marks on the ground | only its own code, in fights too | secure buttons with the types `raidtarget` and `worldmarker` |
| Ready check, countdown, everyone an assistant | addons only outside of fights, some of them more often | secure buttons click those of the game's raid manager, which also works while that is hidden |
| Roles | no limit is documented | the same, so that it follows the game |
| Party into raid and back | addons only outside of fights; the game has no single button | called by LUIm, dimmed in a fight |
| Leave | no limit is documented | the second click within five seconds leaves. The group of a dungeon is left with the button of the game, which asks itself if it is not finished. LUIm enables that button, because the game only does so while it can be seen |
| Come and go with the group | a state driver does it at any time | so it also works in a fight |
| Fold, unfold, move, arrange | not in a fight | in a fight the menu stays as it was when it began; the tooltip of the handle and the settings say so |

- The handle is at the top left. The menu unfolds beside it, towards the middle of the screen, and ends just above the frames of the party. Both layouts have the same place.
- A left click on a sign or a color sets it, or takes it away if it is there already. A right click takes it away.
- A rank that changes in a fight is followed after it. The buttons of the game do nothing if the player may not do it any more.
- "Show it without a group" in the settings is for putting it in its place. It lasts until the next fight, and the commands do nothing then.
- "Hide it" for the raid manager of the game is off at first. If a group is joined in a fight, the manager is there until the fight is over.

Left out: unfolding in a fight; which sign or color is in use (the game keeps that secret); difficulty, who may ping, and the filters of the game's raid frames,
which stay in the raid manager; leaving a battleground or an arena, which has its own ways.

### Questions for the owner

- It cannot be unfolded in a fight. Should it unfold by itself when a fight begins, and fold after it? The game allows that, as the event comes just before the lock.
- Should the raid manager of the game be hidden from the start? It also has the difficulty, who may ping and the filters.

### To check in the game

1. Alone nothing is there; in a group the handle appears, also when the group is joined or left in a fight.
2. Signs on a target and marks on the ground, left and right click, in a fight and outside; "No Sign" with the right button takes all signs away.
3. As leader, assistant and member, in a party and in a raid: only what is allowed is there, and it changes with the rank.
4. Ready check, roles, countdown, everyone an assistant, in a fight too; to raid and to party outside.
5. Leave with two clicks, and the group of a dungeon with the question of the game.
6. Drag it by the handle and by the background, lock it, reload: place and folding are kept.
7. A click on the handle in a fight does nothing, without a message about a blocked action.
8. Hide the raid manager of the game, change the group, and turn the option off again. The raid frames of the game, if they are used, stay as they are.
