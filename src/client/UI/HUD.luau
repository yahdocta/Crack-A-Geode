--!strict
-- Always-on HUD: Cash and ⛏️ Mine Skill counters (top-left), side buttons that toggle windows (left), and a
-- "Loading..." badge until ClientData has its first snapshot. Built by UIController inside its scaled root, so
-- sizes are reference pixels (UITheme.ReferenceResolution).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local UITheme = require(ReplicatedStorage:WaitForChild("Shared").Config.UITheme)

local ClientData = require(script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("ClientData"))
local Style = require(script.Parent.Style)
local BubbleButton = require(script.Parent.Components.BubbleButton)
local StatPill = require(script.Parent.Components.StatPill)

type Scope = Style.Scope

export type Props = {
	openWindow: Fusion.Value<string?>,
	toggleWindow: (id: string) -> (),
}

local HUD = {}

-- Fusion Value mirroring a numeric data path (nil until ClientData is ready).
local function observeNumber(scope: Scope, path: { string }): Fusion.Value<number?>
	local value = scope:Value(nil :: number?)
	table.insert(
		scope,
		ClientData.observe(path, function(newValue: any)
			value:set(if type(newValue) == "number" then newValue else nil)
		end)
	)
	return value
end

local function buildCounters(scope: Scope): Instance
	local pill = UITheme.StatPillSize
	return scope:New("Frame")({
		Name = "Counters",
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Size = UDim2.fromOffset(pill.X, pill.Y * 2 + UITheme.StatPillGap),
		[Fusion.Children] = {
			scope:New("UIListLayout")({
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, UITheme.StatPillGap),
			}),
			StatPill(scope, {
				Name = "Cash",
				Icon = UITheme.Icons.Cash,
				Color = UITheme.Colors.Cash,
				PopupColor = UITheme.Colors.CashPopup,
				Size = UDim2.fromOffset(pill.X, pill.Y),
				LayoutOrder = 1,
				Amount = observeNumber(scope, { "Cash" }),
			}),
			StatPill(scope, {
				Name = "MineSkill",
				Icon = UITheme.Icons.MineSkill,
				Color = UITheme.Colors.Skill,
				PopupColor = UITheme.Colors.SkillPopup,
				Size = UDim2.fromOffset(pill.X, pill.Y),
				LayoutOrder = 2,
				Amount = observeNumber(scope, { "MineSkill" }),
			}),
		},
	})
end

local function buildSideButtons(scope: Scope, props: Props): Instance
	local size = UITheme.SideButtonSize
	local gap = UITheme.SideButtonGap
	local columns = UITheme.SideButtonColumns
	local rows = math.ceil(#UITheme.SideButtons / columns)

	local children: { Fusion.Child } = {
		scope:New("UIGridLayout")({
			CellSize = UDim2.fromOffset(size, size),
			CellPadding = UDim2.fromOffset(gap, gap),
			FillDirectionMaxCells = columns,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}
	for index, button in UITheme.SideButtons do
		table.insert(
			children,
			BubbleButton(scope, {
				Name = button.id,
				Text = button.label,
				Icon = button.icon,
				Color = button.color,
				Size = UDim2.fromOffset(size, size),
				LayoutOrder = index,
				Selected = scope:Computed(function(use)
					return use(props.openWindow) == button.id
				end),
				OnActivated = function()
					props.toggleWindow(button.id)
				end,
			})
		)
	end

	return scope:New("Frame")({
		Name = "SideButtons",
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Size = UDim2.fromOffset(columns * size + (columns - 1) * gap, rows * size + (rows - 1) * gap),
		[Fusion.Children] = children,
	})
end

local function buildLoading(scope: Scope): Instance
	local ready = scope:Value(ClientData.isReady())
	local connection = ClientData.Ready:Connect(function()
		ready:set(true)
	end)
	table.insert(scope, function()
		connection:Disconnect()
	end)
	return scope:New("Frame")({
		Name = "Loading",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, UITheme.ScreenPadding),
		Size = UDim2.fromOffset(UITheme.LoadingBadgeSize.X, UITheme.LoadingBadgeSize.Y),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Visible = scope:Computed(function(use)
			return not use(ready)
		end),
		[Fusion.Children] = {
			Style.corner(scope, UITheme.PillCornerRadius),
			Style.stroke(scope),
			Style.gradient(scope, UITheme.Colors.Loading),
			Style.text(scope, {
				Text = UITheme.LoadingText,
				Size = UDim2.fromScale(0.8, 0.65),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
			}),
		},
	})
end

-- Counters and side buttons share one top-left column: compact on phones and clear of the touch thumbstick
-- (bottom-left) and jump button (bottom-right).
function HUD.build(scope: Scope, props: Props): { Instance }
	local padding = UITheme.ScreenPadding
	return {
		scope:New("Frame")({
			Name = "LeftColumn",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(padding + 6, padding), -- + counter icon overhang
			AutomaticSize = Enum.AutomaticSize.XY,
			[Fusion.Children] = {
				scope:New("UIListLayout")({
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, UITheme.SideButtonGap),
				}),
				buildCounters(scope),
				buildSideButtons(scope, props),
			},
		}),
		buildLoading(scope),
	}
end

return HUD
