# Plan: the installer suggests more addons

**Status (2026-12-23): written, not tried in the game.** What was built is at the end.

**Wanted:** somewhere in the installer LUIm suggests other addons to install, for a better experience. For now it only suggests.

## What is there today

`installer/addons.lua` has a page for other addons. It sets up Bartender4, Masque and Prat when they are there, and says something
about the Kui nameplates.

## Notes

- An addon cannot install another one. The installer can name it, say what it adds and where it is found. A link can only be shown to
  be copied.
- What is installed is not suggested again, and nothing is required: LUIm works alone.
- A suggestion is only shown for a client the addon is made for.
- The installer changes another addon only as it does today, on a copy of the profile, when the player chooses it.

## Candidates

Suggestion of the agent who wrote this, approved since; addons the owner has or talked about: Bartender4 (action bars), Masque (look
of the buttons), Prat (chat), XLoot (loot, see [xloot.md](xloot.md)), nameplates (see [nameplates.md](nameplates.md)).

## What was built

- **Part of the page "Other Addons"**, not a page of its own: a list at its end with every addon LUIm can set up that is not installed. So it is empty and gone when all are there,
  whoever takes the short way through the installer sees it too, and each addon is on one page before and after it was installed.
- On the list: Bartender4, Masque, Prat, XLoot and, only in Forever, "KuiNameplates 2.0". The original Kui Nameplates has no release for the patch of Retail. The other four are
  made for both clients, by their TOC files.
- Each has a sentence and a button that shows its address at CurseForge, selected to be copied. The addresses were looked up on 2026-12-23. In code: `address`, `adds`, `folder` and `suits`
  in `ADDONS` of `installer/addons.lua`; a new entry there needs them.
- An addon that is installed but turned off is not suggested; the page says that it is turned off.

To check in the game: the page without one of these addons, the button with the address and Ctrl+C, and an addon that is turned off in the list of addons.
