# Plan: a switch for the threat meter in the dock

**Status (2026-12-23): started on the branch `feature/threat`, not merged.** The files of neither addon have been read: CurseForge
asks a person to confirm the download. Written so far: the switch, for Omen only and after the names of its older versions (`Omen:Toggle`,
`OmenAnchor`; without both there is no switch). Before a merge: read both addons, check those names and that `Toggle` changes nothing
else, add Forever Meter, then the choice for both at once on the settings page. The owner wants the switch, only when such an addon is there, and for now only for
addons that run in both clients: **Omen 3 - Reforged** and **Forever Meter**. The rest is proposed. Do not start before the owner says so.

## Goal

A fourth switch "Threat" in the dock, beside Chat, Damage and Group. It shows and hides the window of the threat meter the player has.

## What there is

As far as could be found on 2026-12-22, the game has a damage meter but no threat meter of its own. One addon page says so; Blizzard was not found
to say it. LUIm's unit frames only show who has aggro. Numbers from CurseForge on that day:

| Addon | Clients | Downloads | Last update | Its window |
|---|---|---|---|---|
| [ForeverThreat](https://www.curseforge.com/wow/addons/foreverthreat-threat-meter-for-wow-forever) (Loyftwa) | Forever | 844,000 | 2026-12-19 | no command found to show or hide it |
| [Omen 3 - Reforged](https://www.curseforge.com/wow/addons/omen3-reforged) | Forever, Retail 12.1.7, others | 193,000 | 2026-12-13 | `/omen` opens the settings |
| [Forever Meter](https://www.curseforge.com/wow/addons/forever-meter) | Forever, Retail 12.1.5 | 60,000 | 2026-11-23 | damage, healing and threat in one |
| [OmenReloadedForever](https://www.curseforge.com/wow/addons/orf) | Forever | 6,900 | 2026-11-08 | `/orf toggle` |
| [ForeverThreatMeter](https://www.curseforge.com/wow/addons/foreverthreatmeter) (Maks31) | Forever | 1,900 | 2026-10-25 | `/ftm` |
| [DamageMeter Threat Extension](https://www.curseforge.com/wow/addons/damagemeter-threat-extension) | Forever | 400 | 2026-12-18 | part of the game's damage meter |

The original Omen by Xinhuan has no version for today's clients. None of these addons is installed at the owner's.

## Steps

1. **`modules/dock/features.lua`:** a feature "threat" with a list of known addons. Each entry says how to find the window, whether it is shown,
   and how to show and hide it. `available()` is true when one of them is loaded; without one there is no switch.
2. **Omen 3 - Reforged and Forever Meter**, no others for now. Use the addon's own function where there is one: older versions of Omen have
   `Omen:Toggle(shown)` and the frame `OmenAnchor`. Whether Reforged kept them, and what Forever Meter has, must be read in their files first.
3. **Both at once:** Omen, with a choice on the settings page of the dock.
4. **The state follows the window**, also when the addon shows or hides it by itself, by its `OnShow` and `OnHide`.
5. **Label and width:** four switches and the button for [addon buttons](addon-buttons.md) have to fit; the bar gets wider on both sides, because
   the clock stays in the middle.
6. **In the game**, Forever first: pressed in combat and outside of it, with the window hidden by the addon outside of groups.

## Limits

- LUIm does not measure threat. Against bosses the numbers can be secret, and how to deal with that is up to the addon.
- An addon may remember that its window was hidden, as if the player had used its own button. LUIm changes nothing else in its settings.
- An addon that shows its window only in a fight may show it again by itself. The switch then says so, but does not fight with it.
- Forever Meter has damage, healing and threat in one window, so the switch hides all of it. The switch "Damage" stays with the meter of the
  game.
- The addons that only run in Forever are left out for now, also ForeverThreat, the one with the most downloads. The list makes it easy to add
  them later.
- Start after the bars for experience in `modules/dock/` are committed.
