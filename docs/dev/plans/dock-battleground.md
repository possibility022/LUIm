# Plan: the dock covers things of the game on a battleground

**Status (2026-12-23): written, not tried in the game**, as a part of the [small frames of the game](game-frames.md). `UIWidgetTopCenterContainerFrame` stands
below the dock and its second bar by default. By the code of both clients it is not protected, and the game places it only once. To check on a battleground.

**Seen:** on a battleground some things of the game lie behind the dock, for example the state of the resources in Arathi Basin.

**Wanted:** both can be seen.

**Notes from reading the code, not checked in the game:**

- The dock stands in the middle of the top edge by default (`modules/dock/dock.lua`, `y = -6`). The game shows the score and the
  resources of a battleground there too, probably in `UIWidgetTopCenterContainerFrame`. LUIm does nothing with it.
- The same frame is likely to have things of other places (dungeons, events), so the fix should not be for battlegrounds only.

**Decided by the owner (2026-12-23):** the things of the game move, so that they stand below the dock. The dock stays.

Check first whether that frame can be moved without taint and without the game putting it back. If only a workaround does it, rule 6
applies: describe it to the owner and ask before building it.
