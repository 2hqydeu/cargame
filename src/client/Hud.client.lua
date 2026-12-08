-- The HUD. Always: cash (top middle) and the CARS / SETTINGS buttons (left). While you
-- drive: the speedometer and gear (bottom right) and the keybinds (bottom left). On foot
-- by your car: a "get in" hint. The CARS menu opens by itself when you join. Scales with
-- the screen's height.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Controls = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Controls"))
local Modules = script.Parent:WaitForChild("Modules")
local UI = require(Modules:WaitForChild("UI"))
local CarState = require(Modules:WaitForChild("CarState"))
local Settings = require(Modules:WaitForChild("Settings"))
local Speedometer = require(Modules:WaitForChild("Speedometer"))
local Keybinds = require(Modules:WaitForChild("Keybinds"))
local CashDisplay = require(Modules:WaitForChild("CashDisplay"))
local SideButtons = require(Modules:WaitForChild("SideButtons"))
local SpawnMenu = require(Modules:WaitForChild("SpawnMenu"))
local SettingsMenu = require(Modules:WaitForChild("SettingsMenu"))

local player = Players.LocalPlayer

for _, kind in { Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health } do
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, false)
end

local gui = UI.new("ScreenGui", {
	Name = "Hud",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})
local scale = UI.new("UIScale", { Parent = gui })
local function rescale()
	local h = workspace.CurrentCamera.ViewportSize.Y
	scale.Scale = math.clamp(h / 1000, 0.6, 1.3)
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
rescale()

local speedo = Speedometer.Build(gui)
local keys = Keybinds.Build(gui)
local cash = CashDisplay.Build(gui)
local spawnMenu = SpawnMenu.Build(gui)
local settingsMenu = SettingsMenu.Build(gui)

local function toggle(menu, other)
	if menu:IsOpen() then
		menu:Close()
	else
		other:Close()
		menu:Open()
	end
end
SideButtons.Build(gui, function()
	toggle(spawnMenu, settingsMenu)
end, function()
	toggle(settingsMenu, spawnMenu)
end)

-- "get in" hint, bottom middle, when you're on foot by your car
local hint = UI.panel({
	Name = "EnterHint",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -110),
	AutomaticSize = Enum.AutomaticSize.X,
	Size = UDim2.fromOffset(0, 42),
	Visible = false,
	Parent = gui,
}, 10)
UI.new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 14), Parent = hint })
UI.new("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	Padding = UDim.new(0, 10),
	Parent = hint,
})
local hintKey = UI.label({
	Size = UDim2.fromOffset(28, 28),
	BackgroundTransparency = 0,
	BackgroundColor3 = UI.Colors.Text,
	TextColor3 = UI.Colors.Panel,
	FontFace = UI.FontHeavy,
	TextSize = 14,
	Parent = hint,
})
hintKey.BackgroundTransparency = 0
UI.corner(6).Parent = hintKey
UI.label({ AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 28), TextSize = 15, Text = "GET IN", Parent = hint })
local function refreshHint()
	local name = Controls.KeyName(Settings.Key("EnterExit"))
	hintKey.Text = name
	hintKey.Size = UDim2.fromOffset(#name > 1 and math.max(28, 12 + #name * 8) or 28, 28)
end
refreshHint()

local driving = nil
local function showCar(physics)
	speedo:SetCar(physics.Tune, Settings.Units)
end
Settings.Changed.Event:Connect(function()
	refreshHint()
	if CarState.Physics and CarState.Driving then
		showCar(CarState.Physics)
	end
end)

CarState.Pressed.Event:Connect(function(action, worked)
	keys:SetHeld(action, true, worked)
	if action == "ShiftUp" or action == "ShiftDown" then
		speedo:Bump(worked)
	elseif action == "Transmission" then
		speedo:Bump(true)
	elseif action == "EnterExit" then
		task.delay(0.15, function()
			keys:SetHeld(action, false)
		end)
	end
end)

-- the CARS menu greets you when you join without a car
task.delay(2, function()
	if not CarState.Car and not settingsMenu:IsOpen() then
		spawnMenu:Open()
	end
end)

RunService.RenderStepped:Connect(function(dt)
	local physics = CarState.Driving and CarState.Physics or nil
	if physics ~= driving then
		driving = physics
		speedo:SetVisible(physics ~= nil)
		keys:SetVisible(physics ~= nil)
		if physics then
			showCar(physics)
		end
	end
	if physics then
		speedo:Update(physics, dt)
		keys:SetAuto(physics.Auto)
		for action, held in CarState.Held do
			if not held then -- (released: the key fades back)
				keys:SetHeld(action, false)
				CarState.Held[action] = nil
			end
		end
	end
	hint.Visible = CarState.Near == true and not CarState.Driving
	CarState.MenuOpen = spawnMenu:IsOpen() or settingsMenu:IsOpen()
	cash:Update(dt)
end)
