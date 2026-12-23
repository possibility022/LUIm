# Plan: publish LUIm for the addon managers

**Status (2026-12-23): wanted by the owner, not started.**

**Wanted:**

- Files, names and metadata of the addon set up so that LUIm can be published.
- Pipelines that build the addon, in a way CurseForge supports.
- LUIm supports CurseForge and WowUp ("WoW App" in the owner's words, as understood by the agent who wrote this).
- Research other addon managers and installers, and support them too.

## What is there today

- `.pkgmeta` for the BigWigs packager: folder name `LUIm`, the libraries, the files left out, `manual-changelog: CHANGELOG.md`.
- `LUIm.toc`: interface for Retail and Forever, title, notes, a fixed version `0.1.0`.
- No build pipeline, no license file, no project on any platform.

## To do

Suggestion of the agent who wrote this, not yet approved. Check every point against the documentation of the platform or tool first.

- **Research:** CurseForge, WowUp, Wago Addons, WoWInterface and whatever else players use: where each takes addons from (its own
  platform or GitHub releases), what it needs in the TOC and the release, whether it installs required addons, and whether it knows
  Forever. Report to the owner before building for more than CurseForge.
- **Required addon:** SharedMedia, see [unitframes-look.md](unitframes-look.md). The managers shall install it together with LUIm; check
  that with the first release, in the CurseForge app and in WowUp.
- **TOC:** author, icon, category, the ids of the projects, and the version filled in by the packager.
- **Pipeline:** GitHub Actions: tests and luacheck on every push; on a tag the packager builds and uploads a release for both clients.
  The tokens of the platforms are secrets of the repository, set by the owner, never in a file.
- **Project pages:** description and pictures. No picture with names or chat of real players.

## Open, for the owner, before the first release

- **License.** The README says it is chosen later. The platforms ask for one.
- **The font Prototype** is free for personal use only. Find out whether it may be published with LUIm; if not, another default font.
- **Accounts** on the platforms are made by the owner.
- Which name the author has on the platforms.
