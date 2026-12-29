# Plan: the license of LUI, and the unit bars exactly as the owner had them

**Status (2026-12-29): built, not confirmed in the game. Three files of LUI are in the repository since then**, see the end.

## License

**Decided:** LUIm gets the same license as the original LUI. LUI names the GNU General Public License v3.0 in its `README.md`,
with the text in `docs/License.txt` (read in the Forever client). To do: the license file, the `README.md`, what the platforms and
`.pkgmeta` need, see [publishing.md](publishing.md). This answers the open question there.

## The look of the unit bars

**Decided:** copy the assets of LUI, and the default textures of the unit bars are exactly the ones the owner used in LUI:
textures of the bars and their backgrounds, shadows and glows ("shaders" in the owner's words, as understood by the agent who
wrote this), borders, and whatever else makes up the unit bars.

This replaces "copy no LUI files" of [unitframes-look.md](unitframes-look.md) and "Nothing is copied from LUI" in `AGENTS.md`;
change that text with the work.

## Where to read it

In the Forever client, read only: the profile `Foreverv1` in `SavedVariables/LUI.lua` and the addon `LUI` (`modules/unitframes/`,
its `defaults/`, `media/`). What the profile does not save has LUI's default.

First look, not complete: in the profile the bars use `Flat` (which LUIm already takes from SharedMedia); LUI's defaults name
`LUI_Gradient` and `LUI_Minimalist`, and the borders use `glow`. So compare element by element what is drawn, not only the names of
the bar textures.

## To watch

- The GPL covers what the authors of LUI own. Files in `LUI/media` that come from others (several bar textures, fonts) may have
  terms of their own, and the repository is public. For every file copied, note where it comes from; one with unknown or forbidding
  terms is named to the owner before it is pushed.
- Say in the `README.md` which files come from LUI and name its authors, as its `.toc` does.

## Where the files of LUI come from

Every file the unit bars of LUI are drawn with, in the version in the Forever client, compared point by point with files of other addons. "The same" means every point is equal.

| File in `LUI/media` | What for | Found |
|---|---|---|
| `statusbars/Minimalist.tga` and `ufNameplates.tga` (one and the same file) | second resource, empty part and delay of the cast bar | the same as `NormTex2.tga` of ElvUI, whose license says "all rights reserved" and leaves out what comes from others |
| `borders/glow.tga` | edge and shadow around everything | the same as `GlowTex.tga` of ElvUI |
| `statusbars/Gradient.tga` | cast bar, class resources, runes, totems | no copy found elsewhere; nobody is named |
| `statusbars/highlightTex.tga` | light under the mouse | unknown |
| `buttons/ufAura.tga` | frame of auras and of the icon of a cast | unknown |
| `textures/ufAggro.tga` | glow for aggro | unknown |
| `textures/icons/raidicons.blp` | marks of the raid | unknown |
| `Flat` | health and power of the owner's profile | SharedMedia, "all rights reserved". LUIm requires that addon and copies nothing |
| `fonts/prototype.ttf` | texts | already in LUIm, with its own terms |

LUI passes them on under the GPL, but that only covers what is its own. Who was first with the two files that ElvUI has as well is not known either.

**Decided by the owner on 2026-12-29**, knowing this and that somebody could demand their removal: `Gradient.tga`, `Minimalist.tga` and `glow.tga` are in the repository, unchanged,
in `media/lui/`. The other files of the table are not. `LUIm Gradient`, `LUIm Smooth` and `LUIm Glow` stay to choose from, and could take their place again.

## As it was built

- **License:** `LICENSE` (the text of the Free Software Foundation), `README.md` with the authors of LUI and the parts of others, `## X-License` in the TOC. The package has the file,
  because `.pkgmeta` does not leave it out.
- **What each part is drawn with** was compared in the code of LUI and in the owner's profile, which changes only the textures of health, power, shields and the like to `Flat`:

| Part | LUI of the owner | LUIm before | Now |
|---|---|---|---|
| Health, power and what is empty of them, shields, alternative power | `Flat`, the empty part at 0.4 | the same | unchanged |
| Border, shadow, ground | glow, black, edge 5, reaches 4 | the same with `LUIm Glow` | unchanged |
| Class resources, runes | gradient, the empty ones 0.08 gray | flat, the empty ones in their own color, darker | as LUI |
| Second resource (mana of a druid in a form) | `LUI_Minimalist` | flat | `LUIm Smooth` |
| Cast bar | gradient | the same | unchanged |
| Cast bar, empty part and delay | `LUI_Minimalist` | flat; one even color | `LUIm Smooth` |
| Under the mouse | a faint light at the upper and lower edge | nothing | the same, drawn by LUIm, with a switch |

- **How near the drawn textures are** to those of LUI, of 255 steps: `LUIm Gradient` 1 to 3, `LUIm Smooth` up to 5, `LUIm Glow` up to 10 in its opacity. The ground of the health bar on
  the reference is 30 of 255 where the simulator has 36: the owner's client has other values for brightness and contrast, which the simulator does not know.
- Three new settings of the style, also for a single unit: the textures of the empty cast bar, of the class resources and of the second resource. One switch for the light.
- **Not as in LUI, on purpose:** auras and the icon of a cast keep the look the owner chose for all icons ([icons.md](icons.md)). Aggro colors the border instead of adding a glow; the
  marks of the raid are the ones of the game.
- A cast bar texture that a profile has saved stays: LUIm never wrote one by itself.

To check in the game: the frames beside the old screenshot, a cast with its delay at the end, combo points or runes, a druid in a form, and the light under the mouse.

## The files of LUI (2026-12-29)

- `LUI_Gradient`, `LUI_Minimalist` and `LUI_Glow` are in every list of textures and borders. They are the defaults of the unit frames where `LUIm Gradient`, `LUIm Smooth` and
  `LUIm Glow` were: cast bar, class resources, second resource, empty part of the cast bar, border. Whoever chose another texture keeps it.
- The table above is right for player, target, target of target and pet only. The profile of the owner says nothing about the power of party and raid (`LUI_Minimalist` then), the empty part
  of the health in the raid, or the health of the other units (`LUI_Gradient`). LUIm has `Flat` there. The owner has been told; not changed.
