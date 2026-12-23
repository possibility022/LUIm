# Plan: XLoot in the installer

**Status (2026-12-23): wanted by the owner, not started.**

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

## Proposed by the agent who wrote this, not yet approved

- One more entry in `ADDONS` of `installer/addons.lua`, on a copy of the profile as always (`Installer.UseProfileCopy`, rule 3 of
  `AGENTS.md`).
- The places are in units of the owner's screen. Keep them as shares of the screen, or as distances from an edge or the middle, so that
  they fit other screens.

## To find out

- The size of the owner's screen in the units of the game, to convert the places: `/run print(GetScreenWidth(), GetScreenHeight())`.
- How XLoot anchors each of the three places (`XLoot_Frame/Frame.lua`, `XLoot_Group/Group.lua`, `XLoot_Monitor/Monitor.lua`); it also has
  a transfer of settings of its own (`XLoot_Options/Transfer.lua`).
- How to make XLoot apply a changed profile at once, or whether a `/reload` is needed.

**Open, ask the owner:** whether the installer also takes over the choices about looting by itself (`autoloots` and the item list).
They change what is looted, not only the look, and LUIm is public.
