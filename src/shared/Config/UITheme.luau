--!strict
-- UI tuning: palette, rarity colors, font, sizes and animation feel for the poppy/bubbly HUD (docs/ART_STYLE.md).
-- All pixel sizes are authored for REFERENCE_RESOLUTION and scaled per device by UIController (UIScale).

export type SideButton = {
	id: string, -- window id it toggles (UIController.registerWindow uses the same id)
	label: string,
	icon: string,
	color: Color3,
}

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

local RARITY_ORDER: { string } = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }
table.freeze(RARITY_ORDER)

-- docs/GAME_DESIGN.md "Geodes & rarity"
local RARITY: { [string]: Color3 } = {
	Common = hex("B0C3D9"),
	Uncommon = hex("5E98D9"),
	Rare = hex("4B69FF"),
	Epic = hex("8847FF"),
	Legendary = hex("D32CE6"),
	Mythic = hex("EB4B4B"),
	Secret = hex("E4AE39"),
}
table.freeze(RARITY)

local COLORS = table.freeze({
	Stroke = hex("1E1633"), -- thick dark outline around everything
	Text = Color3.new(1, 1, 1),
	TextDark = hex("2A2140"),
	Cash = hex("4CD964"),
	CashPopup = hex("7CFF8A"),
	Skill = hex("FFA62B"),
	SkillPopup = hex("FFD35C"),
	Shop = hex("FFC93C"),
	Pickaxes = hex("4FB3FF"),
	Rebirth = hex("C86BFF"),
	Index = hex("FF6FAE"),
	Close = hex("FF4F5E"),
	WindowBody = hex("FFF4DC"),
	WindowInner = hex("FFE7B8"),
	Loading = hex("6C7BFF"),
	Backdrop = Color3.new(0, 0, 0),
})

local SIDE_BUTTONS: { SideButton } = {
	{ id = "Shop", label = "Shop", icon = "🛒", color = COLORS.Shop },
	{ id = "Pickaxes", label = "Pickaxes", icon = "⚒️", color = COLORS.Pickaxes },
	{ id = "Rebirth", label = "Rebirth", icon = "🔄", color = COLORS.Rebirth },
	{ id = "Index", label = "Index", icon = "📖", color = COLORS.Index },
}
for _, button in SIDE_BUTTONS do
	table.freeze(button)
end
table.freeze(SIDE_BUTTONS)

return table.freeze({
	Font = Font.fromEnum(Enum.Font.FredokaOne),
	Colors = COLORS,
	Rarity = RARITY,
	RarityOrder = RARITY_ORDER,
	SideButtons = SIDE_BUTTONS, -- HUD side buttons, top-left to bottom-right

	Icons = table.freeze({
		Cash = "💵",
		MineSkill = "⛏️",
		Close = "X",
	}),

	-- Gradient fills: top = color lerped toward white, bottom = color lerped toward black.
	GradientLighten = 0.35,
	GradientDarken = 0.18,

	CornerRadius = UDim.new(0, 18),
	PillCornerRadius = UDim.new(1, 0), -- fully round
	StrokeThickness = 4,
	TextStrokeThickness = 3,

	-- Device scaling: UIScale = clamp(min(viewport / REFERENCE_RESOLUTION), MIN, MAX).
	ReferenceResolution = Vector2.new(1280, 720),
	MinScale = 0.55, -- keeps side buttons >= ~48px on phones (44px tap target)
	MaxScale = 1.5,

	-- Layout (reference pixels)
	ScreenPadding = 16,
	StatPillSize = Vector2.new(230, 56),
	StatPillGap = 10,
	SideButtonSize = 88,
	SideButtonGap = 12,
	SideButtonColumns = 4, -- one row under the counters
	WindowSize = Vector2.new(620, 420),
	WindowCornerRadius = UDim.new(0, 28),
	WindowContentMargin = 20, -- gap between the window edge and its inner content panel
	WindowContentPadding = 12, -- UIPadding inside the content panel
	CloseButtonInset = 10, -- close X center sits this far in from the window's top-right corner
	WindowTitleHeight = 56,
	CloseButtonSize = 56,
	BackdropTransparency = 0.55,
	BackdropFadeTime = 0.2,
	LoadingBadgeSize = Vector2.new(220, 48),
	ComingSoonText = "Coming soon!",
	LoadingText = "Loading...",

	-- Animation feel. Springs: speed = how fast (higher = snappier), damping < 1 = bouncy overshoot.
	ButtonSpring = table.freeze({ speed = 35, damping = 0.45 }),
	ButtonHoverScale = 1.08,
	ButtonPressScale = 0.9,
	WindowSpring = table.freeze({ speed = 28, damping = 0.6 }),
	PillSpring = table.freeze({ speed = 16, damping = 0.4 }),
	PillPopScale = 1.25, -- counter scale bump when its value changes
	CountDuration = 0.6, -- seconds a counter takes to count to its new value
	PopupRise = 70, -- reference pixels a "+X" popup floats up
	PopupDuration = 1.1,
	PopupFadeStart = 0.6, -- fraction of PopupDuration before the fade-out starts
	PopupFadeFraction = 0.4, -- fraction of PopupDuration the fade-out takes
	PopupOffset = 12, -- reference pixels between a counter's right edge and its popups
	PopupJitter = Vector2.new(18, 10), -- max random +/- offset so rapid popups don't stack exactly
	PopupTextSize = 34,
})
