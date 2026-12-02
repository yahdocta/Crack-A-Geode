--!strict
-- Rounded counter pill: icon bubble + abbreviated number that counts to its new value and pops on change.
--
--   StatPill(scope, {
--       Name = "Cash", Icon = "💵", Color = Color3, PopupColor = Color3, Size = UDim2,
--       Amount = Value<number?>,   -- nil shows "..." (not loaded). The first number shows instantly (no pop);
--                                  -- later changes count up/down, bump the scale and (if increased) float "+X".
--   })

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FormatNumber = require(Shared.Util.FormatNumber)
local UITheme = require(Shared.Config.UITheme)

local Style = require(script.Parent.Parent.Style)
local FloatingPopup = require(script.Parent.FloatingPopup)

type Scope = Style.Scope
type UsedAs<T> = Fusion.UsedAs<T>

export type Props = {
	Name: string?,
	Icon: string,
	Color: Color3,
	PopupColor: Color3?,
	Size: UsedAs<UDim2>,
	Position: UsedAs<UDim2>?,
	LayoutOrder: number?,
	Amount: Fusion.Value<number?>,
}

local function easeOut(alpha: number): number
	return 1 - (1 - alpha) ^ 3
end

local function StatPill(scope: Scope, props: Props): Instance
	local displayed = scope:Value(nil :: number?)
	local popScale = scope:Spring(scope:Value(1), UITheme.PillSpring.speed, UITheme.PillSpring.damping)

	-- Count animation state
	local fromValue, toValue, elapsed = 0, 0, 0
	local animating = false

	local popupLayer = scope:New("Frame")({
		Name = "PopupLayer",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 10,
	})

	local function onAmountChanged()
		local target = Fusion.peek(props.Amount)
		local current = Fusion.peek(displayed)
		if target == nil or current == nil then
			-- Not loaded yet / first value: show instantly, no pop or popup.
			animating = false
			if target ~= nil then
				toValue = target
			end
			displayed:set(target)
			return
		end
		if target == toValue and animating then
			return
		end
		local previousTarget = if animating then toValue else current
		fromValue, toValue, elapsed = current, target, 0
		animating = true
		popScale:setPosition(UITheme.PillPopScale)
		local gained = target - previousTarget
		if gained > 0 then
			FloatingPopup.spawn(
				popupLayer,
				"+" .. FormatNumber.format(gained),
				props.PopupColor or props.Color,
				UDim2.new(1, UITheme.PopupOffset, 0.5, 0)
			)
		end
	end

	table.insert(scope, scope:Observer(props.Amount):onChange(onAmountChanged))
	displayed:set(Fusion.peek(props.Amount))
	if Fusion.peek(displayed) ~= nil then
		toValue = Fusion.peek(displayed) :: number
	end

	table.insert(
		scope,
		RunService.RenderStepped:Connect(function(dt)
			if not animating then
				return
			end
			elapsed += dt
			local alpha = math.min(elapsed / UITheme.CountDuration, 1)
			displayed:set(fromValue + (toValue - fromValue) * easeOut(alpha))
			if alpha >= 1 then
				animating = false
				displayed:set(toValue)
			end
		end)
	)

	local text = scope:Computed(function(use)
		local value = use(displayed)
		return if value == nil then "..." else FormatNumber.format(value)
	end)

	return scope:New("Frame")({
		Name = props.Name or "StatPill",
		BackgroundTransparency = 1,
		Size = props.Size,
		Position = props.Position,
		LayoutOrder = props.LayoutOrder,

		[Fusion.Children] = {
			popupLayer,
			scope:New("Frame")({
				Name = "Pill",
				BackgroundColor3 = Color3.new(1, 1, 1),
				Size = UDim2.fromScale(1, 1),
				[Fusion.Children] = {
					Style.corner(scope, UITheme.PillCornerRadius),
					Style.stroke(scope),
					Style.gradient(scope, props.Color),
					scope:New("UIScale")({ Scale = popScale }),
					-- Icon bubble on the left, slightly overhanging the pill
					scope:New("Frame")({
						Name = "IconBubble",
						BackgroundColor3 = Color3.new(1, 1, 1),
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.new(0, -6, 0.5, 0),
						Size = UDim2.fromScale(1.2, 1.2),
						SizeConstraint = Enum.SizeConstraint.RelativeYY,
						[Fusion.Children] = {
							Style.corner(scope, UITheme.PillCornerRadius),
							Style.stroke(scope),
							Style.gradient(scope, props.Color:Lerp(Color3.new(1, 1, 1), 0.3)),
							Style.text(scope, {
								Name = "Icon",
								Text = props.Icon,
								Size = UDim2.fromScale(0.7, 0.7),
								Position = UDim2.fromScale(0.5, 0.5),
								AnchorPoint = Vector2.new(0.5, 0.5),
							}),
						},
					}),
					Style.text(scope, {
						Name = "Amount",
						Text = text,
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -16, 0.5, 0),
						Size = UDim2.new(1, -96, 0.72, 0),
						TextXAlignment = Enum.TextXAlignment.Left,
					}),
				},
			}),
		},
	})
end

return StatPill
