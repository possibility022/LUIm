# Plan: the setting "Scrolling" of the list of quests

**Status (2026-12-24): reported by the owner from the game, not started.**

**Seen:** the setting "Scrolling" changes nothing.

**Wanted:** a setting with an effect the player can see, or a page that says when it has one.

**From reading the code, not checked in the game:** `modules/quests/quests.lua` only uses it for the greatest height of the list:
"Greatest height" with it, the edge of the screen without it. A list shorter than that height looks the same both ways. Check with
a long list whether that is all, or whether it is broken.
