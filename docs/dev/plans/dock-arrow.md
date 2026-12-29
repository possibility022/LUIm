# Plan: the dock in the shape of an arrow

**Status (2026-12-29): written, not tried in the game.** Page "Dock", section "Look", row "Shape": "Slim bar" (the default, as before) or "Arrow". The installer asks for it
in the way "Step by Step". The code: `modules/dock/arrow.lua`; the textures: `tools/textures.lua`, last part.

**Wanted by the owner:** a second mode of the dock after the long strip at the top of the old LUI with its ornaments in the corners. All of it is one arrow: its head has the
place of the clock, moves like the orb of LUI and can be clicked, and the buttons go to the left and to the right as parts of the arrow.

**Decided by the owner (2026-12-29), in four rounds with drawings:**

- Minimalist: no boxes around the buttons, one thin line in the accent that flows without corners, a short arc beside the head.
- In the head is a flame that starts at the tip and spreads upwards, in place of the galaxy of LUI. A rim closes it in, and that rim is the head.
- The head is subtle: a slim diamond with a pointed top and sides that are bent a little.

## As it was built

- **The row of buttons is still the frame of the dock.** It stands 17 below the edge of the screen and always in the middle, so menu, switches, entries, arranging with the mouse
  and the protected buttons work as before. The arrow is drawn behind it in the strata `BACKGROUND`: what the game and other addons have at the top lies on the strip.
- **The head is the button of the clock** with a larger area for the mouse. A click hides everything the switches show, or brings it back. It is dark while nothing is
  shown and lights up under the mouse.
- **The time** is at the right end of the strip. Where the minimap reaches into the strip, as it does by default, the time is beside the map.
- **The flame** is an animation of the kind `FlipBook`, which both clients have and which the game uses itself: 64 pictures in one file of 1 MB. It is drawn by a formula; no
  file of LUI is in it. Nothing runs while the dock is hidden.
- **Experience, reputation and honor** are on the strip above the buttons, at most 11 high, in both styles.
- **Place:** the arrow cannot be moved; the saved place comes back with the slim bar. The scale works, and the arrow gets smaller when it would not fit on the screen.
- **The bars with information:** one below the dock is below the head. A line at the top of the screen is the strip itself.
- **The objectives of a zone and the score of a battleground** (`modules/gameframes/`) begin below the head when their place is in its way; what is saved stays. The callback
  `DockChanged` tells that the dock is something else now, `Dock:GetClearance(x, width)` where there is room.
- **The lines in the lower corners** can be turned off. They keep their size with every scale of the dock.
- In a fight the dock keeps its shape until the end of it, because the buttons of the menu cannot follow.

Checked offline for both clients and with the simulator for Forever. That one does not play the flame: it was only seen as a single picture.

To check in the game, in Forever first:

- The flame: does it move, without a jump when it starts again and without the whole file being seen? Is it bright enough, or too much? Frames per second with it and without it.
- The lines: thin and sharp at the UI scale in use, no gaps or steps between the pieces, the same on both sides of the head.
- A click on the head, also on its tip and below the row; the tooltip is below the tip. Clicks beside the tip belong to the world, apart from a narrow edge.
- The menu: every button opens its window without "action blocked", also after changing the shape, and after `/reload` in a fight.
- The upper right corner: the time beside the map, and the buffs of the game, which lie on the strip. Is the time covered by them?
- The experience on the strip: is the text readable, with one bar and with two? The thin line under the mouse.
- A battleground or a zone with objectives: they are below the head.
- The lines in the corners with the chat, the damage meter and the action bars: is anything in the way?
- Changing the shape in a fight, another profile, the dock turned off and on, arranging the entries with the mouse.
