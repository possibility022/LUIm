# Plan: the steps of the installer, and a short or a full way through it

**Status (2026-12-23): the owner is still thinking about it, do not build yet.**

**Wanted:** the installer goes in steps, one after another, with a preview of how things will look.

**Considered by the owner, not decided:** two ways through it.

- **Simple:** a few short steps that set everything up.
- **Advanced:** asks about practically every thing. (In the owner's words it "remembers" practically every thing, understood by the
  agent who wrote this as: lets the player set it.)

## What is there today

The installer is a window with pages (`installer/pages.lua`), and the picture of a layout is drawn from what the modules tell
(`drawLayout`).

## Suggestion of the agent who wrote this, not yet approved

- One installer with a choice on the first step: "Quick" or "Step by step", not two installers.
- "Quick": the layout with its preview, the other addons, done. Everything else gets the defaults.
- "Step by step": the same pages and one more for every module, each with its preview. Every setting stays in the settings window, so
  that the installer only asks what changes the look or the feel.

**Open, ask the owner:** two ways or one; and if two, which steps each has.
