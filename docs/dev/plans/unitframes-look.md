# Plan: the unit frames look as they did in LUI

**Status (2026-12-23): written, not confirmed in the game.** What was built is at the end.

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

**Decided by the owner (2026-12-23):** only the look comes from the owner's LUI in Forever (the profile `Foreverv1` named above): the
textures of the bars, the lines around them, the shadows and things like that. The layout stays as it is now: do not change places or the
arrangement of "Compact". The owner makes no screenshot of LUIm for now.

The owner still has these settings and says to take them from there: `SavedVariables/LUI.lua` of the account in the client of Forever.
"Textures" means how they look; for files of LUI see below.

## Where the files of the owner's look come from

Looked up on 2026-12-23 on the owner's computer and in the history of `FireSiku/LUI` on GitHub.

| Used in the profile `Foreverv1` | File | Comes from |
|---|---|---|
| Bars, `Flat` | `SharedMedia/statusbar/Flat.tga` | the addon SharedMedia (by Elkano), not LUI; it has no license file |
| Some bars, `LUI_Minimalist` | `LUI/media/statusbars/Minimalist.tga` | LUI |
| Shadow around the frames, `glow` (default) | `LUI/media/borders/glow.tga` | LUI |
| Font, Prototype (default) | `LUI/media/fonts` | already in LUIm, with its own terms |

- `Flat` is one single gray (143 of 255) on 32 x 32 points. There is nothing in it to copy. It darkens every color to 56 %.
- `LUIm Flat` (`tools/textures.lua`) has the same brightness on average, but a gradient and a grain, which `Flat` has not. That is one
  visible difference.
- `glow.tga`, `Minimalist.tga` and the gradient are in the history of LUI since its first commit there (2012-09-06, "3.7.2"), which
  already has the text of the GPL v3. Until 2024-01-29 they lay under `media/textures/`. Nobody is named as their author, and what was
  before 2012 is not in Git. No other license was found, and no proof of who drew them either.
- SharedMedia has a `Minimalist.tga` too, with other content.

## The flat bar, and addons that LUIm requires

**Decided by the owner (2026-12-23):** the flat texture becomes one even color, like `Flat`. If it comes from a shared package of media,
LUIm may simply require that addon.

Looked up on 2026-12-23:

- In the TOC: `## Dependencies: SharedMedia`. The game then does not load LUIm without that addon (`## OptionalDeps` only sets the order).
- In `.pkgmeta`: `required-dependencies:` with `- sharedmedia`. The wiki of the BigWigs packager says it shows on CurseForge. That the apps
  then install the addon by themselves is common, but no page read for this says so. Nothing was found about Wago and WoWInterface.
- SharedMedia on CurseForge: by Elkano, **All Rights Reserved**, made for Retail and Forever, updated in October 2026. So its files may not
  be copied into LUIm; requiring the addon is the only way to use them.
- `LibSharedMedia-3.0`, which LUIm carries already, is only the library through which addons share media. It has no `Flat`.

**Decided by the owner (2026-12-23), after first deciding the opposite:** LUIm **requires SharedMedia**, and its bars use `Flat` of it
where the owner's profile does. Nothing of SharedMedia is copied into LUIm.

- `LUIm.toc`: `## Dependencies: SharedMedia`. `.pkgmeta`: `required-dependencies:` with `- sharedmedia`.
- Get the texture through LibSharedMedia by its name, `Flat`. `AGENTS.md`, `README.md` and the tests have to know about the required addon.
- WowUp installs required dependencies by itself, as its source says (`addon.service.ts`, `installDependencies`). Whether it learns them
  from CurseForge was not verified. No page was found that says the CurseForge app does the same; test both with the first release,
  see [publishing.md](publishing.md).

## Copying textures or fonts of LUI

The owner asked whether files of LUI may be copied and changed so little that nobody sees it, so that LUIm has the rights to them.

- No. A small change gives no rights: the changed file stays the work of its author.
- The README of LUI names the GNU GPL v3. That allows copying and changing, but then those files and most likely LUIm with them have to be
  passed on under the GPL, with the names of the authors and the changes marked. The license of LUIm is still to be chosen.
- The GPL of LUI does not give rights to what others made: several of its fonts are commercial ones, and where its textures come from is
  not documented.

**Proposed by the agent, not yet approved:** copy nothing and draw what is missing with `tools/textures.lua`, as decided on 2026-12-22.
Flat bars and thin lines need no file of LUI. This is no legal advice.

## As it was built

What was different, measured on the reference and on pictures of the simulator:

| | LUI of the owner | "Compact" before | Now |
|---|---|---|---|
| Bars | one even gray | gradient and grain over both bars | `Flat` of SharedMedia |
| Between health and power | black line, 2 wide | nothing | the same line |
| Cast bar | gradient (the default of LUI) | flat | gradient |
| Around the frame | black line of 1, then a shadow that ends after 4 | the same | unchanged |
| Colors, font, outlines | | the same | unchanged |

- Flat bars are the default, so the layout "LUI" has them too. It had the line already.
- **No frame changed its size or place.** In "Compact" the line takes its 2 from the health (28 instead of 30), so player and target are still 40 high and the power
  lies where it did.
- **Profiles that exist** are changed once, when they are used (`UnitFrames:UpdateProfile()`, `flat` in the profile): textures only where the old ones of "Compact" are
  still set, also in the own style of a unit; the line only where the bars still touch. A profile with another layout has the new default, unless another texture
  was chosen. One thing cannot be told apart: who chose exactly the old default has nothing saved about it and gets the new one.
- Should SharedMedia lack `Flat` one day, `LUIm Flat` stands in (`core/media.lua`). It is drawn anew as one even gray. "LUIm Flat Lower" is gone.
- The health bar in the tooltip of a character uses `LUIm Flat` and is even now, too.
- `tools/deploy.ps1` stops before changing anything if a client lacks a required addon. `tools/preview.ps1` gives the simulator an empty addon with that name.
- The points of a class (combo points and the like) have the texture of the health. In LUI they kept the gradient. LUIm has one texture for both.

To check in the game:

- LUIm loads at all, and is not marked with a missing dependency in the list of addons.
- Player, target, pet and party beside the old screenshot: flat bars, the thin line, the shadow. Numbers are easy to read on them.
- Each character once, because the profiles are changed when they are used.
- The cast bar: is the gradient wanted there?
