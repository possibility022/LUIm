-- A theme as different from the dark one as it gets, to prove that nothing of a look is written into the toolkit.
-- Only for tests: dofile("tests/fixtures/ui_light_theme.lua")(UI) registers it as "TestLight".
return function(UI)
	UI:RegisterTheme("TestLight", {
		Parent = "Dark",
		Palette = {
			Surface = {0.93, 0.92, 0.89, 1}, Raised = {0.98, 0.98, 0.96, 1}, Field = {1, 1, 1, 1}, FieldHover = {0.96, 0.95, 0.92, 1},
			FieldPressed = {0.90, 0.89, 0.86, 1}, Track = {0.76, 0.75, 0.72, 1}, Line = {0.25, 0.22, 0.18, 1},
			Text = {0.13, 0.12, 0.10, 1}, TextSoft = {0.30, 0.28, 0.25, 1}, TextMuted = {0.48, 0.45, 0.41, 1}, Danger = {0.75, 0.15, 0.12, 1},
		},
		Fonts = {
			PageTitle = {Size = 30, Color = "Accent", Shadow = false}, WindowTitle = {Shadow = false}, DialogTitle = {Shadow = false},
			Label = {Size = 14}, Section = {Size = 12, Color = "Accent"},
		},
		Window = {
			Width = 940, Wash = false, Sidebar = {Width = 210, Fill = {Color = "Line", Alpha = 0.10}},
			Footer = {Fill = {Color = "Line", Alpha = 0.05}}, Header = {Pad = 26, Height = 104},
		},
		Page = {
			Pad = 26, SectionGap = 28, TitleHeight = 28, RowHeight = 52, RowPad = 18, MinColumn = 280,
			Card = {Color = "White", Alpha = 0.75}, Hover = {Color = "Accent", Alpha = 0.10},
		},
		Controls = {Toggle = {Width = 44, Height = 22, KnobSize = 14}, Dropdown = {Width = 150, Height = 30}, Input = {Width = 150, Height = 30}},
	})
end
