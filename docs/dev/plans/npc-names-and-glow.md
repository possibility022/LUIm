# Plan: the glow of things to use, and KuiNameplates in the installer

**Status (2026-12-23): written**, in `modules/extras/glow.lua`, `installer/game.lua` and `installer/nameplates.lua`; tested offline in `tests/extras.lua` and
`tests/addons.lua` and in the simulators, not tried in a game.

## What was built

**The glow** is a section "Things to use" on the page "Extras" and a page "Things to Use" in the installer. What is shown is read from the game, so it is in no
profile, and an import never changes it. What the game had before the first change is kept for the account; "Back to How It Was" brings it back. Turning "Extras" off
changes nothing there. The settings of the game, the same in both clients:

| Choice | Sets |
|---|---|
| Glow: Sparkles (the owner's) | `graphicsOutlineMode` 0, `raidGraphicsOutlineMode` 0, `outlineModeShowLootEffectWhenDisabled` 1 |
| Glow: Outline | the two outline modes 2 |
| Glow: None | all three 0 |
| Icon above the nearest one: Always, also from afar (the owner's) | `SoftTargetInteract` 3, `SoftTargetInteractArc` 2, `SoftTargetInteractRange` 60, `SoftTargetIconInteract` 1, `SoftTargetIconGameObject` 1, `SoftTargetLowPriorityIcons` 1 |
| Icon: As the game has it at first | the same: 1, 0, 10, 1, 0, 0 |
| Icon: None | the three for icons 0 |

- The icon was not in the plan: the addon that is gone had changed these settings too, and they are part of what the owner sees.
- A choice puts back what an earlier one had changed and it does not set itself, so no wide search stays behind "None".
- In the installer nothing is chosen at first, because a setting of the game may change only on a click.
- `SoftTargetInteract` and `SoftTargetInteractRange` are closed to addons in a fight, so everything waits for its end.
- Not known: whether the glow of NPCs to hand a quest to comes from these settings.
- The setting `Outline` (outlines of characters) is left alone. Forever does not offer it in its options.

**KuiNameplates:** every value named below is a default of the addon. The settings of the owner differ from the defaults in `auraWidth` 24 (20),
`auraTextSize` 13 (11) and `minimapButton` false (true) only. The installer writes all settings, so a player who has changed something gets what the owner has.
Left out are `seenAuras`, `minimapAngle`, `hiddenAuras`, `maxDistance` (a setting of the game) and `thinCast` (a mark of the addon). It draws anew through its own
command `/kui fontface`.

## To check in the game

1. "Extras", "Things to use": which choice is shown at first (expected with the owner: "Sparkles" and "Always, also from afar"). Choose each one near a chest, a herb
   and an NPC with a quest: what changes, and is `/reload` needed?
2. "Back to How It Was", also after `/reload` and with another character.
3. Choose something in a fight: it says that it waits, and changes after it.
4. Installer, "Other Addons", Kui Nameplates: the warning, then "Set up only these addons". The nameplates change at once, and after `/reload` it is still so.

**Decided by the owner (2026-12-23):**

- **Glow:** LUIm sets the glow of things to use, the player can configure it, and the installer offers it.
- **Names above NPCs:** LUIm's own customization is for later. For now the installer only sets in KuiNameplates what the owner has there.

## The glow

- By default as the owner sees it now. That was probably left by an addon no longer installed (Sparkles_Forever), which changed the
  settings of the game `graphicsOutlineMode` from 2 to 0 and `outlineModeShowLootEffectWhenDisabled` from 0 to 1. Not checked in the
  game, and not known whether the glow of NPCs to hand a quest to comes from these.
- Find out which settings of the game make which glow, and whether an addon may change them. A setting of the game is changed only on a
  click of the player, and it has to be possible to set it back. If the game does not allow something, rule 6 applies.
- Copy nothing from Sparkles_Forever.

## The owner's settings

`KuiNameplatesForeverDB`, read on 2026-12-23. What matters for the names: `font = "francois"`, `nameOnly = true`,
`hideOnFriends = true`, `friendNameSize = 11`, `titleSize = 10`, `nameSize = 11`, `showTitle = true`, `friendLevel = false`,
`nameOnlyOffset = 0`.

`seenAuras` and `minimapAngle` are not settings to take over.

## Allowed by the owner: the settings are overwritten

KuiNameplates (Forever) has no profiles, so the installer cannot work on a copy, as rule 3 in `AGENTS.md` asks. **The owner allows
(2026-12-23) that the installer writes over the player's settings of this addon**, on the player's click only. The page says before the
click that they are overwritten. Whoever builds it adds this exception to rule 3. It holds for this addon only, see also
[nameplates.md](nameplates.md).

## Kept for later

- LUIm customizes the font of the names above ordinary NPCs and how they are shown. Players after that.
