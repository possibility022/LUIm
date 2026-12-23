# Plan: the player's buffs, their place and their time

**Status (2026-12-23): the font of the time is written**, in `modules/gameframes/buffs.lua`, tested offline in `tests/gameframes.lua` and in the simulators, not tried
in a game. **The place is left out and waits for a decision of the owner**, see below.

## What was built

"Game Frames", "Your buffs": the time below the buffs and debuffs has the font of the numbers of the unit frames (Prototype, 12). Font and size can be chosen, or the
font of the game kept. It is on by default.

- A skin of Masque can give this text a place and a size, but no font (`Core/Regions/Text.lua`), and BlizzBuffsFacade does not hand the text to Masque.
- The game gives the text its font once, when it makes the buttons. So one call of `SetFont` for each text is enough, without a hook or a change of a field.
- In Taiwan (zhTW) the game chooses between two fonts all the time. The setting is not available there.
- Left out: the color, which the game sets all the time (yellow, white in the last minute), and the place of the text, which depends on the Edit Mode. The private auras
  of bosses are drawn by the client.

## The place: a question for the owner

The Edit Mode of the game has the place of both frames, in both clients (`BuffFrame.system`). It has replaced `SetPoint` of the frame with a function of its own that
notes what the frame snaps to, and it sets the place again with every change of a layout. A call by LUIm would taint that. The one clean way is to write into a
layout of LUIm in the Edit Mode, as for the damage meter, and the owner allowed that for the damage meter only.

**May LUIm write the place of the buffs into its own layout of the Edit Mode too**, on a click and with a reload? If so, the damage meter, the buffs and
[the chat](chat-fixes.md) should share the code of `modules/damagemeter/editmode.lua` and one click, because each writing needs a reload.

Until then the place is set by hand in the Edit Mode. By default the bar at the minimap and the dock count on the buffs being at the top right.

## To check in the game

1. The font of the time below buffs and debuffs, with and without Masque (the simulator has no fonts of addons, so nobody has seen it yet): does it fit, is 12 the right size, does "60 m" have room between two icons?
2. It stays after `/reload`, a change of zone, a fight, a change of the layout of the Edit Mode, and closing the Edit Mode.
3. Right click on a buff still removes it, in a fight and outside.
4. Turned off, the numbers look as the game has them.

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

**For the owner to decide:** whether the font of the numbers of the unit frames is right. It can be changed in the settings.
