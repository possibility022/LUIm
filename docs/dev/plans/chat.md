# Plan: the look of the chat

**Status (2026-12-23): steps 1 to 4 are written** (`modules/chat/`), step 5 is open. The look was chosen by the owner, who then approved the steps.
What has to be checked in the game is in [project-context.md](../project-context.md). Different from the plan: Prat is one more addon on the page
"Other Addons" of the installer, not a page of its own.

## Goal

The chat windows look like the rest of LUIm: background, shadow, tabs and the box to type into. What stands in the chat stays the
work of the game and of Prat.

## How it is now

From the saved settings of the owner in Forever (2026-11-19):

- Three tabs in one window: General, Combat Log and XpLog. Font size 14, black background of 16 % (25 % for XpLog).
- Prat-3.0 is installed. By default it styles the box to type into and handles the buttons beside the chat. Its styling of tabs is off.
- The chat of the old LUI is turned off.
- The dock of LUIm has a switch that hides the chat windows (`modules/dock/features.lua`).

## The look

Chosen by the owner on 2026-12-22 from a drawing in the chat, not from a picture of the game: variant A, "one panel". Check the values
in the game.

| Part | Value |
|---|---|
| Panel | one black background of 30 % behind tabs and text, with the soft shadow of the unit frames, as faint as the background |
| Active tab | a line of 2 px in the accent below its name; no textures of the game |
| Tabs | while the mouse is over the chat, and when there is a new whisper, whose blinking tab would not be seen otherwise; their part of the panel comes and goes with them |
| Box to type into | in the place of the tabs, above the text, and covers them; only shown while the player types, never because of the mouse; black at 70 %, edge of 1 px in the color of the channel, soft shadow |

Not chosen: B, nearly without a background, and C, a glowing line in the accent between tabs and text.

## Prat and the installer

Decided by the owner on 2026-12-22: LUIm does not replace Prat, which has too many functions for that. The installer sets Prat up, or at least
suggests it.

Proposed:

- A page "Chat" of the installer, with `LUIm.Installer:AddPage`. The player chooses whether Prat is set up for LUIm; nothing happens without
  that choice and "Install".
- **Prat is there:** the installer copies the profile in use in Prat (`Prat.db`, an AceDB) to one whose name starts with "LUIm", for example
  "LUIm Default", and switches this character to it. The profiles of the player stay as they are, and choosing the old one in Prat brings
  everything back. Only in the copy the box to type into and the buttons beside the chat are turned off, because LUIm takes care of them; the
  rest stays as the player had it. When the copy is there already, it is used again and not made anew.
- **Prat is missing or turned off:** the page says what it adds and where to get it. LUIm cannot install addons, and works without it.
- A `/reload` may be needed afterwards.

The owner allowed this on 2026-12-22 and made it the rule for all addons: LUIm only ever works on such a copy, see rule 3 in `AGENTS.md`.

## Steps

1. **Panel** in `core/style.lua`, from `LUIm:CreateBackdrop`. The frames behind the minimap and the damage meter can use it later.
2. **Module `modules/chat/`:** the panel behind the docked windows and behind windows that stand alone, the tabs, the box to type into, the font.
   Windows that open for a whisper get the same.
3. **Settings page and layouts** of the installer, as for every module, and the page for Prat.
4. **Dock:** the panel disappears and comes back with the switch for the chat.
5. **In the game**, Forever first: whispers, new and closed windows, Edit Mode, a fight and a dungeon, with Prat on and off.

## Limits

- Messages can be secret in combat. LUIm does not read, change or filter them, and does not replace the functions that handle them, as
  ElvUI does. The one exception, decided by the owner, is the extra that hides the lines about learned and unlearned spells: a filter of the game for system
  messages only, registered while it is on (`modules/extras/messages.lua`, [extras.md](extras.md)). Short channel names, times, links and copying therefore stay with Prat.
- The game draws a background of its own behind each window (the owner has 16 %). Only one of the two may show, or the panel gets darker
  than 30 %. Found: its textures are hidden with `Hide`. The game only changes their color and alpha and never shows them again, so the saved
  setting of the window stays as it is and counts again when the module is off.
- Two addons must not style the same thing. While Prat styles the box to type into or the buttons, LUIm leaves them alone and says so on its
  settings page. The player turns the part off in Prat, or lets the installer do it, see above.
- Place and size of the main window belong to the game's Edit Mode. LUIm follows the window and does not move it.
- LUIm must not open the chat to type from its own code, see `wow-addon-development.md`.
- The code of ElvUI is "all rights reserved" and Prat is under the GPL: read them, copy nothing.
