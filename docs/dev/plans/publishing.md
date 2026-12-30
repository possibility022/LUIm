# Plan: publish LUIm for the addon managers

**Status (2026-12-30): every merge to `main` is released on GitHub. Nothing is on CurseForge**: no account, project or token exists.
The research is at the end; support for other platforms is reported there and not built.

**Wanted:**

- Files, names and metadata of the addon set up so that LUIm can be published.
- Pipelines that build the addon, in a way CurseForge supports.
- LUIm supports CurseForge and WowUp ("WoW App" in the owner's words, as understood by the agent who wrote this).
- Research other addon managers and installers, and support them too.

## What was built

- `.github/workflows/build.yml`: every push runs `tools/libs.ps1` and `tests/run.ps1` (tests and luacheck) on Ubuntu. After
  them a push to `main` gets the next patch version as a tag (the first one `v0.1.0`; for another minor or major one push that
  tag by hand) and starts the workflow again on the tag, where the BigWigs packager makes the release of GitHub with the zip and
  `release.json`, and uploads to CurseForge once it can (2026-12-30). Only those two jobs may write; both actions are pinned to
  a commit (`actions/checkout` 7.0.1, `BigWigsMods/packager` 2.7.0).
- `.pkgmeta`: the changelog is uploaded as Markdown. The rest was there already.
- `LUIm.toc`: `## Version: @project-version@`, which the packager replaces with the tag, and `## Category: UI Overhaul`. A working
  tree, so also an install with `tools/deploy.ps1`, shows the version "dev" (`LUIm.GetVersion()` in `core/init.lua`).
- Left out, each needs a decision or an account: `## Author`, `## IconTexture`, `## X-Curse-Project-ID`, `## X-Wago-ID`,
  `## X-WoWI-ID`. The license file came on 2026-12-24.

Checked on 2026-12-23 in an Ubuntu 24.04 container on a fresh clone: the libraries are fetched, all tests and luacheck pass, and
the packager (with `-d`, no upload, on a tag that existed only in that clone) builds one zip for both clients without the files for
developers. One of the two runs failed because `repos.wowace.com` answered with error 500 to the packager; the next one passed.
A failed build for that reason only needs to be run again.

## To release on CurseForge (the owner)

1. Decide on the font Prototype, see the questions below.
2. Make the account and the project. It asks for a name, a one-line summary, a logo (PNG, 1:1, at least 400 x 400), a category, a
   description and a license (GPL v3, see below); a moderator looks at it
   ([submission guide](https://support.curseforge.com/support/solutions/articles/9000199552-project-submission-guide-and-tips)).
3. Put `## X-Curse-Project-ID: <number>` into `LUIm.toc`.
4. Make an API token on the page for them at authors.curseforge.com
   ([Upload API](https://support.curseforge.com/support/solutions/articles/9000197321-curseforge-upload-api)) and save it on GitHub
   as the secret `CF_API_TOKEN` (Settings, Secrets and variables, Actions).
5. Merge into `main`, or re-run the last release. Every release then goes to CurseForge too; `CHANGELOG.md` is its changelog, so
   keep it up to date. A tag pushed by hand with "alpha" or "beta" in it makes a file of that kind.

Before steps 3 and 4 nothing goes to CurseForge, and the run says so in a warning.

## Open, for the owner

- **License: answered (2026-12-24).** GPL v3, as LUI: `LICENSE` is in the repository and in the package, and `## X-License` in the TOC. On the project
  page of CurseForge the owner chooses the same one.
- **The font Prototype.** `media/fonts/Prototype.txt` says "free for personal use" and asks to be passed on with the font. It
  gives no permission to publish it as a part of an addon, and CurseForge wants a license or explicit permission for work of others
  ([moderation policies](https://support.curseforge.com/support/solutions/articles/9000197279-moderation-policies)). Suggestion:
  ask the author, or make another font the default and leave Prototype out of the package. "Personal use" does not fit the GPL either: the font
  is a work of its own beside LUIm, but somebody who passes the whole package on may not have the rights to it.
- **The author's name** on the platforms and in `## Author`.
- **An icon** for the list of addons (`## IconTexture`) and a logo for the project pages.
- **Versions:** `v0.1.0` and then patch by patch, as full releases, was chosen by the agent (2026-12-30); say if they should be betas.
- **Other platforms**, see below.
- **Project pages:** description and pictures. No picture with names or chat of real players.

## Research (2026-12-23)

Read from the pages and the source code named; nothing was tried with an account.

| | Takes addons from | Needs | Installs SharedMedia with LUIm | Forever |
|---|---|---|---|---|
| CurseForge (site and app) | its own projects | project id, token, license | the file names it as required; that the app then installs it is not confirmed by CurseForge itself | yes (game version 1.60.1) |
| WowUp-CF | CurseForge | nothing more | yes by its code, to be tried | yes, since 2.24 |
| WowUp (the other edition) | Wago, GitHub releases, others, not CurseForge | a Wago project, or GitHub releases | from Wago: no, its code knows no required addons there | yes |
| Wago Addons | its own projects | `## X-Wago-ID`, secret `WAGO_API_TOKEN` | not documented | yes |
| WoWInterface | its own site | `## X-WoWI-ID`, secret `WOWI_API_TOKEN` | not documented | the site lists 1.60.1, but the packager skips Forever there |
| instawow | CurseForge, Wago, WoWInterface, GitHub and others | nothing more | not found out | not found out |

- **WowUp** comes in two editions, and only WowUp-CF has CurseForge
  ([README](https://github.com/WowUp/WowUp/blob/master/README.md)). So the plan of CurseForge alone reaches the CurseForge app and
  WowUp-CF, not the other WowUp. Required addons: `installDependencies` in
  [addon.service.ts](https://github.com/WowUp/WowUp/blob/master/wowup-electron/src/app/services/addons/addon.service.ts); the Wago
  provider returns an empty list of them
  ([wago-addon-provider.ts](https://github.com/WowUp/WowUp/blob/master/wowup-electron/app/services/addon-providers/wago-addon-provider.ts)).
  Forever: [releases](https://github.com/WowUp/WowUp/releases) 2.24.0 and 2.24.1.
- **GitHub releases** (built 2026-12-30): WowUp picks the zip for Forever by the `release.json` that the packager attaches
  ([github-addon-provider.ts](https://github.com/WowUp/WowUp/blob/master/wowup-electron/app/services/addon-providers/github-addon-provider.ts)).
  It needs `GITHUB_OAUTH` for the packager and `contents: write` in the workflow. No account. The player has to
  enter the address of the repository, and SharedMedia does not come with it.
- **Wago:** the packager uploads there with an id and a token
  ([docs](https://docs.wago.io/bigwigs-packager)); its [game data](https://addons.wago.io/api/data/game) has Forever 1.60.1.
  Whether SharedMedia is on Wago was not found out.
- **WoWInterface:** its [list of versions](https://api.wowinterface.com/addons/compatible.json) has 1.60.1 "Forever", but
  [the packager 2.7.0](https://github.com/BigWigsMods/packager/blob/v2.7.0/release.sh) says it does not support it and uploads the
  zip for Retail only. Suggestion: leave this site out.
- **The packager** takes Forever from an interface number `16...` and uploads one zip for both clients. It skips a platform
  without an id or a token without failing.
- **SharedMedia** has a [CurseForge project](https://www.curseforge.com/wow/addons/sharedmedia) (id 14638) with a Forever file, and
  its 3.1.3 declares interface 16001.
- **TOC:** [format](https://warcraft.wiki.gg/wiki/TOC_format), [categories](https://warcraft.wiki.gg/wiki/Addon_Categories).

Still to check with the first release: that the CurseForge app and WowUp-CF install SharedMedia along with LUIm, in both clients.
