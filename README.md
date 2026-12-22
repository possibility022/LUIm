# LUIm

A complete replacement for the user interface of World of Warcraft, for **Retail** and **WoW: Forever**.

LUIm is written from scratch and takes the look of LUI as its starting point. It is at the very beginning: there are profiles,
shared colors, a module system and the settings window, but no module changes the interface of the game yet.

## Use

`/luim` opens the settings. `/luim ui` shows all controls of the UI toolkit the settings are made with.

LUIm has its own folder (`LUIm`) and its own settings (`LUImDB`).

## Development

The libraries are not part of the repository. To work on LUIm under Windows:

1. Copy `tools/local.example.psd1` to `tools/local.psd1` and fill in the paths of your computer.
2. `.\tools\libs.ps1` copies the libraries from an installed addon into `libs/`.
3. `.\tests\run.ps1` runs the tests and luacheck.
4. `.\tools\deploy.ps1` backs up the `WTF` folder and installs the working tree in the game (`-WhatIf` only shows what it would do).

[AGENTS.md](AGENTS.md) describes the code and its rules, [ui/README.md](ui/README.md) the UI toolkit.
