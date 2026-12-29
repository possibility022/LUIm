# Plan: the unit frames look as they did in LUI

**Status (2026-12-23): written, not confirmed in the game.** What was built is at the end. The license, the files of LUI and the textures of the single
parts were decided anew on 2026-12-24: [unitframes-lui.md](unitframes-lui.md).

**Seen:** the unit frames of LUIm still do not look exactly as the owner had them in the original LUI.

**Wanted:** the same look as in the owner's LUI. Find out how it looked exactly.

## The reference

A screenshot of the owner's game with the original LUI in Forever: `Screenshots/WoWScrnShot_112926_160038.jpg` in the folder of the
client (3440 x 1440). It shows the player and the pet. Never commit it: it has names and whispers on it.

Seen on it:

- Flat bars without a gradient. The health bar is a very dark grey.
- A thin black line around each frame and between health and power. Hardly any soft shadow around them.
- The power bar is a strip of about a quarter of the height, in the color of the resource or of the class.
- Numbers in Prototype, white with a dark outline: health large at the right, power smaller at the left in its color, both lying over the
  line between the bars. The name of the pet lies over the lower edge of its frame.

The settings behind it are in the saved variables of LUI, namespace `Unitframes`, profile `Foreverv1`.

**Notes from reading the code, not checked against a picture of LUIm:**

- The layouts of LUIm were made from the defaults of LUI and from the owner's LUI on Retail 9.0, not from the profile in Forever
  (see [project-context.md](../project-context.md)). That may well be the difference.

**Decided by the owner (2026-12-23):** only the look comes from the owner's LUI in Forever (the profile `Foreverv1` named above): the
textures of the bars, the lines around them, the shadows and things like that. The layout stays as it is now: do not change places or the
arrangement of "Compact". The owner makes no screenshot of LUIm for now.

The owner still has these settings and says to take them from there: `SavedVariables/LUI.lua` of the account in the client of Forever.
"Textures" means how they look; for files of LUI see below.

## Where the files of the owner's look come from

Looked up on 2026-12-23 on the owner's computer and in the history of `FireSiku/LUI` on GitHub.

| Used in the profile `Foreverv1` | File | Comes from |
|---|---|---|
| Bars, `Flat` | `SharedMedia/statusbar/Flat.tga` | the addon SharedMedia (by Elkano), not LUI; it has no license file |
| Some bars, `LUI_Minimalist` | `LUI/media/statusbars/Minimalist.tga` | LUI |
| Shadow around the frames, `glow` (default) | `LUI/media/borders/glow.tga` | LUI |
| Font, Prototype (default) | `LUI/media/fonts` | already in LUIm, with its own terms |

- `Flat` is one single gray (143 of 255) on 32 x 32 points. There is nothing in it to copy. It darkens every color to 56 %.
- `LUIm Flat` (`tools/textures.lua`) has the same brightness on average, but a gradient and a grain, which `Flat` has not. That is one
  visible difference.
- `glow.tga`, `Minimalist.tga` and the gradient are in the history of LUI since its first commit there (2012-09-06, "3.7.2"), which
  already has the text of the GPL v3. Until 2024-01-29 they lay under `media/textures/`. Nobody is named as their author, and what was
  before 2012 is not in Git. No other license was found, and no proof of who drew them either.
- SharedMedia has a `Minimalist.tga` too, with other content.

## The flat bar, and addons that LUIm requires

**Decided by the owner (2026-12-23):** the flat texture becomes one even color, like `Flat`. If it comes from a shared package of media,
LUIm may simply require that addon.

Looked up on 2026-12-23:

- In the TOC: `## Dependencies: SharedMedia`. The game then does not load LUIm without that addon (`## OptionalDeps` only sets the order).
- In `.pkgmeta`: `required-dependencies:` with `- sharedmedia`. The wiki of the BigWigs packager says it shows on CurseForge. That the apps
  then install the addon by themselves is common, but no page read for this says so. Nothing was found about Wago and WoWInterface.
