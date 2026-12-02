--!strict
-- Shared building blocks for the bubbly look: gradient fill, thick outline, rounded corners, outlined cartoon text.
-- Every function takes a Fusion scope and returns an Instance to drop into [Children].

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local UITheme = require(ReplicatedStorage:WaitForChild("Shared").Config.UITheme)

export type Scope = Fusion.Scope<typeof(Fusion)>
type UsedAs<T> = Fusion.UsedAs<T>

local Style = {}

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

function Style.gradientSequence(color: Color3): ColorSequence
	return ColorSequence.new(color:Lerp(WHITE, UITheme.GradientLighten), color:Lerp(BLACK, UITheme.GradientDarken))
end

-- Vertical light-to-dark gradient. The parent's BackgroundColor3 should be white so the gradient shows true colors.
function Style.gradient(scope: Scope, color: UsedAs<Color3>): Instance
	return scope:New("UIGradient")({
		Rotation = 90,
		Color = scope:Computed(function(use)
			return Style.gradientSequence(use(color))
		end),
	})
end

-- Thick dark border around a GuiObject.
function Style.stroke(scope: Scope, thickness: number?): Instance
	return scope:New("UIStroke")({
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = UITheme.Colors.Stroke,
		Thickness = thickness or UITheme.StrokeThickness,
		LineJoinMode = Enum.LineJoinMode.Round,
	})
end

function Style.corner(scope: Scope, radius: UDim?): Instance
	return scope:New("UICorner")({
		CornerRadius = radius or UITheme.CornerRadius,
	})
end

export type TextProps = {
	Name: string?,
	Text: UsedAs<string>,
	Size: UsedAs<UDim2>?,
	Position: UsedAs<UDim2>?,
	AnchorPoint: UsedAs<Vector2>?,
	TextColor3: UsedAs<Color3>?,
	TextXAlignment: Enum.TextXAlignment?,
	TextScaled: boolean?,
	TextSize: number?,
	LayoutOrder: number?,
	ZIndex: number?,
	StrokeThickness: number?,
}

-- Bold cartoon text with a dark outline. TextScaled by default (fills Size).
function Style.text(scope: Scope, props: TextProps): Instance
	local scaled = if props.TextScaled == nil then props.TextSize == nil else props.TextScaled
	return scope:New("TextLabel")({
		Name = props.Name or "Text",
		BackgroundTransparency = 1,
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		FontFace = UITheme.Font,
		Text = props.Text,
		TextColor3 = props.TextColor3 or UITheme.Colors.Text,
		TextScaled = scaled,
		TextSize = props.TextSize or 24,
		TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Center,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		[Fusion.Children] = {
			scope:New("UIStroke")({
				ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
				Color = UITheme.Colors.Stroke,
				Thickness = props.StrokeThickness or UITheme.TextStrokeThickness,
				LineJoinMode = Enum.LineJoinMode.Round,
			}),
		},
	})
end

return Style
