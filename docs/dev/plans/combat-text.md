# Plan: scrolling combat text

**Status (2026-12-22): dropped by the owner. Do not build it.** Only the player's own damage may be shown, and the one way to do that keeps the
damage meters empty, which the owner does not want. The findings stay here so that nobody has to look for them again; it is worth another
look if the game gives addons a source for the player's own hits.

## Goal

The damage the player does scrolls in one place, as with the owner's Parrot in Retail 9.0.

## The model: Parrot in Retail 9.0

| Area | Values |
|---|---|
| Damage done | 529 right of the middle, 79 above; 160 high; straight up; hits, criticals the same size |
| Damage taken | 424 left of the middle, 82 below; 150 high; static, downwards |
| Messages | 759 left, 258 above; experience, currencies, skill gains; nearly everything else is off |
| Text | Prototype 14, outline, amounts shortened |
| Hidden | names of spells and of units, white hits and damage over time |

In Forever (Parrot3) both areas are 260 high, at -418 / -32 and 552 / -28, and scroll down.

## Two ways

From the API documentation in the interface code of the game (the same in Retail and Forever) and the code of the addon MidnightBattleText 1.6.1
(CurseForge, for both clients, "all rights reserved": read, copy nothing). Nothing was tried in the game. `COMBAT_LOG_EVENT_UNFILTERED` is closed for
addons.

| | `UNIT_COMBAT` | Damage meter (`C_DamageMeter`) |
|---|---|---|
| Only the player's damage | no, everybody's on that unit | yes |
| Icon and name of the spell | no | yes |
| Critical hits, misses, school | yes | no |
| Which enemy was hit | yes | no |
| Damage taken and heals on the player | yes | not needed |
| Damage meters | keep working | **stay empty, also the one of the game and Details** |

How the second way works: the amounts are secret, so an addon cannot calculate what was added since the last look. MidnightBattleText therefore
reads the player's damage by spell at `DAMAGE_METER_COMBAT_SESSION_UPDATED`, shows it, and at once clears the meter with
`C_DamageMeter.ResetAllCombatSessions()`, at most every 0.15 s. What is in the meter is then always the newest damage. Hits of one spell within
that time become one number. Damage taken comes from `UNIT_COMBAT` on the player. It has a switch between text and meter.

This is a workaround (rule 6): it empties data that other addons and the game use, and the owner said no.

## What is left

The game's own numbers above the enemies count only the player's damage and leave the meter alone, but do not scroll in one place. They are
settings (CVars), off in the owner's Forever. LUIm does not turn them on or off. Since 2026-12-23 it can change their font, size, gravity and duration, see
[extras.md](extras.md).
