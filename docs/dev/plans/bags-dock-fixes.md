# Plan: corrections for the bags and the dock

**Status (2026-12-23): built, checked offline and in the simulator, nothing tried in the game.** What is different from the plan is at "As it was built".

## 1. One addon for bags, not two

The key for the bags opens BetterBags, which is still installed, and the bags of LUIm stay off beside it. The owner wants only one of the two in use, and to get the
bags of LUIm with the key. Today the settings only say why the bags are off; the player has to know the list of addons.

- Where the bags are explained to be off because of another addon (`Bags:GetObstacle`), a button **"Use the bags of LUIm"**. It asks first and says what happens:
  the other addon is turned off **for this character**, its settings stay, and the interface is reloaded. The same on the pages of bank and vendor, which are off for the
  same reason.
- With `C_AddOns.DisableAddOn(name, character)`, which the game offers for this, and a reload. Only on that click, never by itself, and not in a fight. Read in the code
  of the game (`Blizzard_AddOnList`) which text it wants for the character. No saved variables and no profile of the other addon are touched.
- More than one of them can be there: turn off all that are loaded, and name them in the question. The bags of the old LUI are a module and not an addon: there
  the text stays as it is, without the button.
- The way back is said in the question: the list of addons. When LUIm's bags are turned off in its settings, nothing is turned on by itself.
- Proposed: the same choice in the installer, on the page for other addons, unchosen by default. Only if it fits without a reload in the middle of the installer;
  otherwise leave it out.
- **The key:** check that every binding for bags (`TOGGLEBACKPACK`, `OPENALLBAGS`, `TOGGLEBAG1` and so on), also with Shift, opens and closes LUIm's window once the
  other addon is gone. LUIm sets no binding of its own. BetterBags uses override bindings of its own frame, which are gone with it.

## 2. The entry for free bag slots on the dock

- **A click opens and closes the bags**, whichever addon shows them. The windows of the game must not be opened by a function call from LUIm (taint), so the
  click goes to `MainMenuBarBackpackButton` through a protected button, as in the menu of the dock: `CreateMenuButton` and `ArrangeMenu` in `modules/dock/dock.lua`.
- The entry can also be on another bar, which can be moved, follow the dock, be a column or be there only under the mouse. Those bars are not protected and must stay
  so: no protected button may be their child or be anchored to them. Place the button by numbers, outside of combat, as the holder of the menu is. A
  bar that is moved or changed in a fight must not leave an invisible button behind that takes clicks somewhere else; if that cannot be made
  sure, the click works on the dock only, and the tooltip says nothing about it elsewhere.
- Tooltip, light under the mouse and arranging with the mouse go on working through the button. The tooltip names the key, like the one in the menu.
- **Another icon:** the present one looks like a weight. Draw one that is a bag at first sight at 13 and 14 units, for example a backpack with a flap, a buckle and a
  small loop, in `tools/textures.lua`. It is used by the menu and by the entry. Look at it in its real size, not only enlarged.
- This answers the older question whether a click on an entry may open a window of the game: for the bags, yes. The other entries stay as they are.

## 3. The settings in the menu of the dock

The icon with three lines becomes a **gear**. Only this one: look for other places that use `media/icons/menu.tga` and leave those with the lines if they mean a menu.

## 4. "What Is Where" becomes "All Items"

Decided by the owner: the window stays, its **title is removed completely**. Where a name is needed (settings, tooltips of the dock and of the button in the bags) it is
**"All Items"**. `Storage` in the saved settings, the entry `storage` and `/luim items` stay. Bags, bank and vendor keep their titles. Later the owner decided on
[one window](one-items-window.md) for this and the bags, so the look of this one is not worked on any further.

## 5. No "Warband bank" in Forever

The window with what every character has offers "Warband bank" in its list of characters, also in Forever, where the owner took it for a character they do not have.
`HasWarband` in `modules/storage/window.lua` only asks whether `Enum.BankType.Account` exists, and it does in both clients.

