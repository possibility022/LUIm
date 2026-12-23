# Plan: small extras

**Status (2026-12-23): planned, no code is written.** The owner wants all of these, as the old LUI had them. The details are proposed and approved.
All are off by default except where it says otherwise, and cost nothing while they are off.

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

## Check in the game

Each one turned on and off, in and out of a fight; the font after a new login; the chat and Enter afterwards without "action blocked".
