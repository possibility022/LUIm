# Plan: the steps of the installer, and a short or a full way through it

**Status (2026-12-23): wanted by the owner, not started.**

**Wanted:** the installer goes in steps, one after another, with a preview of how things will look.

**Decided by the owner (2026-12-23):** one installer, not two. On the first screen the player chooses "Quick" or "Step by step".
"Quick" shows only the few most important pages, "Step by step" shows all of them. They are the same pages, so that every change is
made once.

## What is there today

The installer is a window with pages (`installer/pages.lua`), and the picture of a layout is drawn from what the modules tell
(`drawLayout`).

## Suggestion of the agent who wrote this, not yet approved

- "Quick": the layout with its preview, the other addons, done. Everything else gets the defaults.
- "Step by step": the same pages and one more for every module, each with its preview. It only asks what changes the look or the
  feel; every setting stays in the settings window.

**Open, ask the owner:** which pages "Quick" shows.
