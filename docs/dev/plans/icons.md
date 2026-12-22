# Plan: one look for all icons

**Status (2026-12-22): planned, no code is written.** The goal and the look were chosen by the owner, the steps are proposed. Do not
start before the owner says so.

## Goal

Icons look the same everywhere: on the action bars (Bartender4), on the player's own buffs and debuffs, and on the debuffs of the
target.

## How it is now

| Icons | Drawn by | Look |
|---|---|---|
| Action bars | Bartender4, skinned by Masque | The skin chosen in Masque |
| The player's buffs and debuffs near the minimap | The game, given to Masque by the addon BlizzBuffsFacade | A skin of Masque, chosen for a group of its own |
| Buffs and debuffs of unit frames | `modules/unitframes/auras.lua` | Edge of 1 px, black; in the color of the kind only with an option that is off; no shadow |
| Icon of the cast bar, totems | `castbar.lua`, `extras.lua` in `modules/unitframes/` | The soft shadow of `LUIm:CreateBackdrop` |

## The look

Chosen by the owner on 2026-12-22 from a drawing in the chat, not from a picture of the game: variant B, "thick edge", with shadow 2
and spacing 5. All numbers are pixels of that drawing, where auras were 34 and action buttons 44 wide. Check them in the game.

| Part | Value |
|---|---|
| Icon | cut to 0.08-0.92, as LUIm does already |
| Edge | 2 px; the color of the kind (magic, curse, poison, disease), otherwise black |
| Line around the edge | 1 px, black |
| Shadow | black and small: 2 px of blur, reaching about 1 px further than the icon |
| Active action button | edge in cyan, 0 / 0.82 / 1 in the drawing; proposed: the accent of LUIm |
| Space between icons | 5 |

Not chosen: A, an edge of 1 px with a larger shadow, and C, a glow in the color of the kind.

## Steps

1. **Shared style:** one function for icons in `core/style.lua`, on top of `LUIm:CreateBackdrop`: crop, edge, shadow. It knows nothing about
   unit frames.
2. **Unit frames:** auras of all units, the icon of the cast bar and totems use it. In `defaults.lua` the auras get `spacing = 5` (now 2) and
   `kind = true` (now off), without which the edge has no color. Eight icons of 26 are then 243 wide and still fit the frame of 250.
3. **Skin for Masque:** LUIm adds a skin "LUIm" with Masque's `AddSkin`, only when Masque is there. It covers Bartender4, and the
   player's buffs with BlizzBuffsFacade.
4. **In the game:** compare all of them side by side in Forever, also in combat. Retail when it can be tested.

## Limits

- The player chooses the skin in Masque, for Bartender4 and for the buffs. LUIm does not write to the settings of other addons.
- The space between action buttons is a setting of Bartender4 (padding), and the one between the buffs near the minimap belongs to
  the game. The owner sets them; a skin cannot.
- Aura buttons may not always be changed after they are made, and their container is scaled, so an edge or a shadow scales with it. A
  change of the look may need a `/reload`.
- In combat the kind of a debuff can be secret. BlizzBuffsFacade then keeps the color of the game's own border, so debuffs near the
  minimap may look a little different.
- ElvUI has one place for its look too, which all its modules use. Only that idea is taken: its code is "all rights reserved".

## Not in this plan

Action bars of LUIm's own in place of Bartender4. That would be a large module; it could use the same style later.
