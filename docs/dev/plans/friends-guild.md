# Plan: friends and guild in the dock

**Status (2026-12-22): steps 1 to 5 are written** (`people.lua` and `panel.lua` in `modules/dock/`), step 6 is open. The owner wants the two lists that
the old LUI had on its top bar; they were very useful. The look was chosen by the owner, who then approved the steps. What has to be checked in the
game is in [project-context.md](../project-context.md). Different from the plan: a click on a cell does not open the window of the game, because that
would taint it, and the whisper does not use `SetItemRef`, see the limits.

## Goal

The dock shows how many friends and guild members are online. Each number opens a list of them, from which one can whisper and invite.

## How the old LUI does it

`modules/infotext/friends.lua` and `guild.lua`; for reading only.

- Texts "Friends: 3" and "Guild: 12"; the list opens under the mouse, a click opens the window of the game.
- **Guild:** message of the day, then class icon, name in the color of the class, level in the color of its difficulty, zone, note, rank. The
  owner sorted by rank and zone in Retail 9.0.
- **Friends:** those of Battle.net with name, character, level, zone or game and their note, then the friends of the realm. A line for
  the own broadcast.
- **Clicks:** left whispers, Alt invites, Ctrl changes the note, the middle button removes a friend.
- It asks the server again every 15 s for the guild.

## The look

Chosen by the owner on 2026-12-22 from a drawing in the chat, except for the lines marked as proposed.

| Part | Value |
|---|---|
| In the dock | two narrow cells, icon and number; the number in the accent |
| Place | at the right end, after the switches: friends, then guild. The button for the [buttons of addons](addon-buttons.md) comes last (proposed) |
| Opening | under the mouse; by a click as an option (proposed) |
| List | look of the [tooltip](tooltip.md): black at 80 %, neon line at the top (proposed) |
| Columns | name, level, zone, note, and the rank in the guild; notes and ranks can be turned off (proposed) |
| Friends in other games | shown below the others, with the game; can be turned off (proposed) |
| Clicks | left whispers, Alt invites; a click on the cell in the dock opens the window of the game when the list opens by the mouse (proposed) |

Not taken over: removing a friend with the middle button, which is too easy to do by mistake, and changing notes (proposed).

## Steps

Both cells are entries of the dock now, see `Dock:AddEntry` in `modules/dock/bars.lua`: with `place = "dock"` they stand at its right end and can be
moved like the others, `enter` and `leave` open and close the list.

1. **`modules/dock/people.lua`:** the two cells and the numbers. The guild cell is only there in a guild. Both sides of the dock are equally wide
   because the clock is in the middle, so the new cells may make the dock wider.
2. **The list:** one window for both, with rows that are reused, as wide as it needs to be, on the side of the dock where there is room, and
   scrolled with the wheel when it is long.
3. **Data:** by events (`GUILD_ROSTER_UPDATE`, `FRIENDLIST_UPDATE`, `BN_FRIEND_*`), and one question to the server when a list opens. No timer as in LUI.
4. **Clicks:** whisper and invitation.
5. **Settings** in the page of the dock.
6. **In the game**, both clients: no guild, a big guild, no friends, friends in other games, whisper and invitation, in and out of a fight.

## Limits

- The API for the guild and the friends list is the same in Retail and Forever, by the documentation. Forever may have the friends of the realm or
  those of Battle.net turned off (`IsLegacyFriendSystemEnabled`, `IsBattleNetFriendsListEnabled`): ask before showing.
- The message of the day can be secret or blocked in some fights. Check every value with `issecretvalue`; leave out what cannot be read.
- The names of Battle.net friends may only be shown, never saved.
- `ChatFrame_OpenChat` must not be called from code of an addon, see the notes on development. LUI whispers with `SetItemRef` and a player link,
  but called from an addon that runs the same code of the chat and taints it just as well. So the texts in the list are links to the player, on rows made
  from Blizzard's `InlineHyperlinkFrameTemplate`: the click is answered by Blizzard's code alone. Only the texts react to it, not the space between them.
- Start after the bars for experience in `modules/dock/` are committed.
