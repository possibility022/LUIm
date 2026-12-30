# Project context

Read this first when you take over work on LUIm. It holds the goal, the decisions made so far and what comes next.
Technical rules are in `AGENTS.md`. Update this file when a decision is made or a stage is finished.
Plans are in `docs/dev/plans/`. Written: [icons](plans/icons.md), [minimap](plans/minimap.md),
[tooltip](plans/tooltip.md), [information in the dock](plans/dock-info.md), [friends and guild](plans/friends-guild.md),
[buttons of addons](plans/addon-buttons.md), [chat](plans/chat.md), [damage meter](plans/damage-meter.md),
[places of the action bars](plans/action-bars.md), [own action bars](plans/own-action-bars.md) (written, neither tried in the game nor in the simulator), [nameplates](plans/nameplates.md), [bags](plans/bags.md) (the guild bank is open). Not started: [threat meter](plans/threat.md).
Corrections that are open: [chat](plans/chat-fixes.md) (its place is a question for the owner), [color of the experience bar](plans/dock-xp-color.md) (a choice is written, the default is a question for the owner), [an action the game blocks](plans/blocked-action.md) (set aside). Made, but not confirmed in the game: [dock](plans/dock-fixes.md), [tooltip](plans/tooltip-fixes.md), [the window of the bags](plans/bags-window-fixes.md), [one icon for the bags](plans/dock-bags-icon.md), [the look of the unit frames](plans/unitframes-look.md), [place of the bar with information](plans/dock-info-bar.md), [the glow of things to use and Kui Nameplates in the installer](plans/npc-names-and-glow.md).
Added on 2026-12-23 from the modules of LUI that were missing: the list of quests (written since, see below; scenarios, world quests and the like are open),
small frames of the game and a menu for groups (written since, see below),
small extras (written since, see below). New as well: talking to characters (written since, see below), [XLoot in the installer](plans/xloot.md), [addons the installer suggests](plans/installer-addons.md), [the chat in the installer](plans/installer-chat.md) and [the ways through the installer](plans/installer-paths.md) (written, with what to check in the game), [place and time of the buffs](plans/buffs.md) (the font of the time is written; the place is a question for the owner). Not wanted: themes, the side pictures of LUI and panels behind the raid frames.
Written, not tried in the game: [the menu apart from the dock](plans/dock-menu.md), [the dock in the shape of an arrow](plans/dock-arrow.md), [corrections for the layout "Compact"](plans/compact-layout.md), [friends, guild and clicks on the dock](plans/people-fixes.md), [the buttons of addons](plans/addon-buttons-fixes.md), [one window for all items](plans/one-items-window.md), [one window at the bank in Forever](plans/bank-window.md), [what follows from the owner's decisions](plans/follow-ups.md) about bags, vendor and damage meter, [sharing profiles](plans/profile-sharing.md), [small extras](plans/extras.md), [talking to characters](plans/dialogs.md), [menu for groups](plans/raid-menu.md), [list of quests](plans/quests.md), [small frames of the game](plans/game-frames.md) and with them [the dock over things of the game](plans/dock-battleground.md).
Next: [corrections for bags and dock](plans/bags-dock-fixes.md).
Written, not tried in the game: [three rounds for the settings of every module](plans/settings-rounds.md), all of them.

Looked into and dropped: [scrolling combat text](plans/combat-text.md).

## Goal

LUIm is a new World of Warcraft addon that replaces and sets up practically the whole interface, the way ElvUI and LUI do.
It is written from scratch and based on the look of LUI. The old addon (LUI Exte, `possibility022/LUI_Exte`) is a source to
read from, not a code base to continue.

## Decisions by the project owner

- **Clients:** Retail and WoW: Forever, both from the start.
- **Unit frames:** built on oUF. The default look of LUI's bars must be kept, above all the border and the soft shadow.
- **Textures:** the unit bars look exactly as the owner had them in LUI, with LUI's own files (2026-12-24), as far as those may be passed on. None of them
  may, as far as is known, so what is in the repository is drawn by LUIm and hardly to be told apart: see
  [plans/unitframes-lui.md](plans/unitframes-lui.md).
- **Required addon:** SharedMedia (2026-12-23), for the flat texture of the bars. Nothing of it is copied. Without it the game does not load LUIm.
- **Fonts of the unit frames:** Prototype, the font of LUI's unit frames, for numbers and for names (2026-12-22). It is free for personal use
  and may be passed on together with its `Prototype.txt`. It has no Cyrillic and few Polish letters. The rest of LUIm, and who chooses it for the names, has
  Noto Sans SemiCondensed Bold, taken from the Noto project (SIL Open Font License).
- **Outlines:** health, power and the name of the target have a thin one in all layouts (2026-12-22), which LUI does not have by default.
- **Colors of creatures:** as in LUI (2026-12-22). The name has the color of the resource; power, its number and the cast bar the one of the
  class, which is the warrior for most. Only health in the color of the class goes by reaction.
- **Settings:** drawn with the UI toolkit in `ui/`, taken over from LUI Exte.
- **Windows are dragged by every empty place** of their background, not only by a title line (2026-12-23). This is the rule for every new window: the window itself is the
  handle (`LUIm.MakeDraggable`), areas that only lie there let clicks through (`SetMouseClickEnabled(false)`), and buttons lie above it on a frame level of their own.
  "Lock position" stops it. `Bags.CreateWindow` does all of it.
- **Colors:** different colors must be supported everywhere. LUI's class colors are the defaults.
- **Artwork** (orb, top bar, corner pieces): to be renewed. More modern, but keeping the neon feeling.
  Decided on 2026-12-22: the direction "Dock" in place of the orb and its navigation bar, whose buttons were hard to hit and which could
  not be moved. After a try of large tiles in the game the owner chose one slim bar: the menu of the game, the clock in the middle, the
  switches. Locked by default, without a grip, horizontal only.
- **Smoothness:** the interface has to feel fluid. Leave out needless animations and keep the CPU cost low.
- **Modules:** each one is worked on separately. For every LUI module the owner decides whether it is dropped or reworked.
- **Nameplates:** an ordinary module. What it will be is decided later; do not design it in advance.
- **Installer:** made before the other modules (2026-12-22), so that each of them adds its part. It offers two layouts: the defaults of LUI
  first, then "Compact", which has the places, sizes and flat bars of the owner's LUI on Retail 9.0. Its colors are the defaults of LUI: the
  owner wants it so, although the saved `MainConfigV4` colors health by class and power by type.
- **Integrations** with other addons (such as Bartender4) are wanted, but come later.
- **License:** GPL v3, the one of LUI (2026-12-24). LUIm is written from scratch, at most with the source
  of other repositories as a reference. The toolkit in `ui/` comes from LUI Exte, where it was written by the owner.

## Stages

1. **Foundation:** addon skeleton, profiles, module system, colors, settings window, tests, preview and deploy scripts.
2. **Shared style:** one place for border, shadow and textures, compared with LUI on screenshots. It must not depend on unit
   frames, so that other modules can use it.
3. **Unit frames:** oUF is embedded here. Player and target first, then the rest.
4. **New artwork.**
5. **Remaining modules**, nameplates among them, one at a time.
6. **Integrations** with other addons, as pages of the installer.

The order is a proposal and can change. Agree on the scope with the owner before starting a stage.

## Status

Publishing (stage 22, 2026-12-23): the preparation for CurseForge, see [plans/publishing.md](plans/publishing.md). GitHub runs the tests on
every push. The owner decided on 2026-12-30 that every merge to `main` is published: it gets the next patch version as a tag and a release of
GitHub with the zip and `release.json`; the TOC gets its version from the packager ("dev" in a working tree). Nothing is on CurseForge: the
font Prototype, the accounts, the project id and the token are the owner's. To check in the game: the version at the top of the
settings window and the category in the list of addons.

Stage 1 is written (2026-12-22): skeleton, profiles, module system, colors, settings window, tests and scripts. The offline
tests, luacheck and the simulator pass, on Windows and Linux and in both clients. The owner first loaded it in Forever on 2026-12-22;
in Retail nobody has tried it yet.

To check in the client:

- LUIm loads without errors, alone and next to LUI Exte; `/luim`, `/luim ui` and `/luim help` work.
- A change of the accent or of a color shows at once and is still there after `/reload`.
- Profiles: new, copy, reset, delete, and a second character.
- The window opens in combat and closes with Escape.

Stage 2 is written (2026-12-22): `core/style.lua` and the textures in `media/`. In the simulator the player frame looks like the one
with LUI's textures, in both clients. In the game it has not been compared yet. 
Stage 3 is written (2026-12-22): `modules/unitframes/`, with oUF 14.3.2, which supports both clients. All units of LUI are there. In the simulator every setting was changed on the real oUF, in both clients and with several
classes, without Lua errors. In Forever the owner found that the player frame could not be clicked (2026-12-22); that is fixed and works
there. The rest has not been confirmed. To check, in Forever first:

- Player, target, focus, pet and their targets: values, casts, auras, right click, vehicles; `/reload` in combat.
- Party and raid: frames appear and move while people join, also in combat. No "action blocked" message.
- Combo points of rogues and druids, runes, mana of a druid in cat form.
- Secret values: a boss fight and a dungeon without Lua errors.
- The party, raid and target frames of the game are gone, and back after turning the module off and `/reload`.
- Side by side with LUI Exte's look (only one of the two unit frame modules can be on).

The owner wants all options LUI has, except combat feedback (numbers of hits and heals on the frames), which stays out. Those that
were missing at first followed in `extras.lua`, `fading.lua`, `lines.lua` and `movers.lua`. To check in the game as well: totems and taking them
away with the right button, happiness of a pet, portraits (also while fading), dimmed debuffs of others, the aggro border, the game's cast bar in vehicles, a
raid of more than 25, dragging frames.

Allowed by the owner on 2026-12-22, by the rule about workarounds in `AGENTS.md`:

- `groups.lua` makes all group frames in advance, because restricted code does not work in Forever.
- Auras are resized by scaling their container, because the buttons may not always be changed later.
- The dock hides chat windows and tells the game with `SetChatWindowShown` that they are still open, because it would close a window of
  the player's own for good. It also hides them again when the game shows them by itself.
- Debuffs of others are dimmed as a second group of auras, with the filters `PLAYER` and `!PLAYER` of the game.

Compared with LUI Exte on 2026-12-22: LUI ran in the simulator, and the places and sizes of its frames, bars, cast bars, texts and
icons were compared with LUIm's by script. What is on by default is the same to within a pixel. `tests/unitframes.lua` keeps the
numbers. On purpose different: cast bars and debuffs of the party do not overlap, debuffs of bosses are on the left (in LUI they are
off the screen), and a raid of up to 25 shows its real groups instead of filling up columns.

LUI sets textures, fonts and borders for every single bar and text; LUIm has one shared style and, where wanted, an own one per unit.
Not taken over: the full time of a cast ("1.5 / 3.0"), shield icons beside the cast bar, separate textures for the empty part of bars.
LUI has two palettes for resources. LUIm uses the paler colors of its unit frames for mana, focus and energy (decision of the owner).

The installer is written (2026-12-22). The owner installed "Compact" with it in Forever and adjusted the look there. Not tried yet:

- Retail, and `/luim install` in combat.
- Whether it comes back by itself after it was closed, and stays away after "Not Now".
- "Compact" puts frames 371 units below the middle. On a screen with a UI scale near 1 that is below its edge.

Since 2026-12-23 the cast bars of player and target in "Compact" are alike and mirror each other, and so do the frames; profiles with the old values are changed once, see
[plans/compact-layout.md](plans/compact-layout.md), which has what overlaps with the owner's arrangement of the bars, and what to check in the game.

"Compact" on purpose differs from the old settings. The bars of the player are as high as the ones of the target (30 and 10, not 20 and 20).
Since the evening of 2026-12-23 the bars have the look of the owner's LUI in Forever in every layout: "Flat" of SharedMedia, which LUIm requires, and a black line
between health and power, which touched before, see [plans/unitframes-look.md](plans/unitframes-look.md). The focus is placed from the middle of the screen, and the shards of warlocks stay above the frame.

Stage 4 has started with the dock (2026-12-22): `modules/dock/`. The panel behind the chat came with the chat;
the one behind the damage meter with that. The switches are Chat, Damage and Group, and Threat for an addon with a threat meter
(Omen or Forever Meter, `modules/dock/features.lua`, see [plans/threat.md](plans/threat.md),
which has what to check in the game).
Damage sets the CVar `damageMeterEnabled`, the switch of the game's own settings.

The owner tried a first version in Forever: the switches seemed to work, the tiles were too big. Mock-ups for the game are drawn for a
screen 768 units high, not 1080. The slim bar that followed was tried by the owner in Forever,
who is content with it; which of the points below were checked is not known. How its menu works, read in Blizzard's files:

- A protected button clicks the game's own button (`clickbutton`). Which buttons there are, and their order, is read from the game's
  menu. Hidden buttons can be clicked, disabled ones cannot.
- The button of the game's menu (Escape) is missing: it reacts only while the mouse is really above it, and `ToggleGameMenu` called by an
  addon would taint the menu. The last button opens the settings of LUIm instead.
- `MicroMenuContainer` is hidden with a plain `Hide` outside of combat. LUI uses a protected state driver for this in Retail, because of
  taint. If the plain way causes errors there, the owner decides what to do.

To check in the game:

- Looks and font at the UI scale in use; that nothing of the game at the top center gets in the way.
- Every button of the menu, outside of combat and in it, with "press on key down" on and off. No "action blocked", also afterwards in the
  talents, the group finder and the bags. With single bags the bag button opens only the backpack.
- The game's menu is gone and comes back with the setting, also after `/reload`, in a vehicle and in Edit Mode. The eye of the group
  finder is still there. Tutorials of the game may point at the hidden menu.
- Unlocked: dragging, also to the edges of the screen and into a fight, and the place after `/reload`.
- `/reload` in combat: the bar is there at once, its menu works after the fight.
- Chat: hiding and showing with several tabs, an undocked window and a whisper that opens a window, also in combat and in an
  instance. No Lua errors from secret chat messages. After a `/reload` with the chat hidden all windows are there again.
- Damage: the meter follows the switch, also in combat, without "action blocked". What Edit Mode hides stays hidden.
- Group: party and raid frames, pressed in combat and outside of it. No "action blocked".
- Clock: it shows what the minimap clock shows, with local and realm time, and changes with the minute.

The dock has bars for experience, reputation and honor (`progress.lua`, 2026-12-22). The owner wanted both drawn versions, to be
chosen in the settings: "Below the dock" (the default), a strip with short text, and "In the dock", a thin line without text; also
"Off". At most two things show, split under the clock: experience while it can be gained, then honor on battlegrounds, in open PvP
or while the player watches it, then the watched reputation. The game's bars are hidden with a plain `Hide` of
`StatusTrackingBarManager` outside of combat. The game only shows and hides what is inside that frame.
The owner tried them in Forever and is content; which of the points below were checked is not known.
Since 2026-12-29, as the owner wanted: the line in the dock grows into a strip with text while the mouse is on it, and a strip is
divided into 20 parts, as the experience bar of the game. Written, not tried in the game.

The dock can have the shape of an arrow (2026-12-29), chosen by the owner from drawings: a strip along the top of the screen, the buttons on a bar that hangs from it, and a
head like a slim diamond with a flame in it, in place of the clock. The slim bar stays the default. See [plans/dock-arrow.md](plans/dock-arrow.md), which has how it was built and
what to check in the game. Checked offline for both clients and in the simulator for Forever only.

Left out: the option to follow the reputation gained last. `FACTION_STANDING_CHANGED` gives a faction and its new standing, not
whether it went up, and reading chat messages is not wanted. Proposed, for the owner to decide: follow the reputation that changed
last, losses included.

To check in the game:

- Both styles at the UI scale in use: the text, the line below the switches, tooltips, the dock at the bottom of the screen.
- The line in the dock under the mouse: it opens and closes without flickering, also from one bar to the other, with the dock at the
  bottom of the screen and with another bar right below. The marks between the parts are seen on the fill and beside it.
- Experience and rested experience while leveling, the last level, experience turned off.
- Reputation after choosing and unchoosing a faction to watch; friendships, renown and paragon in Retail.
- Honor: entering and leaving a battleground, open PvP, "show as experience bar" in the honor window.
- The game's bars are gone, and back with the setting. No errors in Edit Mode or vehicles. Hiding them also hides the game's
  bars for artifact, azerite and house favor; whether that is missed, and whether the action bars leave a gap.

All icons have one look (2026-12-22), chosen by the owner: `LUIm:CreateIcon` in `core/style.lua` for auras, the icon of the cast bar and
totems, and a skin "LUIm" for Masque (`core/masque.lua`) for the action bars of Bartender4 and, with BlizzBuffsFacade, the player's own buffs.
Auras are 5 apart and show their kind by default, unlike LUI. The border settings of the cast bar no longer change its icon. The installer has a page
that sets up Bartender4 and Masque on copies of their profiles. In the simulator for Forever this was tried with the real addons, in the one for Retail
without them. Details in [plans/icons.md](plans/icons.md).

To check in the game, in Forever first:

- Side by side: action bars, own buffs and debuffs, auras of the target, cast bar, totems. Are 2 for the edge and 5 for the space right at
  the UI scale in use, and is the edge above the shadow?
- Kinds of auras: magic, curse, poison, disease and none, on the target and the party, also in combat. Own debuffs near the minimap in
  combat, where the game can keep their kind secret.
- Action buttons: active, pressed, under the mouse, out of range, cooldown, glow of a proc; another accent colors the active one. The icons of
  the bags, which the game cuts with a mask of its own, and small ones like those of the pet.
- The installer: both addons at once, then `/reload`; the old profiles are unchanged and bring everything back. A second time, with the
  copy there already. Pressed in combat. No "action blocked".
- Which bars have to be moved, now that they are wider.

The minimap (2026-12-22): `modules/minimap/`, a square map with neon corners in the accent, texts under the mouse and the tracking menu on right
click, see [plans/minimap.md](plans/minimap.md). By default it is at the top right, in the layout "Compact" near the bottom right, where it was in the
owner's old settings. `core/style.lua` has the neon lines for later panels too (`LUIm:CreateNeonCorners`, `LUIm:CreateNeonLine`),
and `core/mover.lua` the dragging that the dock, the minimap and the tooltip share. Checked offline and in the simulator for both clients only.

For the owner to decide: whether the map draws its picture and signs for the new size at once is not known. If it does so only after a turn of
the mouse wheel, a simple workaround would be to change the zoom by one step and back.

To check in the game, in Forever first, with the minimap of the old LUI turned off:

- Looks at the UI scale in use: corners, edge, shadow, texts, and whether the left corners touch the player's own buffs.
- After the login and after a change of the size: do the picture, the arrow and the signs fit the map before the wheel is turned?
- Pings with the left button, the zoom with the wheel, tooltips of the signs. No "action blocked", also in combat.
- Right click: the tracking menu under the mouse, turning kinds of tracking on and off, and the menu follows.
- Mail: the letter at the bottom left, also when new mail arrives in combat. The simulator does not draw it.
- Buttons of addons: all there, on the edge of the map, left and right click. The eye of the group finder in a queue.
- `/reload` in combat: the map of the game until the fight ends, then the one of LUIm.
- Edit Mode: open, change something of the minimap, save. The key that hides the minimap. A rotating map stays square.
- A dungeon: no coordinates, no errors. In Retail also the difficulty, crafting orders, the button of the expansion and a house.
- Turned off: everything of the game is back, also after `/reload`.
- The list of quests stays where it is; is the space above it right?

The tooltip (2026-12-22): `modules/tooltip/`, a black background with a neon line at the top for the tooltips of the game, and a head with fixed places
for characters and creatures, see [plans/tooltip.md](plans/tooltip.md). Tooltips that the game puts at its default place hang from a corner that can be
moved: right of the middle of the screen by default, in the layout "Compact" about where it was in the owner's old settings. A profile that is already
installed gets the default until the layout is installed again. Below the name stands the race of a player, or the kind of a creature with "Elite" or
"Rare" at the right. Titles of players are left out. Checked offline, with stand-ins for secret values, and in the simulator
for both clients only. That one does not know the types of the lines, so level and kind show twice there, and in Forever it ignores the space for the head.

After the owner's first try in Forever (2026-12-22) it is about a quarter smaller, guild and class stand only in the lines of the game, the race is green or
red by faction, and players of the other faction have a slightly red background, which a setting turns off. See [plans/tooltip-fixes.md](plans/tooltip-fixes.md).
In Forever the game does not mark the line with the level, so level and race are there once more; the owner accepted that.

To check in the game, in Forever first, with the tooltip module of the old LUI turned off (LUIm prints a message when it is on):

- Players, creatures, elites, corpses, pets, somebody with a target and without: everything always in the same place, and nothing of the
  game shows through the last row of the head. Other lines begin right below it, and the width is 220.
- Guild and class of a player are there exactly once, in Retail too. Players of both factions: color of the race and background. The background is black
  again for the next creature or item, also when the mouse goes straight from one to the other. A battleground and a fight.
- Long names, and names with a surname. The size of the numbers at the UI scale in use.
- In a fight and in a dungeon: the head is there, no Lua errors, also for enemies and on the frames of units. Health and target follow. Switching
  the target while the mouse is on its frame.
- Items with comparison, links in the chat, spells, quests with rewards, the world map, the friends list: the look, and no errors about secret values
  or sizes. Do items keep the color of their quality?
- The place: units, dragging it, a tall tooltip near the bottom of the screen, and whether the ones of action buttons may be there too.
- "Hide units in fights", with a tooltip that is open when the fight begins. The scale. Turned off: the look and the place of the game are back.
- With TellMeWhen, Auctionator and others that add lines.

The chat (2026-12-23): `modules/chat/`, one see-through panel (`LUIm:CreatePanel`) behind each window and its tabs, see [plans/chat.md](plans/chat.md).
It only changes how things look and never reads a message. How it works:

- Each window has two panels as children, one behind the text and one that reaches up behind the tabs, and LUIm fades between them. As children
  they come and go with the window, so the switch of the dock hides them without knowing them.
- Tabs, their part of the panel and the buttons beside the chat follow the fading that the game does with its tabs: a secure hook on `SetAlpha` of
  each tab. What the game shows faintly without the mouse is gone here. A tab with a new whisper stays bright in the game, so all tabs stay here. How
  long the mouse has to be there, and that they fade out over two seconds, comes from the game.
- The box to type into is moved above the text and drawn anew. When the player types is known from the method with which the game shows its colored edge.
  LUIm neither opens nor closes the box. In the chat style with a box that is always there ("im") it is hidden while nobody types.
- What Prat styles (box, buttons, tabs, and with some of its settings font and background) is left alone, and followed when it is turned on or off in
  Prat. The installer turns off only box and buttons, in a copy of the profile.
- The game keeps its own look for: minimized windows, the arrow for tabs that do not fit, the sign of a whisper on its tab, the buttons for voice.

Checked offline, in the simulator for both clients, and for Forever with a real copy of Prat 3.9.122.

To check in the game, in Forever first, with the chat module of the old LUI turned off:

- The panel: 30 % and shadow, does it look right behind text on snow and in the dark? General, Combat Log and XpLog look the same, and nothing of the
  game's own background is left. The bar with the filters of the combat log.
- Tabs: they come with the mouse and go again, for the docked windows together and for one that stands alone by itself. The line under the active
  one. Are names cut off that were not before? Right click, dragging a tab out and back, a new window, closing one, the size of the font in the menu.
- A whisper, with whispers in windows of their own: the tab blinks and all tabs stay until it is read. Also in a fight and in a dungeon, where the
  name can be secret. No Lua errors.
- Typing: Enter, `/`, `/r`, a click on a name, links with Shift, long texts, and Escape. The box covers the tabs, its edge has the color of the
  channel, and tabs come back after it. All of it in and out of a fight, without "action blocked" (`/console taintLog 1`).
- Where the box has moved to, and what the game or another addon opens beside it, such as the list of names while typing.
- The buttons beside the chat come with the tabs. Is it a problem that they are not seen otherwise? An invitation from the friends button still pops up.
- The switch in the dock: chat, panels, tabs and buttons are gone, and neither the mouse nor a whisper brings anything back. Enter still opens the box.
- Edit Mode: moving and resizing the window; panel and box follow.
- Prat: as it is now, box and buttons look as Prat makes them, and the settings page says so. Then "Other Addons" in the installer: the box is the one
  of LUIm, everything else of Prat is as before, also after `/reload`. The old profile in Prat brings its box back.
- The font has no Asian letters: names and texts with them may show as boxes. If that happens, choose another font.
- Turned off: everything of the game is back, also without `/reload`.

The damage meter (2026-12-23): `modules/damagemeter/`, the meter of the game as thin lines in the colors of the classes, with the text above them, see
[plans/damage-meter.md](plans/damage-meter.md). How it works:

- Everything belongs to the game, which calculates with secret values in a fight. LUIm only calls methods of the frames themselves (points, fonts,
  textures) and hooks the functions that arrange and color an entry. It neither reads a value nor calls a function that changes a setting.
- The look does not depend on the style or the icons chosen in the Edit Mode. Height, spacing and numbers do come from there. By default entries are 16
  high there, and the text is made smaller to fit. The settings page says what to set.
- The spells of one player keep their icons, because the tooltip of a spell opens there. That window is darker, because it opens above other things.
- The title stays when the window is minimized or was made to ignore the mouse.
- On a click in its settings LUIm writes height, spacing and numbers into a layout of its own in the Edit Mode and reloads the interface, see
  [plans/follow-ups.md](plans/follow-ups.md) and the head of `modules/damagemeter/editmode.lua`. No other place may call `SaveLayouts` or `SetActiveLayout`.

Checked offline with stand-ins for secret values, and in the simulator for both clients with the sample list of the Edit Mode only.

To check in the game, in Forever first:

- "Set Up the Edit Mode" on the page of the meter, out of combat: the interface reloads, a line in the chat says that the layout "LUIm" is in use, the entries are 23
  high and 6 apart, and in the Edit Mode the old layouts are all there, unchanged. Then a fight: no Lua errors, nothing blocked. After logging out and in it is still
  so. Then "Back to Your Layout". By hand it goes back in the Edit Mode by choosing the old layout.
- A fight alone and in a group: names, numbers and lines follow, no Lua errors, no taint (`/console taintLog 1`). The glow ends where the line ends.
- All kinds of lists: healing, interrupts, deaths (a click opens the recap), damage taken by enemies. The own entry at the lower or upper edge of a long
  list can be read. Scrolling, also in a fight. With a scroll bar the numbers are not cut off at the right (the simulator draws them so).
- The title: it comes over the entries, the edge and the wheel, stays while a menu is open, and goes. Minimized and back. "Make uninteractable" and back.
- The window for one player, by a click and with Shift; tooltips on the icons of its spells; changing its size.
- A second and a third window: new, moved, resized, hidden and shown again, also after `/reload`.
- The Edit Mode: height, padding, text size and transparency follow at once. "Edit Mode" and all other entries in the menu behind the wheel still work.
- The switch in the dock with the module on and off. Turned off: everything of the game is back, also without `/reload`.

Corrections for the bags and the dock (2026-12-23), see [plans/bags-dock-fixes.md](plans/bags-dock-fixes.md), which also has what to check in the game: a button that makes
the bags of LUIm the ones in use, a click on the free bag slots, new icons, "All Items" without a title and in Forever without a warband, windows that are dragged by their
background. The X and the order button of "All Items" did nothing in the owner's game. The likely cause is changed; it is not proven.

Bags (2026-12-23): `modules/bags/`, stage 1 of [plans/bags.md](plans/bags.md): one window with groups, orders (also by price), search and money. How it works:

- The buttons are those of the game, and their click stays the game's own. The head of `modules/bags/buttons.lua` says what must never be written to them.
- The game opens and closes its own bags, out of sight, and the window follows. With another addon for bags on, such as BetterBags, LUIm's stay off and nothing
  is touched, not even with a hook; the settings say so.
- Nothing is moved, sold or used by itself. The button that tidies the real bags calls the function of the game.

Checked offline for both clients, and in the simulator with invented items. The window is not in the picture of a layout and tells no space to the installer,
because it is only there while it is open.

To check in the game, in Forever first, **with BetterBags turned off** and `/console taintLog 1`:

- Opening and closing: both keys, the keys of single bags, the button in the dock, Escape, the button of the window; vendor, mail, auction house, bank and
  trade open the bags and close them again, but not when they were open before.
- A click on every kind of item: use, equip, open, split with Shift, link, drag to another place, to the action bar, to the mail and to the auction house, sell,
  destroy, give back to a vendor. No "action blocked", and always the right item.
- In a fight: open, close, drink a potion, loot, equip a weapon, and all of that after `/reload` in the fight.
- Looting and selling quickly with the mouse on the items: nothing jumps away. The free places, full bags, a new bag, a bag taken off, the quiver, keys.
- Prices with Auctionator: the order after a click, the line in the tooltip, and after a new scan.
- Tidying with the button. A cooldown, a quest item, junk, new items. The search with letters that have accents.
- BetterBags on again: only its bags are there. LUIm's bags turned off without another addon: those of the game are back, also without `/reload`.

Vendor (2026-12-23): `modules/vendor/`, stage 2 of [plans/bags.md](plans/bags.md): the goods as a list or as icons, buying, buying back, repairing, junk, and what the
vendor does by itself (all off by default). How it works and what is different from the plan is in "Stage 2, as it was built" there.

- The window of the game stays open under a hidden frame. The owner allowed that workaround for this window and, on 2026-12-23, for the bags of the game.
- Left out: a menu on the items in the bags for the lists, and `SellAllJunkItems`, which knows no exceptions.
- **Favorites** (2026-12-23, `modules/bags/favorites.lua`): the star at the top of the bags and the bank turns on marking; then a click marks all items of a kind.
  LUIm never sells them, whatever the lists say. Not Alt and a click: the game treats every click with a key held in a way of its own, and the player can give the
  keys other meanings, so it cannot be ruled out that the click does something else as well. The marks are kept in the profile, like the lists of the vendor.
- **Restocking** buys whole bundles, so there may be up to one less than a bundle too many.

To check in the game, in Forever first, **with BetterBags turned off** and `/console taintLog 1`:

- Opening a vendor: only LUIm's window and the bags. Closing with its button, Escape, another window of the game, walking away: each time the visit ends, the
  bags close and the next vendor opens. Also in a fight. No "action blocked" when an item is used afterwards.
- A right click on an item in the bags **sells** it while a vendor is open and **uses** it afterwards. Items that can still be given back: the question of the game comes.
- Buying one, several, more than a stack, limited goods, with a special currency. Buying back. Laying an item down on the goods. Repairing all, one item, with the guild.
- First with cheap things, each switch alone: junk with an exception, repairs with a limit, restocking of water or arrows. Leaving in the middle. Holding Shift.
- Favorites: mark a gray item and one of the list "sell as well", then sell junk with the button and by itself: both stay. While marking is on, a click must neither use nor
  pick up an item; afterwards items can be used as before, also in a fight. The star in the bank, and the group in the bags.
- Turned off in the settings, the window of the game is back in its place. With BetterBags on, its window is there and nothing of LUIm's.

Bank (2026-12-23): `modules/bank/`, stage 3 of [plans/bags.md](plans/bags.md): all tabs of the bank in one window like the one of the bags. On Retail
it is **beside** the window of the game, which stays as it is; in Forever, which has no bank of the warband, it is the only one. The head of `modules/bank/bank.lua` says why, and "Stage 3, as it was built" in the plan has the rest.

- The window shows the bank that the window of the game shows, the own one or that of the warband. Its own tabs only choose what is shown.
- Buying tabs, money, depositing everything and tidying stay in the window of the game, where it is there. LUIm moves nothing without a click.
- **One window in Forever** ([plans/bank-window.md](plans/bank-window.md)): the window of the game is hidden, which the owner allowed for clients without a bank of the warband. LUIm's
  window has the places for bags, buying and tidying; a setting brings the other one back. The plan also has what was left out and **what to check in the game, before the list below**.

To check in the game, in Forever first, **with BetterBags turned off** and `/console taintLog 1`:

- Opening and closing a bank several times, and after that, away from it: use, equip and drink something from the bags, also in a fight. No "action blocked".
- A right click on an item in LUIm's bank takes it out, one in the bags puts it into the bank that the window of the game shows. Dragging in both directions,
  onto the free places too; splitting a stack; a link.
- The tabs of the window of the game (own bank, warband): LUIm's window follows. Its own tabs, with their names and icons; in Forever these are bags.
- Something bought for a special currency, that can still be given back: held over LUIm's window with the warband's bank it is covered, and the window of the game asks.
- Buying a tab or putting in a bag while the window is open. Walking away and Escape while an item is moved. A full bank: scrolling, search, how fast it opens.
- Where the window stands: it must not cover the window of the game or its tabs at the right. It has to be moved on a small screen.

All items, first called "What Is Where" (2026-12-23): `modules/storage/`, stage 4 of [plans/bags.md](plans/bags.md): remembers what every character carries, wears and has in the bank, and the bank of the
warband. Numbers in the tooltip. "Stage 4, as it was built" in the plan has the rest. Its own window is gone: the one of the bags shows all of it and searches it, see
[plans/one-items-window.md](plans/one-items-window.md), which also has what to check in the game.

- **One window** (2026-12-23, `modules/bags/places.lua`, `elsewhere.lua`): it always opens with the own bags, which alone have buttons of the game. `Bags:ShowPlace(owner, place, key)` shows
  something else, `Bags:ShowOwn()` goes back, `Bags:Find(text)` is the command. With another addon for bags the same window opens with remembered items only.

- It only reads and works beside BetterBags. What is saved is in `LUImDB` for the account, not in a profile.
- Left out: the guild bank.
- For others: the callback `StorageChanged`, `Storage:GetCounts(id)`, `Storage:GetContents(owner, place)`. `Bags.SetButton(item, button)` shows any item at a plain button in a
  window made with `Bags.CreateWindow`, and `Window:Draw(sections, own)` leaves room for something else than items.

To check in the game, in Forever first, **BetterBags may stay on**:

- After the login, a few seconds later: `/luim items` shows the bags. After opening the bank once: the bank, also away from it, with the time.
- The tooltip of an item: the numbers are right, also after looting, selling, mailing and in a fight. No line where there is nothing. Beside the lines of other addons.
- **After loading screens** (flight, dungeon, hearthstone), a `/reload` and a logout right after a change: nothing is missing in the window, and what was mailed or sold right
  before the logout is gone. The order of events at a logout and at closing the bank could only be read, not tried.
- A second character: both are in the menu, with money and the color of the class; the search finds the items of both, and a click opens the place and marks the item.
- Retail: the bank of the warband, pets in cages, keystones, crafted items with their quality; how long the first search takes with many items.
- Forgetting a character, and turning off remembering.

Places for the bars of Bartender4 (2026-12-23): `installer/bartender.lua`, arrangements to choose from on the page "Other Addons" of the installer, see
[plans/action-bars.md](plans/action-bars.md), which also has the open questions and what to check in the game. "Current" is the default and moves nothing; with the space alone every bar keeps its middle or the edge it stands at. The others
write places into the copy of the profile and move the frames of bosses and arena enemies out of the way of columns; both can be taken back. Modules tell with
`info.getAreas` what they need on the screen, so the page can name what would overlap before anything is installed. `tests/bars.lua` measures every arrangement with
both layouts at 1920 x 1080. In the simulator for Forever the real Bartender4 put its buttons where the tests expect them; nothing was tried in the game.

Nameplates (2026-12-23): only an entry for Kui Nameplates on the page "Other Addons", see [plans/nameplates.md](plans/nameplates.md); the version
for Forever can be set up since, see [plans/npc-names-and-glow.md](plans/npc-names-and-glow.md).
On Retail it is only named when it is installed, because no release for 12.1 was found. To check in the game: what the entry says with the addon on and off.

Information in the dock (2026-12-22): twelve entries in `modules/dock/info.lua`, on the dock and on bars of their own, see
[plans/dock-info.md](plans/dock-info.md). Free bag slots and durability are at the right end of the dock; gold, frames with latency, and saved instances
on a second bar below the minimap (since 2026-12-23, see [plans/dock-info-bar.md](plans/dock-info-bar.md)); the others are off. The bars are arranged with the mouse or on the page "Information" of the dock. Anything
that is added with `Dock:AddEntry` can be moved the same way: with `enter` and `leave` instead of a tooltip it can open a panel, and without
`value` it is only an icon. Specialization and loot are not there in Forever, which has no specializations to choose. Checked offline and in the
simulator for both clients only.

In the old LUI a click on some entries opened a window of the game. An addon that opens them taints them, so no function here does that. Decided by the owner on
2026-12-23: an entry may have a protected button above it that clicks one of the game (`native`). The free bag slots, friends, guild and durability have it; the
others have no fitting button in the game, see [plans/people-fixes.md](plans/people-fixes.md). The bar of such an entry keeps its place and form in a fight.

Durability pulses when it is low, and faster when something is broken (2026-12-23). Any entry can ask for that with a third value of `value`, see the top of
`modules/dock/bars.lua`. What to check in the game is in the same plan.

In Forever the owner saw only the icons of most entries, without their values (2026-12-22). The likely cause is changed, see
[plans/dock-fixes.md](plans/dock-fixes.md); whether that was it only the game can show.

To check in the game, in Forever first, with the top bar of the old LUI turned off:

- Every entry shows its value from the login on, also after `/reload`, after turning it off and on, and on another bar.
- The settings of the dock from before are still there: place, scale, progress bars. The dock is wider now; does it still fit?
- Each entry: the value, the tooltip, and that it follows. Bags with a bag for one kind of things only (in Retail the one for reagents), a repair, money
  that is earned and spent, instances after a boss, new mail and the mailbox, a currency that is chosen for the backpack.
- Specialization, loot (Retail) and equipment sets: the menus, and that nothing is blocked. In a fight they do not open.
- Move speed in a fight and in a dungeon: a number or a dash, never an error. The tooltip of the memory with many addons: how long does the game stop?
- Arranging: within a bar, to another one, to a free place, a bar by its handle, all edges and corners, a column at the left and right edge, "Done".
  A fight that begins in the middle of a drag. Is an entry easy to hit, and is it clear where it will go?
- Bars at another UI scale and on a small screen: sharp edges, nothing off the screen. Only under the mouse, without a background, with space between.
- The second bar, put below the dock, with and without the experience bar, and above it when the dock is at the bottom. Does it cover anything of the game?
- A fight, `/reload` in a fight, another profile, the dock turned off: no "action blocked", and all bars go and come with it.

Friends and guild in the dock (2026-12-22): two entries in `modules/dock/people.lua`, see [plans/friends-guild.md](plans/friends-guild.md). Each shows how
many are online and opens a list under the mouse, or by a click: name, level, zone, note and rank, the guild sorted by rank, zone and name with the
message of the day, the friends with those in other games below. A click opens the window of the game; when the lists open by a click, the right button does. `modules/dock/panel.lua` has what panels of the dock have in common, also for the
buttons of addons. A click on a name whispers, with Alt it invites. Checked offline and in the simulator for both clients only.

For the owner to decide:

- The server is asked for the guild only at the login and when the list opens. If the number falls behind in between, LUIm could ask again whenever the
  game says that the guild has changed (`GUILD_ROSTER_UPDATE` with `true`), still without a timer.

To check in the game, in Forever first:

- The numbers: right after the login, when somebody comes and goes without the list being opened, without a guild, after joining and leaving one.
- The lists: a big guild (does it stutter when it opens?), nobody online, friends in other games and in the app, names of Battle.net friends, notes that are
  cut off, the wheel, and whether the mouse reaches the list without it closing.
- Whisper: a click on a name and on the other texts of a row, for the guild, a friend of the realm and one of Battle.net, in and out of a fight and in an
  instance. Afterwards chat, Enter and `/r` have to work without "action blocked" (`/console taintLog 1`). A right click may open the game's menu.
- Alt and a click invites, also when Alt is pressed before the list opens; then no whisper may open.
- The message of the day in a raid fight or a dungeon with a timer: it may be missing or old, but there is no error.
- The dock is wider by the two cells: does it still fit? Panels at another scale, with the dock at the bottom, and from a column at the edge.

Buttons of addons (2026-12-22): the last entry of the dock, `modules/dock/buttons.lua`, opens a panel with the buttons that addons put at the minimap, in
two rows and in the look of the icons, see [plans/addon-buttons.md](plans/addon-buttons.md). `core/mapbuttons.lua` finds them, also for the minimap module,
which takes them along when the size of the map changes. LUIm neither shows nor hides a button at the map. The panel also has those that are hidden there and the launchers of
addons without a button (2026-12-23), see [plans/addon-buttons-fixes.md](plans/addon-buttons-fixes.md), which has what to check for them. Checked offline and in
the simulator, for Forever also with real copies of BugTabs, Kui Nameplates, DeathNote and Masque, for Retail with stand-ins only.

To check in the game, in Forever first. Kui Nameplates and BugTabs have their button turned off in their settings; turn them on for this:

- After the login no button is left at the minimap, except those that are protected. The panel opens under the mouse, and by a click with the option.
- Left, right and middle click, tooltip and menu of every button. The menu of Spoken opens at its icon. The panel stays while a menu of the game is
  open and closes after it. Nothing opens twice or in the wrong place.
- The pictures: is each one recognizable, and is no round frame left? With BugTabs the red dot for new errors.
- A button that is turned on, and one that is turned off, in the settings of its addon: right the next time the panel opens. Nothing changes its place at the map.
- In a fight: opening, clicking, no "action blocked". `/reload` in a fight.
- An addon taken out of the panel, the panel turned off, the dock turned off: the buttons are around the map and can be dragged. The same with the
  minimap of LUIm on and off, in both orders.
- The dock is wider by one more cell: does it still fit?

Sharing profiles (2026-12-23): `core/sharing.lua` and the page "Profiles", see [plans/profile-sharing.md](plans/profile-sharing.md), which also has what to check in the game. A profile becomes a text, and a
text a new profile, with functions both clients have (`C_EncodingUtil`). Nothing in a text is trusted. For the owner to decide: settings with which LUIm sells or spends something are left out of an
import unless the player wants them; the plan did not say this. Checked offline and with the simulators of both clients only.

Small extras (2026-12-23): `modules/extras/`, one page with five things that are all off by default: inviting by a whispered word, hiding error messages, hiding the lines about
learned spells, the scale of the game's windows, and font and size of the damage numbers (instead of the addon NiceDamage). See [plans/extras.md](plans/extras.md), which has how each works,
what was left out and what to check in the game. Checked offline and with the simulators of both clients only.

For the owner to decide:

- "Hide error messages" hides all of them. Should "Inventory is full" and the like stay? That needs a list of numbers of messages.
- "Hide messages about talents" also hides what a trainer teaches.

Small frames of the game (2026-12-23): `modules/gameframes/`. The timers for breath, fatigue and feigned death and the eye of the group finder in the look of LUIm, objectives and scores
at the top center below the dock, and places of the player for bars for capturing and rolls for loot. See [plans/game-frames.md](plans/game-frames.md), which has what was found in the
code of the game, what was left out, the questions for the owner and what to check in the game. Checked offline and with the simulators of both clients only.

Talking to characters (2026-12-23): `modules/dialogs/`, one window for talks and quests. The windows of the game are not hidden but do not hear of a talk, so nothing there opens or ends
it. See [plans/dialogs.md](plans/dialogs.md), which has how it works, what was left out, the questions for the owner and what to check in the game. Checked offline and with the
simulators of both clients only.

Menu for groups (2026-12-23): `modules/raidmenu/`, a handle that is there in a group and unfolds signs, marks on the ground and commands, only those the player may use. In a fight it
cannot be folded or unfolded: the game does not allow it. See [plans/raid-menu.md](plans/raid-menu.md), which has what is protected and how each button works, what was left out, the
questions for the owner and what to check in the game. Checked offline and with the simulators of both clients only.

List of quests (2026-12-23): `modules/quests/`, a list of LUIm's own with quests and achievements, tabs, scrolling, both directions, buttons for items and the play button of Spoken. The
list of the game could not be used: it sets its size and place again all the time. It is hidden, and shown in place of LUIm's while it has something else, such as a scenario. In a fight
a quest cannot be opened. See [plans/quests.md](plans/quests.md), which has why and how, what was left out, the questions for the owner and what to check in the game. Checked offline and
with the simulators of both clients only.

Corrections of 2026-12-24 after the owner played, checked offline and with the simulators only; each plan says what it was and what to check in the game:

- [scrolling in the list of quests](plans/quests-fixes.md): it had nothing to do, because the list was allowed to be as high as the screen. The page says now what the setting does.
- [the window for conversations](plans/dialogs-fixes.md): rewards are always seen, in an area of their own; long quests make the window higher; money and experience have pictures.
- [the notice about a new talent](plans/talent-alert.md): notices of the game's small menu are at the icons of the dock, with an arrow that points at them.
- [scrolling the damage meter](plans/damage-meter-fixes.md): the player's own bar covers the entry below it exactly. The line of that one was seen under it.
- [the license and the unit bars of LUI](plans/unitframes-lui.md): GPL v3; class resources, second resource, cast bar and its delay have the textures they had in LUI, and there
  is a faint light under the mouse. LUI's own files are not in the repository, because nobody could show whose they are.

Settings, round 1 (2026-12-24), see [plans/settings-rounds.md](plans/settings-rounds.md): unit frames, icons, dock, minimap, tooltip, chat, damage meter, bags, bank, all items, vendor, extras, game frames, group menu, quests,
conversations, the core pages and the installer. For action bars,
nameplates and threat there are tables, but nothing to build: those are other addons. The tables with what can be changed, what
is missing, what is left for the next round and what to check in the game are at the end of [plans/unitframes-look.md](plans/unitframes-look.md), [plans/icons.md](plans/icons.md),
[plans/dock-info.md](plans/dock-info.md), [plans/minimap.md](plans/minimap.md), [plans/tooltip.md](plans/tooltip.md), [plans/chat.md](plans/chat.md),
[plans/damage-meter.md](plans/damage-meter.md), [plans/bags.md](plans/bags.md) (the vendor too), [plans/bank-window.md](plans/bank-window.md), [plans/one-items-window.md](plans/one-items-window.md),
[plans/action-bars.md](plans/action-bars.md), [plans/nameplates.md](plans/nameplates.md), [plans/threat.md](plans/threat.md), [plans/extras.md](plans/extras.md),
[plans/game-frames.md](plans/game-frames.md), [plans/raid-menu.md](plans/raid-menu.md), [plans/quests.md](plans/quests.md), [plans/dialogs.md](plans/dialogs.md) and
[plans/installer-paths.md](plans/installer-paths.md) (core pages and installer).
Checked offline and with the simulators only.

Settings, round 2 (2026-12-24): the rules of order and naming, the helpers in `core/rows.lua`, sections that fold, "Reset" for one section, "Show Preview" at the lower edge of the settings window, and with
them the pages of the unit frames and the icons; then dock, minimap, tooltip and chat; then damage meter, bags, bank, "All Items" and vendor; then extras, game frames, group menu, quests, conversations, the core pages and the installer. With that it is through all modules, see [plans/settings-rounds.md](plans/settings-rounds.md#round-2-rules-of-order-and-naming). Not tried in the game; what to check is at the end
of [plans/unitframes-look.md](plans/unitframes-look.md), [plans/dock-info.md](plans/dock-info.md), [plans/minimap.md](plans/minimap.md), [plans/tooltip.md](plans/tooltip.md), [plans/chat.md](plans/chat.md),
[plans/damage-meter.md](plans/damage-meter.md), [plans/bags.md](plans/bags.md), [plans/bank-window.md](plans/bank-window.md), [plans/extras.md](plans/extras.md), [plans/game-frames.md](plans/game-frames.md), [plans/raid-menu.md](plans/raid-menu.md),
[plans/quests.md](plans/quests.md), [plans/dialogs.md](plans/dialogs.md) and [plans/installer-paths.md](plans/installer-paths.md).

Settings, round 3 (2026-12-24): does it hold with values nobody planned for? It is through all modules, and with it the three rounds are; nothing of it was tried in the game. What was wrong and is
corrected, what is left and what to check are at the end of [plans/unitframes-look.md](plans/unitframes-look.md), [plans/icons.md](plans/icons.md), [plans/dock-info.md](plans/dock-info.md),
[plans/minimap.md](plans/minimap.md), [plans/tooltip.md](plans/tooltip.md), [plans/chat.md](plans/chat.md), [plans/damage-meter.md](plans/damage-meter.md), [plans/bags.md](plans/bags.md) (the vendor too),
[plans/bank-window.md](plans/bank-window.md), [plans/one-items-window.md](plans/one-items-window.md), [plans/extras.md](plans/extras.md), [plans/game-frames.md](plans/game-frames.md), [plans/raid-menu.md](plans/raid-menu.md),
[plans/quests.md](plans/quests.md), [plans/dialogs.md](plans/dialogs.md) and [plans/installer-paths.md](plans/installer-paths.md) (core pages and installer). The batches are in [plans/settings-rounds.md](plans/settings-rounds.md#round-3-in-use).
A question for the owner is in [plans/quests.md](plans/quests.md): a large "Height" can turn the automatic direction of the list of quests around.

Review of the whole code (2026-12-25), checked offline and with the simulators only: the cast bar in vehicles and after the preview, dragging pets and targets of groups, fading, the class resource of the
Devourer, and the button for the bags. What was wrong and what to check in the game is at the end of [plans/unitframes-look.md](plans/unitframes-look.md) and [plans/dock-info.md](plans/dock-info.md).

## The look of LUI's bars

Values of the player frame in LUI Exte, which `core/style.lua` has as defaults (sources there:
`modules/unitframes/defaults/player.lua`, `modules/unitframes/layout/layout.lua`):

| Part | Value |
|---|---|
| Frame | 250 x 43 |
| Backdrop | black, reaches 4 px beyond the frame on every side, texture "Blizzard Tooltip" |
| Border | `media/borders/glow.tga`, black, edge size 5, insets 3 |
| Health bar | 250 x 30, texture `LUI_Gradient`, color 0.25 / 0.25 / 0.25 |
| Power bar | 250 x 10, offset -32, texture `LUI_Minimalist`, class color |
| Bar backgrounds | the bar's own color times 0.4 |
| Castbar border | the same glow texture, thickness 4, black at 0.7 alpha |
| Cast bar | texture `LUI_Gradient`; its empty part `LUI_Minimalist`, 0.15 gray at 0.67; the delay the same texture, 0.11 gray at 0.74 |
| Class resources, runes | texture `LUI_Gradient`, the empty ones 0.08 gray |
| Second resource | texture `LUI_Minimalist` |
| Under the mouse | `media/statusbars/highlightTex.tga`, added at 0.1 |

## Tools

| Tool | What it is for |
|---|---|
| LuaJIT (Lua 5.1 dialect) | runs the offline tests in `tests/` |
| luacheck | lint, configured in `.luacheckrc` |
| PowerShell | runs the scripts: Windows PowerShell 5.1, or PowerShell 7 (`pwsh`) on Linux |
| `tests/run.ps1` | runs all tests and luacheck, or only the named tests |
| wow-ui-sim | simulator of the WoW interface, for screenshots and Lua errors without the game |
| `tools/preview.ps1` | loads the working tree in wow-ui-sim: screenshot, `-ExecLua`, `-Errors`. Uses the simulator of `tools/local.psd1`, or else Docker with `-Client retail` or `forever` |
| `tools/sim/Dockerfile` | the simulator for Docker: both clients and Blizzard's interface files, without the game's textures and fonts. The version is `$simVersion` in `preview.ps1` |
| `tools/textures.lua` | draws the textures in `media/`, run with LuaJIT |
| `tools/libs.ps1` | fills `libs/` (not in git) from the addresses in `.pkgmeta` (needs `svn`), or from a local folder |
| `tools/deploy.ps1` | backs up the `WTF` folder with 7-Zip and copies the addon to the game; `-WhatIf` only shows what it would do |
| `tools/local.psd1` | paths of this computer, not in git; copy `tools/local.example.psd1`. Only `deploy.ps1` cannot do without |
| `/luim ui` in the game | gallery of the UI toolkit |
| BigWigs packager | builds a release from `.pkgmeta` and fetches the libraries |

Libraries in the addon: LibStub, CallbackHandler-1.0, AceDB-3.0, LibSharedMedia-3.0, oUF. No AceAddon,
AceConfig or AceGUI: LUIm has its own module system and draws its settings with `ui/`.

For artwork nothing is decided. Scripts and Blender are the candidates.

## Testing

Tests, luacheck and the preview run without the game and do not replace it: taint, secret values in combat, looks and speed
have to be checked in the client. The owner tests in Forever. Retail has not been available for testing, so say so whenever
something is only checked offline.
