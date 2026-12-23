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
- The item buttons are made from `QuestObjectiveItemButtonTemplate`. Using an item must stay the game's own click.
- Spoken_Quests looks for `QuestObjectiveTracker` and `CampaignQuestObjectiveTracker` and puts one button on each block. It loses its place if LUIm draws a
  list of its own.
- EQ - Objective Tracker (CurseForge, Retail and Forever) has up to three tabs, Kaliel's Tracker and Toban's Tracker scroll. Ideas only, copy no code.

## Steps

1. **Try first:** whether the game's own list can be shown in a window that cuts it off and moves it with the wheel, and whether sections can be shown by
   tab, and whether it can hang from its lower edge to grow up, without writing into its tables and without taint. That keeps items, Spoken and other addons working.
2. If that does not work cleanly, ask the owner. The choices then: a list of LUIm's own (items need protected buttons, Spoken needs support), or
   only the look.
3. **Module `modules/quests/`:** look, tabs, scrolling, settings page, layouts of the installer.
4. **Icons:** items of quests, and the button of Spoken.
5. **In the game**, Forever first: both directions, many quests, items used in and out of a fight, finishing and abandoning quests, a dungeon with its own objectives, Edit
   Mode, Spoken, `/reload` in a fight.

## Limits

- Frames with item buttons are protected in effect: nothing that moves them runs in combat. Scrolling in a fight has to be tried; if it is not
  possible, the list stays where it is until the fight is over.
- Hook, never replace the functions of the game; write no field that they read.
