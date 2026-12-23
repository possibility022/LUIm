# Plan: the names above NPCs, and the glow of things to use

**Status (2026-12-23): wanted by the owner, not started.**

**Wanted:** LUIm lets the player customize:

- the font of the names above ordinary NPCs, and how they are shown,
- the glow of things to pick up and of NPCs to hand a quest to.

Names of players come later.

## Where the look that the owner likes comes from

Read on 2026-12-23 from the files of the game, not checked in the game.

- **Names, thicker and with an outline:** KuiNameplates (Forever), with its setting `nameOnly` and the font `francois`.
- **Glow:** probably left by an addon that is no longer installed (Sparkles_Forever). It turned the outlines of the game off
  (`graphicsOutlineMode` 2 to 0) and the sparkle on loot on (`outlineModeShowLootEffectWhenDisabled` 0 to 1). Whether the glow of NPCs
  comes from this too is not known.

## Notes for whoever builds it

- LUIm has no nameplates, and may not change the settings of KuiNameplates (Forever), see [nameplates.md](nameplates.md) and rule 3.
  So with that addon on, the names it draws stay its own.
- Find out what the game lets an addon change: the font of the names it draws itself, the look of its own nameplates for friendly
  NPCs, and the settings above. A setting of the game is changed only on a click of the player, and it has to be possible to set it back.
- If the game does not allow something, rule 6 applies: leave it out and tell the owner. Copy nothing from the addons named here.

**Open, ask the owner:** if only LUIm nameplates of its own could give the look, are they wanted now?
