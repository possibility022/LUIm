# Plan: one window for all items

**Status (2026-12-23): decided by the owner, not started.** Comes after [bags-dock-fixes.md](bags-dock-fixes.md) and before the [bank window](bank-window.md). Details marked "proposed" are approved.

## Goal

There are two windows today: the bags, and "What Is Where" with the bags, the worn items and the bank of every character. The owner wants **one window, and the look of the bags is the one
that stays**. What the second window can do goes into it and is not lost.

## How it looks

- It opens as the bags of the character in play, exactly as now: groups, orders, favorites, search, money. Whoever only wants the bags notices nothing but a few small controls.
- Proposed: in the line with the title, or in a slim line below it, a choice of the character and the tabs **Bags, Worn, Bank**. On a client with a bank of the warband that is one more
  choice; Forever does not show the word. The title "Bags" gives way when there is not enough room.
- **The search always looks through everything** (decided by the owner): the bags, the worn items and the banks of all characters. In the window it lights up what is shown, as today. Beside the search
  stands how much there is elsewhere, for example "+3 elsewhere"; it is gone when there is nothing. A click on it unfolds the list of those hits with character and place, and a click on a hit
  goes there. There is no switch "Everywhere".
- **It can be set** (decided by the owner), proposed: the search elsewhere on or off (on); which places count (other characters, banks, worn items, each on or off, all on); whether the number counts items
  or places (items, with their stacks added up); whether the list unfolds by a click or by itself when the shown place has no hit (by a click).
- The number is worked out from what `Storage` remembers, not on every letter but shortly after the last one, and never by reading bags again.
- What is only remembered is recognized as such: paler or with a short text "as of <day>", and its items cannot be used, only looked at and linked.
- **Opened with the key, the dock or by a vendor, it always shows the own bags first**, whatever it showed the last time. While it is open the tab stays when the character changes.

## How it is built

- The own bags keep the item buttons of the game, everything else has plain buttons (`Bags.SetButton`). **Read the head of `modules/bags/buttons.lua` first:** no field may be written to a
  button of the game. They are hidden while another place is shown. Check what that means in a fight, and stop and ask if it does not work without a workaround.
- The module `Storage` stays as what reads, remembers and counts, with its tooltips and its page in the settings. Its own window goes away, together with its settings for places and sizes, its entry on
  the dock and the button in the bags that opened it. An id on the dock that is unknown is kept in saved arrangements and does no harm; check it.
- `/luim items` opens the window with the search ready to type, `/luim items <text>` with that text and the list of hits unfolded.
- **When the bags of LUIm are off**, because of another addon or by the setting, the same window opens for this command with the remembered items only, and without buttons of the game. So the
  search through all characters goes on working beside any addon for bags. No second implementation for it.
- **At the bank** the window with the real bank stays a window of its own: bags and bank have to be side by side to move items. The tab "Bank" shows what is remembered; proposed: at
  the banker it leads to the real one.
- Tests for each of these points, with the two clients.

## To check in the game

- The key, with the bags last left on another character: the own bags are shown.
- Using, equipping, moving and selling items after looking at other places, also in a fight. No "action blocked".
- The search finds something in the bank and on another character: the number beside it is right, the list unfolds, and the click leads there.
