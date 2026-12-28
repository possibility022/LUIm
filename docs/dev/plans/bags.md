# Plan: bags and the vendor

**Status (2026-12-23): all four stages are written** (`modules/bags/`, `modules/vendor/`, `modules/bank/`, `modules/storage/`), checked offline and in the
simulator, not in the game. Open is the guild bank, which was left out. What was "proposed" here has
been approved. What differs from the plan is in "Stage 1, as it was built" and the three sections after it.

## Goal

From the owner, 2026-12-22, who uses BetterBags now and found AdiBags on Retail the best:

- **Bags of LUIm's own**, not a theme for BetterBags (which would have been possible and was offered).
- Items are **sorted**, as well as AdiBags did it. This is a must.
- They can also be sorted **by the price in the auction house**, which the addon Auctionator knows: the most valuable first, inside each group.
- The goods of a vendor are **one list to scroll**, not pages, as in BetterBags.
- The vendor can be shown **as a list or as icons with prices**, chosen in the settings.
- The player has control over all of this in the settings.
- All of it has the look of LUIm.

## The look (proposed)

As drawn in the chat: black background of 80 %, neon line on top in the accent, icons as in [icons.md](icons.md) with an edge in the color of the
quality, eight in a row (as the owner had in AdiBags). At the top the free places, at the bottom the search and the money. The vendor has the same
window, as a list (rows of icon, name and price) or as a grid of icons with the price below each; both scroll. Below them are buying back, repairing and selling junk.

## Groups and sorting (proposed)

As in AdiBags, read in `widgets/Section.lua` and `core/DefaultFilters.lua`:

- Groups: new items, quest, equipment, to use, crafting, the rest, junk, free places. A group can be folded.
- Inside a group: place on the body, kind, quality, level, name, then the larger stack. In the settings also: price (see below), quality
  first, or name.
- **Sorting is only how the items are shown.** They stay in their places in the real bags. A button can also sort the real bags with the game's
  own `C_Container.SortBags`, which both clients have.

## Sorting by price

The owner's wish; the details are proposed. Auctionator (360 at the owner's, for both clients) has public functions for other addons:
`Auctionator.API.v1.GetAuctionPriceByItemLink("LUIm", link)` gives the last price it saw for one item, or nil, and `RegisterForDBUpdate` tells when there
are new ones.

- **What counts** is the value of the whole stack: price times number. A setting changes that to the price of one.
- **Soulbound items** cannot be sold in the auction house, and some items have no price yet. For them the price of a vendor counts. What has no
  price at all comes last, in the usual order.
- **Shown:** the tooltip has a line with the value and where it comes from. The order is changed with a button in the window of the bags, so that
  it takes one click before going to the auction house.
- **Without Auctionator** the prices of vendors are used, and the settings say so. LUIm changes nothing in Auctionator.
- Prices are read once for each item and kept until Auctionator has new ones, never inside the sorting.

## Stages

Each one can be used by itself.

1. **The bags:** `modules/bags/`: window, groups, sorting (also by price), search, money. Opened by the game's keys and the button in the dock.
2. **The vendor:** the list, buying (also stacks), buying back, repairing, junk (`C_MerchantFrame.SellAllJunkItems`), and what it does by itself, see below.
3. **The bank**, with the same window, and with bank tabs and the bank of the warband where the client has them.
4. **What is where:** numbers, looking into the bank from anywhere, other characters, searching all of them. See below. The guild bank comes last.

## What is where: bank and other characters

Wanted by the owner on 2026-12-23. The details are proposed.

- **How many:** the tooltip of an item says how many are carried, how many are in the bank, and which other characters have some, with a sum. Only lines that
  are not zero. For the own character the game counts (`C_Item.GetItemCount`), also away from the bank.
- **The bank from anywhere:** LUIm remembers what is in the bank whenever it is open. Away from the bank the same window shows it as it was, clearly marked with
  the time of the last visit; items there can be looked at and linked, not moved.
- **Other characters:** a menu at the top of the window changes to another character: bags, bank, worn items and money. Also only to look at. A
  character is known after logging in with it once with LUIm on, its bank after opening it once; until then the page says so.
