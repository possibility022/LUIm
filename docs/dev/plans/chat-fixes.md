# Plan: corrections for the chat

**Status (2026-12-23): reported by the owner from the game, not started.** The plan it corrects: [chat.md](chat.md).

## The tabs appear late

**Seen:** with the mouse over the place of the tabs they appear only after a moment, not at once. The owner wonders whether the hidden
box to type into, which lies in the same place, is the reason.

**Wanted:** the tabs appear at once.

**Notes from reading the code, not checked in the game:**

- `modules/chat/tabs.lua` adds no delay: it follows the alpha the game gives the tabs. The delay is probably the game's own, which waits a
  moment (`CHAT_TAB_SHOW_DELAY`) before it fades the tabs in. Check this in the code of the client first, and whether the box plays a part.
- Do not write that global: the code of the game reads it, so it would be tainted.
