# Plan: one window for all items

**Status (2026-12-23): written, checked offline and in the simulator, not in the game.** Came after [bags-dock-fixes.md](bags-dock-fixes.md) and before the [bank window](bank-window.md). What was "proposed" was approved. See "As it was built" at the end.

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
- At a mailbox or a vendor, while something else is shown: the own bags come forward. At the banker: the tab "Bank" brings the real bank to the front.
- With BetterBags on: the bag key opens BetterBags, `/luim items` the window of LUIm with remembered items. Its X and Escape close it.
- `/luim items` in the chat: the next letters go into the search. The first search with many characters: does the game stop for a moment?
- The list beside the window with the bags in a corner, on a small screen, and after dragging the window: it does not leave the screen.

## As it was built

- `modules/bags/places.lua` has the line with the character and the places, what is remembered, and the command. `modules/bags/elsewhere.lua` has the number and the list.
- The window has two areas (`Window:CreateArea`, `Window:UseArea`): one with the buttons of the game, one with plain ones for everything remembered. While the second is shown the
  first is hidden as a whole, which is what happens when the window closes. Nothing is done to the buttons, so it needs no workaround, also in a fight. The own bags are not read meanwhile.
- The remembered area is as wide as the own bags and at least as high, so that the tabs stay under the mouse. It is paler, says "as of <day>", and the tooltip of the menu has the time too. The button that
  tidies the bags is hidden there.
- The list is **beside** the window instead of in it: the own items keep their places and can be used meanwhile. It has up to 100 hits, ten in sight. A click on one folds it, keeps the search and lays a
  frame around the item.
- In a narrow window the number loses its word, and then the money makes room for it.
- At the banker the tab "Bank" and hits in the bank bring LUIm's bank window to the front (`Bank:ComeForward`), with the search, if the window of the game shows that bank. Otherwise the remembered one is shown.
- The settings are in the section "Search" on the page of the bags. The saved values of the old window (place, size, groups) are not used any more; nothing deletes what was remembered.
- Left out: nothing of the plan.

## Settings, round 1 (2026-12-24)

The first of the [three rounds](settings-rounds.md): what a player sees of "All Items" and cannot change, compared with the bags and the tooltip of LUIm (the old LUI has nothing like it, and no addon of the kind is installed). Every default is as it was. Checked offline and in the simulator
only.

| Element | Can be changed | Missing | Done |
|---|---|---|---|
| Lines in the tooltip | own, other characters; now how many characters have a line (1 to 20, 8 by default), and the sum | bags and bank of other characters apart; only while a key is held | built; the rest: next round |
| Who is counted | everybody who is known; "Forget" | leaving a character or a realm out without forgetting it | next round |
| Colors of the names | the class colors of LUIm | | |
| What is remembered | on or off for the character in play | | |
| Remembered bags and banks in the window | as the bags; now with the edge, level and junk as there | how pale they are | left, an inner detail |
| Search and its list | what it looks through, what the number counts, how it unfolds | place and length of the list | left: it stands where there is room |

To check in the game: an item that many characters have, with 1 and with 20 lines.

## Settings, round 2 (2026-12-24)

By the [rules of order and naming](settings-rounds.md#round-2-rules-of-order-and-naming). Every setting is still there, under the same saved key and with the same default. Each section has "Reset" while
something in it was changed. Not tried in the game.

- The page has the order of before: the numbers in the tooltip, remembering, the known characters. Nothing has another name.
- What the search looks through is on the page of the bags, in the section "Search elsewhere" (before: "Search").
- "Reset" never forgets a character: the list of the known ones has no such link.

## Settings, round 3 (2026-12-24)

Does it hold with values nobody planned for? Tried offline: every setting with its smallest and its largest value, with eight characters with very long names, and the window with the list of what is elsewhere in every size. Nothing on
this page was wrong. `tests/storage.lua`, "Values Nobody Planned For", keeps doing it. **Not tried in the game.** What was corrected in the window is in the plan of the [bags](bags.md).

- What another character has is shown as large as the own bags, also when these had to get smaller.
- The list beside the window chooses its side by where the window really is, also when that is smaller.

To check in the game: the list of what is elsewhere beside a very large window.
