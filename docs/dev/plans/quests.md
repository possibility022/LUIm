# Plan: the list of quests

**Status (2026-12-23): written as plan B up to its step 3, not tried in the game** (`modules/quests/`). Step 4, the other sections, is open. "As it was built" below says why plan A
failed, how it works, what is different and what to check. The owner chose tabs together with scrolling, and wants one look for everything in the list. The
rest is proposed and approved.

## Goal

The list of watched quests and other objectives (`ObjectiveTrackerFrame`) looks like the rest of LUIm, and a long list stays usable.

- **Tabs** at the top divide the sections: quests, achievements, the rest. A line of 2 px in the accent is under the active one, as in the
  [chat](chat.md). A tab without content is not there; with only one left there are no tabs.
- **Scrolling** with the wheel for what does not fit, with a thin mark at the side as in the lists of friends and guild. No scroll bar.
- **Direction** (wanted by the owner): the list grows down or up. Up suits a minimap at the bottom of the screen: the lower edge stays where it is, the
  tabs are at the bottom, and more quests make the list taller towards the top. The order of the quests stays the same in both. Proposed: the setting has
  "automatic" (default: up in the lower half of the screen, otherwise down), "down" and "up".
- Tabs and scrolling can be turned off in the settings; then all sections are below each other, as in the game.
- **Items of quests** (the button beside a quest) get the look of [icons.md](icons.md).
- **The play button of the addon Spoken**, which stands beside a quest, gets the same look. Only when Spoken is there.
- Fonts, headers, progress bars and timers in the look of LUIm; colors from the shared ones.

## What is known

Read in the code of the game (`Blizzard_ObjectiveTracker`, in both clients) and of the installed addons on 2026-12-23; nothing was tried in the game.

- The game fills the list by its height: sections that do not fit are cut off (`GetAvailableHeight`). So there is nothing to scroll to unless the list is
  taller than what is shown.
- The list belongs to the Edit Mode, which sets its place and height.
- No frame of the list has a secure template, also not the item buttons (`QuestObjectiveItemButtonTemplate`). They call `UseQuestLogSpecialItem`, and a note in
  Spoken says that a field of a block written by an addon can block that click. So the danger is taint, not a protected frame.
- Spoken_Quests puts its button on each block of `QuestObjectiveTracker` and `CampaignQuestObjectiveTracker`. For a list of somebody else, Spoken has public
  functions: `Spoken:Supports("story:quest")`, `HasStory`, `PlayStory`, `StopStory` and `IsPlayingStory` with the kind `"quest"` and the number of the
  quest, and `ShowsPlayButtons("tracker")` for the player's choice.
- EQ - Objective Tracker (CurseForge, Retail and Forever) has up to three tabs, Kaliel's Tracker and Toban's Tracker scroll. Ideas only, copy no code.

## Steps

1. **Try first:** whether the game's own list can be shown in a window that cuts it off and moves it with the wheel, and whether sections can be shown by
   tab, and whether it can hang from its lower edge to grow up, without writing into its tables and without taint. That keeps items, Spoken and other addons working.
2. **Decide** with the list under "Plan B". When plan A fails there, go on with plan B without asking; tell the owner afterwards.
3. **Module `modules/quests/`:** look, tabs, scrolling, settings page, layouts of the installer.
4. **Icons:** items of quests, and the button of Spoken.
5. **In the game**, Forever first: both directions, many quests, items used in and out of a fight, finishing and abandoning quests, a dungeon with its own objectives, Edit
   Mode, Spoken, `/reload` in a fight.

## Plan B: a list of LUIm's own

Wanted by the owner on 2026-12-23, so that the work does not stop when the list of the game does not go along. The details are proposed.

**Plan A has failed** when one of these is true, on either client, after a real try:

- An item of a quest cannot be used, or the game reports a blocked action, while LUIm's changes are on.
- Tabs, scrolling or growing up need a field or function of the game's list to be written or replaced.
- The list jumps back or flickers, because the game or the Edit Mode sets its place again.

The simulator does not know taint. What cannot be decided offline is decided by the owner's test in the game; until then plan A stays.

**What plan B is:**

- LUIm draws the list itself, from `C_QuestLog`: watched quests in the order of the game, title with level, objectives, progress, finished or failed. Then
  achievements. Tabs, wheel, direction and look are as in the goal above, and now all of it is in LUIm's hands.
- **A click does what it does in the game:** left opens the quest, right has the menu (follow, map, stop watching, share, abandon), Shift stops watching.
- **Items** are secure buttons (`type = "item"`). Such a button cannot be moved, shown or hidden in combat, and neither can a frame it hangs on. So they do not
  scroll with the text: they are in a narrow strip of their own at the edge of the list, and the same icon, as a picture, is beside its quest. The list
  itself then has nothing protected and scrolls in combat too. An item that arrives in a fight gets its button after the fight.
- **Spoken:** a play button in the look of LUIm beside each quest that has a recording, through the public functions above. Not by taking the names of
  another addon that Spoken knows.
