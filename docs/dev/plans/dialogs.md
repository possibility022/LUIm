# Plan: talking to characters

**Status (2026-12-23): written, not tried in the game** (`modules/dialogs/`). "As it was built" below says what was found and what is different. The owner wants these windows to fit the interface, to be easier to read, with better reachable buttons,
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

## As it was built

Read in the code of both clients, checked offline and with the simulators. Nothing of it was tried in the game.

- **Step 1, the windows of the game:** they are not hidden. `CustomGossipFrameManager` no longer hears of `GOSSIP_SHOW`, and `QuestFrame` no longer of
  `QUEST_GREETING`, `QUEST_DETAIL`, `QUEST_PROGRESS` and `QUEST_COMPLETE`. So nothing opens, and nothing that hides can end the talk. This is `UnregisterEvent`,
  which the client offers for that and which LUIm uses already for the red error messages. No field of the game is written, and none of its functions is called but
  one that only reads. The frames are not protected, so it works in a fight too. Read the head of `modules/dialogs/game.lua` before changing it.
- **Shift** has to be held before the page comes: LUIm cannot open the windows of the game without taint, it can only let them hear of what comes next.
- **Talks with a window of their own** (Torghast, the guide for new players; Retail only) are recognized when they have begun. LUIm shows their answers and says that
  the window of the game comes when the player talks once more. That one talk then belongs to the game.
- **Questions about a price** (`GOSSIP_CONFIRM`) come from the game as before. For PvP quests and quests that cost money LUIm asks in its own window.
- **A quest from an item or a place** is shown at once, and no key accepts it. In a fight it goes into the list of the objectives, as the game does it always. LUIm can
  add it there, but not make the list draw it; that happens with the next change in the log.
- **Keys** do not count in the first 0.4 seconds, nor while they are held down since before: nobody shall accept a quest by jumping. Not in a fight.
- **Escape** closes the window always; the setting is for the other keys.
- **Dark colors** in what characters say are made lighter: they were made for paper.
- **Spoken** starts reading by itself. Its public functions have buttons to stop, repeat and pause, which are at the top right. None of them starts a text that was not
  read, so there is no "Listen".
- **A button in the settings** shows an example, to set up the window without a character.
- The title is not in capital letters: Lua cannot do that for all languages.

**Left out:** pictures and models of characters beside a quest, seals, letters that appear one by one, "Warband has done this" and bonuses of the war mode, and the
window of the game for gamepads.

**For the owner to decide:**

- The game chooses a single answer by itself when the character wants that (many flight masters and vendors). LUIm does not, because the plan says that nothing is chosen by
  itself. That is one more click, or the key 1. Should LUIm do it as the game does?
- Should a quest from an item or a place go into the list of the objectives outside of fights as well, as in the game?

**To check in the game**, besides step 6: that no window of the game comes up beside the one of LUIm; Shift before talking and in the middle of a talk; a character with
several quests; a quest found in a bag or by walking into a place, also in a fight; a quest that costs money and one for PvP; a hearthstone's innkeeper and an answer
with a price; keys right after opening, while typing and after a fight; Alt-Z; turning the module off during a talk; the buttons of Spoken; no "action blocked".

**Since 2026-12-24** the rewards do not scroll and a long quest makes the window higher, see [dialogs-fixes.md](dialogs-fixes.md).

## Limits

- **What LUIm does not know, the game shows:** for a kind of talk with widgets or a window of its own the game's window comes up as before. Nothing may
  ever be impossible because of this module. Holding Shift while talking also opens the game's window.
- Nothing is accepted, completed or chosen by itself.
- Keys are only taken while the window is open, and never while somebody types. Taking them may not be allowed in combat; then the mouse is left.
- Books and letters (`ItemTextFrame`) could get the same look later.

## Settings, round 1 (2026-12-24)

The first of the [three rounds](settings-rounds.md): what a player sees of the window and cannot change. Every default is as it was. Checked offline and in the simulator
only.

| Element | Can be changed | Missing | Done |
|---|---|---|---|
| Place, size, scale, background, neon line | yes | | nothing |
| Texts | sizes; now the space between the lines, 0 to 100 %; the font is on the page General | how long a line is at most | built. The length: next round, only seen in wide windows |
| Portrait | now on or off | | built. Without it, name and place begin at the side |
| Rewards | value of the items | | nothing |
| Answers and keys | keys on or off | keys of the player's own | left |

To check in the game: a long quest with the smallest and the largest space between the lines.

## Settings, round 2 (2026-12-24)

By the [rules of order and naming](settings-rounds.md#round-2-rules-of-order-and-naming). Every setting is still there, under the same saved key and with the same default. Each section has "Reset" while
something in it was changed. Not tried in the game.

- "Show an example" is now "Show Preview" at the lower edge of the window. It is not there during a real talk, or when another addon shows the conversations.
- "Window" goes from the portrait and the size to the texts, the background and the neon line. "Size of the titles" is "Font size of the titles", "Space between lines" is "Spacing of the lines".
- "Hold Shift ..." is in "Use", with the keys.
- "Reset Position" is now "Reset" in the heading of "Position".

How it works: `info.preview.isPossible(module)` is optional and hides the button; see `options/window.lua`. `OptionsChanged` is sent when the window comes and goes.

To check in the game: the preview, closed with the button, with Escape and by talking to somebody.

## Settings, round 3 (2026-12-24)

Does it hold with values nobody planned for? Tried offline on two screens (1365 x 768 and 1024 x 768) with a long talk, a long quest with eight rewards and one in progress: every setting with its smallest and its largest
value, all of them at once, and scales, sizes, letters and corners with each other. `tests/dialogs.lua`, "Values nobody planned for", keeps
doing it. **Not tried in the game.** No key, default or range has changed.

| What was tried | What was wrong | Now |
|---|---|---|
| 200% with a wide window | wider than the screen, with the buttons outside | as large as the screen is wide |
| Letters of more than about 15 | the name of the character and the place lay on each other | the part with the name is higher for them; with the usual letters it is as before |
| "1,250/2,000" on an item a quest needs | reached out of the icon and of the window | the number is small enough for its icon |
| Another resolution during a talk | the window kept its old place | it follows |
| A profile from a text | sizes far beyond the page got through | the limits are those of the page |

To check in the game: letters of 24 with a long name and a friendship; 200% on the screen in use; a quest that needs many of something.
