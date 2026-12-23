# Plan: the unit frames look as they did in LUI

**Status (2026-12-23): reported by the owner from the game, not started.**

**Seen:** the unit frames of LUIm still do not look exactly as the owner had them in the original LUI.

**Wanted:** the same look as in the owner's LUI. Find out how it looked exactly.

## The reference

A screenshot of the owner's game with the original LUI in Forever: `Screenshots/WoWScrnShot_112926_160038.jpg` in the folder of the
client (3440 x 1440). It shows the player and the pet. Never commit it: it has names and whispers on it.

Seen on it:

- Flat bars without a gradient. The health bar is a very dark grey.
- A thin black line around each frame and between health and power. Hardly any soft shadow around them.
- The power bar is a strip of about a quarter of the height, in the color of the resource or of the class.
- Numbers in Prototype, white with a dark outline: health large at the right, power smaller at the left in its color, both lying over the
  line between the bars. The name of the pet lies over the lower edge of its frame.

The settings behind it are in the saved variables of LUI, namespace `Unitframes`, profile `Foreverv1`.

**Notes from reading the code, not checked against a picture of LUIm:**

- The layouts of LUIm were made from the defaults of LUI and from the owner's LUI on Retail 9.0, not from the profile in Forever
  (see [project-context.md](../project-context.md)). That may well be the difference.

**Decided by the owner (2026-12-23):** the starting point of the layout "Compact" is what the owner had in LUI in Forever, not on Retail
(the profile `Foreverv1` named above). The owner makes no screenshot of LUIm for now: the screenshot of LUI and those settings are the
reference.

The owner still has these settings and says to take them from there: `SavedVariables/LUI.lua` of the account in the client of Forever.

**To check while building:** [compact-layout.md](compact-layout.md) has later wishes of the owner, for example that player and target
mirror each other. Where the profile in Forever says something else, ask which one counts.

## Copying textures or fonts of LUI

The owner asked whether files of LUI may be copied and changed so little that nobody sees it, so that LUIm has the rights to them.

- No. A small change gives no rights: the changed file stays the work of its author.
- The README of LUI names the GNU GPL v3. That allows copying and changing, but then those files and most likely LUIm with them have to be
  passed on under the GPL, with the names of the authors and the changes marked. The license of LUIm is still to be chosen.
- The GPL of LUI does not give rights to what others made: several of its fonts are commercial ones, and where its textures come from is
  not documented.

**Proposed by the agent, not yet approved:** copy nothing and draw what is missing with `tools/textures.lua`, as decided on 2026-12-22.
Flat bars and thin lines need no file of LUI. This is no legal advice.