- **The rest** (dungeons and scenarios, bonus objectives, world quests, recipes and others) comes in a second stage. Until then the game's list is shown
  instead of LUIm's whenever one of those has content, with LUIm's fonts and colors. Nothing is ever missing on the screen.
- The list of the game is only hidden, never taken apart, and comes back when the module is turned off. Other addons that hang parts on it (Auctionator,
  SkillUpForever, ForeverDungeonJournal) then lose their place: look at what they do, and list it for the owner.

**Order:** 1. quests, both directions, scrolling. 2. Items and Spoken. 3. Achievements and tabs. 4. The other sections, one at a time.

**Plan C**, only if plan B fails as well: the list of the game with the look of LUIm and nothing else. Ask the owner before that.

## Limits

- Plan A: scrolling in combat has to be tried. If it leads to a blocked action, the list stays where it is until the fight is over.
- Values that can be secret in combat (cooldown and number of an item) go straight to widgets that accept them. No polling for the range of an item.
- Hook, never replace the functions of the game; write no field that they read.

## As it was built

Read in the code of the game and of the addons on 2026-12-23, and tried in the simulators of both clients. Nothing was tried in the game.

### Why plan A failed

Two of its three criteria, the same in both clients:

- **The game sets height and place again at every update.** Tried in the simulator for Forever: the list was made 2000 high and moved to the middle; after one update of the game it was
  808 high and back at its old place. `UpdateHeight` and `ManageFramePositions` do that, the Edit Mode does the like. So the list can be neither longer than what is seen, which
  scrolling needs, nor hang from its lower edge. The Edit Mode ends at a height of 1000.
- **A change of the size writes into the list.** `OnSizeChanged` calls `MarkDirty`, which sets the field `dirty`. Done by an addon, the next update runs tainted, with the buttons of the
  items in it. A comment in the addon TellMeWhen describes a real case where this blocked `UseQuestLogSpecialItem`.

### How it works

| What | How |
|---|---|
| Reading | only functions of the client (`C_QuestLog`, `GetQuestLogLeaderBoard`, `C_ContentTracking`, ...). Those the game wrote in Lua, such as `QuestCache` and `QuestUtil`, keep what they found and are not called |
| Order | as in the game: the campaign first, then callings, then the order of the watched quests. Tasks of a place are left out, and nothing in arenas |
| Hiding the game's list | the sections LUIm draws, the title and the background get a hidden frame as parent (`SetParent` of the client). `ObjectiveTrackerFrame` itself is not touched: its `Hide`, `SetPoint` and `SetScale` belong to the Edit Mode and write into it. The game goes on filling the sections |
| Clicks | no function of the client opens a quest. Outside of fights a secure button lies over the entry under the mouse and clicks the button the game made for it. So left, right, Shift and links are the game's own |
| Items | up to 12 secure buttons (`LUImQuestItem1` and so on, also for macros) in a strip beside the list, on the side towards the middle of the screen. It has a place on the screen and is not tied to the list |
| The game's list | is shown as soon as another section has something, or a quest is offered or handed in by a sign in the list. `Update` of the sections is hooked to notice that |

### What is different from the plan

- **In a fight** a click follows the quest and Shift takes it off the list. There is no menu and a quest cannot be opened: the secure button may not be moved then. The same goes for a
  quest the game has no button for, because its own list is folded or full. The tooltip says so.
- **Automatic direction** is up when the lower edge is in the lowest quarter of the screen, not when the middle is in the lower half: at the usual place in "LUI" the middle is a little below
  the one of the screen. "Compact" sets "up" itself.
- **Place:** left of the columns of action bars, in line with the frames of the bosses. In "Compact" there is only room for 230 between the bar of the target's casts and the bosses.
  The installer knows the place (`getAreas`) and no longer looks at the list of the game while the module is on.
- A timer is shown in Retail only; in Forever the game shows none either.

### Left out

- **Step 4:** scenarios, bonus objectives, world quests, recipes, the Trading Post and the others. The list of the game stands in for LUIm's then, at its place in the Edit Mode, with fonts,
  headers and lines of LUIm. In Retail that is often the case.
- The button to look for a group for a quest (Retail), the sign on the map beside a title (the followed quest has a line at its side), and the animations.
- What the game skips because its own list is full stays unknown to LUIm: it would not be seen in the game either.

### Other addons at the list of the game

- **Spoken** puts its buttons on the entries of the game; they are hidden with them, and LUIm has its own.
- **SkillUpForever** puts a column below the list of the game and reads its background for that. The column stays where the list of the game would be, and may stand alone at the right edge.
  It knows some other lists by name, not the one of LUIm.
- **Auctionator** has a button at the recipes. It is there whenever recipes are, as the list of the game is shown then.
- **ForeverDungeonJournal** has a list of its own and does not use the one of the game.

### Questions for the owner

