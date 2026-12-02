--!strict
-- Centered bubbly panel with a title badge and a round X close button. Springs open (bouncy scale-in) and
-- shrinks away when closed; it stays Visible until the close animation has finished.
--
--   Window(scope, {
--       Name = "Shop", Title = "Shop", Icon = "🛒", Color = Color3, IsOpen = UsedAs<boolean>,
--       OnClose = fn, Content = Child,   -- content is parented to the window's "Content" frame
--   })

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local UITheme = require(ReplicatedStorage:WaitForChild("Shared").Config.UITheme)

local Style = require(script.Parent.Parent.Style)
local BubbleButton = require(script.Parent.BubbleButton)

type Scope = Style.Scope
type UsedAs<T> = Fusion.UsedAs<T>

export type Props = {
	Name: string?,
	Title: string,
	Icon: string?,
	Color: Color3,
	IsOpen: UsedAs<boolean>,
	OnClose: () -> (),
	Content: Fusion.Child?,
}

local HIDDEN_SCALE = 0.02

local function Window(scope: Scope, props: Props): Instance
	local size = UITheme.WindowSize
	local titleHeight = UITheme.WindowTitleHeight
	local closeSize = UITheme.CloseButtonSize

	local scale = scope:Spring(
		scope:Computed(function(use)
			return if use(props.IsOpen) then 1 else 0
		end),
		UITheme.WindowSpring.speed,
		UITheme.WindowSpring.damping
	)
	-- Start closed without animating in on creation.
	scale:setPosition(if Fusion.peek(props.IsOpen) then 1 else 0)

	local title = if props.Icon then `{props.Icon} {props.Title}` else props.Title

	return scope:New("Frame")({
		Name = props.Name or "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = UITheme.Colors.WindowBody,
		Visible = scope:Computed(function(use)
			return use(props.IsOpen) or use(scale) > HIDDEN_SCALE
		end),
		ZIndex = 2,

		[Fusion.Children] = {
			Style.corner(scope, UDim.new(0, 28)),
			Style.stroke(scope, UITheme.StrokeThickness + 2),
			scope:New("UIScale")({
				Scale = scope:Computed(function(use)
					return math.max(use(scale), 0)
				end),
			}),

			-- Title badge straddling the top edge
			scope:New("Frame")({
				Name = "TitleBar",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.new(0.55, 0, 0, titleHeight),
				BackgroundColor3 = Color3.new(1, 1, 1),
				ZIndex = 3,
				[Fusion.Children] = {
					Style.corner(scope, UITheme.PillCornerRadius),
					Style.stroke(scope),
					Style.gradient(scope, props.Color),
					Style.text(scope, {
						Name = "Title",
						Text = title,
						Size = UDim2.fromScale(0.85, 0.72),
						Position = UDim2.fromScale(0.5, 0.5),
						AnchorPoint = Vector2.new(0.5, 0.5),
						ZIndex = 3,
					}),
				},
			}),

			BubbleButton(scope, {
				Name = "CloseButton",
				Text = UITheme.Icons.Close,
				Color = UITheme.Colors.Close,
				Radius = UITheme.PillCornerRadius,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(1, -10, 0, 10),
				Size = UDim2.fromOffset(closeSize, closeSize),
				ZIndex = 3,
				OnActivated = props.OnClose,
			}),

			-- Inner content area
			scope:New("Frame")({
				Name = "Content",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -20),
				Size = UDim2.new(1, -40, 1, -(titleHeight / 2 + 40)),
				BackgroundColor3 = UITheme.Colors.WindowInner,
				ZIndex = 2,
				[Fusion.Children] = {
					Style.corner(scope),
					scope:New("UIPadding")({
						PaddingTop = UDim.new(0, 12),
						PaddingBottom = UDim.new(0, 12),
						PaddingLeft = UDim.new(0, 12),
						PaddingRight = UDim.new(0, 12),
					}),
					props.Content :: any, -- caller-provided Fusion.Child
				},
			}),
		},
	})
end

return Window
