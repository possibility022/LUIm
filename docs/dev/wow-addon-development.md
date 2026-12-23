# WoW addon development reference (Retail 12.x + WoW: Forever)

Research notes, collected 2026-12-13 while working on LUI Exte and taken over from there. Most facts come from [Warcraft Wiki](https://warcraft.wiki.gg), a
community wiki; the rest are noted where they appear. The API keeps changing patch by patch, so check anything critical in the
live client (`/dump ...`) or in Blizzard's own UI source before relying on it.

## 1. Target clients

| | Retail (Midnight) | WoW: Forever |
|---|---|---|
| Interface number | `120107` (12.1.7) | `16001` |
| Client version (`GetBuildInfo()`) | `12.1.7.x` | `1.60.1.x` (live build `71139` reported 2026-11-25) |
| `WOW_PROJECT_ID` | `WOW_PROJECT_MAINLINE` = 1 | `WOW_PROJECT_CAMELOT` = 18 (early beta builds reported 1) |
| TOC game type / family | `standard` / `mainline` | `forever` (alias `camelot`) / `mainline` |
| Per-client TOC suffix | `_Standard.toc`, `_Mainline.toc` | `_Forever.toc` / `_Camelot.toc`, `_Mainline.toc` |
| Install folder | `World of Warcraft/_retail_/Interface/AddOns` | `World of Warcraft/_forever_/Interface/AddOns` |
| PTR / beta interface | Test `120200` (12.2.0), Beta `120001` | `16001` |

**What Forever is.** It launched 2026-11-04 with a level-60 cap and vanilla-era gameplay. It runs on the **Mainline
(Midnight) client**, not Classic Era, and has most of the 12.1.5 API and the same Midnight addon restrictions (secret values,
combat-log lockdown). Classic Era addons (`115xx`) don't load. It includes the built-in Damage Meter, Cooldown Manager and
Edit Mode, but leaves out some Retail-only native addons, among them Housing and the Encounter Journal.

**How LUIm detects the client** (`core/init.lua`): `IsForever` = `GetBuildInfo()` matches `^1%.60%.`; `IsRetail` =
`WOW_PROJECT_ID == WOW_PROJECT_MAINLINE and not IsForever`. The version-prefix check also works on early Forever builds that
reported project ID 1. For feature differences probe for the feature itself (`type(C_Foo.Bar) == "function"`).

**Forever gotchas reported by the community** (not verified here):
- Character and realm keys differ (regional names with surnames). Use AceDB `db.keys.char` / `db.keys.realm` instead of
  `GetRealmName()`.
- Several legacy globals (`GetSpellInfo`, `GetItemInfo`, old talent APIs) were missing on beta. Use the `C_Spell` and `C_Item` equivalents.
- Restricted code of secure headers (`initialConfigFunction`, `_onenter` and the like) does not work, as LUI Exte found out. Unit
  frames of groups are therefore made in advance and set up from normal code, see `modules/unitframes/groups.lua`.
- `UnitHealPredictionCalculator:EvaluateCurrentHealthPercent` is missing (build 70707), so oUF's `colorSmooth` for health fails. Use
  `UnitHealthPercent(unit, true, curve)`.
- Combat-log events are restricted, as on Retail.
- Avoid `ChatFrame_OpenChat` / `ChatEdit_ActivateChat` from tainted code, and don't set secure attributes on Blizzard unit frames.

Sources: [TOC format](https://warcraft.wiki.gg/wiki/TOC_format),
[WOW_PROJECT_ID](https://warcraft.wiki.gg/wiki/WOW_PROJECT_ID),
[Template:API_LatestInterface](https://warcraft.wiki.gg/wiki/Template:API_LatestInterface),
[wowforeverguides.com: developer guide](https://wowforeverguides.com/addons/developers) (community),
[kami-labs.fr: Forever addons](https://kami-labs.fr/en/addons-wow-forever/) (community),
[tobarisu1/wow_forever_addons](https://github.com/tobarisu1/wow_forever_addons) (example addons + install scripts),
[Questie_Forever.toc](https://github.com/Questie/Questie/blob/master/Questie_Forever.toc) (real-world example).

## 2. TOC format essentials

- The file name must match the folder name. Files load top to bottom. List only `.lua`/`.xml` files. Lines are cut at 1024 chars.
  A new or renamed TOC needs a client restart; a changed Lua file only needs `/reload`.
- `## Interface: 120107, 16001` takes a comma list (since 10.2.7). The wiki prefers this, plus inline directives, to
  separate per-client TOC files. If the number doesn't match the client, the addon is marked out of date.
  In-game: `/dump select(4, GetBuildInfo())`.
- Common directives: `Title`, `Notes` (both localizable, e.g. `Title-deDE`), `Author`, `Version`, `IconTexture`/`IconAtlas`,
  `Category`, `Group`, `SavedVariables` (account), `SavedVariablesPerCharacter`, `Dependencies`, `OptionalDeps`,
  `LoadOnDemand`, `LoadWith`, `LoadManagers`, `DefaultState`, `X-*` (custom metadata, read with `C_AddOns.GetAddOnMetadata`).
- Addon compartment (minimap addon menu, Midnight and Forever): `AddonCompartmentFunc`, `...OnEnter`, `...OnLeave`, each
  naming a global function.
- `AllowLoadGameType` / `ExcludeLoadGameType`, as a directive or inline per file:
  `file.lua [AllowLoadGameType standard]`. Game types: `standard, forever, camelot, mists, cata, wrath, tbc, vanilla, …`.
  Families: `mainline`, `classic`. Warning: if none of the listed values is recognized, the condition passes.
- Path variables in file lines: `[Family]`, `[Game]`, `[TextLocale]`. Patch 12.1.7 stopped variables working in
  *directive* lines; 12.2.0 PTR brings them back.
- `[Bootstrap]` (12.1.0+) lets a file of a load-on-demand addon load at startup.
- Saved variables can't store secret values: a secret is written as `nil`.

## 3. Midnight addon restrictions: secret values

This is the biggest change in 12.0. It applies to both Retail and Forever.

- A **secret value** wraps a value that tainted (addon) code may receive, store and pass on, but not inspect. Untainted
  Blizzard code sees a normal value.
- **Not allowed on secrets (immediate Lua error):** arithmetic, comparisons, `#`, indexing, using one as a table key, calling one.
  **Allowed:** storing it, passing it to functions, `..` concatenation, `string.format/concat/join`, `type()`, and an
  `if x then` truthiness test. `tonumber(secretString)` is not allowed.
- Checks: `issecretvalue(v)`, `canaccessvalue(v)`, `issecrettable(t)`, `canaccesstable(t)`, `hasanysecretvalues(...)`.
- Common sources: `UnitHealth`/`UnitPower` in combat, `UnitHealthMax`/`UnitPowerMax` for non-player units, unit names and
  identity in combat (`UnitName`, `UnitClass`, `UnitGroupRolesAssigned`, … in 12.1), aura data, cooldowns, cast info, and chat
  in instances. APIs are flagged `SecretWhenInCombat`, `SecretWhenUnitAuraRestricted`, `SecretWhenCooldownsRestricted`, etc.
- **Widgets that accept secrets:** `StatusBar:SetValue`/`SetMinMaxValues`, `FontString:SetText`, `Region:SetAlphaFromBoolean`,
  `SetVertexColorFromBoolean`, `Cooldown:SetCooldownFromDurationObject`, `StatusBar:SetTimerDuration`. `Texture:SetTexture`
  rejects secret strings. Passing a secret gives that *aspect* of the object secret state, after which its getters return secrets too.
  Anchoring to a frame with secret position spreads to the frames anchored to it (`IsAnchoringSecret()`).
- **Curves and durations** are how addons display secret data without reading it: `C_CurveUtil.CreateCurve/CreateColorCurve`
  (e.g. health colour from `UnitHealthPercent(unit, curve)`), `C_DurationUtil.CreateDuration`, `C_Spell.GetSpellCooldownDuration`,
  `C_UnitAuras.GetAuraDuration`, `UnitCastingDuration`.
- **Restriction state:** `C_RestrictedActions.IsAddOnRestrictionActive(type)` (Combat, Encounter, ChallengeMode, PvPMatch,
  Map) and the event `ADDON_RESTRICTION_STATE_CHANGED`. `C_Secrets.Should*BeSecret` predicts what will be secret.
- **Testing without a raid:** CVars such as `secretCombatRestrictionsForced`, `secretEncounterRestrictionsForced`, and
  `addonCombatRestrictionsForced` force the restrictions on (not saved).
- `COMBAT_LOG_EVENT(_UNFILTERED)` can't be registered by addons any more.

Sources: [Secret Values](https://warcraft.wiki.gg/wiki/Secret_Values),
[Patch 12.0.0 API changes](https://warcraft.wiki.gg/wiki/Patch_12.0.0/API_changes) +
[notes](https://warcraft.wiki.gg/wiki/Patch_12.0.0/API_changes/notes),
[Planned API changes](https://warcraft.wiki.gg/wiki/Patch_12.0.0/Planned_API_changes),
[Blizzard: Combat philosophy and addon disarmament in Midnight](https://news.blizzard.com/en-us/article/24246290/combat-philosophy-and-addon-disarmament-in-midnight).

## 4. Auras in 12.1+ (AuraContainer)

- 12.1.0 added native frame types `AuraContainer` and `AuraButton` (`CreateFrame("AuraContainer", ...)`). Aura data is
  fully secret in combat, encounters, M+ and PvP. Private auras are invisible. `UNIT_AURA` payloads are secret, and
  index/slot/instance-ID APIs error while auras are secret.
- Addons configure the container instead of building buttons: `SetUnit`, `AddAuraGroup(key, filter, options)`,
  `AddAuraSlot`, `AddItemEnchantment`, `SetAuraGroupLayout`, `SetAuraGroupEnabled` (12.1.5). Options include `maxFrameCount`,
  `sortMethod`, `sortDirection`, `initializeFrame`, `templateNames`.
- AuraButtons have forbidden aspects: no script handlers, mixin hooks, event registration or reparenting. Style them through
  `SetAuraBorder`, `SetDurationText`, `SetApplicationCount`, `SetIcon`, pandemic animations and so on.
- Filters: `HELPFUL`, `HARMFUL`, `PLAYER`, `RAID` (debuffs the player can dispel), `DISPELLABLE` (whoever can), `IMPORTANT`; `!` negates (`!PLAYER`).
- `SecureAuraHeaderTemplate` was removed from Mainline.
- Other 12.1.x changes worth knowing: `Frame:SetOnUpdateMode`, `CreateFrameWithOptions`, the native pixel rounding
  `SetRoundLayoutToNearestPixel`, the new Lua helpers (`math.clamp/round/lerp`, `string.startswith/contains`,
  `table.contains/keys`), the `C_Intl` string APIs, and `Cooldown:SetCooldown` being blocked on protected cooldown frames
  from tainted code. `UIParentLoadAddOn` became `LoadAddOnWithErrorHandling`; `getglobal`/`setglobal` are deprecated.

Sources: [Patch 12.1.0 API changes](https://warcraft.wiki.gg/wiki/Patch_12.1.0/API_changes),
[Patch 12.1.5 notes](https://warcraft.wiki.gg/wiki/Patch_12.1.5/API_changes/notes),
[Patch 12.1.7 API changes](https://warcraft.wiki.gg/wiki/Patch_12.1.7/API_changes),
[Patch 12.2.0 API changes](https://warcraft.wiki.gg/wiki/Patch_12.2.0/API_changes) (PTR; next patch to prepare for).

## 5. Taint and protected frames

- Execution starts secure and becomes **tainted** when it reads addon code or data. Taint lasts until reload. Protected
  functions called from tainted code fail with "Interface action failed because of an AddOn" / `ADDON_ACTION_BLOCKED`.
- Protected frames (secure templates, action buttons, unit buttons, group headers) can't be shown, hidden, moved or resized in
  combat. Create them and set attributes out of combat; check `InCombatLockdown()`, or queue the work for
  `PLAYER_REGEN_ENABLED` (`LUIm:RunOutOfCombat`).
- Use `hooksecurefunc(tbl, "Name", fn)` and `frame:HookScript(...)` for post-hooks that don't taint. Never replace Blizzard
  functions or write fields on Blizzard tables that secure code reads later. That is the usual cause of "taint spreading".
- `/console taintLog 1` (or `2`) and then `/reload` writes `Logs/taint.log`, which is useful when chasing blocked actions in the client.

Sources: [Secure Execution and Tainting](https://warcraft.wiki.gg/wiki/Secure_Execution_and_Tainting),
[Protected functions](https://warcraft.wiki.gg/wiki/Category:World_of_Warcraft_API/Protected_Functions),
[SecureTemplates](https://warcraft.wiki.gg/wiki/SecureTemplates),
[SecureHandlers](https://warcraft.wiki.gg/wiki/SecureHandlers).

## 6. Lua environment

- Lua 5.1 with WoW changes: no `goto`, no `//`, no native bitwise operators (use the `bit` library), no `_ENV`, no `io`/`os`,
  no `require`/`dofile`/`loadfile` in the client. Each addon file gets `local addonName, ns = ...`.
- Extra globals and string helpers: `strsplit`, `strtrim`, `wipe`, `tinsert`, `format`, `Mixin`, `CreateFromMixins`, and more.
  See [Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions).

## 7. Reference hubs

| What | Link |
|---|---|
| Global API index | https://warcraft.wiki.gg/wiki/World_of_Warcraft_API |
| Widget (frame) API | https://warcraft.wiki.gg/wiki/Widget_API |
| Events | https://warcraft.wiki.gg/wiki/Events |
| CVars | https://warcraft.wiki.gg/wiki/Console_variables |
| FrameXML helper functions | https://warcraft.wiki.gg/wiki/FrameXML_functions |
| XML schema | https://warcraft.wiki.gg/wiki/XML |
| API changes per patch | https://warcraft.wiki.gg/wiki/API_change_summaries |
| Saved variables | https://warcraft.wiki.gg/wiki/Saving_variables_between_game_sessions |
| AddOn namespace | https://warcraft.wiki.gg/wiki/Using_the_AddOn_namespace |
| Escape sequences (colours, textures in text) | https://warcraft.wiki.gg/wiki/UI_escape_sequences |
| C_Secrets / C_RestrictedActions | https://warcraft.wiki.gg/wiki/Category:API_systems/SecretUtil, https://warcraft.wiki.gg/wiki/Category:API_systems/RestrictedActions |

## 8. Source code, tools and libraries

These are well-known community resources. They weren't re-checked for this document, so confirm they're current before you rely on them.

| What | Link | Notes |
|---|---|---|
| Blizzard UI source mirror | https://github.com/Gethe/wow-ui-source | Branches per flavour (`live`, `ptr`, …). The best way to see how Blizzard frames, mixins and API docs (`Blizzard_APIDocumentationGenerated`) actually look. Forever builds are mirrored too. |
| FrameXML browser | https://www.townlong-yak.com/framexml/live | Browse and diff Blizzard UI code between builds. |
| VS Code / LuaLS annotations | https://github.com/Ketho/vscode-wow-api | Type definitions for the WoW API. LUIm uses `---@class` annotations. |
| Ace3 | https://github.com/WoWUIDev/Ace3 · docs: https://www.wowace.com/projects/ace3/pages/api | Of its libraries LUIm uses only AceDB. |
| oUF | https://github.com/oUF-wow/oUF | Unit-frame framework, used for the unit frames. |
| LibSharedMedia-3.0 | https://www.wowace.com/projects/libsharedmedia-3-0 | Fonts, textures, borders. |
| BigWigs packager | https://github.com/BigWigsMods/packager | Reads `.pkgmeta`, fetches `externals` into `libs/`, builds and uploads releases to CurseForge, Wago and WoWInterface. |
| BugGrabber / BugSack | https://www.curseforge.com/wow/addons/bug-grabber | In-game error capture. |
| WoWUIDev Discord | linked from https://warcraft.wiki.gg | Where Blizzard UI engineers post API change announcements. |

## 9. Working without a game client

- The repository has no in-game test harness. `tests/*.lua` run under plain Lua 5.1 with fixtures; see `AGENTS.md`.
- `libs/` isn't committed. `tools/libs.ps1` downloads them from the addresses in `.pkgmeta`, or copies them from
  an installed addon. The packager fetches them too (e.g. run the BigWigs packager locally with `-d -z` to skip upload and zip).
- `tools/preview.ps1` loads the addon in a simulator, for Lua errors and screenshots of both clients.
- Things that only the client can verify: real taint and blocked actions, secret-value behaviour in combat or instances,
  layout and visuals, and Forever-specific frames. Say so when handing work back.