- **Search everywhere:** the search has a switch "this window / everywhere". Everywhere lists item, number, and where it is: character, bags or bank. A
  click opens that place and lights up the item.
- The bank of the warband is kept once for the account, not for each character.

**Saving:**

- In `LUImDB`, for the whole account and not in a profile, so that it is not part of the export of [profiles](profile-sharing.md) and changing the
  profile changes nothing. The key of a character is `LUIm.db.keys.char`.
- Only item link (or number, where nothing else is needed), count and place. Same items are added up for the search. Names, icons and quality come from the game.
- Written in one piece after a change has settled, and when the bank closes; not at every event, not in a fight.
- The settings list the known characters with the date and can forget one, or all. A setting turns off remembering.
- Values that are secret or not loaded are not saved; a place that could not be read keeps what was known, never "empty".

**To be tested:** two characters with the same name on two realms, a bank that was never opened, sold and mailed items, a damaged entry, a character
that no longer exists, a search with thousands of items without a noticeable pause.

## What the vendor does by itself

Wanted by the owner on 2026-12-23, as the module "Merchant" of the old LUI had it. The details are proposed; all of it is off by default.

- **Restocking:** a list of items with a wanted number, such as food, arrows or reagents. When a vendor has one, LUIm buys what is missing, never more, and
  only while there is room and money. An item gets on the list by dropping it there or from its menu in the bags.
- **Limit for repairs:** repairs by itself only up to a price; above it a message says what it would cost. With the money of the guild first, where that is
  allowed.
- **Exceptions for selling junk:** items on this list are never sold. With exceptions LUIm sells one item after the other, because
  `SellAllJunkItems` knows none. A second list has items that are sold although they are not junk.
- One line in the chat says what was sold, bought and repaired. Holding Shift while opening the vendor leaves everything out for this visit.

## Settings

That there are settings for all of it, and the first row of the vendor, are the owner's wish; the rest and the defaults are proposed.

| Page | Setting | Default |
|---|---|---|
| Bags | icons in a row; size of the icons; space between them | 8; as in [icons.md](icons.md); 5 |
| | background; neon line top, bottom, both or none | 80 %; top |
| | order: as AdiBags, price, quality, name | as AdiBags |
| | price of the whole stack or of one | whole stack |
| | groups: which there are, their order, junk and free places shown or not | all |
| | line with the value in the tooltip | on |
| | position, lock, reset | free |
| Vendor | **list or icons with prices** | list |
| | icons in a row (icons only); height of the window | 5 |
| | vendor of LUIm, or the window of the game | LUIm |
| | sell junk by itself, exceptions, items to sell as well | off |
| | repair by itself; limit; money of the guild | off; none; off |
| | restocking, with its list | off |
| Bank | the same as for the bags, apart from them | icons in a row: 12 |
| What is where | numbers in the tooltip: bags and bank; other characters | on; on |
| | remember the bank and this character; list of characters, forget one | on |

A change shows at once while the window is open. Changes that need new places for the buttons wait until a fight is over.

## Building it

- **Buttons of the game:** `ContainerFrameItemButtonTemplate`. Using an item is protected, so the click has to stay the game's own. An addon must
  not write any field that this click reads, or using items fails with `ADDON_ACTION_FORBIDDEN`. BetterBags had this in 12.1.7: calling
  `Initialize` or `UpdateExtended` of the button was enough. Check with `/console taintLog 1` at every stage.
- **All buttons are made before the first fight**, enough for every place, and are only filled later. Test how far they can be moved in combat;
  otherwise the arrangement waits until the fight is over, and only contents and numbers change.
- Several changes at once (looting, selling junk) lead to one update in the next picture, not to one for each event. Compare items by values read
  once, not inside the sorting.
- Item data may arrive late: wait for the game's event, then sort again.
- Another bag addon is on: LUIm's bags stay off, and the settings say why.

## Stage 1, as it was built

- **Opening:** the game keeps opening and closing its own bags; LUIm hears of it through `hooksecurefunc` and shows its window in the next picture. The
  frames of the game lie under a hidden frame, as the buttons of the zoom do with the minimap module. No function of the game is replaced or called. They and the item
  buttons are not protected by the code of the game, so opening works in a fight; should the client see it differently, the window waits.
