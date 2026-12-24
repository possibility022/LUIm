# Plan: a switch for the threat meter in the dock

**Status (2026-12-23): built for Forever, written after the files of Omen 3 - Reforged 3.3.3 and Forever Meter 1.18.2; not tried in the
game.** See "As built" at the end. The owner wants the switch, only when such an addon is there, and for now only for
addons that run in both clients: **Omen 3 - Reforged** and **Forever Meter**. The rest was proposed and approved.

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

## As built

- `modules/dock/features.lua` has the list. Omen: `Omen:Toggle(shown)`, window `OmenAnchor`. Forever Meter: `ForeverMeter_Toggle()`,
  the function of its key binding, state from its first window `ForeverMeterFrame`. Neither window is protected.
- With both, the switch is for Omen; the page "Dock" then has a choice.
- Omen remembers that it was hidden (`Shown` in its own settings), as after `/omen toggle`. Its function also counts as a choice of the
  player: its own rules for when to show the window rest until the group changes. With "Only active in parties or raids" it stays hidden
  while solo, and the switch stays off.
- Forever Meter hides all of its windows. With its automatic hiding it shows and hides them by itself; the switch follows.

To check in the game:

- Omen alone, Forever Meter alone and both, with the choice: pressed in combat and outside of it, no "action blocked".
- The window hidden by the addon outside of groups, or by `/omen toggle` and `/fm toggle`: the switch follows.
- `/reload` with the window hidden, and the dock turned off while it is hidden.
- Four switches: does the dock still fit?

## Settings, round 1 (2026-12-24)

The first of the [three rounds](settings-rounds.md): what a player sees of the threat meters and cannot change, compared with the settings of both addons. Every default is as it was. Checked offline and in the simulator
only: nothing was changed.

LUIm measures no threat. It has the switch in the dock, for the window of an addon.

| Element | Can be changed | Missing | Done |
|---|---|---|---|
| Switch "Threat" | there or not, with or without its name, on the page "Dock" | | |
| Whose window it is | Omen or Forever Meter, when both are there | both with one switch; other addons | left: the owner wanted these two, and one of them |
| Bars, colors, font, place, when the window shows | in the addon | the look of LUIm | a question for the owner: LUIm changes no settings of other addons outside of the installer. Omen has profiles, so the installer could set up a copy of one, as for XLoot |
| Threat on the unit frames | the aggro border, on the pages of the units | | see [unitframes-look.md](unitframes-look.md) |

Both addons are installed at the owner's by now, in the versions this was written for: Omen 3.3.3 and Forever Meter 1.18.2. Both still have the functions LUIm calls.

Nothing was built.
