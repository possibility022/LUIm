# Plan: small extras

**Status (2026-12-23): written, not tried in the game** (`modules/extras/`). The owner wants all of these, as the old LUI had them. The details are proposed
and approved. All are off by default and cost nothing while they are off. "As it was built" below says what is different or was found.

| Extra | What it does |
|---|---|
| Invite by a word | Whoever whispers a chosen word is invited to the group. Only friends and guild members by default |
| Hide error messages | The red texts in the middle of the screen ("Not enough mana") |
| Hide messages about talents | The lines in the chat about learned and unlearned spells when talents change |
| Scale of the game's windows | One size for the character window, spell book, mail, quest window and so on |
| Font of the damage numbers | Font and size of the numbers above enemies, see below |

## Font of the damage numbers

The owner uses the addon NiceDamage for this and wants the function in LUIm. Settings there: font "Pepsi Modern", size 0.5, gravity 1, the font for the
text of the interface on.

- **Numbers in the world:** the global `DAMAGE_TEXT_FONT`, which the client reads at the login, and the CVars `WorldTextScale`, `WorldTextGravity` and
  `WorldTextRampDuration`, each also with the ending `_v2`. Setting this global is how the client offers it, so it is an exception from the rule about
  globals. A new font needs a new login; the settings say so.
- **Scrolling text of the interface:** the font of `CombatTextFont`, as a second setting. Do not write into `CombatTextConstants`: the game reads it for
  secret values.
- Any font of LibSharedMedia can be chosen. LUIm brings none of its own for this; "Pepsi Modern" is there while NiceDamage or another pack with it is
  installed. Do not copy its font files without a look at their licenses.
- While NiceDamage is on, LUIm leaves all of this alone and says so. Turned off, the CVars go back to what they were.
- This changes what [combat-text.md](combat-text.md) says about the CVars at its end, for these only.

## Limits

- **Invite by a word:** whispers can be secret in some fights; check with `issecretvalue`, and then do nothing. No answer to people who may not be invited.
- **Messages about talents:** through the message filter of the game (`ChatFrameUtil.AddMessageEventFilter`), only for system messages, and nothing is read that is
  secret. It is the only filter in LUIm, see the limits in [chat.md](chat.md), and is registered only while it is on. Check the chat for taint.
- **Scale of windows:** only outside of combat, and also for windows that are loaded later. Moving them is not part of this.
- They get one page in the settings, "Extras", as a module of its own, `modules/extras/`.

## As it was built

Read in Blizzard's interface code of both clients, which is alike in all of this.

- **Invite by a word:** `C_PartyInfo.InviteUnit` and `C_BattleNet.InviteFriend` are not protected and need no click. The word ("inv" by default) has to stand in
  the message by itself, so "invisible" does not count. Whispers through Battle.net count too, from friends who play in this version of the game. Who is in a group
  invites only as its leader or assistant. When a group would become a raid, the game asks the player. An imported profile does not turn it on unasked (`trusted`).
- **Error messages:** `UI_ERROR_MESSAGE` is taken from `UIErrorsFrame`, as the game's own command for macros does. **All** of them go, also "Inventory is full",
  and what the character says to them. The yellow ones stay.
  A macro that turns them off for one spell and on again afterwards does not bring them back while the extra is on.
- **Messages about talents:** by the texts of the client in its language, as in the old LUI. The lines about a spell from a trainer are the same and go too: whether the
  talents changed cannot be told from a line, and which event comes first is not known. The game keeps secret messages away from filters by itself.
- **Scale of windows:** a list of 43 windows by name. The game takes the scale into account when it puts windows side by side. It is not asked to do so again for
  open windows (`UpdateUIPanelPositions`), because that code would then run as the addon's and taint; they move at the next opening or closing. Large ones, such as the spells and the
  professions, get a new scale from the game each time they open; a secure hook on their `SetScale` puts the wanted one back. No window gets larger than the screen.
  In a fight nothing is changed, so a large window that is first opened there has the size of the game until the fight is over.
  Left out on purpose: the map (it calculates with its own size), the window for loot (its size is in the Edit Mode) and the bank (nothing should touch `BankFrame`).
