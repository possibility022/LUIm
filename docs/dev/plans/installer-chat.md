# Plan: the installer sets the chat up as the owner has it

**Status (2026-12-23): written, not tried in the game.** What was built, and two questions, are at the end.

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

## What was found and built

- **Font of the chat, box to type into, backgrounds:** they are the defaults of the module "Chat", and no layout changes them, so every layout has what the owner has. A test keeps it so.
  The size in the box comes from the game.
- **Size of the text, 12:** a page "Chat" in the installer (`installer/chat.lua`). The menu of the game does two things when a size is chosen: `SetFont` on the window and
  `SetChatWindowSize`, which saves it for the character. Both are plain functions of the client, so LUIm calls these two and nothing of the game's own Lua. The main window gets it and
  every window that has the same size. It is chosen from the start for a profile in which nothing was installed yet, and only happens when "Install" is pressed. Later the player has to choose it.
- With the part "Font" of Prat on, Prat sets the size at every login, to 12 when nothing else was chosen there. Then the page only says so. This may be where the owner's 12 comes from.
- **The black background of 16 %** is left out: it is the background of the game, which LUIm hides, so nobody would see it.
- **Speech bubbles:** they are only smaller with Prat, by "Set up Prat" on the page "Other Addons", as before. The page "Chat" says so. It is **not** chosen from the start: it changes the
  profile another addon uses, and rule 3 of `AGENTS.md` wants the player to choose that.

**Questions for the owner:**

- May "Set up Prat" be chosen from the start at the first time, like the size of the text? It still would only happen with "Install", on a copy.
- The other modules of Prat, see "Open" above. They stay as each player has them.

To check in the game:

- A new character without Prat, or with its "Font" off: after "Install" the text has the size 12, also after `/reload` and the next login. A right click on the tab shows 12.
- Whispers, typing and the chat in a fight work as before, without "action blocked".
