# Plan: three rounds for the settings of every module

**Status (2026-12-24): round 1 is through all modules and waits for the test in the game.** Written: unit frames ([table](unitframes-look.md)), icons ([table](icons.md)), dock ([table](dock-info.md)), minimap ([table](minimap.md)),
tooltip ([table](tooltip.md)), chat ([table](chat.md)), damage meter ([table](damage-meter.md)), action bars ([table](action-bars.md)), nameplates ([table](nameplates.md)), bags and vendor
([tables](bags.md)), bank ([table](bank-window.md)), all items ([table](one-items-window.md)), threat ([table](threat.md)), extras ([table](extras.md)), game frames ([table](game-frames.md)), group menu ([table](raid-menu.md)),
quests ([table](quests.md)), conversations ([table](dialogs.md)), and the core pages with the installer ([table](installer-paths.md)). Next: round 2. It comes after all other plans are built. The owner wants three rounds over every module, so that a player can fit a large part
of the elements to their own needs. How the rounds are divided is proposed.

## Goal

What a player sees of a module can be changed in its settings: place, size, content, colors, fonts, and when it is visible. The page stays easy to read.

## The rounds

Each round goes over **all** modules, the core pages and the installer, one module after the other. The next round starts when the one before is through
all of them.

| Round | Question | Work |
|---|---|---|
| 1. What is missing | What can a player see but not change? | List every visible element and its settings, compare modules with each other, with the old LUI and with known addons of the kind; add what is missing |
| 2. In order and alike | Does a player find it, and is it the same everywhere? | The same names, order, ranges and steps for the same thing in all modules; common ones first, rare ones further down or on a page below; descriptions; a preview where it helps; reset for one section |
| 3. In use | Does it hold with values nobody planned for? | Smallest and largest values, combinations, both directions, long texts, other fonts, change of profile, layouts; correct what looks bad or does nothing; build what the owner missed while playing |

**The modules:** unit frames, dock with its entries, panels and progress bars, minimap, tooltip, chat, icons, and whatever the other plans add (damage meter, action bars,
nameplates, bags and vendor, threat, extras, small frames, menu for groups, list of quests).

## Rules

- **The defaults stay as they are.** Nobody sees a change after an update until they change a setting. A key in the saved settings is never renamed without taking
  the old value along.
- A setting has to be worth its place: it changes something a player can see or that bothers them. No settings for inner details.
- A setting works at once. When it needs a new login or the end of a fight, the page says so.
- What several modules need is built once, in `core/` or `ui/`.
- New settings are in the layouts of the installer where that makes sense, and in the export of [profiles](profile-sharing.md) without extra work.
- Rules about taint, secret values and speed hold here too: what the API does not allow is not offered as a setting.

## For each module and round

1. Write the table: element, what can be changed, what is missing, what is done about it. It goes at the end of the plan of that module.
2. Build, with tests for every new setting: default, smallest, largest, change of profile, module turned off.
3. Review, merge, deploy as usual, and a short list for the owner: what is new and what to try.

After each round the owner gets one summary. Wishes that come in between go into the table of the module and are built in the next round.
