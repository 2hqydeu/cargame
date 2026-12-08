-- The HUD: cash top right always; while you drive, the speedometer and gear bottom
-- right and the keybinds bottom left. Scales with the screen's height.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Controls = require(Shared:WaitForChild("Controls"))
local Modules = script.Parent:WaitForChild("Modules")
local UI = require(Modules:WaitForChild("UI"))
local CarState = require(Modules:WaitForChild("CarState"))
local Speedometer = require(Modules:WaitForChild("Speedometer"))
local Keybinds = require(Modules:WaitForChild("Keybinds"))
local CashDisplay = require(Modules:WaitForChild("CashDisplay"))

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
local keys = Keybinds.Build(gui, Controls)
local cash = CashDisplay.Build(gui)

local driving
CarState.Pressed.Event:Connect(function(action, worked)
	keys:SetHeld(action, true, worked)
	if action == "ShiftUp" or action == "ShiftDown" then
		speedo:Bump(worked)
	elseif action == "Transmission" then
		speedo:Bump(true)
	end
end)

RunService.RenderStepped:Connect(function(dt)
	local physics = CarState.Physics
	if physics ~= driving then
		driving = physics
		speedo:SetVisible(physics ~= nil)
		keys:SetVisible(physics ~= nil)
		if physics then
			speedo:SetCar(physics.Tune)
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
	cash:Update(dt)
end)
