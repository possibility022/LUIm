# Plan: the setting "Scrolling" of the list of quests

**Status (2026-12-24): built, not tried in the game.** What was found and changed is at the end.

**Seen:** the setting "Scrolling" changes nothing.

**Wanted:** a setting with an effect the player can see, or a page that says when it has one.

**From reading the code, not checked in the game:** `modules/quests/quests.lua` only uses it for the greatest height of the list:
"Greatest height" with it, the edge of the screen without it. A list shorter than that height looks the same both ways. Check with
a long list whether that is all, or whether it is broken.

## What it was, and what changed

- The setting works, tried with a list longer than the greatest height: with it the list ends at that height and the wheel moves it, without it the list becomes as long as it has to be.
- The owner's list may be 881 high and its lower edge is 312 above the one of the screen, so it reaches the top of the screen either way. No usual list is that long, and the setting has nothing to do.
- The other half of it, "Greatest height", was far away on the same page, below "Position", and could only be changed while scrolling is on. It is now right beside the switch.
- Below both the page says what they do right now, with the heights of the list as it is: that it fits and the setting changes nothing, that the wheel moves it, or where it would end
  with scrolling.

## To check in the game

- Settings, "Quests": the line below "Scrolling". Turn it on and make the greatest height smaller than the list needs: the list gets shorter at once, a thin line in the accent is at its right
  side, and the wheel over it scrolls. Turned off, the whole list is there again.