- SharedMedia on CurseForge: by Elkano, **All Rights Reserved**, made for Retail and Forever, updated in October 2026. So its files may not
  be copied into LUIm; requiring the addon is the only way to use them.
- `LibSharedMedia-3.0`, which LUIm carries already, is only the library through which addons share media. It has no `Flat`.

**Decided by the owner (2026-12-23), after first deciding the opposite:** LUIm **requires SharedMedia**, and its bars use `Flat` of it
where the owner's profile does. Nothing of SharedMedia is copied into LUIm.

- `LUIm.toc`: `## Dependencies: SharedMedia`. `.pkgmeta`: `required-dependencies:` with `- sharedmedia`.
- Get the texture through LibSharedMedia by its name, `Flat`. `AGENTS.md`, `README.md` and the tests have to know about the required addon.
- WowUp installs required dependencies by itself, as its source says (`addon.service.ts`, `installDependencies`). Whether it learns them
  from CurseForge was not verified. No page was found that says the CurseForge app does the same; test both with the first release,
  see [publishing.md](publishing.md).

## Copying textures or fonts of LUI

The owner asked whether files of LUI may be copied and changed so little that nobody sees it, so that LUIm has the rights to them.

- No. A small change gives no rights: the changed file stays the work of its author.
- The README of LUI names the GNU GPL v3. That allows copying and changing, but then those files and most likely LUIm with them have to be
  passed on under the GPL, with the names of the authors and the changes marked. The license of LUIm is still to be chosen.
- The GPL of LUI does not give rights to what others made: several of its fonts are commercial ones, and where its textures come from is
  not documented.

**Proposed by the agent, not yet approved:** copy nothing and draw what is missing with `tools/textures.lua`, as decided on 2026-12-22.
Flat bars and thin lines need no file of LUI. This is no legal advice.

## As it was built

What was different, measured on the reference and on pictures of the simulator:

| | LUI of the owner | "Compact" before | Now |
|---|---|---|---|
| Bars | one even gray | gradient and grain over both bars | `Flat` of SharedMedia |
| Between health and power | black line, 2 wide | nothing | the same line |
| Cast bar | gradient (the default of LUI) | flat | gradient |
| Around the frame | black line of 1, then a shadow that ends after 4 | the same | unchanged |
| Colors, font, outlines | | the same | unchanged |

- Flat bars are the default, so the layout "LUI" has them too. It had the line already.
- **No frame changed its size or place.** In "Compact" the line takes its 2 from the health (28 instead of 30), so player and target are still 40 high and the power
  lies where it did.
- **Profiles that exist** are changed once, when they are used (`UnitFrames:UpdateProfile()`, `flat` in the profile): textures only where the old ones of "Compact" are
  still set, also in the own style of a unit; the line only where the bars still touch. A profile with another layout has the new default, unless another texture
  was chosen. One thing cannot be told apart: who chose exactly the old default has nothing saved about it and gets the new one.
- Should SharedMedia lack `Flat` one day, `LUIm Flat` stands in (`core/media.lua`). It is drawn anew as one even gray. "LUIm Flat Lower" is gone.
- The health bar in the tooltip of a character uses `LUIm Flat` and is even now, too.
- `tools/deploy.ps1` stops before changing anything if a client lacks a required addon. `tools/preview.ps1` gives the simulator an empty addon with that name.
- The points of a class (combo points and the like) have the texture of the health. In LUI they kept the gradient. LUIm has one texture for both. (Changed
  on 2026-12-24: they have the gradient.)

To check in the game:

- LUIm loads at all, and is not marked with a missing dependency in the list of addons.
- Player, target, pet and party beside the old screenshot: flat bars, the thin line, the shadow. Numbers are easy to read on them.
- Each character once, because the profiles are changed when they are used.
- The cast bar: is the gradient wanted there?

## Settings, round 1 (2026-12-23)

The first of the [three rounds](settings-rounds.md): what a player sees and cannot change, compared with the old LUI. Everything new is off or has the value it always
had. Checked offline and in the simulator of Forever; the one of Retail stops while it makes the raid frames, with and without this. Icons: [icons.md](icons.md).