- Ask the client whether there really is such a bank, for example with `IsAccountBankEnabled` (`PlayerInfoDocumentation.lua`) or `C_Bank.CanViewBank`. Find out first what they
  answer away from a banker: on Retail the entry has to stay there. If no answer can be trusted away from a banker, offer it only once its contents
  are known, or on a client where it is known to exist.
- Look for the same question elsewhere (settings page, texts, search, tooltips, `modules/bank/`): Forever shows the word "warband" nowhere unless the client has one.
- One place for this question, as the plan for the [bank window](bank-window.md) needs it too.

## 6. The tab is kept when the character changes

In the same window: with "Bags" chosen, going to "Warband bank" and back to the character leaves the tab on "Bank", so it takes two clicks to be where one was. The bank of
the warband has only that one tab and must not change the choice: back at a character, the tab chosen last for a character is shown again. This matters on
Retail also after part 5. A test for it.

## 7. The X and the order button of "All Items" do nothing

Seen by the owner in Forever, without a Lua error. An invisible handle for dragging lay over the line with the title, on the **same frame level** as the buttons there, and the client does
not say which of two such frames gets a click. Another strata, which only this window sets, may change the order. So the clicks most likely never arrived. **Likely, not proven.**

- The buttons lie above everything else at the top, with a level that is written down. Dragging goes on working.
- Tests: the buttons are above, each point of them gets the click, the X closes, the order button changes what is shown.

## 8. Windows are dragged by their background

Decided by the owner: bags, bank, all items and the vendor are dragged by every empty place, not only by the title line. Buttons, titles of groups, search, menu, tabs and the scroll bar keep
what they do, dragging an item picks it up, and "Lock position" stops it. The rule for new windows is in [project-context.md](../project-context.md).

## As it was built

- **1:** `Bags:ReplaceOthers`, `Bags:GetOthers`. The game's list of addons names the character by `UnitGUID("player")`, so LUIm does too, and afterwards it asks whether the addon really is off; if not,
  nothing is changed and nothing reloaded. The bags of LUIm are turned on if they were off. The installer has the choice too: a page can have `finish`, which runs after
  everything else, so the reload comes last. By the code of the game all keys for bags end in the functions the window follows.
- **2:** `native` in an entry, for any entry and on every bar. The button is on a frame of its own, tied to the screen by the same numbers as the bar. In a fight a bar with such a button keeps its place
  and form, so a longer value is cut off until the end; if the dock is turned off in a fight, that bar stays to be seen until then.
- **4:** in one line if there is room, which there is with the default size; in a narrow window the places are below the character. The day beside them goes away if it does not fit, the time is in the
  tooltip of the menu. While searching everywhere there is no order button, because that list is sorted by name.
- **5:** `Bank:HasWarbandBank()`: Retail yes, otherwise only if `C_Bank.CanViewBank` says yes, which the game itself only asks at a banker. `IsAccountBankEnabled` is documented, but
  the game never uses it, so it was not relied on.
- **8:** the window itself is the handle, the separate one is gone (and with it the cause in part 7). With an item in the hand the window is not dragged.

## To check in the game

- "All Items" from the dock and from the bags: the X closes it, the order button changes the order and its icon.
- All four windows: dragging by the space between and below the items, by the title and beside the search. Items, buttons and the scroll bar react as before, the wheel scrolls. Locked, nothing moves.
  An item can still be dragged to another place and laid down on the goods of the vendor.
- "All Items": Bags, then another character: the tab stays. The names of the tabs and the day do not lie on each other.

- The button: BetterBags is off after the reload, for this character only, and its settings are still there after turning it on again.
- The key, with and without Shift, opens and closes the bags. Using and equipping items from them works, also in a fight.
- A click on the entry, on the dock and on another bar, before, during and after a fight. No "action blocked".
- Both new icons can be recognized.
- Forever: the list of characters has no "Warband bank". Retail: it is still there.
