# LUIm

A complete replacement for the user interface of World of Warcraft, for **Retail** and **WoW: Forever**.

LUIm is written from scratch and takes the look of LUI as its starting point. It is at the beginning: so far there are profiles,
shared colors, the settings window, the unit frames, a square minimap, tooltips and the dock, a slim bar with the menu of the game, a clock,
switches for parts of the interface, bars for experience, reputation and honor, and information such as gold and durability.

## Install

Every change on the main branch becomes a [release](https://github.com/possibility022/LUIm/releases) with one zip for both clients.
In [WowUp](https://wowup.io) choose "Install from URL" and give the address of this repository; or unpack the zip into
`Interface/AddOns` of the game. SharedMedia does not come with it either way, install it too. LUIm is not on CurseForge yet.

## Use

LUIm needs the addon [SharedMedia](https://www.curseforge.com/wow/addons/sharedmedia). Without it the game does not load LUIm.

`/luim` opens the settings. `/luim items` opens the items of all your characters, and with a name behind it searches for an item everywhere. `/luim ui` shows all controls of the UI toolkit the settings are made with.

LUIm has its own folder (`LUIm`) and its own settings (`LUImDB`).

## License

LUIm is licensed under the GNU General Public License v3.0, as LUI is; the text is in [LICENSE](LICENSE). It comes without any warranty.

The look follows [LUI](https://github.com/FireSiku/LUI), created by Loui and carried on by Siku, Nitsah and Pahn. Three textures in `media/lui/` are files of LUI,
unchanged; the others are drawn by `tools/textures.lua`.

These parts are the work of others, with terms of their own:

| Part | Terms |
|---|---|
| `media/fonts/NotoSans-*` | SIL Open Font License, see `media/fonts/OFL.txt` |
| `media/fonts/Prototype.ttf` | free for personal use, see `media/fonts/Prototype.txt` |
| `media/lui/gradient.tga`, `minimalist.tga`, `glow.tga` | from [LUI](https://github.com/FireSiku/LUI) (`media/statusbars/Gradient.tga`, `Minimalist.tga`, `media/borders/glow.tga`), which passes them on under the GPL v3. Who drew them is not known. ElvUI has the last two as well (`NormTex2.tga`, `GlowTex.tga`), under "all rights reserved" |
| the libraries in `libs/`, which only the package has | each its own, see there; LibActionButton-1.0 by Hendrik Leppkes is under the BSD license |

## Development

The scripts run on Windows and, with PowerShell 7, on Linux: write `pwsh tools/libs.ps1` there instead of `.\tools\libs.ps1`.

| Needed | For |
|---|---|
| LuaJIT and luacheck | the tests |
| Subversion and git | downloading the libraries, unless they are copied from an installed addon |
| Docker | the preview, unless [wow-ui-sim](https://github.com/Osso/wow-ui-sim) and the game are installed |
| the game and 7-Zip | installing the addon in the game |

On Ubuntu: `apt install luajit lua-check subversion`, and `powershell` from the package repository of Microsoft.

1. `.\tools\libs.ps1` fills `libs/`; the libraries are not part of the repository.
2. `.\tests\run.ps1` runs the tests and luacheck.
3. `.\tools\preview.ps1 -Errors` lists the Lua errors in a simulator, for the other client with `-Client forever`. Without
   `-Errors` it makes a screenshot. The first run builds a Docker image of about 3 GB, which takes a few minutes.
4. `.\tools\deploy.ps1` backs up the `WTF` folder and installs the working tree in the game (`-WhatIf` only shows what it would do).

Only `deploy.ps1` needs the paths of your computer: copy `tools/local.example.psd1` to `tools/local.psd1` and fill it in. The
other scripts use what they find there instead of downloading or Docker.

[AGENTS.md](AGENTS.md) describes the code and its rules, [ui/README.md](ui/README.md) the UI toolkit.
