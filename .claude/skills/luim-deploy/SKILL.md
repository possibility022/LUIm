---
name: luim-deploy
description: Install the current LUIm working tree in the local game client for testing. Use when the user asks to deploy or wants to test a change in the game. Main conversation only, not for sub-agents.
---

# luim-deploy

Only on the computer with the game, with its paths in `tools/local.psd1`. Elsewhere (a server, a container) say that it is not
possible there and offer the preview of `luim-test` instead.

1. Run `luim-test`. Do not deploy when anything fails.
2. If the game is running and files were added or `LUIm.toc` changed, ask the user to close it first.
3. `.\tools\deploy.ps1` from the repo root. `-WhatIf` shows what it would do. For every client in `tools\local.psd1` it backs up
   the whole `WTF` folder with 7-Zip, then replaces `Interface\AddOns\LUIm`. Other addons are not touched.
4. Tell the user exactly what to check in the game: the steps, and what should happen. `/reload` is enough unless files were
   added or the TOC changed; then the game has to be restarted.
5. Never claim that something was tested in the game. Only the user's confirmation counts. Name the clients that were not tried.
