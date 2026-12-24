# Plan: one window at the bank in Forever

**Status (2026-12-23): written, checked offline and in the simulator, not in the game.** It answers the question about the bank in [bags.md](bags.md), "Stage 3, as it was built".
See "As it was built" at the end, which also has what to check in the game.

## Decision

- **Where the client has no bank of the warband** (Forever, by the code of BetterBags; to be confirmed by asking the client, not by its name) only LUIm's window is
  shown at the bank. The window of the game stays out of sight, under a hidden frame. The owner agreed to this workaround (rule 6) for this case.
- **Where there is one** (Retail) both windows stay, as built: right clicks and the bank of the warband need the game's window there.
- A setting brings the game's window back, for the next visit. It is also back when the module or the bags are off, or another bag addon is on.

## What LUIm's window needs for that

- **Places for bags** in the bank with what is in them: put in, take out and swap, as the game's buttons do. Out of combat.
- **Buying the next place** with the game's own protected button template and its question, never by LUIm itself.
- The first place, which the game takes for free when its window is shown: the player gets it with a click there too.
- "Deposit all" and tidying only where the client has them for this bank and an addon may call them; otherwise left out.
- Closing LUIm's window ends the visit once, as with the vendor; walking away and Escape too.

## Limits

- What the head of `modules/bank/bank.lua` forbids stays forbidden: no `SetBankType`, no writing of fields, no showing of `BankPanel` by LUIm. BetterBags does these
  things and warns in its own code that they can stop items from being used; LUIm does not need them with only one kind of bank.
- `BankFrame` is moved only while it is closed, and never in combat. Nothing of its scripts is removed or replaced.
- Work out from the code what a right click on an item does while `BankFrame` is under a hidden frame and `bankType` was never set, at the bank and away from it. If
  it does not put the item into the bank, stop and ask the owner.
- **In the game**, first of all: after a visit to the bank use a potion, equip something, in a fight too, without "action blocked" and without `/reload`.

## As it was built

- **Files:** `modules/bank/game.lua` hides the window of the game, gives it back and begins and ends the visit; `modules/bank/places.lua` has the places for bags, buying and
  tidying. `Bank.taken` says whether the window of the game is hidden now.
- **The right click works, so there was nothing to ask.** By the code of the game in Forever, `BankFrame` chooses its first tab as it is made, and that writes the own bank to
  `BankPanel.bankType` long before any addon runs. `BankFrame` is shown and hidden by the game as always, only below a hidden frame. So a right click
  passes the own bank, at the bank and away from it, as it does without LUIm; the client knows whether a bank is open. In the simulator, which runs that code, both were
  seen. What the client then does is for the game to show.
- **Whether there is a bank of the warband** is asked of the client, at the login and once more at the bank. If it says there that it has one, the window of the game is
  back at the next visit.
- **The setting** "At the bank" has "Only this window" (the default) and "The one of the game too". It is only there where there is a choice, and counts from the next visit on.
- **The buttons for the tabs are the places for bags too:** a click shows what is in one, dragging takes the bag out, laying one on it puts it in or changes the two. An empty
  place has a gray edge. Not in a fight.
- **Buying** is the plus behind them: the button template the game made for addons, with its question. The free first place is the same click. It is only there if the client has
  the template and another place to buy.
- **Tidying** is a button at the top (`C_Container.SortBank`), with a question unless the player has turned that off in the window of the game.
- **The bags** open with the bank and close with it. If the player goes straight on to a mailbox or a vendor they stay. Bank and vendor share this: `Bags:OpenFor(module)` and
  `Bags:CloseFor(module)` in `modules/bags/game.lua`.
- **The place:** a window that was never moved stands where the one of the game would be, or beside it if both are there.
- **In a fight:** a first visit opens the window at once, and the items come after the fight. If the module is turned off in a fight, the next visit is ended at once
  instead of leaving the player at a bank without any window; after the fight the window of the game is back.

Left out:

- "Deposit all": the window of the game has no such button in Forever.
- The question of the game about buying stays open when the player walks away. A yes then does nothing. Closing it from an addon could keep the game from buying the next time.
- LUIm has no switch for the question before tidying. The game has one in its own window.

To check in the game, in Forever, **with BetterBags turned off** and `/console taintLog 1`:

- **First of all:** open and close the bank, then drink a potion, eat and equip something from the bags, in a fight too. No "action blocked", and no `/reload` needed.
- Only LUIm's window is there, with the bags. A right click in the bags puts an item into the bank, one in the bank takes it out. Dragging both ways.
- Every way to close it: the button, Escape, walking away. After each of them a right click in the bags uses the item again, and the bank opens again at once.
- From the bank straight to a mailbox or a vendor, and back: the bags stay open.
- Buying a place: the plus, the question, yes and no; with too little money. On a new character the first, free place.
- A bag put in, taken out and changed for another, an empty one and one with items in it. Tidying.
- The setting "The one of the game too": both windows at the next visit, and back again. The module turned off, the bags turned off, BetterBags on: the window of the game is there.
- Coming to the bank in a fight, and a fight that begins there.
- Retail: both windows, as before.

## Settings, round 1 (2026-12-24)

The first of the [three rounds](settings-rounds.md): what a player sees of the bank and cannot change, compared with the bags and the bank of the old LUI. Every default is as it was. Checked offline and in the simulator
only.

| Element | Can be changed | Missing | Done |
|---|---|---|---|
| Window | place, icons in a row, height, size, space, font size, background, neon line | the font | next round, with the bags |
| Items | order, groups; now the colored edge, the level of equipment, junk without color | | built, with values of their own beside those of the bags |
| Tabs of the bank | nothing | which one is open first, their size | next round |
| Places for bags, buying, tidying (Forever) | nothing | folding them | next round, if wanted |
| Window of the game | on Retail always there; in Forever by choice | | what the game allows, see above |

To check in the game: the level and the edge of items in the bank, also of a bag that was just bought.

## Settings, round 2 (2026-12-24)

By the [rules of order and naming](settings-rounds.md#round-2-rules-of-order-and-naming). Every setting is still there, under the same saved key and with the same default. Each section has "Reset" while
something in it was changed. Not tried in the game.

- "At the bank" is the first row of "Window", in Forever as before only. "Height" stands before the size of the icons, and "Space between the icons" is "Spacing".
- "Reset Position" is now "Reset" in the heading of "Position". It goes to the place that fits: that of the window of the game, or beside it.
- The groups and their order can be set back.

To check in the game: "Reset" of the position with one window at the bank and with two.

## Settings, round 3 (2026-12-24)

Does it hold with values nobody planned for? Tried offline on a screen of 1024 x 768, on both clients, with six tabs: every setting with its smallest and its largest value, and all of them at once. `tests/bank.lua`, "Values Nobody
Planned For", keeps doing it. **Not tried in the game.** No key, default or range on a page has changed. What is the same as in the bags is [there](bags.md).

| What was tried | What was wrong | Now |
|---|---|---|
| Narrow window | title and number ran into the buttons at the top | the number goes first, then the title |
| Narrow window without anything to show | the reason ran out of the window | the window is as high as the text needs |
| Many large icons in a row | wider than the screen | as many as there is room for |

To check in the game: 6 icons in a row, with a search that finds nothing.
