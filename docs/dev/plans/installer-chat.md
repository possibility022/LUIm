# Plan: the installer sets the chat up as the owner has it

**Status (2026-12-23): wanted by the owner, not started.**

**Wanted:** the installer sets by default, in every layout, what the owner has now in Forever: the font of the chat, the text in the box
to type into, and the speech bubbles.

## The owner's settings

Read on 2026-12-23 from the files of the game. ("Ustawienia Prata" in the owner's words, as understood by the agent who wrote this.)

| What | Where it is saved | Value |
|---|---|---|
| Size of the chat text | the chat settings of the game (`chat-cache.txt` of the character), window 1 | 12 |
| Black background of the window | the same | 16 % (40 of 255) |
| Text of the speech bubbles | `Prat3DB`, namespace `Prat_Bubbles`, profile `LUIm Default` | `fontsize = 11` |
| Box to type into, styled by Prat | `Prat3DB`, `Prat_Editbox` and the list of modules | off, so LUIm draws it |
| Buttons beside the chat, by Prat | the list of modules | off |
| Font and backgrounds of the chat by LUIm | `LUImDB`, module `Chat` | nothing saved: the defaults (`LUIm Noto Sans`, 0.3, box 0.7) |

Further modules that are off in that profile of Prat: Alias, AltNames, ChatLog, KeyBindings, LinkInfoIcons, Mentions, OriginalButtons,
Paragraph, PopupMessage, Sounds. `EventNames` has the value 3.

## Notes from reading the code, not checked in the game

- The installer has Prat already (`installer/addons.lua`): it works on a copy of the profile and turns Prat's box and buttons off. The
  size of the bubbles fits there. Today the player has to choose it; here it is wanted by default.
- The size of the chat text is a setting of the game. Find out whether an addon can set it without taint; if not, rule 6 applies.
- The box to type into has the face of the chat of LUIm, and the size the game gives it. Nothing of the owner is saved for it. Check in
  the game that it has the size that is wanted.
- [chat-fixes.md](chat-fixes.md) asks where the big text of the bubbles came from: it is the part `Bubbles` of Prat.

**Open:** whether the other modules of Prat that the owner turned off are turned off for every player too.
