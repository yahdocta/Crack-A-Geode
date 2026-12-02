--!strict
-- Owns the player's UI: builds the HUD and the window layer, scales everything per device and keeps track of
-- which window is open (only one at a time).
--
-- Window registry — later features fill in their window like this (before or after start, any client module):
--
--   UIController.registerWindow("Shop", {
--       title = "Shop", icon = "🛒", color = UITheme.Colors.Shop,
--       build = function(scope) return scope:New("ScrollingFrame")({ ... }) end,  -- content, built once
--   })
--
-- `build` must NOT yield (no WaitForChild, remote invokes, task.wait...): it runs synchronously while the window
-- is created. Load data elsewhere and bind it with Fusion state / ClientData.observe inside the content.
--
-- Registering an id again replaces that window (and its content). The HUD side buttons (UITheme.SideButtons)
-- toggle the window with their id; ids without a registered window get a "Coming soon" placeholder.
--
--   UIController.open(id) / close() / toggle(id) / isOpen(id) / getOpenWindow()
--   UIController.OpenWindow          Fusion Value<string?> (read with peek/use; do not :set it directly)
--   UIController.WindowChanged       Signal(id?) fired when the open window changes
--
-- Opening the Roblox menu (Esc), gamepad B, the window's X button and clicking the dimmed backdrop close the
-- open window.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Fusion = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Util.Signal)
local UITheme = require(Shared.Config.UITheme)

local UI = script.Parent.Parent:WaitForChild("UI")
local HUD = require(UI:WaitForChild("HUD"))
local Style = require(UI:WaitForChild("Style"))
local Window = require(UI.Components:WaitForChild("Window"))

type Scope = Style.Scope

export type WindowDefinition = {
	title: string,
	icon: string?,
	color: Color3?,
	build: (scope: Scope) -> Fusion.Child,
}

type WindowEntry = {
	definition: WindowDefinition,
	scope: Scope?, -- set while the window instance exists
}

local rootScope: Scope = Fusion.scoped(Fusion)
local windows: { [string]: WindowEntry } = {}
local windowLayer: Instance? = nil
local started = false

local UIController = {
	OpenWindow = rootScope:Value(nil :: string?),
	WindowChanged = Signal.new() :: Signal.Signal<string?>,
}

local function setOpen(id: string?)
	if Fusion.peek(UIController.OpenWindow) == id then
		return
	end
	UIController.OpenWindow:set(id)
	UIController.WindowChanged:Fire(id)
end

local function sideButtonFor(id: string): UITheme.SideButton?
	for _, button in UITheme.SideButtons do
		if button.id == id then
			return button
		end
	end
	return nil
end

local function buildWindow(id: string)
	local entry = windows[id]
	local layer = windowLayer
	if layer == nil then
		return -- built on start()
	end
	if entry.scope then
		Fusion.doCleanup(entry.scope)
	end
	local scope = rootScope:innerScope()
	entry.scope = scope
	local definition = entry.definition
	local fallback = sideButtonFor(id)
	local content: Fusion.Child = nil
	local ok, err = pcall(function()
		content = definition.build(scope)
	end)
	if not ok then
		warn(`[UIController] building window '{id}' failed: {err}`)
	end
	local frame = Window(scope, {
		Name = id,
		Title = definition.title,
		Icon = definition.icon,
		Color = definition.color or (if fallback then fallback.color else UITheme.Colors.Loading),
		IsOpen = scope:Computed(function(use)
			return use(UIController.OpenWindow) == id
		end),
		OnClose = function()
			UIController.close()
		end,
		Content = content,
	})
	frame.Parent = layer
end

local function comingSoon(scope: Scope): Fusion.Child
	return Style.text(scope, {
		Name = "ComingSoon",
		Text = UITheme.ComingSoonText,
		TextColor3 = UITheme.Colors.Text,
		Size = UDim2.fromScale(0.8, 0.25),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
	})
end

function UIController.registerWindow(id: string, definition: WindowDefinition)
	assert(type(id) == "string" and id ~= "", "window id must be a non-empty string")
	assert(type(definition.build) == "function", "window definition needs a build(scope) function")
	local entry = windows[id]
	if entry then
		entry.definition = definition
	else
		entry = { definition = definition, scope = nil }
		windows[id] = entry
	end
	buildWindow(id)
end

function UIController.open(id: string)
	if windows[id] == nil then
		warn(`[UIController] no window registered as '{id}'`)
		return
	end
	setOpen(id)
end

function UIController.close()
	setOpen(nil)
end

function UIController.toggle(id: string)
	if Fusion.peek(UIController.OpenWindow) == id then
		UIController.close()
	else
		UIController.open(id)
	end
end

function UIController.isOpen(id: string): boolean
	return Fusion.peek(UIController.OpenWindow) == id
end

function UIController.getOpenWindow(): string?
	return Fusion.peek(UIController.OpenWindow)
end

