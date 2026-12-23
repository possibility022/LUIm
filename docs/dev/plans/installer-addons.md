# Plan: the installer suggests more addons

**Status (2026-12-23): wanted by the owner, not started.**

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

Suggestion of the agent who wrote this, not yet approved; addons the owner has or talked about: Bartender4 (action bars), Masque (look
of the buttons), Prat (chat), XLoot (loot, see [xloot.md](xloot.md)), nameplates (see [nameplates.md](nameplates.md)).

**Open, ask the owner:** which addons are on the list, and whether it is a page of its own or part of the page there is.
