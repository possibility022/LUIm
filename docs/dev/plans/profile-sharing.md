# Plan: export and import of profiles

**Status (2026-12-23): built, not tried in the game.** The owner wants it, as LUI had it. The details are proposed and approved. See "As it was built" below.

## Goal

On the page "Profiles": **Export** shows the current profile as one text to copy. **Import** takes such a text and makes a new profile from it.

- The text holds the settings of LUIm and of all its modules. Settings of other addons are not in it.
- An import never overwrites a profile: the player gives a name, and it is switched to only after a question.
- Before the import the page says what is in the text: name, version, which modules are on.

## Building it

- Only what differs from the defaults is in the text, as AceDB saves it.
- The client may have functions for this (`C_EncodingUtil`: CBOR, compression, Base64); check both clients. Then no library is needed. Otherwise ask before a
  library is added.
- **A text from somebody else is not to be trusted.** It is only ever read as data, never run (`loadstring` is not allowed). Unknown modules and keys are
  dropped, every value has to have the type of its default, tables have a limit for depth and size. A text that is damaged leaves everything as it was.
- A version in the text, so that later changes can be handled.
- Names of characters, realms and friends are never in the text.

## Check

Tests: export and import give the same settings; damaged, cut, very long and hostile texts; a text from a newer version. In the game: copying and pasting a
long text, both clients.

## As it was built

- `core/sharing.lua` writes, reads and checks; the sections "Export" and "Import" are in `options/profiles.lua`. The dialog of the toolkit can show a long text to copy.
- Both clients have `C_EncodingUtil` with the same functions (Blizzard's documentation in the files of both), so there is no library. A client without them does not show the sections.
- The text is `LUIm:1:<checksum>:<data>`: a table as CBOR, compressed, in Base64. In the simulators a profile with next to no changes has about 120 letters, one with every number and
  switch changed about 12,000. More than 50,000 are refused.
- The check goes through the defaults, not through the text. Types alone were not enough: a scale of 0 or a hundred thousand auras have the right type. So numbers have limits and corners,
  directions and the like are lists. `tests/sharing.lua` sets every row of the settings pages and compares, so that the limits never refuse what the player can set.
- **Added with the extras: inviting.** The settings of "Invite by a word" are `trusted` as well, so that no text makes LUIm invite people unasked.
- **Added: selling and buying.** A profile could tell LUIm to sell the player's best items at the next vendor. The settings for that (`trusted` of the vendor: selling junk by itself, the list
  "Sell as well", repairs, restocking) are left out of an import unless the player turns on a switch, which is only there when the text has such settings. "Never sell" always comes along.
- **Names:** what is not in a profile (characters, items of others) is never looked at. The name of the profile is left out when it has the name of a known character or of a realm in it.
  Where the frames of bosses moved aside for Bartender4 names a profile of that addon, so it stays out, and the frames are written with their old place.
- The question before the import has three answers: cancel, only make the profile, or make and use it.
- The installer does not open by itself in an imported profile.

To check in the game, in Forever first, then in Retail:

- "Show the Text": it is selected, Ctrl+C copies it, also after a click into it. Escape and "Done" close it.
- Pasting it with Ctrl+V: does the game stop for a moment, also with a long text (many favorites and changes)? Are the lines broken within the box?
- "Read the Text", then the import: the look is the same. The other way round between two accounts, and between the clients.
- A text that went through a chat or a forum. One with a letter missing is refused.
- With an own profile that sells junk by itself: the switch is there, and without it nothing is sold.
