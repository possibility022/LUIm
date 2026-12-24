# Plan: buttons of addons in the dock

**Status (2026-12-22): steps 1 to 5 are written** (`modules/dock/buttons.lua`, `core/mapbuttons.lua`), step 6 is open. The idea is the owner's: the
minimap stays clean, and the dock has a place where the buttons unfold that addons put at the minimap. The owner approved the steps. What has to be
checked in the game is in [project-context.md](../project-context.md).

## Goal

A button in the dock opens a panel with the buttons of all addons, in the look of [icons.md](icons.md).

## How addons make these buttons

Found in the addons of the owner in Forever:

- **With the library LibDBIcon**, the common way. It has a list of its buttons (`GetButtonList`), tells about new ones
  (`LibDBIcon_IconCreated`), and each has the icon, the click and the tooltip in its `dataObject`.
- **On their own**, as a named button on `Minimap`: `BugTabsMinimapButton`, `KuiNameplatesMinimapButton`, `OpenMapMinimapButton`. DeathNote has
  `DeathNoteMinimapButton` only without the library, which it brings along.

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

## How it is built

- **Whether a button is shown** is decided by its addon alone. LUIm moves buttons to another parent and never shows or hides them, so a button in a hidden
  frame keeps the state its addon gives it, and nobody has to be watched.
- **LibDBIcon:** the originals are in a hidden frame. A click ties the original to its stand-in, because some addons (Spoken) open their menu at it.
  The tooltip is written into the `GameTooltip`, beside the panel.
- **Other buttons** are scaled to 28, lose the round frame of the game and get their picture inside of the edge. Dragging is turned off while they are in the
  panel, because it writes a new place to the settings. Everything comes back when they leave.
- **When LUIm looks for buttons:** after the login and three seconds later, after an addon was loaded, when the library tells about a new one, and
  whenever the panel opens.
- **No fight over a button:** Kui Nameplates and OpenMap place their button at the map again when a setting or the size of the screen changes. It stays
  in the panel, is put back in its row when that opens, and the new place counts for the time at the map. An addon that gives its button another parent takes it
  back: it stays at the map until the panel is turned on anew. None of the installed ones does that.
- **A menu** of the game closes with the button it belongs to, so a panel stays open as long as any menu of the game is open.
- **At the map**, with the dock off, buttons of both kinds keep their distance to the edge when the size of the map changes: `LUIm.ResizeMap`.
- The choice of addons is a setting of the profile, `buttonsOut`. Turning the panel off is the same as "Off" on the page "Information".

## Limits

- Left out: protected buttons stay at the map, because the panel would be protected with them and could not open in a fight. So do buttons with another name.
- Two rows are the default since 2026-12-24; rows and size of the icons are settings.
- A single button is one row, not two. If there were more than fit in two rows on the screen, there would be a third one.
- The tooltips of some addons say that the button can be dragged; in the panel it cannot.
- A button that its addon first shows later is at the map until the panel is opened the next time.

- What the player hid in an addon (`db.hide`) stays hidden at the map, but is in the panel since [addon-buttons-fixes.md](addon-buttons-fixes.md). LUIm does not write to the settings of other addons.