- **Numbers:** in Forever only the CVars with `_v2` are there. What they were is saved once for the account, not in the profile, because they belong to the computer; it also
  comes back when another character has the extra or the module off. The font is set at `ADDON_LOADED`, before the login.
  When NiceDamage is turned on later, they go back once before it is loaded, and it sets its own.
- **"Pepsi Modern"** is offered while NiceDamage is installed but turned off, straight from its folder. Nothing is copied. Without NiceDamage, or another pack with
  the font, the font of the game is used, and the settings say that the chosen one is missing.
- The scrolling text keeps its size and outline; only the font changes. NiceDamage also changes `DamageNumberFont` and `WorldFont`, which are not in the interface code of either client.

## Check in the game

In Forever first, with `/console taintLog 1`:

- **Invite:** a friend, a member of the guild, a stranger and a friend on Battle.net whisper "inv"; alone, as the leader, as a plain member. A full group: the game asks.
  In a dungeon and during a boss fight: no Lua errors. Do people with a surname get the invitation?
- **Error messages:** on, then attack without mana, in and out of a fight; off again.
- **Talents:** change talents, and learn a spell from a trainer: no lines. Other yellow lines are still there. Then Enter, `/r` and a click on a name, also in a fight,
  without "action blocked".
- **Windows** at 80 % and 120 %: character, spells and talents, mail with a letter open, quest, vendor, trade, professions, menu (Escape), two windows side by side. Each once first
  opened in a fight. Afterwards change talents, use an item and log out from the menu: no "action blocked". Back to 100 %.
- **Numbers:** turn NiceDamage off, log out and in. "Pepsi Modern", 50 %, gravity 1: do they look as before? Another font after a new login; is `/reload` enough? Turned off, everything
  is as before after a new login. With NiceDamage on, the settings say so and nothing changes.
- **Scrolling text**, turned on in the settings of the game: the font changes, also in a fight, without Lua errors.

## Settings, round 1 (2026-12-24)

The first of the [three rounds](settings-rounds.md): what a player sees of the extras and cannot change. Every default is as it was. Checked offline and in the simulator
only.

| Element | Can be changed | Missing | Done |
|---|---|---|---|
| Invite by a word | word, for whom | | nothing |
| Error messages of the game | hidden or not; now also only in fights | size and place of the messages | "Only in fights" built. Size and place: next round, if wanted |
| Messages about talents | hidden or not | | nothing |
| Windows of the game | one scale for all | one scale for each window | left: a long list for little |
| Damage numbers | font, size and what the client has besides | | nothing: the rest is in the settings of the game |
| Things to use | the settings of the game | | nothing |

How it works:

- The errors are hidden as before, and given back at the end of each fight. What the player turned off with a macro stays off.
- `Extras:WatchFights(func, wanted)` tells the parts when a fight begins and ends, because a module has only one handler for an event.

To check in the game: "Only in fights": no error in a fight, "Inventory is full" outside of it.

## Settings, round 2 (2026-12-24)

By the [rules of order and naming](settings-rounds.md#round-2-rules-of-order-and-naming). Every setting is still there, under the same saved key and with the same default. Each section has "Reset" while
something in it was changed. Not tried in the game.

| Before | Now |
|---|---|
| "Invite by a word", "Change the numbers", "Change the font" as rows | sections with "Enabled" as their first row; folded while they are off |
| "The word" | "Word" |
| "Numbers above enemies": "Size" | "Scale", behind the switch |
| "Windows of the game": up to 150 % | up to 200 %, as every scale. No window gets larger than the screen |
| With NiceDamage only a text inside | the heading says it too |

"Things to use" has no "Reset": these are settings of the game, and "Back to How It Was" is for them.

To check in the game: windows of the game at 200 %; "Reset" of the numbers, which shows after a new login.

## Settings, round 3 (2026-12-24)

Does it hold with values nobody planned for? Tried offline: every setting with its smallest and its largest value, and all of them at once, with a window of the game, with and without NiceDamage, and the module
turned off afterwards. `tests/extras.lua`, "Values nobody planned for", keeps
doing it. **Not tried in the game.** No key, default or range has changed.

Nothing was wrong: windows never get larger than the screen, the numbers follow, and everything of the game comes back.

To check in the game: windows of the game at 50% and at 200%, on the screen in use.
