# Plan: one window at the bank in Forever

**Status (2026-12-23): decided by the owner, no code is written.** It answers the question about the bank in [bags.md](bags.md), "Stage 3, as it was built".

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
