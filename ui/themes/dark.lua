--- The dark theme: charcoal surfaces, light text and the host's accent color. It is also the parent other themes build on.
-- Data only. Sizes are UI units; widgets round them to whole pixels.

local _, ns = ...
local UI = ns.UI

UI:RegisterTheme("Dark", {
	Palette = {
		White = {1, 1, 1, 1},
		Black = {0, 0, 0, 1},
		Accent = {0.29, 0.62, 0.95, 1},
		-- Marks drawn on top of the accent use whichever of these two is readable.
		Dark = {0.07, 0.08, 0.10, 1},
		Light = {0.97, 0.98, 1, 1},

		Surface = {0.075, 0.082, 0.098, 0.97},
		Raised = {0.110, 0.120, 0.142, 0.99},
		Field = {0.135, 0.147, 0.172, 1},
		FieldHover = {0.170, 0.185, 0.215, 1},
		FieldPressed = {0.100, 0.109, 0.129, 1},
		Track = {0.225, 0.243, 0.280, 1},
		Line = {0.72, 0.79, 0.90, 1},

		Text = {0.925, 0.937, 0.957, 1},
		TextSoft = {0.735, 0.765, 0.815, 1},
		TextMuted = {0.545, 0.580, 0.640, 1},
		Danger = {0.94, 0.38, 0.36, 1},
	},

	-- Shadow is the strength of a one-unit black shadow, nil for none.
	Fonts = {
		WindowTitle = {Size = 19, Color = "Text", Shadow = 0.6},
		WindowVersion = {Size = 11, Color = "TextMuted"},
		NavGroup = {Size = 11, Color = "Accent"},
		NavItem = {Size = 13, Color = "TextSoft"},
		NavItemHover = {Size = 13, Color = "Text"},
		NavItemSelected = {Size = 13, Color = "Text"},
		PageTitle = {Size = 25, Color = "Text", Shadow = 0.6},
		PageDescription = {Size = 13, Color = "TextSoft"},
		Section = {Size = 11, Color = "TextMuted"},
		Fold = {Size = 11, Color = "TextSoft"},
		Label = {Size = 13, Color = "Text"},
		Body = {Size = 13, Color = "TextSoft"},
		Muted = {Size = 12, Color = "TextMuted"},
		Button = {Size = 12, Color = "Text"},
		ButtonPrimary = {Size = 12, Color = "Text"},
		ButtonDanger = {Size = 12, Color = "Danger"},
		ButtonLink = {Size = 12, Color = "TextSoft"},
		ButtonLinkHover = {Size = 12, Color = "Accent"},
		Input = {Size = 12, Color = "Text"},
		InputHelp = {Size = 12, Color = "TextMuted"},
		MenuItem = {Size = 12, Color = "Text"},
		MenuItemSelected = {Size = 12, Color = "Accent"},
		MenuItemDisabled = {Size = 12, Color = "TextMuted"},
		MenuHeader = {Size = 11, Color = "TextMuted"},
		Tab = {Size = 13, Color = "TextMuted"},
		TabHover = {Size = 13, Color = "TextSoft"},
		TabSelected = {Size = 13, Color = "Text"},
		DialogTitle = {Size = 16, Color = "Text", Shadow = 0.6},
		DialogText = {Size = 13, Color = "TextSoft"},
	},

	Time = {
		Window = 0.16,
		Scroll = 0.14,
		Fade = 0.20,
		Toggle = 0.18,
		Tabs = 0.22,
		Nav = 0.20,
		-- How long a setting found by the search stays lit, and how long typing rests before the search runs.
		Flash = 1.6,
		SearchDelay = 0.15,
	},

	Window = {
		Width = 1000, Height = 720,
		-- The largest share of the screen a window may take before it is scaled down.
		ScreenShare = 0.95,
		Fill = "Surface",
		Wash = {Color = "Accent", Gradient = {"VERTICAL", 0, 0.10}, Height = 190},
		Edge = {Color = "Line", Alpha = 0.24, Size = 1},
		Outline = {Color = "Black", Alpha = 0.85, Size = 1, Outset = 1},
		Sidebar = {
			Width = 232, Pad = 14,
			Fill = {Color = "Black", Alpha = 0.26},
			Line = {Color = "Line", Alpha = 0.13, Size = 1},
		},
		Brand = {
			Height = 72, IconSize = 26, Gap = 11, IconColor = "Accent",
			Line = {Color = "Accent", Gradient = {"HORIZONTAL", 0.75, 0}, Size = 1},
		},
		-- Room for a field under the brand, used while the search host is shown.
		Search = {Top = 14, Height = 26},
		Nav = {
			Top = 14, Bottom = 40,
			GroupHeight = 24, GroupGap = 14, ItemHeight = 28, Indent = 15,
			Hover = {Color = "Line", Alpha = 0.055},
			Selected = {Color = "Line", Alpha = 0.105},
			Marker = "Accent", MarkerWidth = 3,
			-- The glyph of the way back and the arrow of pages that lead to a list of their own.
			Icon = "TextMuted", IconActive = "Text", IconSize = 12, IconGap = 8, ArrowSize = 10,
			-- How far a new list slides in.
			Slide = 60,
		},
		Version = {Bottom = 13},
		Header = {Height = 100, Pad = 32, TitleTop = 25, DescriptionGap = 6},
		Close = {Size = 26, Glyph = 14, Inset = 13},
		-- Room for tabs between the header and the content, used while the tabs host is shown.
		Tabs = {Height = 34},
		Footer = {
			Height = 56, Pad = 24, Gap = 8,
			Fill = {Color = "Black", Alpha = 0.14},
			Line = {Color = "Line", Alpha = 0.13, Size = 1},
		},
	},

	-- Pages of settings: rows on cards under small headings.
	Page = {
		Pad = 32, Top = 14, Bottom = 28,
		SectionGap = 22, TitleHeight = 26, TitleGap = 9, NoteGap = 10, NoteSpace = 3,
		RowHeight = 44, RowPad = 14, RowSpace = 9, ButtonGap = 8,
		-- Sections that can be folded: the line with the heading, and the space between two of them.
		Fold = {Height = 36, Gap = 8, ChevronSize = 11, ChevronGap = 9, Chevron = "TextMuted", ChevronHover = "Text"},
		-- Two columns while each gets this much. A control gives way for a name down to MinControl.
		MinColumn = 300, MinLabel = 110, MinControl = 110,
		DisabledAlpha = 0.45,
		Card = {Color = "Line", Alpha = 0.035},
		Divider = {Color = "Line", Alpha = 0.085, Size = 1},
		Hover = {Color = "Line", Alpha = 0.045},
		Flash = {Color = "Accent", Alpha = 0.28},
	},

	Controls = {
		DisabledAlpha = 0.4,
		Button = {
			Height = 26, Pad = 16, MinWidth = 78,
			Plain = {
				Fill = "Field", Hover = "FieldHover", Pressed = "FieldPressed",
				Edge = {Color = "Line", Alpha = 0.24, Size = 1}, HoverEdge = {Color = "Line", Alpha = 0.50, Size = 1},
				Font = "Button",
			},
			Primary = {
				Fill = {Color = "Accent", Alpha = 0.24}, Hover = {Color = "Accent", Alpha = 0.38}, Pressed = {Color = "Accent", Alpha = 0.15},
				Edge = {Color = "Accent", Alpha = 0.70, Size = 1}, HoverEdge = {Color = "Accent", Alpha = 1, Size = 1},
				Font = "ButtonPrimary",
			},
			Danger = {
				Fill = {Color = "Danger", Alpha = 0.12}, Hover = {Color = "Danger", Alpha = 0.23}, Pressed = {Color = "Danger", Alpha = 0.07},
				Edge = {Color = "Danger", Alpha = 0.50, Size = 1}, HoverEdge = {Color = "Danger", Alpha = 0.90, Size = 1},
				Font = "ButtonDanger",
			},
			Link = {
				Fill = false, Hover = false, Pressed = false, Edge = false, HoverEdge = false,
				Font = "ButtonLink", HoverFont = "ButtonLinkHover", Pad = 6, MinWidth = 0,
			},
		},
		Toggle = {
			Width = 36, Height = 18, KnobSize = 12,
			Off = "Track", On = {Color = "Accent", Alpha = 0.85},
			Hover = {Color = "White", Alpha = 0.07},
			Edge = {Color = "Line", Alpha = 0.22, Size = 1}, HoverEdge = {Color = "Line", Alpha = 0.50, Size = 1},
			Knob = "TextSoft", KnobOn = "OnAccent",
		},
		-- Single-line fields, and the box of the multi-line area.
		Input = {
			Width = 170, Height = 26, Pad = 9, IconSize = 13, IconGap = 7, IconColor = "TextMuted",
			Fill = "Field", FocusFill = "FieldPressed",
			Edge = {Color = "Line", Alpha = 0.22, Size = 1}, HoverEdge = {Color = "Line", Alpha = 0.45, Size = 1},
			FocusEdge = {Color = "Accent", Alpha = 0.90, Size = 1},
		},
		TextArea = {Width = 400, Height = 120, Pad = 9},
		Slider = {
			TrackWidth = 120, TrackSize = 4, ThumbSize = 12, FieldWidth = 48, Gap = 10,
			Track = "Track", Fill = {Color = "Accent", Alpha = 0.90},
			Thumb = "TextSoft", ThumbHover = "Text",
		},
		Dropdown = {
			Width = 170, Height = 26, Pad = 10, ChevronSize = 12, ChevronGap = 8, PreviewInset = 2,
			Fill = "Field", Hover = "FieldHover", Pressed = "FieldPressed", OpenFill = "FieldPressed",
			Edge = {Color = "Line", Alpha = 0.22, Size = 1}, HoverEdge = {Color = "Line", Alpha = 0.45, Size = 1},
			OpenEdge = {Color = "Accent", Alpha = 0.90, Size = 1},
			Chevron = "TextMuted", ChevronHover = "Text",
		},
		Menu = {
			ItemHeight = 24, MaxRows = 14, Pad = 4, TextPad = 8, Gap = 3, Margin = 8,
			-- LongWidth is for lists too long to measure.
			MinWidth = 120, LongWidth = 240, MaxWidth = 420,
			CheckSize = 12, CheckGap = 8, DotSize = 10, DotGap = 8,
			PreviewInset = 2, PreviewColor = {Color = "Accent", Alpha = 0.55},
			Fill = "Raised", Hover = {Color = "Line", Alpha = 0.12}, CheckColor = "Accent",
			Edge = {Color = "Line", Alpha = 0.28, Size = 1}, Outline = {Color = "Black", Alpha = 0.85, Size = 1, Outset = 1},
		},
		Swatch = {
			Width = 36, Height = 18,
			Edge = {Color = "Line", Alpha = 0.45, Size = 1}, HoverEdge = {Color = "White", Alpha = 0.95, Size = 1},
			BoardDark = {0.30, 0.30, 0.30, 1}, BoardLight = {0.62, 0.62, 0.62, 1},
		},
		Tabs = {
			Height = 34, Gap = 28, MinGap = 12,
			Marker = "Accent", MarkerHeight = 2,
			Line = {Color = "Line", Alpha = 0.13, Size = 1},
		},
		Dialog = {
			Width = 380, AreaWidth = 520, AreaHeight = 170, Pad = 22, Gap = 12, ButtonTop = 6, ButtonGap = 8,
			Scrim = {Color = "Black", Alpha = 0.60}, Fill = "Raised",
			Edge = {Color = "Line", Alpha = 0.34, Size = 1}, Outline = {Color = "Black", Alpha = 0.85, Size = 1, Outset = 1},
		},
		IconButton = {
			Color = "TextSoft", HoverColor = "Text",
			Hover = {Color = "Line", Alpha = 0.10}, Pressed = {Color = "Line", Alpha = 0.05},
		},
		Scroll = {
			-- Zone takes the mouse; the visible bar is Size wide inside it, HoverSize while used.
			Zone = 12, Inset = 2, Size = 4, HoverSize = 6, MinThumb = 28, Step = 66,
			Track = {Color = "Line", Alpha = 0.05},
			Thumb = {Color = "Line", Alpha = 0.55},
			ThumbActive = "Accent",
			-- Alpha of the whole bar while the pointer is elsewhere, and how long it stays bright after scrolling.
			IdleAlpha = 0.45, Linger = 0.9,
		},
	},
})

UI:SetTheme("Dark")
