# Plan: action bars of LUIm

**Status (2026-12-30): written, not tried in the game.** The Forever simulator shows the bars without Lua errors; Retail was not simulated. `modules/actionbars/`, off by default.

## Goal

The owner's wish (2026-12-30): own action bars instead of those of Bartender4, which can be placed, and look like the bars of Bartender4 with the style
LUIm gives them. Bars for experience and reputation are not part of it: the dock has them.

## As built

- The buttons are those of **LibActionButton-1.0** (BSD), which Bartender4 uses too. It copes with secret cooldowns and flyouts. Glows of procs are drawn by `glow.lua`: the library would need LibButtonGlow-1.0 for them, which is not in LUIm.
- Bars 1 to 10 and 13 to 15 with the numbers of the game and of Bartender4, so spells stay where they are. A pet bar and a stance bar.
- By default as the installer's "Rows and columns" places Bartender4; the layout "Compact" has places of its own.
- The first bar pages with stances, forms, stealth, vehicles and the page keys, as the bar of the game does.
- Keys of the game, and keys bound to the same button in Bartender4 (`CLICK BT4Button…`), which are read from the game's bindings.
- The look is drawn from the files of the Masque skin "LUIm", without Masque. Space 5 between buttons.
- The bars of the game are hung into a hidden frame, with them its bar of bags (`BagsBar`). Nothing is written to them. Turned off, `/reload` brings them back.
- With Bartender4 or Dominos on, LUIm makes no bars and says so.
- While the game shows its bar for vehicles (`OverrideActionBar`, only for vehicles with a look of their own), all bars of LUIm are away. A secure frame on that bar hides the frame they are all in, so it works in fights. Vehicles without such a look use the first bar.
- The button to land early on a flight path or to leave a vehicle is one of LUIm (`leave.lua`): that of the game is a child of its main bar and goes with it.

## Left out

- Keys that can be set in LUIm: bars 2 and 7 to 10 have keys only if Bartender4 had them.
- Taking over the places the player has in Bartender4.
- A choice for the interface of vehicles, a totem bar of its own, own conditions for pages or visibility.
- A swipe on pet and stance buttons while the game keeps their time secret.

## To check in the game, both clients

- With Bartender4 turned off: spells, keys, tooltips, cooldowns, charges, glows of procs, range and mana colors; dragging spells outside of fights.
- Pressing keys and clicking in fights and dungeons: no "action blocked", no Lua errors (`/console taintLog 1`).
- Paging: stances, forms, stealth, Shift with the page keys, vehicles, override bars. In Forever especially: restricted code did not work in early builds.
- Pet bar: commands, stances of the pet, autocast. Stance bar: switching in a fight, a newly learned form.
- The bars of the game are gone, also after the Edit Mode was opened and closed, a vehicle and a pet battle. No errors from the Edit Mode.
- The flyout menus (portals, summons), also on a bar that is only seen under the mouse, and the empty places while dragging.
- A vehicle with the game's own bar: LUIm's bars go away and come back, also in a fight.
- The button on a flight path and in a vehicle, in a fight and after `/reload` in flight.
