# Plan: the notice about a new talent points at a button that is not there

**Status (2026-12-24): built, not tried in the game.** What it was and what changed is at the end.

**Seen:** after a new level a notice with an arrow says that there is a new talent. It points at the place of the game's own
button for the talents.

**Wanted:** no notice that points at nothing. A notice about a new talent belongs where the player opens the talents now.

**Not known:** which frame the notice is, what hides or moves the game's button (LUIm, Bartender4, the game's Edit Mode), and
whether an addon can move or hide the notice without taint. If there is no clean way, rule 6 of `AGENTS.md` applies. Look at the
other notices of the small menu of the game too.

## What it was, read in the code of both clients

- The notice is a "HelpTip" of the game. All notices of its small menu (talents, collections, guild, guide, professions, and the one about bags) are made the same way:
  a frame that belongs to the screen and is tied to the button it is about. LUIm hides the menu, so the button cannot be seen, but the notice can, and it points at the empty place.
- There is a second notice with the same text: a pointer of the tutorials with moving arrows, after a new level. It comes only when the player has tutorials turned on, and takes the
  place of the first one. The code alone does not say which of the two the owner saw, so both are handled.
- In Forever the game has a second button for the talents that is in no menu and has no place. It is the one that gets this notice when both want it.
- What must not be done: `MainMenuMicroButton_SetAlertsEnabled` and the functions of the notice write into tables that the game reads when the talents open. Called by LUIm, that would taint
  the talents. The setting `hideHelptips` of the game would turn off every notice there is.

## What changed

- `modules/dock/notices.lua`: a notice about a button that cannot be seen hangs at the icon of the dock that does the same, below it or above it, with an arrow of LUIm. Text, close button and when it
  comes and goes are the game's. LUIm only sets the points of the frame, which nothing protected is tied to, and hides the arrow of the game, which cannot be turned without its functions.
- While the menu of the game can be seen (in a vehicle, with the setting off, without the dock) the notice is at its own place. LUIm keeps away while the module "Micromenu" of the old LUI is on.
- The pointers of the tutorials are treated the same way when they are about a button of the menu or the bags. With the dock at the top one arrow moves instead of two.
- **Left out:** the tutorial of a boosted character has frames of its own, and the pictures around buttons that light up stay with the hidden buttons.

## To check in the game

- A new level with an unspent talent point: the notice is below the icon of the talents in the dock and the arrow points at it. The cross closes it; a click on the icon opens the talents, and they work: spend a
  point, without "action blocked", also with a fight before and after it.
- The dock at the lower edge of the screen: the notice is above it.
- The same once with the tutorials of the game turned on, which show the pointer instead.
