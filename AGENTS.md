# LUIm: instructions for coding agents

**Read [docs/dev/project-context.md](docs/dev/project-context.md) first:** the goal, the owner's decisions and the stages.

LUIm is a complete World of Warcraft UI replacement written in Lua 5.1 (WoW's dialect). One codebase serves two clients:

- **Retail** (Midnight, patch 12.1.x, interface `120107`)
- **WoW: Forever** (client `1.60.x`, interface `16001`). It runs on the Mainline (Midnight) engine with vanilla-era gameplay.

For WoW API background, the secret-values and taint rules, TOC syntax and links, read
[docs/dev/wow-addon-development.md](docs/dev/wow-addon-development.md) before changing anything that touches combat, auras,
unit frames, protected frames or the TOC file.

## Repository layout

| Path | What it is |
|---|---|
| `LUIm.toc` | Manifest and **file load order**. Every new `.lua`/`.xml` file must be added. |
| `.pkgmeta`, `.github/workflows/build.yml` | The package for CurseForge and the build on GitHub: tests on every push; every push to `main` gets the next version as a tag and a release of GitHub with the zip, made by the BigWigs packager. See `docs/dev/plans/publishing.md`. The version is `LUIm.GetVersion()`. |
| `core/init.lua` | The addon's private table, also the global `LUIm`; client flags, texts `L`, `LUIm.Call`, `LUIm.Reload`, `LUIm.PlaySound(name)`, callbacks. |
| `core/text.lua` | Numbers and money as texts: `LUIm.WriteNumber(value)`, `LUIm.WriteMoney(copper, short)`. `LUIm.HasWord(text, word)`: whether a word stands in a text by itself. |
| `core/combat.lua` | `LUIm:RunOutOfCombat(func, ...)` |
| `core/currencies.lua` | The currencies shown on the dock and in the bags: those of the game's backpack and the player's own choice. `LUIm.Currencies.GetShown()`, callback `CurrenciesChanged`, `LUIm.Currencies.CreateSection()` for the settings. |
| `core/database.lua` | AceDB database `LUImDB`, profile changes. |
| `core/sharing.lua` | A profile as a text, and a new profile from one. A text is never trusted: only settings that are known, with possible values, get through (**read its head first**). |
| `core/colors.lua` | Shared colors, accent. |
| `core/media.lua` | Fonts and textures through LibSharedMedia. The addon SharedMedia is **required** (`## Dependencies` in the TOC, `required-dependencies` in `.pkgmeta`): its `Flat` is the texture of the unit frames. Copy nothing of it; tests and simulator run without its files, `LUIm Flat` stands in. |
| `core/style.lua` | The shared look: `LUIm:CreateBackdrop(owner)` (fill and soft shadow), `LUIm:CreateIcon(owner)` with `LUIm:CreateIconEdge(owner)` and `LUIm.SetIconSize(icon, size)` for small ones (their settings: `LUIm:GetIconLook()`, callback `IconsChanged`), `LUIm:CreateBar(parent)`, and `LUIm:CreatePanel(parent, opacity)`, a see-through surface behind something. Also `LUIm.SetFont(text, size, flags, font)` (without `font` the shared one of the page General, which the text then follows; a text of the game gets `LUIm.GetFontName()`), `LUIm:CreateNeonCorners(owner, distance)`, `LUIm:CreateNeonLine(parent)` and `LUIm:CreateNeonSides(owner)` with `LUIm.GetNeonItems()` for a setting that says which lines are seen, `LUIm.SetNeonGlow(texture)`. |
| `core/mover.lua` | `LUIm:CreateMover(owner, get, move)`: the cover a frame is dragged with while it is unlocked. `LUIm.MakeDraggable(handle, get, move)` does the same with a part of the frame or with its whole background, as the windows of LUIm are dragged. `LUIm.KeepOnScreen(point, x, y, width, height)`. |
| `core/mapbuttons.lua` | The buttons other addons put at the minimap: finding them, and `LUIm.ResizeMap(width, height)`, which takes them along. |
| `core/masque.lua` | The look of the icons as a skin for the addon Masque. |
| `core/modules.lua` | The module system. |
| `core/layouts.lua` | The layouts to choose from in the installer, and how one is written to the profile. `LUIm:ResetModule(module)`. |
| `core/rows.lua` | Rows and sections of settings pages with the same names, ranges and steps everywhere, and a link that sets a section back (**read its head** and the rules in `docs/dev/plans/settings-rounds.md` before touching a page): `LUIm.CreateRows`, `LUIm.CreateSection`, `LUIm.GetInstalledSettings(module)`. |
| `core/bridge.lua` | The only link between the toolkit in `ui/` and LUIm. |
| `core/slash.lua`, `core/startup.lua` | `/luim`; what happens at `ADDON_LOADED` and `PLAYER_LOGIN`. |
| `modules/unitframes/` | The unit frames, on oUF (`LUIm.oUF`). `unitframes.lua` has the list of the units and says what the other files are for. |
| `modules/dock/` | The dock: a slim bar with the menu (`modules/menu/`), a clock, switches and progress bars. `dock.lua` draws and moves it, `arrow.lua` draws it as an arrow along the top of the screen instead (`shape`; textures in `media/dock/`), `notices.lua` brings the notices of the game that point at its menu to the dock (**read its head first**: what may be called), `features.lua` says what each switch does, `progress.lua` has the bars for experience, reputation and honor. `info.lua` has the entries with information, `bars.lua` the arrangement and the bars they are on, by default one below the minimap (add an entry with `Dock:AddEntry`; with `native` a click on it goes to a button of the game), `arrange.lua` moves them with the mouse, `panel.lua` has the panels that open from an entry (`Dock:AddPanelEntry`), `people.lua` friends and guild, `buttons.lua` the buttons of other addons, `options.lua` is their page in the settings. The bars are not protected; the buttons that open windows of the game are, in frames of their own. |
| `modules/menu/` | The menu: the game's buttons on the dock, or on a bar of their own that works without the dock. `menu.lua` has the module, the settings and that bar (**read its head first**: the protected buttons belong to a frame of their own), `buttons.lua` says which buttons there are, the one for the buttons of other addons (`modules/dock/buttons.lua`) among them, and hides the menu of the game. |
| `modules/minimap/` | The minimap. `minimap.lua` has the look, the place and the settings (`Map:GetArea()` and the callback `MinimapChanged` for what stands beside it; `Dock:GetClearance` and `DockChanged` are the same for the head of the arrow), `game.lua` takes the map of the game and gives it back, `texts.lua` has the zone and the coordinates. |
| `modules/tooltip/` | The tooltips of the game. `tooltip.lua` has the look, the place and the settings, `unit.lua` the head for characters and creatures. No size of a tooltip is ever read: it can be secret. |
| `modules/chat/` | The look of the chat windows. `chat.lua` has the windows, the panel and the font, `tabs.lua` the tabs and the buttons beside the chat, `box.lua` the box to type into, `prat.lua` says what is left to the addon Prat, `options.lua` has the settings. No message is ever read, and the chat is never opened to type. |
| `modules/damagemeter/` | The look of the game's damage meter. `damagemeter.lua` has the windows with panel, neon line and title, `entries.lua` the entries, `editmode.lua` writes height, space and numbers into a layout of LUIm in the Edit Mode, on a click and with a reload right after it (**read its head first**), `options.lua` has the settings and the picture in the installer. LUIm counts nothing, and nothing else calls a function of the game that changes a setting of the meter: that would taint its tables. |
| `modules/bags/` | The bags. `bags.lua` has the settings, the events and opening and closing, `items.lua` what is in a place, `prices.lua` what it is worth, `groups.lua` groups and orders, `buttons.lua` the buttons, `window.lua` the window, `favorites.lua` the marked items (`Bags.IsFavorite(id)`, callback `FavoritesChanged`), which LUIm never sells, `equipped.lua` the bags that are worn, to change them, `currencies.lua` the line of currencies, `game.lua` follows the bags of the game and turns another addon for bags off at the wish of the player, `lists.lua` makes lists of items for the settings (`Bags.CreateListSection`), `places.lua` shows what `modules/storage/` remembers in the same window, with plain buttons in an area of its own (`Bags:ShowPlace`, `Bags:ShowOwn`, `Bags:Find`), `elsewhere.lua` has the search through all of it (both are loaded after `modules/storage/`), `options.lua` has the pages. **Read the head of `buttons.lua` before touching a button:** one field written to it and using items is blocked. Items, groups and window know nothing of bags, so that they fit a bank or saved items too. |
| `modules/bank/` | The bank, beside the window of the game, or alone where there is no bank of the warband (`Bank.taken`). `bank.lua` has the settings, reads it and follows the window of the game, `window.lua` draws, `places.lua` has the places for bags, buying and tidying, `game.lua` hides the window of the game (**read its head first**: the owner allowed this for clients without a bank of the warband only), `options.lua` has the pages. **Read the head of `bank.lua` first**: which fields of `BankFrame` and `BankPanel` every click on an item reads, and what must never be called. `Bank:ReadBank(kind)` and the callback `BankChanged` are for whoever wants to remember what is in it. `Bank:ComeForward(kind, search)` brings the open bank to the front. `Bank:HasWarbandBank()` is the only place that says whether there is a bank of the warband. |
| `modules/storage/` | "All Items" (first called "What Is Where"): what every character carries and has in the bank. It only reads, and beside any addon for bags. `storage.lua` has the settings, what is saved and the index for the tooltips, `reader.lua` reads the character in play and says when a place is not believed, `tooltip.lua` the numbers, `options.lua` the page. The window of the bags shows it. |
| `modules/vendor/` | The vendor. `vendor.lua` has the settings and the visit, `goods.lua` reads the goods and buys, `automatic.lua` sells junk, repairs and restocks by itself, `window.lua` draws, `game.lua` hides the window of the game (**read its head first**: the owner allowed this for this window only), `options.lua` has the pages. It spends money: whatever waits goes through `Vendor:Later(visit, ...)`, and everything is looked up again right before it happens. |
| `modules/dialogs/` | Talking to characters and their quests, in one window. `dialogs.lua` has the settings and follows the talk (a visit is one page of the game; ask `Dialogs:IsCurrent(visit)` before doing something), `game.lua` decides whether LUIm or the game shows it (**read its head first**: the windows of the game are never hidden, and none of their functions is called), `talk.lua` and `quests.lua` say what is on a page, `window.lua` draws it (the rewards in an area that does not scroll), `keys.lua` has the keys, `options.lua` the page. Nothing is accepted, completed or chosen by itself. |
| `modules/gameframes/` | Small frames of the game. `gameframes.lua` has the settings and the rules for all of them, `timers.lua` the look of the bars for breath, fatigue and feigned death, `eye.lua` the look of the button of the group finder, `places.lua` places for objectives, bars for capturing and rolls for loot (**read its head first**: how a frame is taken out of a container of the game without taint), `buffs.lua` the font of the time below the buffs, `options.lua` the page. What the Edit Mode moves, LUIm does not move. |
| `modules/raidmenu/` | The menu for groups: a handle and what it unfolds. `raidmenu.lua` has the settings, the handle, the place and hides the raid manager of the game (**read its head first**: what the game allows and when), `menu.lua` the secure buttons, the commands and what the player may do, `options.lua` the page. The frame is protected: everything about it goes through `RaidMenu:Update()`, and only a state driver shows it. |
| `modules/actionbars/` | LUIm's own action bars, off by default. `actionbars.lua` has the settings, the bars, paging, keys and puts the bars of the game away (**read its head first**), `look.lua` draws the buttons as the Masque skin of LUIm does, `glow.lua` lights up procs, `leave.lua` has the button to land early or to leave a vehicle, `pet.lua` has the bars of the pet and of stances, `options.lua` the pages. The buttons are those of LibActionButton-1.0. With Bartender4 or Dominos on, nothing is made. |
| `modules/quests/` | The list of quests and achievements. `quests.lua` has the settings, the place and the events (**read its head first**: why it is not the list of the game, and what works in a fight), `data.lua` reads (functions of the client only), `list.lua` draws entries and tabs, scrolls, and has the secure button over the entry under the mouse, `items.lua` the secure buttons for items, `spoken.lua` the play button of the addon Spoken, `game.lua` hides the list of the game and shows it while it has something LUIm does not draw, `options.lua` the page. Another section to draw is an entry in `SECTIONS` in `list.lua` and in `game.lua`. Nothing protected may be tied to the list. |
| `modules/extras/` | Small extras, each off by default and free of cost until then. `extras.lua` has the settings and says what the other files are for: `invite.lua` (by a whispered word), `messages.lua` (error messages, and the only message filter of the chat), `windows.lua` (scale of the windows of the game), `numbers.lua` (font and size of the damage numbers; leaves everything to the addon NiceDamage while that is on), `glow.lua` (how things to use are marked: settings of the game, changed only on a click, in no profile), `options.lua`. A new one is a file with `Extras:AddPart(update)`; it hears of fights with `Extras:WatchFights(func, wanted)`. |
| `installer/` | The installer: `installer.lua` is the window, with the two ways through it, `pages.lua` the first pages and the pictures, `steps.lua` the pages of the modules and the last one, `addons.lua` the page for other addons, `bartender.lua` the space and the arrangements of the bars of Bartender4 for it, `profiles.lua` copies the profile of another addon and switches to it, `xloot.lua` sets up XLoot, `nameplates.lua` KuiNameplates, `chat.lua` sets the size of the chat text, `game.lua` is the page for settings of the game. Opens at the first login and with `/luim install`. |
| `options/` | The settings window, one file per page. It is built when it is first opened. `window.lua` has the button "Show Preview" for modules with `info.preview`. |
| `ui/` | Self-contained UI toolkit, API in `ui/README.md`. **It must not know LUIm, Ace or LibStub** (a test checks this). `/luim ui` opens its gallery. |
| `libs/` | LibStub, CallbackHandler-1.0, AceDB-3.0, LibSharedMedia-3.0, oUF, LibActionButton-1.0. **Not in git**: fetched by the packager or `tools/libs.ps1`, both from `.pkgmeta`. |
| `media/` | Noto Sans (SIL Open Font License), Prototype (free for personal use, only together with `Prototype.txt`), textures and icons, drawn by `luajit tools/textures.lua`: change the formula there, not the files. `media/lui/` has three files of LUI, unchanged, at the wish of the owner although their origin is unclear, see `docs/dev/plans/unitframes-lui.md`: add no other one without asking. |
| `tests/` | Offline tests; `tests/fixtures/addon.lua` loads the whole addon in the order of the TOC, with `ouf.lua` in place of the real oUF. `tests/fixtures/sweep.lua` tries every setting of a page with its extreme values. |
| `tools/` | `libs.ps1`, `deploy.ps1`, `preview.ps1`, for Windows and Linux. `sim/Dockerfile` is the simulator for the preview. Paths of the computer are in `tools/local.psd1` (ignored by git, optional except for `deploy.ps1`). |
| `reference/wtf/` | The owner's settings of the old LUI and other addons, from Forever (2026) and Retail 9.0 (2020). **Not in git** and may be missing. Read only; start with its `README.md`. |

Modules go into `modules/<name>/`, listed in the TOC between the core and the installer.

## Module pattern

```lua
---@class LUIm
local LUIm = select(2, ...)
local L = LUIm.L

local module = LUIm:NewModule("Minimap", {             -- the name is a key in the saved settings and never changes
	title = L["Minimap"], desc = L["A square minimap."],
	defaults = {profile = {size = 200}},               -- AceDB defaults of the module's own namespace
	options = function(self)                           -- optional: sections of its settings page, see ui/README.md
		local rows = LUIm.CreateRows({module = self, update = function() self:Update() end})
		return {LUIm.CreateSection(L["Look"], {rows.Slider(L["Size"], "size", 100, 400)})}
	end,
})

function module:OnEnable()
	self:RegisterEvent("ZONE_CHANGED", "Update")       -- calls self:Update(event, ...)
	LUIm.RegisterCallback(self, "ColorsChanged", "Update")
	self:Update()
end
function module:OnDisable() end                        -- hide the frames; events and callbacks are removed by the core
function module:OnProfileChanged() self:Update() end   -- still on, but every setting may be another one
```

- `pages = function(self)` in the table returns more pages below the one of the module, see `modules/unitframes/options.lua`.
- `layouts = {compact = {size = 180}}` in the table is what a layout of the installer changes on the defaults of the module. Every new
  module gets it, unless the defaults fit all layouts. The installer finds it, and the switch for the module, by itself. With
  `drawLayout = function(canvas, settings)` the module is also in the picture of a layout, see `modules/unitframes/layouts.lua`. With
  `getAreas = function(add, settings)` it tells what it needs on the screen, so that the installer can say what action bars would cover.
- `choices = {{kind = "slider", key = "size", ...}}` in the table is what the way "Step by Step" of the installer asks for, two to four things that change the look or the
  feel, see `installer/steps.lua`. A window that is not always there is drawn with `drawPreview = function(canvas, settings)`. Every new module gets both; a test checks it.
- Something to install that is not a setting of a module gets a page: `LUIm.Installer:AddPage(page)`, see `installer/installer.lua`. It needs `forget` when it is not on the
  quick way, and `summary` for the last page.
- Another arrangement of the action bars is an entry in `ARRANGEMENTS` in `installer/bartender.lua`, with places for each layout. `tests/bars.lua` checks
  that nothing overlaps; add its id there. A new layout needs places in every arrangement.
- Another addon to set up is an entry in `ADDONS` in `installer/addons.lua`. With `folder`, `address` and `adds` it is suggested while it is not installed. Its settings are only changed through
  `Installer.UseProfileCopy`, see `installer/profiles.lua`.
- `preview = {isShown = function(self), set = function(self, shown)}` in the table is for a module that often has nothing to draw: its pages get the button "Show Preview".
- `enabled = false` in the table makes a module start turned off. The state is kept per profile.
- A setting that is an empty table by default, or can be something else than its default, needs a rule in `sharing = {...}`, or it is missing in the text of an
  exported profile; numbers that make frames or sizes need limits there. Settings that sell or spend something, or act on other players, are named in `trusted`. See the head of
  `core/sharing.lua`; `tests/sharing.lua` tries every row of the settings.
- `function module:OnSettingsLoaded()` runs before the login, also while the module is off. Only for what the client reads that early, see `modules/extras/numbers.lua`.
- Read `module.db.profile` when you need it. Never keep it in a local: it is another table after a change of the profile.
- `set` functions of an options page also run while the module is off, so what they call has to cope with that.
- Changes to protected frames go through `LUIm:RunOutOfCombat`. The work may run later: check then that it is still wanted
  (`module.enabled`).
- Colors come from `LUIm:GetColor(key)` and `LUIm:GetAccent()`, never from constants; follow `ColorsChanged`.
- Texts for the player are `L["English text"]`. The key is the English text.
- The only globals are `LUIm`, `LUImDB`, `SLASH_LUIM1` and named frames that start with `LUIm`. One of the game is written: `DAMAGE_TEXT_FONT`, in `modules/extras/numbers.lua`.

## Hard rules

1. **Secret values.** Combat-related APIs (`UnitHealth`, unit names in combat, auras, cooldowns, power and others) can return
   secrets. Never do arithmetic, comparisons, `#`, indexing or table keys on them. Check with `issecretvalue(v)` or
   `canaccessvalue(v)`, or pass them straight to widgets that accept secrets (`StatusBar:SetValue`, `FontString:SetText`,
   duration and curve objects).
2. **Combat lockdown and taint.** Don't touch protected frames in combat. Prefer `hooksecurefunc` / `HookScript` over
   replacing Blizzard functions, and don't write to state that Blizzard's secure code reads.
3. **Other addons.** Don't change their saved variables or profiles. The one exception is the installer, when the player chooses it there: it
   works on a copy of the profile in use, whose name starts with `LUIm`, and never changes a profile of the player. KuiNameplates (Forever), and only that
   addon, has no profiles: the owner allowed that the installer overwrites its settings, on a click and with a warning before it. LUIm has to run beside the old addon: the globals `LUI`,
   `LUI_ExteDB` and the command `/lui` are not ours.
4. **Client differences.** Probe for the feature (`type(C_Foo.Bar) == "function"`, `_G.SomeFrame ~= nil`) and use
   `LUIm.IsRetail` / `LUIm.IsForever` only when that is not possible. Every change works on both clients or is gated.
   For the identity of a character use AceDB's `LUIm.db.keys.char`, not `GetRealmName()`.
5. **Errors stay where they happen.** Run code of modules through `LUIm.Call`, so that one of them cannot stop the others.
6. **No workarounds for Blizzard's API.** When the API does not allow something, do not look for a way around it: leave the feature
   out and tell the owner. If there is a simple workaround, describe it and ask the owner first; build it only after a yes. Using
   what the API offers for a case (widgets that accept secrets, curves, aura filters) is not a workaround. When in doubt, ask.
7. **The repository is public.** No personal names or paths in tracked files.
8. **LUIm is under the GPL v3** (`LICENSE`), as LUI is. A file or code of others only gets in when its origin and terms are known and fit; name both in the `README.md`.

## Performance

- Event-driven only: no polling in `OnUpdate`. An `OnUpdate` may run for a visible animation or a drag and is removed when
  that ends.
- Register events in `OnEnable`, and only those that are needed. A module that is off costs nothing.
- Make frames when they are first needed. The client cannot free them, so reuse them.
- No new tables, closures or strings in code that runs often in combat.
- Cache globals that are used often as locals at the top of the file.

## Testing

```powershell
.\tools\libs.ps1                 # once: fills libs\
.\tests\run.ps1                  # all tests, then luacheck
.\tests\run.ps1 modules colors   # only the named tests, then luacheck
.\tools\preview.ps1 -Errors      # Lua errors in the simulator; without -Errors a screenshot
```

On Linux write `pwsh tests/run.ps1`, `pwsh tools/preview.ps1 -Errors` and so on. There the preview runs in Docker, without the
game; check both clients with `-Client retail` and `-Client forever`. The scripts have to keep working in Windows PowerShell 5.1
and in PowerShell 7 on Linux.

Needed: `luajit` and `luacheck`; `svn` for `libs.ps1` and Docker for the preview, see `README.md`. The tests load the real files and the real libraries on hand-written
frames. Only oUF is a stand-in there, so check changes to the unit frames with `preview.ps1` too, also with `-Class`. Any luacheck warning fails the run: fix it, or add an inline `-- luacheck: ignore <code>` with the reason.

Screenshots of the simulator are the slowest check, about 2 minutes each. Use them, but sparingly: finish a visible part and its tests first, collect
corrections, and put several states into one run (`-ExecLua`). Check sizes, places and colors in `tests/`, not with pictures. As a guide: one run while
building, one after the corrections, one at the end; more when a picture shows a real fault. The runs with `-Errors` before a merge stay.

For every bug fix add a `Check(condition, "why")` to the closest file in `tests/`. New files there are picked up by themselves.

Tests and the simulator do not know taint, secret values in real combat, or how it looks and feels in the game. Say what still
has to be checked in the client, and never claim that something works there when nobody has tried it.

## Code style

- Tabs in Lua. Longer files have section banners (`-- ####...`), see `core/modules.lua`.
- Small and readable. No abstraction before the second place that needs it.
- Comments say why, not what.
- How work is split between agents is described in the skill `luim-delegate`.