- **Groups of one row stand beside each other**, as in AdiBags. Too high for the screen, the rows get longer. There is no scroll bar.
- **Under the mouse nothing moves:** what is gone leaves an empty place, what is new comes to the end of the last line, and everything is arranged when the
  mouse has left the items. Otherwise the second of two quick clicks at a vendor would sell another item.
- **The bags that are worn** (2026-12-28, wish of the owner) are in a line above the items, hidden until a button at the top shows them, and hidden again the next time the window
  opens. They are changed as on the bar of the game, with `PutItemInBag` and `PickupBagFromSlot`, not in a fight. To check in the game, in both clients: a larger bag laid on a
  smaller one, empty and with items in it; a bag into an empty place; dragging one out; the place for the reagent bag; no "action blocked".
- Free places are one button with the number, and one more for each bag for one kind of things. Items can be laid down there.
- What was new stays in "New" until the bags are closed. Keys have a group of their own in Forever.
- Not there: the magnifying glass over things that can be read, and the size of the stack in the question before giving one back to a vendor. Both need fields that
  a click reads.
- **For the bank:** `Bags.CreateWindow(info)` makes another window; it needs settings of the same form. `Bags:ReadBag`, `Bags.Arrange` and
  `Bags:CreateButtons` take any number of a bag. By the notes in BetterBags, writing to `BankPanel` taints `BankFrame:GetActiveBankType()`, which **every** click on
  an item reads, also in the bags.
- **For saved items:** `Bags:DescribeItem(item)` needs only a link or an id, `Bags.CreateItemLook(button)` and `Bags.PaintItem(look, item)` work on any
  button. `Window` still asks `Bags.GetButton(item)`, which knows places only.

## Stage 2, as it was built

- **A module of its own, "Vendor"**, with its own switch. What the vendor does by itself also works without the bags of LUIm, in the window of the game or of
  another addon. LUIm's window needs LUIm's bags; the settings say why it is not there.
- **`SellAllJunkItems` is not used:** it knows no exceptions. Junk is sold one item after the other, for the button too. What is sold is chosen at the
  beginning by the number of every single item (GUID), and everything about it is read again right before. What is bought back or looted meanwhile stays.
- **Never sold by itself:** exceptions, locked items, items without a price or without data, items of an equipment set, items that can still be given back,
  what is on the list for restocking, and favorites of the auction house where the game tells them. The favorites of the bags came
  later, see [follow-ups.md](follow-ups.md).
- **Restocking** buys whole bundles until there is enough, so up to one less than a bundle too many (the owner's choice of 2026-12-23). The bag for reagents does not count as room.
- **Questions before a purchase are LUIm's own**, for the same cases as in the game: a special currency, a high price, more than one purchase can be. Those of the
  game read fields of its window. Before anything is bought the goods are looked up again; for another price nothing is bought.
- Left click asks for the number and does not pick the goods up: dropping something with a special currency into the bags would buy it without a question.
- The lists of items are filled in the settings (laying an item down, number, link) and, for restocking, with Alt and a click at the vendor. There is no menu on the items in
  the bags: their buttons are the game's, and the click has to stay its own.
- Turning the module or the window off during a visit ends the visit. Only then the window of the game can go back.
- Settings of the plan that are there under another name: the limit for repairs is a number in gold, 0 is none.
- **For the bank:** `Bags.CreateWindow` takes `search`, a function that is called instead of marking the buttons, and `Window:AddTool` returns the button. The callback
  `BagsChanged` says that LUIm's bags took the place of the ones of the game or gave it back. `tests/fixtures/bags.lua` plays the bags of the client.

## Stage 3, as it was built

- **A module of its own, "Bank"**, which needs the bags of LUIm. Its window is there **beside** the window of the game and not in its place, because every click on an
  item, everywhere, reads `BankFrame:IsShown()` and the field `BankPanel.bankType`. If an addon causes that field to be written, items cannot be used until a
  `/reload`. It is written when the window of the game is shown and at a click on its tabs. The head of `modules/bank/bank.lua` has the details.
- So the window of the game decides which bank is open, and with it where a right click puts an item. LUIm's window follows it (`hooksecurefunc` on
  `BankPanel.SetBankType`, which a click on an item does not read). Its own tabs only choose what is shown.
