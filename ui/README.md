# UI toolkit

Themed windows, controls and settings pages for World of Warcraft addons, made of plain frames and textures. No libraries.

**Boundary.** Nothing in this folder knows the addon that uses it, its libraries or its saved variables. The host passes in
what it owns (accent color, font, translations, get and set functions). `tests/ui_theme.lua` checks this, so that the folder
can become an addon or a repository of its own.

## Embedding

1. Copy the folder to `<YourAddon>/ui` (icons are loaded from `<YourAddon>/ui/media`).
2. Add `ui\ui.xml` to the TOC. The toolkit is then `UI` in the addon's private table: `local UI = select(2, ...).UI`.
3. Tell it what is yours. Everything is optional:

```lua
UI:Configure({accent = {0.3, 0.6, 1}, font = "Fonts\\FRIZQT__.TTF", strings = {Search = "Suche"}})
UI:SetAccent(r, g, b) -- later, when the color changes
```

`strings` translates the few texts the toolkit shows by itself; the keys are the English texts (search for `UI:String(`).
A new accent is drawn in the next frame, once, however often it changes until then. Closed windows are drawn when they open.
The gallery (`gallery*.lua`, `UI.Gallery:Toggle()`) shows everything and can be left out of `ui.xml`.

## A settings window

```lua
local window = UI:CreateSettingsWindow({
	name = "MyAddonOptions", title = "My Addon", version = "1.0", icon = "Interface\\...",
	footer = {right = {{text = "Done", style = "Primary", onClick = function() window:Hide() end}}},
	groups = {
		{title = "Settings", pages = {
			{id = "general", title = "General", desc = "What this page is about.", sections = {
				{title = "Bags", rows = {
					{kind = "toggle", name = "Open at vendors", desc = "Tooltip text.",
						get = function() return db.vendor end, set = function(value) db.vendor = value end},
				}},
			}},
		}},
	},
})
window:Toggle()
```

(Declare `local window` before the call when a callback uses it.)

**Page:** `{id, title, desc?, sections | tabs = {{id, text, sections}}, children?, overview?}`. Ids are unique in the window.
`sections` is a list or a function returning one; it is called once, when the page is first opened or searched.
`children` is a list of pages, or of groups `{title, pages}`. Such a page leads to a list of its own in the sidebar, with a way
back. If it has sections too they are the first entry, called `overview` or "General".

**Section:** `{title?, note?, hidden?, fold?, action = {text, onClick, hidden?, confirm?, style?}?, rows}`. With `fold` (a boolean, or a function that is
asked when the page is described) a click on the heading folds the section; `true` starts it folded. What the player did lasts until the page is described
anew. The search shows settings of folded sections too. A `note` stands after the title; one that does not fit there goes below it, on as many lines as it needs. `action` is a link in the heading; `confirm` and `style` (of the OK button) are those of a button in a row.

**Row:** two rows share a line when there is room.

| Field | Meaning |
|---|---|
| `kind` | see below |
| `name`, `desc` | label, and text of the tooltip |
| `get`, `set` | `set(value)` returning `false` refuses the value: the old one is shown again |
| `disabled`, `hidden` | asked again after every change on the page |
| `wide` | takes the whole width |
| `width` | width of the control, for dropdown, slider and input |
| `confirm` | `true`, a question, or a function(value) returning a question or `false`: asks before `set` |
| `confirmStyle` | style of the OK button, for example `"Danger"` |
| `keywords` | more words for the search, a text or a list |

`name`, `desc`, `disabled`, `hidden`, a section's `title` and `note`, and a button's `text`, `tooltip` and `disabled` may be functions.

**Errors.** When a function of a row fails, or a value cannot be shown, the row becomes a disabled one with its name and the
word "Error", and the error is reported once. The rest of the page works on. It is tried again when the page is opened or
rebuilt.

**Fields** keep what was typed on Enter, and as soon as a mouse button goes down anywhere else: a button finds the new value.
A comma in a number is a decimal point ("1,5" is one and a half) and never separates thousands ("1,000" is one).
Closing a window keeps what was typed too; if the setting has a `confirm`, the window stays open for the question.

| Kind | Fields of its own |
|---|---|
| `toggle` | |
| `dropdown` | `items` (list or function), `multi`, `placeholder`, `menuWidth`, `filter`. With `multi`: `get(key)`, `set(key, checked)` |
| `slider` | `min`, `max`, `step`, `dragStep` (a coarser one for the thumb), `bigMin`, `bigMax` (for typed values), `percent`, `format`, `setOnRelease` |
| `color` | `hasAlpha`. `get` returns `r, g, b, a` or a table, `set(r, g, b, a)`. Never asks |
| `input` | `help`, `maxLetters`, `numeric`, `min`, `max`, `format`, `parse`. Set on Enter and when the field is left |
| `textarea` | `help`, `height`, `readOnly`, `maxLetters` |
| `buttons` | `buttons = {{text, style?, onClick, tooltip?, width?, disabled?, confirm?}}` |
| `text` | `text`, `font` (a role of the theme, `"Body"` without it) |
| `custom` | `create(parent)` returns `{frame, Measure = function(self, width) -> height?, Refresh?, SetEnabled?}`; `Refresh` returns `true` when the height is another one now; `flush` drops the side margins. `create` can run more than once, see below |
| `break` | not a row: the next one starts a new line |

`create` of a `custom` row runs once for the page, once more when the search shows the row, and again after `RebuildPage` or
`SetPages` if those describe the row with a new table. Every call has to return a new object: keep the state in your settings,
not in the object.

