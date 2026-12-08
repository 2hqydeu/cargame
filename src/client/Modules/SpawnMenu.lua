-- The CARS menu: a card for each car you own, with the car turning slowly in a little
-- window, its top speed, 0-60 and drive, and SPAWN. Spawning puts the car in front of you
-- and you in it (or swaps the car you're driving for it).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarBuilder = require(Shared:WaitForChild("CarBuilder"))
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local UI = require(script.Parent:WaitForChild("UI"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")

local SpawnMenu = {}
SpawnMenu.__index = SpawnMenu

local CARD = Vector2.new(250, 300)

-- A car model for a preview window: wheels dropped to where they rest on the ground.
local function previewModel(carId)
	local model, tune = CarBuilder.Build(carId, {})
	local drop = Vector3.new(0, tune.Suspension.MountY - tune.Wheels.Radius, 0)
	for _, hub in model:GetChildren() do
		if string.sub(hub.Name, 1, 5) == "Wheel" then
			for _, p in hub:GetDescendants() do
				if p:IsA("BasePart") then
					p.CFrame -= drop
				end
			end
			hub.CFrame -= drop
		end
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
		end
	end
	return model
end

local function stat(parent, order, name, value)
	local row = UI.new("Frame", { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, ZIndex = 22, Parent = parent })
	UI.label({ Size = UDim2.fromScale(0.5, 1), TextSize = 13, TextColor3 = UI.Colors.Dim, TextXAlignment = Enum.TextXAlignment.Left, Text = name, ZIndex = 22, Parent = row })
	UI.label({ Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.5, 1), TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, Text = value, ZIndex = 22, Parent = row })
end

function SpawnMenu.Build(parent)
	local self = setmetatable({}, SpawnMenu)
	self.Previews = {}
	local ids = {}
	for id in CarConfig.Cars do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		return (CarConfig.Cars[a].Order or 99) < (CarConfig.Cars[b].Order or 99)
	end)
	local width = math.max(1, #ids) * (CARD.X + 16) - 16 + 48
	local window, body, close = UI.window(parent, "CARS", Vector2.new(math.max(width, 330), CARD.Y + 90))
	self.Window = window
	close.MouseButton1Click:Connect(function()
		self:Close()
	end)
	UI.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 16),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Parent = body,
	})

	for i, id in ids do
		local car = CarConfig.Cars[id]
		local card = UI.new("Frame", {
			Name = id,
			LayoutOrder = i,
			Size = UDim2.fromOffset(CARD.X, CARD.Y),
			BackgroundColor3 = UI.Colors.Key,
			BackgroundTransparency = 0.3,
			BorderSizePixel = 0,
			ZIndex = 21,
			Parent = body,
		}, { UI.corner(12), UI.stroke(nil, 1, 0.85) })
		local view = UI.new("ViewportFrame", {
			Size = UDim2.new(1, 0, 0, 150),
			BackgroundTransparency = 1,
			Ambient = Color3.fromRGB(150, 150, 160),
			LightColor = Color3.fromRGB(255, 250, 240),
			LightDirection = Vector3.new(-0.4, -1, -0.6),
			ZIndex = 22,
			Parent = card,
		})
		local camera = Instance.new("Camera")
		camera.FieldOfView = 38
		camera.CFrame = CFrame.lookAt(Vector3.new(19, 8, -24), Vector3.new(0, 2, 0))
		camera.Parent = view
		view.CurrentCamera = camera
		table.insert(self.Previews, { View = view, Id = id })

		UI.label({
			Position = UDim2.fromOffset(16, 150),
			Size = UDim2.new(1, -32, 0, 26),
			FontFace = UI.FontHeavy,
			TextSize = 19,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = string.upper(car.Name),
			ZIndex = 22,
			Parent = card,
		})
		local stats = UI.new("Frame", {
			Position = UDim2.fromOffset(16, 180),
			Size = UDim2.new(1, -32, 0, 66),
			BackgroundTransparency = 1,
			ZIndex = 22,
			Parent = card,
		})
		UI.new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder, Parent = stats })
		local s = car.Stats or {}
		stat(stats, 1, "TOP SPEED", s.TopMph and (s.TopMph .. " MPH") or "-")
		stat(stats, 2, "0-60", s.ZeroToSixty and (s.ZeroToSixty .. " S") or "-")
		stat(stats, 3, "DRIVE", car.Drive)
		local spawn = UI.button({
			Name = "Spawn",
			Primary = true,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -14),
			Size = UDim2.new(1, -32, 0, 40),
			Text = "SPAWN",
			TextSize = 16,
			ZIndex = 22,
			Parent = card,
		})
		spawn.MouseButton1Click:Connect(function()
			remotes.SpawnCar:FireServer(id)
			self:Close()
		end)
		self.FirstButton = self.FirstButton or spawn -- (a controller starts here)
	end
	return self
end

function SpawnMenu:IsOpen()
	return self.Window.Visible
end

function SpawnMenu:Open()
	self.Window.Visible = true
	-- (the previews are built when first shown, so the car meshes have had time to load)
	for _, p in self.Previews do
		if not p.Model then
			p.Model = previewModel(p.Id)
			p.Model.Parent = p.View
		end
	end
	if not self.Spin then
		local angle = 0
		self.Spin = RunService.RenderStepped:Connect(function(dt)
			angle += dt * 0.5
			for _, p in self.Previews do
				if p.Model then
					p.Model:PivotTo(CFrame.Angles(0, angle, 0))
				end
			end
		end)
	end
end

function SpawnMenu:Close()
	self.Window.Visible = false
	if self.Spin then
		self.Spin:Disconnect()
		self.Spin = nil
	end
end

return SpawnMenu
