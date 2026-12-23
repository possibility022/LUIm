# Plan: the dock covers things of the game on a battleground

**Status (2026-12-23): reported by the owner from the game, not started.**

**Seen:** on a battleground some things of the game lie behind the dock, for example the state of the resources in Arathi Basin.

**Wanted:** both can be seen. How is not decided.

**Notes from reading the code, not checked in the game:**

- The dock stands in the middle of the top edge by default (`modules/dock/dock.lua`, `y = -6`). The game shows the score and the
  resources of a battleground there too, probably in `UIWidgetTopCenterContainerFrame`. LUIm does nothing with it.
- The same frame is likely to have things of other places (dungeons, events), so the fix should not be for battlegrounds only.

**Suggestion of the agent who wrote this, not yet approved:**

1. The things of the game stand below the dock while the dock is at the top. Check first whether that frame can be moved without taint
   and without the game putting it back; if only a workaround does it, rule 6 applies.
2. Otherwise the dock moves out of the way while the game shows something there.

The owner can unlock the dock and drag it elsewhere already.
