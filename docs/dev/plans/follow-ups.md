# Plan: what follows from the owner's decisions

**Status (2026-12-23): decided by the owner. Everything is written, see the notes in each part. Nothing of it has been tried in the game.** Details marked "proposed" are approved.

## Bags

- **The bags of the game stay under a hidden frame** while those of LUIm are on. The owner agreed to this workaround (rule 6), as before for the vendor.
- **Favorites:** an item can be marked in the bags so that LUIm never sells it, neither as junk nor from the list "sell as well". Proposed: Alt and a click on an
  item, if that does not disturb the game's own click; otherwise from the settings or a mode of the window ("mark items"). A small star on the icon, a group
  "Favorites" that can be turned on, and the mark counts for all items of the kind. Kept for the account or the profile, whichever fits the lists of the vendor.
  Selling by hand with a right click stays possible.
- **Restocking may buy slightly too much:** when goods come only in fives or two hundreds, it buys enough to reach the wanted number, so less than one such
  bundle too much. It still needs the room and the money for it.

As it was built: marking is a mode of the window, a star at the top of the bags and the bank. While it is on, plain buttons of LUIm lie over the items and take the click.
With Alt it could not be ruled out that the game does something with the click too: it treats any click with a key held differently, and the player can change what the keys
mean. There is also a list in the settings. The favorites are in the profile of the bags, like the lists of the vendor, and count for the vendor also while the bags of LUIm
are off. The group stands first until the player gives it another place. A gray favorite is not among the junk.

## Damage meter: height, space and numbers go into the Edit Mode by themselves

The owner wants LUIm to do it, not the player by pasting a text. How it is meant:

- **On a click of the player**, in the settings of the meter or as part of the installer, never at the login or in the background, and out of combat only.
- LUIm copies the layout in use into one whose name starts with `LUIm`, changes only the values of the meter there, saves it, makes it the active one, and
  **reloads the interface at once**, so that nothing goes on in code that LUIm has touched. The click says before that it will reload.
- The layouts of the player are never changed. A preset of the game cannot be changed, so the copy comes from it. No free place for a layout: say so and do nothing.
- The settings name the layout that was in use before, and a button goes back to it, the same way.
- **Not proven:** whether the client keeps the layout over the reload, and whether the call taints something before it. The simulator cannot tell. So it is
  written to be harmless when it fails, and the owner tries it in the game first. If it does harm, it goes out again and the text to paste comes in.

As it was built: `modules/damagemeter/editmode.lua`, with buttons on the page of the meter only, not in the installer: a reload in the middle of it does not fit there.

- The layout of LUIm is one **of the character** and stands at the end of the list. The active layout is only a place in that list, for every character and
  specialization, with the presets of the game in front. One for the account would go in the middle and move the places of others. The limit is five per character.
- LUIm knows its layout by the name it has noted. One of the player that is called `LUIm` too is left alone; the new one is `LUIm2` then. The next click
  replaces the layout of LUIm with a new copy, and says so. If it is in use already, only the values of the meter are written.
- Before the first call, the saved list is compared with what the Edit Mode has, down to the number of presets and the fields. If anything is unknown, nothing is done.
- The order is: save, read again and compare all layouts, only then use the new one, reload. If the list is not what it should be, the old one is saved back, and the
  layout of the player stays in use.
- Five seconds after the reload, one line in the chat says whether the layout is in use.
- By hand: Edit Mode, choose the old layout, and delete the one of LUIm there.

## Decided to be left alone for now

The size of the bars in the arrangements (the owner checks it later), and the first boss frame that reaches a little into the minimap in the layout "LUI".