-- UIScale for device size: authored at UITheme.ReferenceResolution, clamped so phones keep tappable buttons.
local function scaleFor(size: Vector2): number
	local reference = UITheme.ReferenceResolution
	if size.X <= 0 or size.Y <= 0 then
		return 1
	end
	local fit = math.min(size.X / reference.X, size.Y / reference.Y)
	return math.clamp(fit, UITheme.MinScale, UITheme.MaxScale)
end

-- A frame covering its ScreenGui, authored in reference pixels: sized screen / scale, then scaled back up by a
-- UIScale, so children can use plain offsets and still anchor to screen edges with scale positions.
local function scaledRoot(
	scope: Scope,
	name: string,
	screenSize: Fusion.Value<Vector2>,
	uiScale: Fusion.Computed<number>,
	children: { Fusion.Child }
): Frame
	table.insert(children, scope:New("UIScale")({ Scale = uiScale }))
	return scope:New("Frame")({
		Name = name,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = scope:Computed(function(use)
			local s = use(uiScale)
			local size = use(screenSize)
			return UDim2.fromOffset(size.X / s, size.Y / s)
		end),
		[Fusion.Children] = children,
	}) :: Frame
end

-- Layer order (DisplayOrder): Backdrop 1 < HUD 2 < Windows 3. The HUD stays above the dimmed backdrop so its
-- buttons keep working (switch/close windows) while a window is open.
local function buildBackdropGui(scope: Scope, playerGui: Instance, screenSize: Fusion.Value<Vector2>)
	local anyOpen = scope:Computed(function(use)
		return use(UIController.OpenWindow) ~= nil
	end)
	scope:New("ScreenGui")({
		Name = "Backdrop",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None, -- full screen
		DisplayOrder = 1,
		Parent = playerGui,
		[Fusion.Out("AbsoluteSize")] = screenSize,
		[Fusion.Children] = {
			scope:New("TextButton")({
				Name = "Backdrop",
				Text = "",
				AutoButtonColor = false,
				Modal = true, -- frees the mouse in first person while a window is open
				BackgroundColor3 = UITheme.Colors.Backdrop,
				Size = UDim2.fromScale(1, 1),
				Visible = anyOpen,
				BackgroundTransparency = scope:Tween(
					scope:Computed(function(use)
						return if use(anyOpen) then UITheme.BackdropTransparency else 1
					end),
					TweenInfo.new(UITheme.BackdropFadeTime)
				),
				[Fusion.OnEvent("Activated")] = function()
					UIController.close()
				end,
			}),
		},
	})
end

local function buildHudGui(scope: Scope, playerGui: Instance, uiScale: Fusion.Computed<number>)
	local hudSize = scope:Value(Vector2.new(0, 0))
	scope:New("ScreenGui")({
		Name = "HUD",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, -- stay clear of the top bar and device notches
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 2,
		Parent = playerGui,
		[Fusion.Out("AbsoluteSize")] = hudSize,
		[Fusion.Children] = {
			scaledRoot(scope, "Root", hudSize, uiScale, {
				HUD.build(scope, {
					openWindow = UIController.OpenWindow,
					toggleWindow = UIController.toggle,
				}),
			}),
		},
	})
end

local function buildWindowGui(
	scope: Scope,
	playerGui: Instance,
	screenSize: Fusion.Value<Vector2>,
	uiScale: Fusion.Computed<number>
): Frame
	local layer = scaledRoot(scope, "WindowLayer", screenSize, uiScale, {})
	scope:New("ScreenGui")({
		Name = "Windows",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None, -- windows center on the whole screen
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 3,
		Parent = playerGui,
		[Fusion.Children] = { layer },
	})
	return layer
end

function UIController.start()
	if started then
		return
	end
	started = true

	local scope = rootScope
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local screenSize = scope:Value(Vector2.new(0, 0))
	local uiScale = scope:Computed(function(use)
		return scaleFor(use(screenSize))
	end)
	-- Placeholder windows for side buttons nothing has claimed yet.
	for _, button in UITheme.SideButtons do
		if windows[button.id] == nil then
			windows[button.id] = {
				definition = { title = button.label, icon = button.icon, color = button.color, build = comingSoon },
				scope = nil,
			}
		end
	end

	buildBackdropGui(scope, playerGui, screenSize)
	buildHudGui(scope, playerGui, uiScale)
	local layer = buildWindowGui(scope, playerGui, screenSize, uiScale)

	windowLayer = layer
	for id in windows do
		buildWindow(id)
	end

	-- Esc belongs to the Roblox menu in live clients (InputBegan may never see it), so close on MenuOpened
	-- instead; gamepad B (and Esc where it does arrive, e.g. Studio) close directly.
	table.insert(
		scope,
		GuiService.MenuOpened:Connect(function()
			UIController.close()
		end)
	)
	table.insert(
		scope,
		UserInputService.InputBegan:Connect(function(input: InputObject)
			if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
				UIController.close()
			end
		end)
	)
end

return UIController