- Which of the other sections comes first? In dungeons it would be the scenario, in Retail the world quests and bonus objectives.
- Is it right that a click in a fight follows the quest, or should it do nothing?
- The column of SkillUpForever: is it in the way where it stands now?
- Should the list hide in fights with bosses, as an option?

### To check in the game

Forever first. No "action blocked" and no errors anywhere.

- Many quests: order, levels, objectives that count, a finished and a failed quest, one that is handed in by a click. The height of long titles right after the login.
- Left click, right click with each entry of the menu, Shift-click, and a link into the chat; then the same after a fight. Hovering while the objectives change.
- **Items:** use one outside and inside of a fight, on a target, with a cooldown; a quest with an item that is taken or handed in during a fight. Then use an item in the list of the game,
  with the module off and without a reload.
- Scrolling and tabs, also in a fight. The wheel over the list moves the camera when everything fits.
- Direction up, at the minimap of "Compact"; dragging; the columns of action bars beside it.
- An achievement that is tracked: its tab, a click on it.
- A dungeon, a recipe that is tracked, a quest that is offered by an item: the list of the game comes and goes, also in a fight, and nothing jumps.
- Edit Mode with the list of the game: open, move it, change its size and the size of its text, save. `/reload` in a fight.
- Spoken: play and stop, and its own setting for the buttons in the list.
- Turned off: the list of the game is complete, with its own fonts and headers.

## Settings, round 1 (2026-12-24)

The first of the [three rounds](settings-rounds.md): what a player sees of the list and cannot change, compared with the list of the game and the one of the old LUI. Every default is as it was. Checked offline and in the simulator
only.

| Element | Can be changed | Missing | Done |
|---|---|---|---|
| Place, width, height, direction, scrolling | yes | | nothing |
| Background | how dark; now neon lines | | built |
| Texts | font size, levels; the font is on the page General | colors of titles and objectives, space between entries | next round |
| Objectives | now whether finished ones are listed | | built |
| In fights | now: always there, hidden against bosses, hidden in every fight | | built |
| Tabs, items, play button of Spoken | yes | | nothing |
| Order | the one of the game | by distance or zone | left: the game has the order |

How it works:

- Hidden in a fight is only the list of LUIm. The buttons for items are protected and stay, and they are of use there. The list of the game, while it is shown instead (dungeons, for example), stays too.
- A boss is known by `ENCOUNTER_START` and `ENCOUNTER_END`, and by `IsEncounterInProgress` after a login or another place. A value that is secret counts as no boss.

To check in the game: both choices for fights, with a reload in the middle of a boss; the buttons for items meanwhile.

## Settings, round 2 (2026-12-24)

By the [rules of order and naming](settings-rounds.md#round-2-rules-of-order-and-naming). Every setting is still there, under the same saved key and with the same default. Each section has "Reset" while
something in it was changed. Not tried in the game.

| Before | Now |
|---|---|
| "List" with eleven settings | "Look", "Scrolling" and "Visibility" |
| "Scrolling" as a row, "Greatest height" | a section with "Enabled" and "Height"; what the setting does right now is still written there |
| "Items and sound": "Buttons for items", "Size of the items" | the section "Buttons for items" with "Enabled" and "Size" |
| "Play button of Spoken", gray without the addon | "Buttons of Spoken" in "Look", hidden without it, as for conversations |
| "Width" in "Position" | in "Look" |
| "Direction" in "List" | in "Position", because it says which edge stays |
| "Reset Position", also for width and height | "Reset" in the heading of "Position", without them: they have the one of their own section |

To check in the game: "Reset" of the position with "Direction" changed.

## Settings, round 3 (2026-12-24)

Does it hold with values nobody planned for? Tried offline on two screens (1920 x 1080 and 1024 x 768) with 14 quests that all have an item: every setting with its smallest and its largest value, all of them at once,
and corners, directions, heights and sizes with each other. `tests/quests.lua`, "Values nobody planned for", keeps
doing it. **Not tried in the game.** No key, default or range has changed.

| What was tried | What was wrong | Now |
|---|---|---|
| "Height" of more than the screen | the end of the list was below the screen and could not be scrolled to | never higher than the screen |
| Large letters in the tabs | higher than the tab, over the line and the first quest | the tabs grow with them |
| Large letters or a narrow list | the tabs reached out of the list | their letters get smaller until they fit |
| Titles without tabs, large letters | could reach out of the list | cut off at its edge |
| Many large buttons for items | the last ones were off the screen | the strip moves up or down as far as it needs, and what is still too much begins a second column |
| A profile from a text | sizes far beyond the page got through | the limits are those of the page |

Looked at and left, decided by the owner (2026-12-28) to stay so: the height is the room the list keeps. With a much larger one its place moves up, and "Automatic" can change from down to up, because the lower edge is near the
one of the screen then. A short list jumps to the bottom with that. "Direction" set to "Down" keeps it at the top.

To check in the game: letters of 24 in a list 160 wide, with quests and achievements; buttons of 60 for several quests with items, and a click on each; the height at 1200.
