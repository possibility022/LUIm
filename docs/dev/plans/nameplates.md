# Plan: nameplates

**Changed since:** the installer can set up KuiNameplates (Forever), see [npc-names-and-glow.md](npc-names-and-glow.md). The entry is in `installer/nameplates.lua`.

**Status (2026-12-23): written**, in `installer/addons.lua`, tested offline in `tests/addons.lua`; not tried in a game. Decided by the owner: for now LUIm
suggests the addon Kui Nameplates and has no nameplates of its own.

What was built differs from the plan in one point, on Retail: **the addon is not suggested there.** The newest release of the original that could be
found is 2.29.20 of 2025-07-08, made for patch 11.x. Its source (github.com/kesava-wow/kuinameplates2) names the interfaces 120107 and 16001 since the
end of 2026, but no release with that was found. So the page only has the entry on Retail when the addon is installed. Once a release for 12.1 is out,
remove the `IsForever` line in `Describe` in `installer/nameplates.lua`.

For the owner to decide: as the original names Forever's interface in its source too, a release of it may later be the better one to suggest there.

To check in the game (Forever), on the page "Other Addons" of `/luim install`: the entry "Kui Nameplates" says that the addon is there; with it turned
off and after `/reload`, that it is not loaded; it has no switch.

## What to build

The installer gets an entry for Kui Nameplates, like the one for Prat in [chat.md](chat.md):

- **It is there:** the page says so, and there is nothing else to do.
- **It is missing or turned off:** the page says what it adds and where to get it. LUIm cannot install addons, and works without it.

There are two addons:

| Client | Addon | Settings |
|---|---|---|
| Forever | KuiNameplates (Forever) by mjared123, 0.11.1 at the owner's; unofficial, not by the author of the original | `KuiNameplatesForeverDB`, one table without profiles; `/kui` |
| Retail | Kui Nameplates by Kesava, `Kui_Nameplates_Core` | has profiles; whether it runs on 12.1 has to be checked before it is suggested |

## Limits

- The Forever version has no profiles, so there can be no copy whose name starts with `LUIm`. The owner allowed that its settings are overwritten, see rule 3 in
  `AGENTS.md`.
- The nameplates therefore do not get the look of LUIm: no icons from [icons.md](icons.md), no neon line, no accent.
- Its license is "all rights reserved": copy nothing.

## Maybe later: nameplates of LUIm's own

oUF, which draws the unit frames, can draw nameplates too. In both clients the game keeps some nameplates away from addons ("forbidden" ones),
and their size cannot always be changed. It would be a large module.

## Settings, round 1 (2026-12-24)

The first of the [three rounds](settings-rounds.md): what a player sees of the nameplates and cannot change, compared with KuiNameplates (Forever) 0.11.1. Every default is as it was. Checked offline and in the simulator
only: nothing was changed.

LUIm has no nameplates. The installer writes the owner's settings into KuiNameplates (Forever), on a click.

| Element | Can be changed | Missing | Done |
|---|---|---|---|
| Everything on a plate: names, bars, casts, auras, combo points, colors | in KuiNameplates, with `/kui` | | left to the addon |
| The settings LUIm writes | nothing: all of them or none | a choice, such as only font and sizes | belongs to the round over the installer |
| Colors, font | fixed values of the owner | the colors of LUIm for classes and casts | next round: the addon has settings for casts and threat, but takes the classes from the game |
| Edge, shadow, neon line | nothing | | cannot be done: the addon has no settings for it, and LUIm does not reach into its frames |

Looked up in 0.11.1: it still knows each of the 96 settings that LUIm writes. The only ones LUIm leaves alone are the distance, the button at the minimap and a mark that it keeps for itself.

Nothing was built.
