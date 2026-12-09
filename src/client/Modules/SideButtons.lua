-- The buttons down the left edge: CARS (the spawn menu), GARAGE and SETTINGS, each with its key
-- on a small keycap (the player's own key, or the controller button while they're on a
-- controller). In Studio only, one more: DRIFT, which flips the drift kit on your car for
-- testing (without buying it).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Controls = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Controls"))
local UI = require(script.Parent:WaitForChild("UI"))
local CarState = require(script.Parent:WaitForChild("CarState"))
local Settings = require(script.Parent:WaitForChild("Settings"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")

local SideButtons = {}
SideButtons.__index = SideButtons

local WIDTH = 168

local function keyedButton(parent, order, text, action)
	local b = UI.button({
		Name = action,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 40),
		Text = text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = parent,
	})
	UI.new("UIPadding", { PaddingLeft = UDim.new(0, 14), Parent = b })
	local cap = UI.new("Frame", {
		Name = "Key",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(24, 24),
		BackgroundColor3 = UI.Colors.Text,
		BorderSizePixel = 0,
		Parent = b,
	}, { UI.corner(5) })
	local label = UI.label({
		Size = UDim2.fromScale(1, 1),
		FontFace = UI.FontHeavy,
		TextSize = 11,
		TextColor3 = UI.Colors.Panel,
		Parent = cap,
	})
	return b, { Action = action, Cap = cap, Label = label }
end

function SideButtons.Build(parent, onCars, onGarage, onSettings)
	local self = setmetatable({}, SideButtons)
	self.Caps = {}
	local column = UI.new("Frame", {
		Name = "SideButtons",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 20, 0.5, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.fromOffset(WIDTH, 0),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	UI.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = column })
	local cars, carsCap = keyedButton(column, 1, "CARS", "CarsMenu")
	cars.MouseButton1Click:Connect(onCars)
	local garage, garageCap = keyedButton(column, 2, "GARAGE", "GarageMenu")
	garage.MouseButton1Click:Connect(onGarage)
	local settings, settingsCap = keyedButton(column, 3, "SETTINGS", "SettingsMenu")
	settings.MouseButton1Click:Connect(onSettings)
	self.Caps = { carsCap, garageCap, settingsCap }

	if RunService:IsStudio() then
		local drift = UI.button({ LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 40), TextSize = 13, Text = "DRIFT: OFF", Parent = column })
		-- day or night, flipped on the server (DayNight); the clock carries on from there
		local time = UI.button({ LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 40), TextSize = 13, Text = "TIME: DAY", Parent = column })
		time.MouseButton1Click:Connect(function()
			remotes.StudioTime:FireServer()
		end)
		local Lighting = game:GetService("Lighting")
		local function showTime()
			local t = Lighting.ClockTime
			time.Text = (t < 6.3 or t > 17.7) and "TIME: NIGHT" or "TIME: DAY"
		end
		Lighting:GetPropertyChangedSignal("ClockTime"):Connect(showTime)
		showTime()
		UI.label({
			LayoutOrder = 6,
			Size = UDim2.new(1, 0, 0, 14),
			TextSize = 11,
			TextColor3 = UI.Colors.Dim,
			Text = "(STUDIO ONLY)",
			Parent = column,
		})
		drift.MouseButton1Click:Connect(function()
			remotes.StudioDrift:FireServer()
		end)
		RunService.Heartbeat:Connect(function()
			local car = CarState.Car
			local on = car ~= nil and car:GetAttribute("Mod_DriftKit") == true
			drift.Text = on and "DRIFT: ON" or "DRIFT: OFF"
			drift.TextColor3 = on and UI.Colors.Amber or UI.Colors.Text
		end)
	end
	self.Root = column
	self:Refresh()
	return self
end

-- Puts the current keys (or controller buttons) on the caps.
function SideButtons:Refresh()
	local pad = Controls.UsingPad()
	for _, c in self.Caps do
		local code = pad and Controls.ByAction[c.Action].Pad or Settings.Key(c.Action)
		local name = Controls.KeyName(code)
		c.Label.Text = name
		-- (7 px a letter clipped "D-DOWN")
		c.Cap.Size = UDim2.fromOffset(#name > 1 and math.max(24, 12 + #name * 8) or 24, 24)
	end
end

return SideButtons
