# Plan: a menu for groups and raids

**Status (2026-12-23): planned, no code is written.** The owner wants it apart from the dock, so that it can be dragged, visible only in a group and folded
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
