# Plan: XLoot in the installer

**Status (2026-12-23): written, not tried in the game.** What was built is at the end.

## Goal

The installer sets XLoot up the way the owner has it now in Forever: the places of its anchors and whatever else can be set.

## The owner's settings

Read on 2026-12-23 from the saved variable `XLootADB` of the game (file of 11:41). It is an AceDB, profile "Default". What has its default
is not saved there.

| Part (namespace) | Setting | Value |
|---|---|---|
| (the database itself) | `skin` | `"modern"` |
| `Frame` | `frame_position_x`, `frame_position_y` | 1420, 1075.8 |
| `Frame` | `autoloots` | `tradegoods`, `currency`, `quest` = `"always"`; `list` = `"never"` |
| `Frame` | `autoloot_item_list` | `"Strange Dust"` |
| `Group` | `roll_anchor` | `x` 2054.3, `y` 744.7, `visible` false |
| `Monitor` | `anchor` | `x` 1896.8, `y` 749.4, `visible` false |
| `Monitor` | `show_crafted`, `show_xp`, `show_honor`, `show_reputation`, `show_skill`, `show_coin` | true |
| `Monitor` | `threshold_own` | 0 |

Installed: XLoot with Frame, Group, Master, Monitor, Options and Toast. Nothing of Master and Toast is saved, so they have their defaults.

## Proposed by the agent who wrote this, approved by the owner

- One more entry in `ADDONS` of `installer/addons.lua`, on a copy of the profile as always (`Installer.UseProfileCopy`, rule 3 of
  `AGENTS.md`).
- The places are in units of the owner's screen. Keep them as shares of the screen, or as distances from an edge or the middle, so that
  they fit other screens.

## To find out

- The size of the owner's screen in the units of the game, to convert the places: `/run print(GetScreenWidth(), GetScreenHeight())`.
- How XLoot anchors each of the three places (`XLoot_Frame/Frame.lua`, `XLoot_Group/Group.lua`, `XLoot_Monitor/Monitor.lua`); it also has
  a transfer of settings of its own (`XLoot_Options/Transfer.lua`).
- How to make XLoot apply a changed profile at once, or whether a `/reload` is needed.

**Decided by the owner (2026-12-23):** the installer does not take over the choices about looting by itself (`autoloots` and
`autoloot_item_list`). It leaves them as the player has them.

## What was found and built

`installer/xloot.lua`, one more entry on the page "Other Addons". Read in XLoot 12.26.3.

- **The owner's screen** is 3440 x 1440 pixels and 2866.7 x 1200 units (UI scale 0.64, which the game chooses by itself: no scale is saved in its settings). It was not read in the
  game but worked out, and it is quite sure: at 1200 units a pixel is 0.8333 units, and then sizes and places saved by dragging are whole pixels (the window of LUI
  is 1315 x 1059 pixels, the window of XLoot stands at 1704, 1291). At 1440 units they would not be. At 768 the anchors would be off the screen.
- **How XLoot anchors:** the upper left corner of each anchor from the lower left corner of the screen, in units of the anchor, which can have a scale. The rolls and the list of
  what you got grow upwards from there.
- **Places:** shares of the screen, as the defaults of XLoot are. Rolls at 71.66 % and 62.06 %; the list always 157.5 to the left of them, because both would lie over each
  other on a narrower screen otherwise. On a screen narrower than about 1270 units the rolls move to the left until they fit.
- **The place of the loot window** is taken over too, but the owner sees nothing of it: "snap to the mouse" is on, by default, and then XLoot does not use that place.
- **The rest:** the skin "modern", what the list shows (made items, experience, honor, reputation, skills, money, all of one's own items), anchors hidden.
- **At once:** XLoot follows a change of the profile by itself. For a copy that is in use already its own `XLoot:ApplyOptions(true)` is called. No `/reload` is needed.
- Not touched: what is looted by itself, and everything that has its default in the owner's settings, such as sizes, fonts and the direction.

Checked offline and in the simulator for Forever with the real XLoot. For Retail only offline; the same version is made for it.

To check in the game:

- "Other Addons" in the installer, "Set up XLoot": a message about the profile "LUIm Default", and the anchors (`/xlg`, `/xlm`) where they were before. The old profile is unchanged.
- Loot, a roll in a group and the list: the look, and whether rolls and list are clear of each other and of the action bars at the right edge.
- What was looted by itself before still is.
