# Plan: the dock in the shape of an arrow

**Status (2026-12-29): the first version was seen in the game and liked; the fire and the corners were made anew after that and are not tried in the game yet.** Page "Dock", section "Look", row "Shape": "Slim bar" (the default, as before) or "Arrow". The installer asks for it
in the way "Step by Step". The code: `modules/dock/arrow.lua`; the textures: `tools/textures.lua`, last part.

**Wanted by the owner:** a second mode of the dock after the long strip at the top of the old LUI with its ornaments in the corners. All of it is one arrow: its head has the
place of the clock, moves like the orb of LUI and can be clicked, and the buttons go to the left and to the right as parts of the arrow.

**Decided by the owner (2026-12-29), in four rounds with drawings:**

- Minimalist: no boxes around the buttons, one thin line in the accent that flows without corners, a short arc beside the head.
- In the head is a flame that starts at the tip and spreads upwards, in place of the galaxy of LUI. A rim closes it in, and that rim is the head.
- The head is subtle: a slim diamond with a pointed top and sides that are bent a little.
- After seeing it in the game: the fire is slower and built like a galaxy, of small parts that move and make the fire together. The lines in the corners get a better quality.
- The head is smaller, more of a diamond, and reaches 27 below the bar instead of 67: the largest of three sizes that were shown.
- No room is kept above the icons for the experience (2026-12-30). It is a thin line in the upper edge of the screen, as wide as it, and grows under the mouse. A bar below the arrow
  was the other choice. As everything moved up by 12, the head got the middle one of the three sizes, so that it still reaches 27 below the bar.

## As it was built

- **The row of buttons is still the frame of the dock.** It stands 5 below the edge of the screen and always in the middle, so menu, switches, entries, arranging with the mouse
  and the protected buttons work as before. The arrow is drawn behind it in the strata `BACKGROUND`: what the game and other addons have at the top lies on the strip.
- **The head is the button of the clock** with a larger area for the mouse. A click hides everything the switches show, or brings it back. It is dark while nothing is
  shown and lights up under the mouse.
- **The time** is at the right end of the strip. Where the minimap reaches into the strip, as it does by default, the time is beside the map.
- **The fire** is made of 78 small textures, sparks and soft wisps, that rise from the tip and wind around the middle of the head. One takes 12 to 24 seconds for its way. The client
  moves them with its own animations (`Translation` and `Alpha`), so it is smooth at any speed and no code of LUIm runs. It was a `FlipBook` of 64 pictures first; that one would
  jerk when it is slow, and needed a file of 1 MB. Nothing runs while the dock is hidden.
- **Experience, reputation and honor** are a line of 3 in the edge of the screen, with both styles. Under the mouse it is up to 11 high and has its text beside the head, the numbers are
  in the tooltip below the head. At the highest level it is gone and nothing moves.
- **Place:** the arrow cannot be moved; the saved place comes back with the slim bar. The scale works, and the arrow gets smaller when it would not fit on the screen.
- **The bars with information:** one below the dock is below the head. A line at the top of the screen is the strip itself.
- **The objectives of a zone and the score of a battleground** (`modules/gameframes/`) begin below the head when their place is in its way; what is saved stays. The callback
  `DockChanged` tells that the dock is something else now, `Dock:GetClearance(x, width)` where there is room.
- **The lines in the lower corners** are bands like the bar of the arrow: a dark surface, the line with its glow along the inner edge and a faint one along the outer edge. They can be turned off. They keep their size with every scale of the dock.
- In a fight the dock keeps its shape until the end of it, because the buttons of the menu cannot follow.

Checked offline for both clients and with the simulator for Forever. That one does not play the fire: it was drawn outside of the game, from the values the addon gives to the client.

To check in the game, in Forever first:

- The fire: do the parts move slowly and without jumps, also after an hour, and stay in the head? Is it bright enough, or too much? Frames per second with it and without it.
- The lines: thin and sharp at the UI scale in use, no gaps or steps between the pieces, the same on both sides of the head.
- A click on the head, also on its tip and below the row; the tooltip is below the tip. Clicks beside the tip belong to the world, apart from a narrow edge.
- The menu: every button opens its window without "action blocked", also after changing the shape, and after `/reload` in a fight.
- The upper right corner: the time beside the map, and the buffs of the game, which lie on the strip. Is the time covered by them?
- The experience in the edge: does it grow and close again without flickering, also on the way to the icons, and does it cover something of the minimap or of the buffs?
- A battleground or a zone with objectives: they are below the head.
- The lines in the corners with the chat, the damage meter and the action bars: is anything in the way?
- Changing the shape in a fight, another profile, the dock turned off and on, arranging the entries with the mouse.
