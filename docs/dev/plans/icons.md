# Plan: one look for all icons

**Status (2026-12-22): steps 1 to 4 are written, step 5 is open.** The goal and the look were chosen by the owner, who then approved the
steps. What has to be checked in the game is in [project-context.md](../project-context.md).

## Goal

Icons look the same everywhere: on the action bars (Bartender4), on the player's own buffs and debuffs, and on the debuffs of the
target.

## How it was before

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
4. **Page of the installer** for Bartender4 and Masque, see below.
5. **In the game:** compare all of them side by side in Forever, also in combat. Retail when it can be tested.

## The installer

Decided by the owner on 2026-12-22: the installer sets up Bartender4 and Masque, each on a copy of the profile in use with a name that starts with
`LUIm`, as with Prat in [chat.md](chat.md) and by rule 3 in `AGENTS.md`. It happens only when the player chooses it.

Proposed, from the code of the versions the owner has in Forever:

- **Masque** (`MasqueDB`, an AceDB): in the copy the groups of Bartender4 and of the player's buffs get the skin "LUIm". Other groups, such as those
  of the bags, stay as they are. A group can have settings of its own instead of those above it (`Inherit`), so each one is set.
- **Bartender4** (`Bartender4DB`, an AceDB): in the copy the space between the buttons (`padding`) becomes 5. The owner has 0 on most bars, so
  every bar gets wider or higher: twelve buttons by about 55. The installer says so; the places of the bars stay as they are and may
  need to be moved by hand.
- Out of combat only, because the action bars are protected. Choosing the old profile in both addons brings everything back.
- An addon that is missing is only suggested.

Where the bars stand is not part of this plan, see [action-bars.md](action-bars.md).

As built:

- `installer/profiles.lua` makes the copies, for the next plans too: `Installer.UseProfileCopy(variable, change)`. A copy that is there is used
  again. LUIm remembers which copies it made, because the player can have a profile that starts with "LUIm" too. `installer/addons.lua` has the page; an addon is one entry of its table `ADDONS`.
- The space of 5 goes to the action bars and the bars for the pet, stances and bags. Masque does not skin the game's menu and the
  totems of Bartender4, so their space stays.
- With LibDualSpec, which Bartender4 has, the copy is set for the current specialization only.
- "Install" also replaces the settings of LUIm, so the page has a button that sets up only the other addons.
- The skin is in `core/masque.lua`, its textures are drawn by `tools/textures.lua`. The active button has the accent.

## Limits

- Without the installer the player chooses the skin in Masque and the space in Bartender4. LUIm writes to the settings of other addons only as
  described above.
- The space between the buffs near the minimap belongs to the game. A skin cannot change it.
- Aura buttons may not always be changed after they are made, and their container is scaled, so an edge or a shadow scales with it. A
  change of the look may need a `/reload`.
- In combat the kind of a debuff can be secret. BlizzBuffsFacade then keeps the color of the game's own border, so debuffs near the
  minimap may look a little different.
- ElvUI has one place for its look too, which all its modules use. Only that idea is taken: its code is "all rights reserved".

## Not in this plan

Action bars of LUIm's own in place of Bartender4. That would be a large module; it could use the same style later.

## Settings, round 1 (2026-12-23)

The first of the [three rounds](settings-rounds.md): what a player sees of the icons and cannot change. The settings are on the page "General", in `profile.icons` of
the core (`LUIm:GetIconLook()`, `LUIm:UpdateIcons()`, callback `IconsChanged`). Checked offline and in the simulator of Forever only.

| Element | Can be changed | Missing | Done |
|---|---|---|---|
| Colored edge | color by the kind or the quality; now the thickness, 0 to 4 | a color of its own where there is no kind | thickness built. The color: next round, if somebody wants it |
| Picture | now how much is cut off, 0 to 20 % | | built |
| Shadow | now its opacity | its size | opacity built; the size is an inner detail |
| Black line of 1 around it | nothing | | left: without it the edge runs into what is behind |
| Skin for Masque | the accent of the active button; now what is cut off the picture | thickness and shadow | both are drawn in the textures. It would need a set of textures for each thickness: a question for the owner |
| Aura buttons of the unit frames | as above, after a `/reload` | at once | the game does not let a button be changed once it shows auras |
| Pictures in the lists of the settings (`bags/lists.lua`) | nothing | | left, they are no icons with an edge |

An icon follows by itself when it is made by `LUIm:CreateIcon`. Whoever gives its picture other coordinates has to paint it again at `IconsChanged`, as the panel with
the buttons of other addons does. Icons on protected buttons are the reason that a change waits for the end of a fight.

## Settings, round 2 (2026-12-24)

By the [rules of order and naming](settings-rounds.md#round-2-rules-of-order-and-naming): "Edge" is now "Thickness of the edge", and the section has "Reset" while something in it was changed. The page of the auras says where these
settings are. The rest of the page "General" belongs to batch 4.

## Settings, round 3 (2026-12-24)

Smallest and largest edge, cut and shadow on every size of icon the unit frames can have, a change of the profile, borders that are missing. Offline and in the simulator, not in the game.

- With an edge of 4, an icon of 8 had no picture left. An icon that can be smaller than 16 now tells its size with `LUIm.SetIconSize(icon, size)`, and its edge takes at most a quarter on each side. The icon of the
  cast bar and the totems do.
- With a thickness of 0 the color of the quality or the kind cannot be seen. That is what 0 means; the description says it now.
- The largest cut (20 %) and no shadow look as they should; the black line stays.
- Aura buttons are made once with the thickness of that moment and are scaled with their container: they need a `/reload`, as the page says.

To check in the game: totems and the icon of the cast bar at 10 with an edge of 4.