| Element | Could be changed | Was missing | Done |
|---|---|---|---|
| Bars | size, place, color, texture, dark on bright | filling from the right; the three colors of "Health Left" | next round |
| Texts | what, size, place, color, outline, longest width | percentages without a fraction | built, for the text "Percent". Shadow of the texts: next round |
| Cast bar: icon | size, distance | the side | built |
| Cast bar: time | size, color, place | the whole time ("1.5 / 3.0"), which LUI had | built; the game writes it |
| Cast bar: interrupted or failed | nothing | color, how long it stays | built |
| Cast bar: cannot be interrupted | color on top, text, border, hidden | a color for the filled part only, as in LUI | the color on top can cover the bar already; the rest next round |
| Cast bar: outline of each text | nothing | | the style of the unit has it |
| Auras | size, number, rows, place, time, shade, kind, own, dimmed | order, size of the number, what the player can take away | built. Place of number and time: next round |
| Auras in the raid | debuffs | buffs | the own ones built, off at first |
| Order in party and raid | nothing | by role, by name | built, with what the header of the game offers |
| Raid and other groups: target | nothing | a mark, which LUI had for the raid | built for party, raid, bosses and arena |
| Raid: aggro | nothing | the border that party and others have | built |
| Raid: scale | nothing | | left: width and height do the same, and the groups share a space |
| Small units (targets, pets): aggro | nothing | LUI had it | next round, if somebody wants it |
| Totems | size, space | place | built |
| Second resource | height, inside or below | place | built, for the one below |
| Alternative power | height | width, place | built |
| Portrait | kind, opacity | side of a picture | built. Size and free place: next round |
| Lines between frames | on or off | color, thickness | next round |
| Icons | size, place | resurrection, summon, phase | next round; oUF has the elements |
| Tooltip | nothing | off in a fight | belongs to the tooltip, which can hide units in combat |
| Opacity out of range | party, raid, main tanks | target, focus, bosses | the game tells it for the group only |
| Combat feedback | | | not wanted by the owner |

How it works, where it is not obvious:

- The mark of the target is a second border, 2 outside of the one that warns of aggro, so both can be seen. Whether a unit is the target can be a secret, so the mark is
  always there and the game sets its opacity (`SetAlphaFromBoolean`).
- "Only what you can take away" is the filter `RAID` of the game. For debuffs it means those that the player can dispel; that is what the comments in the code of both
  clients say (`AuraUtil.lua`). `RAID_PLAYER_DISPELLABLE` would be what anybody in the raid can take away.
- The header needs `groupingOrder` before `groupBy`, or it fails.
- The whole time of a cast is a second part in the format of the binding of the game. LUIm only touches it once the setting was used.

To check in the game:

- **Cast bar:** the whole time with a normal cast, a channel and a cast that is pushed back; the icon on the right; an interrupted cast with another color, and with 0
  seconds.
- **Auras:** each order; the size of the number after a `/reload`; "Only what you can take away" with a character that can dispel, on the player and in a group.
- **Place of the auras** (2026-12-29, `UnitFrames:SetAuraSide`): "Place" for buffs and debuffs of the target, on each side, with one and with several lines. Both on the same side only keep
  clear of each other's first line: how many auras there are is secret, so more lines can overlap, and "Per row", "Number" or the position have to be changed by hand.
- **Party and raid:** the order by role and by name, also when somebody joins or leaves in a fight; the mark on the target in and out of a fight, together with the
  aggro border; the own buffs in the raid.
- **Totems** can still be taken away with the right button after they were moved. The second resource with a druid, the alternative power in a quest that has one.
- **Icons** (page "General"): the edge, the cut and the shadow in the bags, at the cast bar and in the list of quests at once; at the auras after a `/reload`; what is cut
  off also on the action bars with Masque. Using items from the bags after such a change, with `/console taintLog 1`.

## Settings, round 2 (2026-12-24)

