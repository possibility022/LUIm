# Plan: the installer sets KuiNameplates as the owner has it

**Status (2026-12-23): wanted by the owner, waiting for one answer (below), not started.**

**Decided by the owner (2026-12-23):** LUIm's own customization of the names above NPCs and of the glow of things to use is for later.
For now the installer only sets in KuiNameplates what the owner has there.

## The owner's settings

`KuiNameplatesForeverDB`, read on 2026-12-23. What matters for the names: `font = "francois"`, `nameOnly = true`,
`hideOnFriends = true`, `friendNameSize = 11`, `titleSize = 10`, `nameSize = 11`, `showTitle = true`, `friendLevel = false`,
`nameOnlyOffset = 0`.

Which of these differ from the defaults of the addon has not been checked; whoever builds it compares them with its `config.lua`.
`seenAuras` and `minimapAngle` are not settings to take over.

## Open, ask the owner

KuiNameplates (Forever) has no profiles. Rule 3 in `AGENTS.md` lets the installer change another addon only in a copy of the profile
whose name starts with `LUIm`, so here that is not possible: the installer would write over the player's own settings. See
[nameplates.md](nameplates.md). Build it only if the owner allows this exception; then only on the player's click, saying that the
settings are overwritten. Otherwise the installer can only name the settings for the player to set by hand with `/kui`.

## Kept for later

- LUIm customizes the names above ordinary NPCs and the glow of things to pick up and of NPCs to hand a quest to. Players after that.
- The glow that the owner sees was probably left by an addon no longer installed (Sparkles_Forever), which changed
  `graphicsOutlineMode` from 2 to 0 and `outlineModeShowLootEffectWhenDisabled` from 0 to 1. Not checked in the game.
