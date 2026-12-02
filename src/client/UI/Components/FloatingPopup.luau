--!strict
-- Fire-and-forget "+1.2K" text that pops in, floats up and fades out, then destroys itself.
--
--   FloatingPopup.spawn(parent, "+1.2K", Color3, UDim2?)   -- position is relative to parent (default: right-middle)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local UITheme = require(ReplicatedStorage:WaitForChild("Shared").Config.UITheme)

local Style = require(script.Parent.Parent.Style)

local FloatingPopup = {}

function FloatingPopup.spawn(parent: Instance, text: string, color: Color3, position: UDim2?)
	local scope = Fusion.scoped(Fusion)
	local jitter = UITheme.PopupJitter
	local start = (position or UDim2.new(1, UITheme.PopupOffset, 0.5, 0))
		+ UDim2.fromOffset(math.random(-jitter.X, jitter.X), math.random(-jitter.Y, jitter.Y))
	local finish = start + UDim2.fromOffset(0, -UITheme.PopupRise)
	local duration = UITheme.PopupDuration

	local started = scope:Value(false)
	local fading = scope:Value(false)

	local positionTween = scope:Tween(
		scope:Computed(function(use)
			return if use(started) then finish else start
		end),
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	)
	local transparency = scope:Tween(
		scope:Computed(function(use)
			return if use(fading) then 1 else 0
		end),
		TweenInfo.new(duration * UITheme.PopupFadeFraction, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	)
	local popScale = scope:Spring(
		scope:Computed(function(use)
			return if use(started) then 1 else 0.3
		end),
		UITheme.PillSpring.speed,
		UITheme.PillSpring.damping
	)

	local label = Style.text(scope, {
		Name = "FloatingPopup",
		Text = text,
		TextColor3 = color,
		TextScaled = false,
		TextSize = UITheme.PopupTextSize,
		Size = UDim2.fromOffset(0, UITheme.PopupTextSize),
		TextXAlignment = Enum.TextXAlignment.Left,
		AnchorPoint = Vector2.new(0, 0.5),
		ZIndex = 20,
	})
	scope:Hydrate(label)({
		AutomaticSize = Enum.AutomaticSize.X,
		Position = positionTween,
		TextTransparency = transparency,
		[Fusion.Children] = { scope:New("UIScale")({ Scale = popScale }) },
	})
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		scope:Hydrate(stroke)({ Transparency = transparency })
	end
	label.Parent = parent

	started:set(true)
	task.delay(duration * UITheme.PopupFadeStart, function()
		fading:set(true)
	end)
	task.delay(duration * math.max(1, UITheme.PopupFadeStart + UITheme.PopupFadeFraction) + 0.05, function()
		Fusion.doCleanup(scope)
	end)
end

return FloatingPopup
