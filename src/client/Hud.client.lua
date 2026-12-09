-- The HUD. Always: cash (top middle) and the CARS / SETTINGS buttons (left). While you
-- drive: the speedometer and gear (bottom right) and the keybinds (bottom left). On foot
-- by your car: a "get in" hint. Menus only open from their buttons or the D-pad (the user
-- didn't want CARS opening by itself on joining). Keys show as controller buttons while
-- you're on a controller. Scales with the screen's height.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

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
local GarageMenu = require(Modules:WaitForChild("GarageMenu"))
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
speedo:SetVisible(false) -- (until you drive: they showed on foot at the start)
keys:SetVisible(false)
local cash = CashDisplay.Build(gui)
local spawnMenu = SpawnMenu.Build(gui)
local garageMenu = GarageMenu.Build(gui)
local settingsMenu = SettingsMenu.Build(gui)
local menus = { spawnMenu, garageMenu, settingsMenu }

-- Menus: one open at a time. On a controller, D-pad down opens CARS, left GARAGE and up
-- SETTINGS (Shared.Controls), the stick or D-pad moves between buttons (the first is
-- picked for you), A presses and B closes.
local function closeMenus()
	for _, m in menus do
		m:Close()
	end
	GuiService.SelectedObject = nil
	ContextActionService:UnbindAction("CloseMenu")
end

local function toggle(menu)
	if menu:IsOpen() then
		closeMenus()
		return
	end
	for _, m in menus do
		if m ~= menu then
			m:Close()
		end
	end
	menu:Open()
	if Controls.UsingPad() and menu.FirstButton then
		GuiService.SelectedObject = menu.FirstButton
	end
	ContextActionService:BindActionAtPriority("CloseMenu", function(_, state)
		if state == Enum.UserInputState.Begin then
			closeMenus()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 10, Enum.KeyCode.ButtonB)
end
local function toggleCars()
	toggle(spawnMenu)
end
local function toggleGarage()
	toggle(garageMenu)
end
local function toggleSettings()
	toggle(settingsMenu)
end
local sideButtons = SideButtons.Build(gui, toggleCars, toggleGarage, toggleSettings)
-- the menu keys: the player's own (C, G and P by default) and the D-pad
local function bindMenus()
	for action, fn in { CarsMenu = toggleCars, GarageMenu = toggleGarage, SettingsMenu = toggleSettings } do
		ContextActionService:UnbindAction(action)
		ContextActionService:BindActionAtPriority(action, function(_, state)
			if settingsMenu.Listening then
				return Enum.ContextActionResult.Pass -- (that key is being bound to something)
			end
			if state == Enum.UserInputState.Begin then
				fn()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Settings.Key(action), Controls.ByAction[action].Pad)
	end
end
bindMenus()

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
	local code = Controls.UsingPad() and Controls.ByAction.EnterExit.Pad or Settings.Key("EnterExit")
	local name = Controls.KeyName(code)
	hintKey.Text = name
	hintKey.Size = UDim2.fromOffset(#name > 1 and math.max(28, 12 + #name * 8) or 28, 28)
end
refreshHint()
UserInputService.LastInputTypeChanged:Connect(refreshHint)

local driving = nil
local garageShown = false
local function showCar(physics)
	speedo:SetCar(physics.Tune, Settings.Units)
end
Settings.Changed.Event:Connect(function()
	refreshHint()
	bindMenus()
	sideButtons:Refresh()
	if CarState.Physics and CarState.Driving then
		showCar(CarState.Physics)
	end
end)
UserInputService.LastInputTypeChanged:Connect(function()
	sideButtons:Refresh()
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

RunService.RenderStepped:Connect(function(dt)
	local physics = CarState.Driving and CarState.Physics or nil
	-- (the garage shows your car in the world: the driving HUD and the side buttons hide)
	local inGarage = garageMenu:IsOpen()
	if physics ~= driving or inGarage ~= garageShown then
		driving = physics
		garageShown = inGarage
		speedo:SetVisible(physics ~= nil and not inGarage)
		keys:SetVisible(physics ~= nil and not inGarage)
		sideButtons.Root.Visible = not inGarage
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
	hint.Visible = CarState.Near == true and not CarState.Driving and not inGarage
	local open = spawnMenu:IsOpen() or garageMenu:IsOpen() or settingsMenu:IsOpen()
	if CarState.MenuOpen and not open then -- (closed by its X or SPAWN)
		GuiService.SelectedObject = nil
		ContextActionService:UnbindAction("CloseMenu")
	end
	CarState.MenuOpen = open
	cash:Update(dt)
end)