By the [rules of order and naming](settings-rounds.md#round-2-rules-of-order-and-naming). Every setting is still there, under the same saved key and with the same default; `tests/unitframes.lua` checks that each has
exactly one row. Not tried in the game.

| Page | Before | Now |
|---|---|---|
| All tabs of a unit | everything open, the page "Texts" of the player with 13 sections | rare and repeated sections are folded, with "off" behind the title of what is off |
| All pages | "Show all frames" on the first page and on each tab "Frame" | on the first page, and as "Show Preview" at the lower edge of the window on every page and tab |
| All sections | only the style or a whole unit could be reset, to the defaults | each section has "Reset" while something in it was changed; all of them go to the installed layout |
| Style | textures among other settings of the bars | "Textures of the bars" and "Bars"; the own style of a unit is hidden while it is not used |
| Frame | "General" with everything | "General", "Arrangement" (direction, order, spacing, rows of the groups), "Position", "Visibility" (out of range, outside of fights), "Colored borders" (aggro, your target), "Portrait" |
| Bars | alternative power was on the tab "Frame" | it is here |
| Texts | numbers of the raid groups were on the tab "Frame"; "Size" | they are here; "Font size"; what is shown comes before how it looks |
| Cast bar | one long section | "Border and background" and "Latency" by themselves; "Show them" is "Enabled" |
| Auras | one section with up to 23 settings for each kind | what is shown, "Look of ...", "Position of ..."; the last two only while the auras are on |
| Icons | totems were on the tab "Frame" | they are here |
| Names | "Own width", "Thickness of the border", "Top Left", "Newest First" | "Width", "Thickness", "Top left", "Newest first" |
| Ranges | position ±1500 and ±1000; inside of a frame ±100 to ±300 | ±2500 and ±1500 as everywhere; ±300. A cast bar at its frame keeps ±1500 |

To check in the game: a folded section opens and closes with a click on its whole title line, and "Reset" in that line works by itself; "Show Preview" on another tab, also when a fight ends it; "Reset" of a
position while the preview is on, and with the layout "Compact"; a setting found with the search opens its section with "Open".

## Settings, round 3 (2026-12-24)

Does it hold with values nobody planned for? Tried offline: every setting of every unit with its smallest and its largest value, all of them at once with every switch on and off, a border of 50 around the
smallest frames, long names, stacks in every direction, both layouts, a change of the profile (also while the module is off), and the same sweep in the simulator. `tests/unitframes.lua`, "Values
nobody planned for", keeps doing most of it. Four pictures of the simulator were looked at. **Not tried in the game.** No key, default or range has changed.

| What was tried | What was wrong | Now |
|---|---|---|
| Thick border on a small frame | its corners lay on each other, the sides had a negative height | not thicker than the space around the frame and half of the frame |
| Mark of your target with a thick border | it covered the bars | stays outside of the frame |
| Cast bar with a border of 5 to 20 | the border lay on the empty part of the bar | grows outwards |
| Name on a cast bar after name or time were moved, or on a short bar | ran through the time or out of the bar; as a sliver of a letter where there was no room | ends before a time that is behind it on the same line, and inside of the bar; hidden when not even a letter fits |
| Icon of a cast bar, totems, 8 to 16 large with an edge of 4 | nothing or nearly nothing of the picture | see [icons](icons.md) |
| Text of the power while its bar is off | "Also when empty" and "Also when full" did nothing, or the text stayed hidden | works without the bar |
| Alternative power with the second resource "inside" and the power bar off | both in the same place | one below the other |
| Class resource on a narrow frame with much space | points with a negative width | the space gives way first, a point is at least 2 wide |
| "Narrow frames in large raids" with one or two groups per row | frames of 20 in a row wider than the space it was meant to share | as many groups in a row as leave 20 of a frame, further ones in more rows; the switch is disabled where it can do nothing, as with 8 groups per row |
| Narrow raid frames with a bar of its own width, or with auras | bars and auras lay on the next frame | the bar gets narrower too, the auras take another line |
| Lines of the targets of bosses and arena, when both have another scale | ended beside the frame | end at the frame |
| "Tied to" | the frame jumped, often off the screen | it stays where it is |
| Tied to a unit that is turned off | went to the edge of the screen | keeps its place, and follows the settings of the other one. Bosses and arena make room for action bars then, as if they were not tied |
| "Place on the screen" | the old distance led off the screen | the frame with its cast bar, or a cast bar with a place of its own, is moved back to it |
| "Copy from" with a cast bar on the screen | the cast bars of player and target lay on each other, that of the focus could be off the screen | the cast bar stays where it is, also with another scale |
| Level alone as the text of the name | its color did nothing | it has it |
| "Kind after the level", "Level by difficulty" without a level in the text | did nothing | disabled |
| Another profile, then a new aura; another profile while the module is off | look of the old profile, or an error | the settings are asked for each time |
| A profile from a text, tied to a unit this version does not know | an error on the page | counts as the screen |
| Border "None", or of an addon that is gone | the first asked for a file without a name, the second had no border any more | no border; the usual one |

Looked at and left:

- **Other fonts** were set but not seen: the pictures of the simulator look the same with each. The places do not depend on the font, so only how it looks is open.
- A long name without a width of its own runs over its neighbors. The width is a setting of every text, and a name can be secret, so it cannot be measured.
- The numbers on auras are scaled with the icon, so they are small in the raid. Changing that would change the default look.
- "Shielded" can lie on a long name of a spell. Both can be moved, or the text turned off.
- Totems do not follow the class resource when that is moved. They have a place of their own.
- Another look of the auras needs a `/reload`, as before.

To check in the game:

- "Tied to" and "Place on the screen" with target, focus, party and raid: nothing jumps and nothing is off the screen. Turn off the unit another one is tied to, and on again.
- A raid of more than 25, or the preview: narrow frames with one, two and five groups per row, with debuffs.
- The power bar off, its text with "Also when full" off: the text comes and goes with the power.
- Cast bar with a border of 20, in front of a cast that cannot be interrupted.
- A wide and a narrow font of the game, such as Morpheus and Arial Narrow, on the frames and the cast bar.
- Change the profile, then get a new buff or debuff: its numbers have the size of this profile.

## Review of 2026-12-25

The code was read again, and compared with oUF and with Blizzard's own files for both clients. Every correction has a check in `tests/unitframes.lua` that fails with the old code.
**Not tried in the game.**

| Where | What was wrong | Now |
|---|---|---|
| "Game's cast bar in vehicles" | in a vehicle neither the cast bar of LUIm nor the one of the game was there: oUF turned the element off for the unit "vehicle", and gives the game its cast bar back for "player" only | every frame turns its elements on and off for its own unit |
| Cast bar of the player turned off, then the preview | the game lost its cast bar too, so there was none | it stays |
| The same setting while a creature is possessed | did nothing: `HasPossessBar`, which was asked, does not exist in either client | asks `IsPossessBarVisible` |
| Dragging pets and targets of party, main tanks, bosses and arena, with another scale than 100% | they moved faster or slower than the mouse | they stay under it |
| "Fade outside of fights", module turned off in a fight and on again after it | nothing faded until the end of the next fight | it fades at once |
| Number of the class resource, Demon Hunter with the specialization Devourer | "0" until the bar was full: oUF gives a share of one | a percentage |

Looked at and left: in Retail the action bar of a vehicle has a cast bar of its own in Blizzard's files (`OverlayPlayerCastingBarFrame`), so the game may show one beside that of LUIm while the setting is off.
Only the game can tell.

To check in the game:

- A vehicle or a quest with an action bar of its own, with "Game's cast bar in vehicles" on and off: one cast bar during it, and the one of LUIm after it. The same with mind control.
- Cast bar of the player off, "Show Preview" on and off, then a cast: the game shows it.
- Party at 150%: drag the pets of the party in the preview.
- A Devourer in Retail: the number of the class resource.
