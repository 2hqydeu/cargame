-- The buttons down the left edge: CARS (the spawn menu) and SETTINGS. In Studio only, a
-- third: DRIFT MODE, which flips the drift kit on your car for testing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local UI = require(script.Parent:WaitForChild("UI"))
local CarState = require(script.Parent:WaitForChild("CarState"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")

local SideButtons = {}

function SideButtons.Build(parent, onCars, onSettings)
	local self = {}
	local column = UI.new("Frame", {
		Name = "SideButtons",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 20, 0.5, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.fromOffset(120, 0),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	UI.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = column })
	local cars = UI.button({ LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 40), Text = "CARS", Parent = column })
	cars.MouseButton1Click:Connect(onCars)
	local settings = UI.button({ LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 40), Text = "SETTINGS", Parent = column })
	settings.MouseButton1Click:Connect(onSettings)

	if RunService:IsStudio() then
		local drift = UI.button({ LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 40), TextSize = 13, Text = "DRIFT: OFF", Parent = column })
		UI.label({
			LayoutOrder = 4,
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
	return self
end

return SideButtons
