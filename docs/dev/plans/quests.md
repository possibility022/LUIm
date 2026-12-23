# Plan: the list of quests

**Status (2026-12-23): planned, no code is written.** The owner chose tabs together with scrolling, and wants one look for everything in the list. The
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