- Buying tabs, money, "deposit all" and tidying stay in the window of the game, with its questions.
- **Items that can still be given back** cannot be laid into the bank of the warband here: the buttons of LUIm's window would do it without the question that the
  window of the game asks. While the mouse holds one the window is covered and says so.
- The window scrolls, with a height to choose, instead of longer rows: a bank can have hundreds of items. The search leaves only what fits. Buttons are made for what is
  shown, not for every place; a first visit in a fight waits for its end.
- **For stage 4:** the callback `BankChanged` comes at the beginning of a visit and after changes, at most once in a picture, also when the player has closed LUIm's window.
  Then `Bank:ReadBank(kind)` returns the items and tabs of a bank, for both kinds of `Enum.BankType`, or nothing if it cannot be read, which is not "empty". Only
  what has changed is read again. The items are those of the places and change with the next reading, so copy what is saved. A bank that was never read this way during a
  visit is not watched. All of this runs only while the module is on and the bags of LUIm are used; without them stage 4 has to read by itself.

**Answered on 2026-12-23: yes, where there is no bank of the warband.** It is built, see [bank-window.md](bank-window.md); on Retail both windows stay. What follows is the question as it was.

**Only one window at the bank?** That needs a workaround, so it was not built. As with the vendor, `BankFrame` would be laid under a hidden frame,
only while it is closed. The game would go on opening and closing it, so clicks would work, and no field would be written. What it would cost, by the code of the game:

- A right click in the bags would always put things into the own bank. The bank of the warband could be filled only by dragging, because choosing it means
  `SetBankType`, which is the fault described above. BetterBags does that, and its notes speak of blocked items.
- Its `OnShow` does not run there: the first tab, which Forever buys by itself because it is free, would not be bought, and LUIm would have to open the bags and end the visit
  (`C_Bank.CloseBankFrame`) by itself.
- For buying tabs, money and "deposit all" the player would have to turn the window of the game on again and open the bank a second time. It must never come back during a visit:
  its scripts would then run as those of an addon.

## Stage 4, as it was built

**Since 2026-12-23 there is no window of its own any more:** the one of the bags shows and searches all of it, see [one-items-window.md](one-items-window.md). What is said about the window
below is how it was before. Since then the worn items are gone everywhere, and favorites have a group of their own, see [bags-window-fixes.md](bags-window-fixes.md).

- **A module of its own, "What Is Where"**, called "All Items" since 2026-12-23 (its name in the settings file is "Storage"). It only reads, by itself and without the windows of LUIm, so it works beside
  BetterBags too. `BankFrame` and `BankPanel` are not touched, not even asked.
- **A window of its own** instead of changing the one of the bags or the bank: those hold buttons of the game, which use and move real items. The buttons here are plain ones,
  for a tooltip and a link. It opens from the dock, from a button in the windows of the bags and the bank (which takes the search along), from the settings, and with
  `/luim items`, or `/luim items <name>` to search everywhere.
- **Numbers in the tooltip:** carried (what is worn counts, as the game counts it), bank, bank of the warband, the other characters in the color of their class, and the sum.
  At most eight characters have a line of their own.
- **Saved** is a number for each kind of item: `{[key] = count}` for the bags, for what is worn and for every tab of the bank. The key is the id, or for items that are more
  than that the part of the link that says so, without the level and specialization of the character.
- **When it is saved:** a second after the last change, three after a loading screen, not in a fight. The bank is read while it is open and saved with the rest or as it
  closes. What changed right before a logout is read once more as the character leaves.
- **What is not believed:** the client takes items away for a loading screen and brings them back in pieces, and says nothing about it. A place that suddenly has nothing, or
  items the client does not know, is read again up to five times, a second apart, before it counts.
