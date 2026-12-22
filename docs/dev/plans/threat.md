# Plan: a switch for the threat meter in the dock

**Status (2026-12-22): planned, no code is written.** The owner wants the switch, with Omen supported for certain, and only when such an
addon is there. The rest is proposed. Do not start before the owner says so.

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
2. **First Omen 3 - Reforged and ForeverThreat**, then the others that have a way to do it. Use the addon's own function where there is one:
   older versions of Omen have `Omen:Toggle(shown)` and the frame `OmenAnchor`. Whether Reforged kept them has to be read in its files.
3. **Several at once:** the first of the list that is loaded, with a choice on the settings page of the dock.
4. **The state follows the window**, also when the addon shows or hides it by itself, by its `OnShow` and `OnHide`.
5. **Label and width:** four switches and the button for [addon buttons](addon-buttons.md) have to fit; the bar gets wider on both sides, because
   the clock stays in the middle.
6. **In the game**, Forever first: pressed in combat and outside of it, with the window hidden by the addon outside of groups.

## Limits

- LUIm does not measure threat. Against bosses the numbers can be secret, and how to deal with that is up to the addon.
- An addon may remember that its window was hidden, as if the player had used its own button. LUIm changes nothing else in its settings.
- An addon that shows its window only in a fight may show it again by itself. The switch then says so, but does not fight with it.
- Forever Meter also shows damage. It belongs to the switch "Threat" only if the player chooses it.
- Start after the bars for experience in `modules/dock/` are committed.
