# Plan: buttons of addons in the dock

**Status (2026-12-22): planned, no code is written.** The idea is the owner's: the minimap stays clean, and the dock has a place where the
buttons unfold that addons put at the minimap. The steps are proposed. Do not start before the owner says so.

## Goal

A button in the dock opens a panel with the buttons of all addons, in the look of [icons.md](icons.md).

## How addons make these buttons

Found in the addons of the owner in Forever:

- **With the library LibDBIcon**, the common way. It has a list of its buttons (`GetButtonList`), tells about new ones
  (`LibDBIcon_IconCreated`), and each has the icon, the click and the tooltip in its `dataObject`.
- **On their own**, as a named button on `Minimap`: `BugTabsMinimapButton`, `DeathNoteMinimapButton`, `KuiNameplatesMinimapButton`,
  `OpenMapMinimapButton`.

## The look

| Part | Value | By |
|---|---|---|
| Panel | always two rows; it gets wider with more buttons | owner, 2026-12-22 |
| Opening | an option: under the mouse or by a click | owner, 2026-12-22 |
| Opening by default | under the mouse | proposed; the owner does not mind |
| Button in the dock | at the right end, after the switches and [friends and guild](friends-guild.md) | proposed; the owner does not mind |
| Icons | 28 in the drawing, in the look of the icon plan | proposed |

## Steps

The button is an entry of the dock, see `Dock:AddEntry` in `modules/dock/bars.lua`: without `value` it is only an icon. The panel, its place, and how it
opens and closes are there already: `Dock.CreatePanel` and `Dock:AddPanelEntry` in `modules/dock/panel.lua`, used by `people.lua`. Its file comes behind
the one for friends and guild in the TOC.

1. **Button in the dock:** a narrow cell with an icon. The panel opens below the bar, over the strip for experience, or above it when the
   dock is in the lower half of the screen. It stays on the screen, also with many buttons. When it opens by the mouse, it closes about 0.3 s after the mouse has left both.
2. **Buttons of LibDBIcon:** LUIm draws its own with their icon, and passes clicks and tooltip on to the `dataObject`. The originals are
   hidden. The library is only used when another addon brought it.
3. **Other buttons:** the real button moves into the panel. Only named buttons on `Minimap` whose name contains `MinimapButton`, so that
   pins on the map (herbs, quests) stay where they are.
4. **Settings:** the panel on or off, opening by the mouse or by a click, and which addons are in it.
5. **Turning it off** brings every button back to its place.
6. **In the game**, Forever first: left and right click, tooltip and menu of every button, buttons that are made late, a fight, `/reload`.

## Limits

- An addon with a button of its own may move or show it again by itself, and dragging such a button may write a new place to its
  settings. To be tried with the four above.
- What the player hid in an addon (`db.hide`) stays hidden. LUIm does not write to the settings of other addons.
- Start after the bars for experience in `modules/dock/` are committed: both change the dock.