A slider with `confirm` sets its value when it is released. `UI:RegisterRow(kind, definition)` adds a kind (see
`layout/rows.lua`).

### Window methods

| Method | |
|---|---|
| `Show`, `Hide`, `Toggle`, `IsShown` | |
| `OpenPage(id, tab?, row?)` | open a page; a row (its table) is scrolled to and lit up |
| `GetPage()` | id and tab of the open page |
| `RefreshPage()` | show the current values after a change made elsewhere |
| `RebuildPage()` | ask for the sections again, when a list of settings grew or shrank |
| `ForgetSections()` | the same for the pages that are not open, when they are opened next |
| `IsBusy()` | the player is typing, dragging, choosing, answering or searching; `RebuildPage` and `SetPages` would interrupt that |
| `SetPages(groups)` | describe the whole window anew |
| `RefreshFooter()` | ask `hidden = function(window)` of the buttons in the footer again, and `text` where it is a function; happens by itself when a page opens |
| `ShowSearch(shown)`, `Search(text)`, `StopSearch()` | `search = false` in the options leaves the field out |

`UI:CreateWindow` makes the same window without pages: `SetNav`, `SetHeader`, `SetTabs`, and `content` for your own frames.
`UI:CreatePage(parent)` is a page without a window: `frame`, `SetSections`, `Refresh`, `Reveal(row)`, `SetFolded(section, folded)`.

## Controls by themselves

Each has `frame`, `SetValue` (calls nothing back), `GetValue` and `SetEnabled`. The options are listed above each function.

| Function | Options |
|---|---|
| `UI:CreateButton(parent, o)` | `text`, `style` (Plain, Primary, Danger, Link), `width`, `height`, `onClick`, `tooltip`; no value |
| `UI:CreateIconButton(parent, o)` | `icon`, `size`, `glyph`, `onClick`, `tooltip`; no value |
| `UI:CreateToggle(parent, o)` | `value`, `onChange(checked)`, `tooltip` |
| `UI:CreateInput(parent, o)` | `value`, `help`, `width`, `icon`, `maxLetters`, `align`, `numeric`, `min`, `max`, `format`, `parse`, `onChange(text)`, `onCommit(value)`, `onEnter`, `onEscape`, `onArrow`, `tooltip` |
| `UI:CreateTextArea(parent, o)` | `value`, `width`, `height`, `help`, `readOnly`, `selectAll` (by a click, for a text to be copied), `onEscape`, `onChange(text)`, `onCommit(text)` |
| `UI:CreateSlider(parent, o)` | `min`, `max`, `step`, `value`, `bigMin`, `bigMax`, `percent`, `format`, `width`, `onChange(value)`, `onCommit(value)` |
| `UI:CreateDropdown(parent, o)` | `items`, `value`, `multi`, `placeholder`, `width`, `menuWidth`, `filter`, `onChange(value, checked)`, `tooltip` |
| `UI:CreateSwatch(parent, o)` | `value`, `hasAlpha`, `onChange(r, g, b, a)`, `onClose()`, `tooltip` |
| `UI:CreateTabs(parent, o)` | `tabs = {{id, text}}`, `selected`, `pad`, `onSelect(id)` |
| `UI:CreateScroll(parent)` | none; put content in `child` and call `SetContentHeight` |
| `UI:ShowDialog(owner, o)` | `title`, `text`, `input`, `area = {value}` (a long text to be copied, selected already), `buttons = {{text, style, onClick}}`, `onCancel`. Cancelled at once when the owner is not open |

Entries of a dropdown are plain values or `{value, text, font?, texture?, color?, disabled?, header?}`.

## Themes

A theme is a table of data: `Palette`, `Fonts`, `Time`, `Window`, `Page` and `Controls`. `themes/dark.lua` has every token. A
new skin names only what differs:

```lua
UI:RegisterTheme("Paper", {Parent = "Dark", Palette = {Surface = {0.93, 0.92, 0.89, 1}}, Page = {RowHeight = 52}})
UI:SetTheme("Paper") -- restyles everything that is open
```

Colors are palette names, `{r, g, b, a}` or `{Color, Alpha}`; `"Accent"` is the host's color. `false` leaves a fill or an edge
out. Sizes are UI units and are rounded to whole pixels. `tests/fixtures/ui_light_theme.lua` is an example.

`SetTheme` compares a theme with the first one registered (Dark). One with missing or unusable values is refused with an error
that names them, and the old theme stays. A theme without a `Parent` has to define everything.

Your own widgets take part with `UI:Register(widget, order)` and a `Style` method that reads tokens with `UI:Token(...)`.

## Testing

`tests/ui_theme.lua`, `tests/ui_controls.lua` and `tests/ui_layout.lua` run the real files on the frames of
`tests/fixtures/ui_frames.lua`: `tests/run.ps1 ui_theme ui_controls ui_layout` (on Linux with `pwsh` in front).
`tests/ui_fuzz.lua` uses random pages in random ways and names the seed when something breaks; its head says how to run it
longer. Looks, taint and speed have to be checked in the game.

## Known limits

- Rows are made for every setting of the open page, not only for those in sight. Hundreds are fine, thousands are not.
- The client cannot free frames. Rows are reused, but a `custom` row keeps its frames as long as its page is described.
- The search folds the case and accents of Latin letters and the case of Russian ones. Other scripts have to match exactly.
- The search reads names when it starts and shows at most 60 settings.
- Headings in capitals are left as they are when they have letters outside of ASCII.
- One dialog and one menu can be open at a time.
