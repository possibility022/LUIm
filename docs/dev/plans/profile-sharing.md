# Plan: export and import of profiles

**Status (2026-12-23): planned, no code is written.** The owner wants it, as LUI had it. The details are proposed and approved.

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
