--!strict
-- Big rounded gradient button with a thick outline that springs bigger on hover and squishes on press.
--
--   BubbleButton(scope, {
--       Name = "Shop", Text = "Shop", Icon = "🛒", Color = Color3, Size = UDim2, OnActivated = fn,
--       Selected = Value<boolean>?,   -- keeps the button "puffed up" (e.g. while its window is open)
--       Radius = UDim?,                -- default UITheme.CornerRadius
--   })
--
-- With Icon + Text the icon fills the top and the label sits at the bottom; with only one of them it fills the button.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local UITheme = require(ReplicatedStorage:WaitForChild("Shared").Config.UITheme)

local Style = require(script.Parent.Parent.Style)

type Scope = Style.Scope
type UsedAs<T> = Fusion.UsedAs<T>

export type Props = {
	Name: string?,
	Text: UsedAs<string>?,
	Icon: UsedAs<string>?,
	Color: UsedAs<Color3>,
	Size: UsedAs<UDim2>,
	Position: UsedAs<UDim2>?,
	AnchorPoint: UsedAs<Vector2>?,
	LayoutOrder: number?,
	ZIndex: number?,
	Radius: UDim?,
	Selected: UsedAs<boolean>?,
	OnActivated: () -> (),
}

local function isPointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function BubbleButton(scope: Scope, props: Props): Instance
	local hovering = scope:Value(false)
	local pressed = scope:Value(false)

	local goalScale = scope:Computed(function(use)
		if use(pressed) then
			return UITheme.ButtonPressScale
		elseif use(hovering) or (props.Selected ~= nil and use(props.Selected)) then
			return UITheme.ButtonHoverScale
		end
		return 1
	end)
	local scale = scope:Spring(goalScale, UITheme.ButtonSpring.speed, UITheme.ButtonSpring.damping)

	-- A press that ends anywhere (e.g. a touch sliding off the button) must release the squish.
	table.insert(
		scope,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if isPointer(input) then
				pressed:set(false)
			end
		end)
	)

	local children: { Instance } = {
		Style.corner(scope, props.Radius),
		Style.stroke(scope),
		Style.gradient(scope, props.Color),
		scope:New("UIScale")({ Scale = scale }),
	}

	local hasIcon = props.Icon ~= nil
	local hasText = props.Text ~= nil
	if hasIcon then
		table.insert(
			children,
			Style.text(scope, {
				Name = "Icon",
				Text = props.Icon :: UsedAs<string>,
				Size = if hasText then UDim2.fromScale(0.8, 0.6) else UDim2.fromScale(0.75, 0.75),
				Position = if hasText then UDim2.fromScale(0.5, 0.06) else UDim2.fromScale(0.5, 0.5),
				AnchorPoint = if hasText then Vector2.new(0.5, 0) else Vector2.new(0.5, 0.5),
			})
		)
	end
	if hasText then
		table.insert(
			children,
			Style.text(scope, {
				Name = "Label",
				Text = props.Text :: UsedAs<string>,
				Size = if hasIcon then UDim2.fromScale(0.92, 0.3) else UDim2.fromScale(0.85, 0.7),
				Position = if hasIcon then UDim2.fromScale(0.5, 0.94) else UDim2.fromScale(0.5, 0.5),
				AnchorPoint = if hasIcon then Vector2.new(0.5, 1) else Vector2.new(0.5, 0.5),
			})
		)
	end

	return scope:New("TextButton")({
		Name = props.Name or "BubbleButton",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(1, 1, 1), -- tinted by the UIGradient
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,

		[Fusion.OnEvent("InputBegan")] = function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseMovement then
				hovering:set(true)
			elseif isPointer(input) then
				pressed:set(true)
			end
		end,
		[Fusion.OnEvent("InputEnded")] = function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseMovement then
				hovering:set(false)
			elseif isPointer(input) then
				pressed:set(false)
			end
		end,
		[Fusion.OnEvent("MouseLeave")] = function()
			hovering:set(false)
			pressed:set(false)
		end,
		[Fusion.OnEvent("Activated")] = function()
			pressed:set(false)
			props.OnActivated()
		end,

		[Fusion.Children] = children,
	})
end

return BubbleButton
