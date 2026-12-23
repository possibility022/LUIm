# Plan: correction for the buttons of addons in the dock

**Status (2026-12-23): built, not tried in the game.** Details marked "proposed" are approved. The plan it corrects: [addon-buttons.md](addon-buttons.md).

As built, in `modules/dock/buttons.lua`:

- The cause is certain from the code: `IsUsed` left out every button that is hidden at the map. In the simulator, with copies of the owner's addons, the panel now has ForeverDungeonJournal,
  Masque, NiceDamage, Spoken and XLoot with their buttons hidden, DeathNote with its button shown, and OpenMap, Prat and TellMeWhen, which have a launcher only. Bartender4 did not make its
  button there, so it was not tried.
- An addon with a launcher and a button is there once. For a button of LibDBIcon it is the same launcher or the same name; for one an addon made by itself the name without
  "MinimapButton", and only while that button is shown.
- The setting is `buttonsHidden`. It counts for launchers too, which have nothing at the map. An addon that is taken out of the panel stays as it is at the map.
- Spoken: its menu opens a moment after the click at the original, which stays hidden and is tied to its stand-in. Spoken knows that it cannot be seen and gives the menu another owner.
- The empty panel says one of three things: the buttons are hidden and the setting is off, all are taken out, or there are none.

## What is wrong

The panel is empty in the owner's game. LUIm leaves out every button its addon does not show at the minimap (`IsUsed` in `modules/dock/buttons.lua`), and the owner has hidden nearly all of
them there, to keep the map clean. So the panel is empty for exactly the players it is meant for.

Found in the settings and the code of the installed addons (read only): Bartender4, Spoken, DeathNote, ForeverDungeonJournal, XLoot and NiceDamage have a button of
LibDBIcon that is hidden, some of them by default. BugTabs, Kui Nameplates and OpenMap have buttons of their own that are turned off. Prat, TellMeWhen and OpenMap have only a launcher of LibDataBroker, without a
button at the map. SkillUpForever has none any more. The library makes a button also when it is hidden, with its `dataObject`.

## What to build

- **The panel also has the buttons of LibDBIcon that are hidden at the map.** Their stand-in needs only the `dataObject`. Nothing is written to the settings of
  the addon, and the original stays hidden: with the dock turned off, no button appears at the map that was not there before.
- **Launchers of LibDataBroker without a button** are in it too: `type = "launcher"`, with an icon and a click. No "data source": those are texts for bars and not buttons. The same
  addon must not be there twice. Watch for `LibDataBroker_DataObjectCreated`. The library is only used when another addon brought it.
- **Buttons addons made by themselves** and turned off stay out: showing them would mean deciding for the addon. If one of them has a launcher as well, that one is used.
- Proposed: a setting "Also buttons that are hidden at the minimap", on by default, so that whoever hides a button to be rid of it can have that. The list "Addons in the panel" has
  all of them either way, and still decides for each one.
- A click on a hidden original: some addons open their menu at it (Spoken). Check that the menu comes up beside the panel also when the original is hidden and is only
  tied to its stand-in.
- If the panel is empty after all, its text says why and where to look, not only that there is nothing.
- Tests: hidden by the addon, a launcher only, both of them, an addon that shows and hides its button while the panel is open, the setting off, turning the dock off.

## To check in the game

- The panel has at least Bartender4, Spoken, DeathNote, ForeverDungeonJournal, XLoot, NiceDamage, Prat and TellMeWhen, as far as they are turned on.
- Left and right click, menu and tooltip of each of them. The minimap stays clean, also after `/reload`.
