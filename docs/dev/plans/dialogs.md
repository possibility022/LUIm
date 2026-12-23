# Plan: talking to characters

**Status (2026-12-23): planned, no code is written.** The owner wants these windows to fit the interface, to be easier to read, with better reachable buttons,
better colors and backgrounds, and more modern; and chose a window of LUIm's own from three drawings. The rest is proposed and approved.

## Goal

One window for everything a character says: talking (gossip), several quests to choose from, a new quest, what a quest still needs, and the reward.

```
 (o) Marshal Dughan                x
     Elwynn Forest
 ------------------------------------
  THE MISSING COURIER

  Large, light text on black, with
  enough space between the lines...

  Objectives   8 x Letter
  Rewards      [i] [i] [i]   12s 50c
 ------------------------------------
  [ Decline ]          [ 1  Accept ]
```

- **To read:** light text on a black background of 85 %, one size for text and one for titles, both in the settings, space between the lines, and not more than
  about 65 letters in a line. Title in the accent. No paper and no pictures behind the text.
- **Buttons are always at the same place**, at the bottom, large, and never scroll away; only the text scrolls. The most likely one (accept, continue,
  complete) is at the right in the accent.
- **Answers** are full rows with the icon of the game (quest, vendor, flight ...), at least 28 high, bright under the mouse.
- **Keys:** 1 to 9 choose a row or a reward, Space does what the main button does, Escape closes. In the settings, on by default.
- **Rewards** are icons as in [icons.md](icons.md) with name and quality. The chosen one has an edge in the accent; completing waits until one is chosen. With
  Auctionator or the price of the vendor, the most valuable one can be marked (off by default).
- It can be moved, by every empty place of its background and not only by a title line (decided by the owner on 2026-12-23), and scaled, and has the neon line. It keeps its size while a conversation goes on, so that the buttons do not jump.

## What is known

Read in the code of the game on 2026-12-23, the same in both clients; nothing was tried in the game.

- Talking goes through `C_GossipInfo` (`GetText`, `GetOptions`, `GetAvailableQuests`, `GetActiveQuests`, `SelectOption`, `CloseGossip`), quests through
  `AcceptQuest`, `DeclineQuest`, `CompleteQuest`, `GetQuestReward` and others. The game's own windows are ordinary Lua without secure templates; the documentation
  of `C_GossipInfo` names no protection. For the quest functions this still has to be looked up.
- When `GossipFrame` hides, it calls `CloseGossip` and ends the talk; `QuestFrame` does the like. How to keep them away has to be decided with care.
- Several addons replace these windows (DialogueUI, Immersion, Dialogue Narrator, Palaver). When one of them is on, LUIm's stays off and the settings say
  why. Ideas only, copy no code.
- Some conversations have more than text: a price to confirm (`GOSSIP_CONFIRM`), widgets, reputation with a friend, and own windows of the game
  (`GossipFrame` hands over to them). Quests can also be accepted by themselves or come from an item.
- Spoken puts "Listen" on the game's windows and not on those of others, except for DialogueUI and Immersion, which it knows.

## Steps

1. **Try first:** how the game's windows stay away without ending the talk and without taint. If only a workaround does it, ask the owner.
2. **Module `modules/dialogs/`:** the window and its parts, with talking first.
3. Quests: new, in progress, reward, several at one character.
4. Keys, settings page, layouts of the installer.
5. Listening with Spoken, if its public functions allow it.
6. **In the game**, both clients: vendor, flight master, trainer, innkeeper, bank; quests with a choice of rewards, with money, with a timer, from an item;
   a talk that begins in a fight, walking away, Escape, another window opened in between, full bags at a reward.

## Limits

- **What LUIm does not know, the game shows:** for a kind of talk with widgets or a window of its own the game's window comes up as before. Nothing may
  ever be impossible because of this module. Holding Shift while talking also opens the game's window.
- Nothing is accepted, completed or chosen by itself.
- Keys are only taken while the window is open, and never while somebody types. Taking them may not be allowed in combat; then the mouse is left.
- Books and letters (`ItemTextFrame`) could get the same look later.
