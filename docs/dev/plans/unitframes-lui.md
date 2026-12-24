# Plan: the license of LUI, and the unit bars exactly as the owner had them

**Status (2026-12-24): decided by the owner, not started.**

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