- **Search everywhere** asks the game for the names in pieces, 250 in a picture, and shows at most 100 rows.
- The price of a remembered item is that of the auction house even if it is bound, except for what is worn: whether it is bound is not saved.
- **The guild bank is still open and was left out.** It belongs to a guild and not to a character, others change it, and it can only be read tab by tab after asking the
  server. It would be one more owner beside the characters and the warband in `modules/storage/`.

## The window of the game's vendor

What a right click on an item does (sell or use) depends on the game's own vendor window being open. So it stays open, but under a hidden frame, and
LUIm draws its own list, as BetterBags does. This is a workaround; **the owner agreed to it on 2026-12-22** (rule 6 in `AGENTS.md`), for this window only.

- LUIm writes no fields of the game's window and does not change its tab.
- A window under a hidden frame does not run its `OnHide`, which normally ends the visit. LUIm has to end it itself, once, however its list is closed:
  close button, Escape, another window of the game, walking away.
- With the vendor turned off in the settings, or the module off, the game's window goes back to its place.

## Limits

- A price is as old as the last scan of the auction house by the player. Auctionator can tell the age in days; a very old one could be marked later.
- This is the largest module after the unit frames. BetterBags is the pattern to compare with; it is under the MIT license. AdiBags is under the
  GPL: read it, copy nothing.
- The code of the game and of BetterBags was read, nothing was tried in the game.
- **In the game**, both clients, at every stage: use, equip, split, move, sell and destroy items; in a fight too; full bags; a new bag; a vendor with
  many goods.

## Settings, round 1 (2026-12-24)

The first of the [three rounds](settings-rounds.md): what a player sees of the bags and the vendor and cannot change, compared with those of the old LUI. Every default is as it was. Checked offline and in the simulator
only.

**Bags**

| Element | Can be changed | Missing | Done |
|---|---|---|---|
| Window | place, icons in a row, size, space, font size, background, neon line | the font; a scale | the font: next round, for all windows of items together. No scale: the sizes do it |
| Colored edge of an item | now from which quality on, every item, or none | thickness | built; the thickness is on the page "General" |
| Level of weapons and armor | now on or off, off by default (LUI had it on) | | built |
| Junk | its group; now its pictures without color | | built |
| Number of a stack, sign for a quest, star of a favorite | font size | place, color | left, inner details |
| Titles of the groups | order, on or off, folded | without titles; groups of the player's own | without titles: next round. Own groups would be a feature of its own: a question for the owner |
| Free places | one, all, none | | |
| Things that are new | their group | a glow on the item | next round |
| Buttons at the top, money, search | what the search looks through | leaving them out | next round, if wanted |
| When the bags open | nothing | not at a mailbox or an auction house | left: the game opens them, and LUIm only follows |

**Vendor**

| Element | Can be changed | Missing | Done |
|---|---|---|---|
| Window | place, width or icons in a row, height, sizes, background, neon line, list or icons | | |
| Goods | equipment for the class; now the colored edge and the level of equipment | recipes that are known already, paler | built; known recipes: next round, it takes a look into their tooltip |
| Selling, repairing, restocking by itself | each on its own, with limits and lists | | |
| The line in the chat | now on or off, as in LUI | | built. What was not possible, such as a repair above the limit, is always said |
| Buttons for sold things, junk, repairs | nothing | leaving them out | left: they are only there when there is something to do |

How it works:

- `Bags.CreateItemRows(module, isOff)` in `modules/bags/options.lua` has the rows for edge and level, for every window with items. `Bags.PaintItem(look, item, settings)` gets the settings of its window.
- The level stands where the number of a stack would be, so only at a single piece. It is the one the game gives for this very item. A level of 1 is left out: shirts and tabards.
- With "None" things for quests have no edge either. Their group and the sign for a new quest stay.
- The switch for the line in the chat is one of the settings that a text with a profile only brings along when the player trusts it: without the line nobody hears what was spent.

To check in the game: the level on small icons and with three digits; of an item with an upgrade or an enchantment; bags with "Every item" beside things for quests; junk without color after it was
moved; a vendor with the line in the chat turned off.

## Settings, round 2 (2026-12-24)

