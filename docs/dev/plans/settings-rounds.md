# Plan: three rounds for the settings of every module

**Status (2026-12-24): round 1 is through all modules and waits for the test in the game.** Written: unit frames ([table](unitframes-look.md)), icons ([table](icons.md)), dock ([table](dock-info.md)), minimap ([table](minimap.md)),
tooltip ([table](tooltip.md)), chat ([table](chat.md)), damage meter ([table](damage-meter.md)), action bars ([table](action-bars.md)), nameplates ([table](nameplates.md)), bags and vendor
([tables](bags.md)), bank ([table](bank-window.md)), all items ([table](one-items-window.md)), threat ([table](threat.md)), extras ([table](extras.md)), game frames ([table](game-frames.md)), group menu ([table](raid-menu.md)),
quests ([table](quests.md)), conversations ([table](dialogs.md)), and the core pages with the installer ([table](installer-paths.md)). **Round 2 is through:** its rules and batches are [below](#round-2-rules-of-order-and-naming); all four batches are written, so round 2 is through all modules and waits for the test in the game. **Round 3 is through** as well: [its batches](#round-3-in-use). With that all three rounds are through all modules and wait for the test in the game. The owner wants three rounds over every module, so that a player can fit a large part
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

## Round 2: rules of order and naming

Written with batch 1 after a look through every page. The helpers are in `core/rows.lua` (read its head); `modules/unitframes/options.lua` is the example. No saved key is renamed or moved,
no default changes, and a range never gets smaller than it was: somebody may have such a value.

**Order of a page**

1. "Enabled" (comes by itself), then why the module does nothing, if it is so.
2. The look: "Window" for something with a window, otherwise "Look". Then what is shown, then what it does.
3. "Position", if it has one.
4. Rare sections, folded (`fold = true`). A part that can be turned off is folded while it is off and says "off" (`rows.CreatePart`).
5. "Reset This Module" (comes by itself).

More than about six open sections are too many: fold, or make a page below. A page below has a subject of its own, such as a list or a unit. Many parts of the same kind (texts, icons) are
all folded, so that the page is a list of them.

**Order in a section:** the switch; what is shown; size (Scale, Width, Height, Size, Spacing); text (Font, Font size, Outline, Color); surface (Texture, Border, Background, Neon line);
what it does; the rare. A setting stands right behind the one it depends on.

**The same thing has the same name, range and step**

| Name | What | Helper, range |
|---|---|---|
| Enabled | the switch of a module or a part, always first | `rows.Enabled`, or a toggle with this name |
| Scale | the whole thing larger or smaller | `rows.Scale`, 50 to 200 %, step 5 % |
| Width, Height, Size | in units; Size for what is square | `rows.Slider`, step 1; 5 or 10 for windows |
| Spacing, Distance | between things of the same kind; to something else | `rows.Slider`, step 1 |
| Thickness | of a line, border or edge | `rows.Slider`, step 1 |
| Font, Font size, Outline | with the outlines None, Thin, Thick | `rows.Font`, `rows.FontSize`, `rows.Outline`; size 8 to 24, step 1, unless the place needs others |
| Texture | of a bar | `rows.Texture` |
| Background | how dark the panel behind something is | `rows.Background`, 0 to 100 %, step 5 % |
| Opacity | of anything else | `rows.Percent`, step 5 % |
| Neon line | Top, Bottom, Both, None | `rows.NeonLine` |
| Color, Custom color | the rule, and behind it the own one, disabled while the rule is another | `rows.Dropdown`, `rows.Color` |
| Lock position, Horizontal, Vertical | the section "Position"; ±2500 and ±1500 | `rows.CreatePositionSection` |
| Own corner, Corner of the frame | at another frame, with ±300; ±1500 for what can be dragged away from it | `LUIm.POINTS`, `rows.Offsets(300)` |
| Direction, Order | where the next one goes; what comes first | `rows.Dropdown` |

- A name does not repeat the title of its section: "Size" in "Icon". It says of what only when the section has several: "Font size of the time".
- Names, sections, entries of lists: only the first letter is large. Pages and buttons: Every Word. A note is a sentence with a period, or a few small words without one; one line, about 95 letters.
- **Descriptions:** where name and section do not say what is seen, and always when a change needs a `/reload`, a new login or the end of a fight. Not to repeat the name.
- **What depends on something else** is disabled while that is off. A whole section that means nothing then is hidden, so the search does not find it either.
- **Preview:** a module that often has nothing to draw sets `info.preview = {isShown, set, isPossible?}`; "Show Preview" is then at the lower edge of the window on all of its pages. No button in a section.
- **Reset:** make sections with `LUIm.CreateSection` or the helpers. While something in one differs from the installed layout, its heading has a link "Reset", which asks. The button "Reset
  Position" goes away with it. Every reset goes to the installed layout, not to the bare defaults.
- The choices of the installer (`info.choices`) have the names and ranges of the page.
- A test for each page: every setting still has exactly one row. `tests/unitframes.lua`, "Every setting of a unit has a row", shows how.

**The batches**

| Batch | Modules | State |
|---|---|---|
| 1 | rules, helpers, unit frames ([table](unitframes-look.md)), icons ([list](icons.md)) | written, not confirmed in the game |
| 2 | dock ([table](dock-info.md)), minimap ([list](minimap.md)), tooltip ([list](tooltip.md)), chat ([list](chat.md)) | written, not confirmed in the game |
| 3 | damage meter ([list](damage-meter.md)), bags and vendor ([table](bags.md)), bank ([list](bank-window.md)), all items ([list](one-items-window.md)). Action bars, nameplates and threat have no page of their own: what there is belongs to the installer (batch 4), the dock and the unit frames | written, not confirmed in the game |
| 4 | extras ([table](extras.md)), game frames ([table](game-frames.md)), group menu ([table](raid-menu.md)), quests ([table](quests.md)), conversations ([list](dialogs.md)), core pages and installer ([list](installer-paths.md)); names compared across all batches | written, not confirmed in the game |

Seen on the way:

- **From batch 2:** a row before those of "Position" goes in with `table.insert(section.rows, 1, row)`, as in the tooltip. A setting that is not in the profile of the module, or
  that is written by a function of its own, gets `get`, `set` and `keys` in the last table, as the bars of the dock. `tests/rows.lua` has a list of modules whose pages are checked for one row
  for each setting and a link in each section: add those of the next batch. **Minimap, dock, quests** save `unlocked`, the others `locked`: `CreatePositionSection` takes `unlock` or `lock`.
- **From batch 3:** a list the player has made (items, characters) has no "Reset". When a part has a page of its own, its section has the name of the part and starts with "Enabled", with
  `rows.Part` and not folded. Rows that are one setting together, such as the order of the groups, name the key in the first one. `rows.Input` is a field to type into.
- **From batch 4:** `tests/rows.lua` compares names, scales and backgrounds on all pages and in the choices of the installer ("The same thing everywhere"). A part that cannot work, because of another
  addon or a client without it, says why in its heading: put a function around `section.note`, as `CreatePlaceSection` in the game frames.

## Round 3: in use

| Batch | Modules | State |
|---|---|---|
| 1 | unit frames ([table](unitframes-look.md)), icons ([list](icons.md)) | written, not confirmed in the game |
| 2 | dock ([table](dock-info.md)), minimap ([table](minimap.md)), tooltip ([list](tooltip.md)), chat ([list](chat.md)) | written, not confirmed in the game |
| 3 | damage meter ([list](damage-meter.md)), bags and vendor ([table](bags.md)), bank ([table](bank-window.md)), all items ([list](one-items-window.md)). Action bars, nameplates and threat still have no page of their own | written, not confirmed in the game |
| 4 | extras ([list](extras.md)), game frames ([table](game-frames.md)), group menu ([table](raid-menu.md)), quests ([table](quests.md)), conversations ([table](dialogs.md)), core pages and installer ([table](installer-paths.md)) | written, not confirmed in the game |

Seen on the way:

- **From batch 1:** `tests/unitframes.lua`, "Values nobody planned for", sets every row of the pages to its smallest and largest value and looks for errors and for regions with less than no size. It finds the
  settings through `row.source.find()` and `row.keys[1]`, so it works for the pages of any module made with `core/rows.lua`. What it cannot find are things that lie on each other: compare edges in a test, or look.
- Three faults to look for everywhere: a table of settings kept from an old profile (it loses its defaults when the profile changes), a corner that is changed while the distance stays (the
  thing leaves the screen), and a setting that does nothing because of another one (disable it).
- **From batch 2:** `tests/fixtures/sweep.lua` does the sweep for any list of sections, with `get` and `set` of the rows, so rows that write by themselves are tried too. Give it the frames to look at,
  and a function for what else has to be true. In a test and in the game scales multiply: what has a scale of its own on something with a scale can be four times as large. `Dock.FitScale` gives one that fits on the screen.
- The client does not keep a scale exactly: do not compare `GetScale()` with a setting without some tolerance.
- **From batch 3:** try a small screen too: `Load({width = 1024, height = 768})`. A window that gets a scale has to turn it into units of the screen in `KeepOnScreen`, `SetPoint` and wherever it is compared with `UIParent`
  (`LUIm.GetArea`). Texts that stand at two ends of one line need a rule for who gives way. The limits in `sharing` should be those of the page.
- `LUIm.SetIconSize` is for icons that can be smaller than 16. `LUIm:GetMedia("border", ...)` is nil for "None" and the usual border for a missing one.
- **From batch 4:** what unfolds beside something needs a look at the room that is left there, not only at the screen. A list of buttons along the edge needs a rule for when they are too many. Text above text needs a
  part that grows with the letters.

All three rounds are through. What is left is the test in the game: the lists "To check in the game" at the end of each plan.
