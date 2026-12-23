# Plan: the player's buffs, their place and their time

**Status (2026-12-23): wanted by the owner, not started.**

## Place, set by the installer

**Wanted:** the installer places the buffs too, for now at the left edge of the screen, as the owner has them.

**The owner's places**, read on 2026-12-23 from the Edit Mode of the game in Forever (`edit-mode-cache-account.txt`, a layout of the
owner's), in units of the game:

| Frame | Anchor | To | Offset |
|---|---|---|---|
| Buffs (system 6, index 0) | `BOTTOM` | `BOTTOM` of `UIParent` | -1191.3, 1002.0 |
| Debuffs (system 6, index 1) | `TOPLEFT` | `TOPRIGHT` of `BuffFrame` | -11, 0 |

The further settings of the two frames (direction, size and so on) stand in the same lines, encoded. Take them over too.

**Notes from reading the code, not checked in the game:**

- The buffs belong to the game and its Edit Mode places them. `modules/damagemeter/editmode.lua` is the pattern there is for writing into
  a layout of LUIm, on a click and with a reload. The wish for [the chat](chat-fixes.md) needs the same, so one way should serve both.
- The place above is measured from the middle of the owner's screen. For other screens it has to be measured from the left edge, for which
  the size of the screen in the units of the game is needed, as for [XLoot](xloot.md).

## The time below the buffs

**Seen:** the numbers for the remaining time below the buffs do not fit the style of the icons, which have the Masque skin.

**Wanted:** numbers that fit that look.

**Notes from reading the code, not checked in the game:**

- The skin in `core/masque.lua` says nothing about the text of the time, so it is the one of the game or of the skin it is built on.
  Find out whether Masque lets a skin set font, size and place of that text.
- If neither Masque nor the game offers a clean way, rule 6 of `AGENTS.md` applies.

**Open, ask the owner:** what the numbers shall look like, for example the font of the numbers of the unit frames, and their place.