By the [rules of order and naming](settings-rounds.md#round-2-rules-of-order-and-naming). Every setting is still there, under the same saved key and with the same default. Each section has "Reset" while
something in it was changed; lists of items have none, because the player has made them. Not tried in the game.

| Page | Before | Now |
|---|---|---|
| Bags | "Space between the icons" | "Spacing" |
| | "Value in the tooltip" in "Order" | in "Items" |
| | "Search", with the switch "Search elsewhere" | "Search elsewhere", with the switch "Enabled"; folded while it is off, and it says so when the module "All Items" is missing |
| | "Reset Position" | "Reset" in the heading of "Position" |
| Groups | | both sections can be set back. The order counts as changed only when the groups stand in another one |
| Vendor | "Window of vendors": "LUIm" or "The one of the game" | "At the vendor": "Only this window" or "The one of the game", like "At the bank" |
| | "Width of the list", "Height of the window", "Space between the icons" | "Width", "Height", "Spacing" |
| | with the window of the game eleven rows were gray | they are hidden, and so is "Items" |
| Junk, Repairs, Restocking | "Sell junk by itself", "Repair by itself", "Restock by itself" as rows | sections with these titles, and "Enabled" as their first row |

`Bags.CreateRows(module)` makes the rows for every window with items; `Bags.CreateSettingRow` and `Bags.CreateItemRows` are gone. `rows.Input` in `core/rows.lua` is new.

To check in the game: "Reset" of the groups and their order while the bags are open; the page of the vendor with the window of the game chosen, and back; the limit for repairs after "Reset"; the
section "Search elsewhere" with "All Items" off.

## Settings, round 3 (2026-12-24)

Does it hold with values nobody planned for? Tried offline, on a screen of 1920 x 1080 and one of 1024 x 768: every setting of bags and vendor with its smallest and its largest value, all of them at once, and narrow and wide windows
with small and large icons and fonts, with 86 full places and with 30 goods. `tests/bags.lua` and `tests/vendor.lua`, "Values Nobody Planned For", keep doing it. **Not tried in the game.** No key, default or range on a page has changed.

| What was tried | What was wrong | Now |
|---|---|---|
| Many icons in a row, large and far apart | the window was wider than the screen | a row has as many as the screen has room for |
| Large icons with many places | when longer rows did not help, the window was higher than the screen | the whole window gets smaller, and is dragged as before. The page says so |
| Large font | the title of a group ran into its line and the icons; the title of the window into the line below | the line of a group grows with the font; at the top the font stops at 18 |
| Large font on small icons | numbers of stacks were wider than the icon | they are as large as the icon allows, smaller with four digits |
| Narrow window | the money ran into the search | only the gold, or nothing where even that has no room |
| | with room for the title but not for the number of free places, both were gone | the title stays |
| | the number of what is elsewhere could leave the window | it gets smaller |
| Vendor with few icons in a row, or a list of 260 | the texts of the buttons below the goods were cut off | two lines of buttons, when there are four |
| Vendor, narrow list with a large font | the price left no room for the name | the price in gold only; the tooltip has all of it |
| "Equipment" where the game cannot leave anything out | did nothing | hidden |
| A question over a narrow window at the edge of the screen | began beyond the edge | it stays on the screen (`ui/controls/dialog.lua`) |
| Another profile while the question how many to restock is open | the number went into the profile from before | into the one in use |
| A profile from a text with sizes the page does not offer | a window of one icon in a row | the limits are those of the page, for bags, bank, vendor and damage meter |

Looked at and left: with 24 icons in a row on a small screen, 15 and 24 can look the same.

For others: `Bags.GetMostColumns(settings, more, scale)`, `Window:GetWantedWidth()`, `Window:SetInfo(text, short)` and `window.scale`, which `Window:Place` takes into account. `CheckLayout` in `tests/fixtures/bags.lua` says what has
to be true of every window made with `Bags.CreateWindow`.

To check in the game: the bags with icons of 56, spacing 16 and "Free places: All": the window stays on the screen, and a click still hits the right item; dragging it then; a font of 20; a vendor who repairs, with 4 icons in a row,
in a guild that pays for repairs.
