# Plan: the glow of things to use, and KuiNameplates in the installer

**Status (2026-12-23): wanted by the owner, not started.** The part about KuiNameplates waits for one answer (below).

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

Which of these differ from the defaults of the addon has not been checked; whoever builds it compares them with its `config.lua`.
`seenAuras` and `minimapAngle` are not settings to take over.

## Open, ask the owner

KuiNameplates (Forever) has no profiles. Rule 3 in `AGENTS.md` lets the installer change another addon only in a copy of the profile
whose name starts with `LUIm`, so here that is not possible: the installer would write over the player's own settings. See
[nameplates.md](nameplates.md). Build it only if the owner allows this exception; then only on the player's click, saying that the
settings are overwritten. Otherwise the installer can only name the settings for the player to set by hand with `/kui`.

## Kept for later

- LUIm customizes the font of the names above ordinary NPCs and how they are shown. Players after that.
