-- The GARAGE: your car turning on the left with whatever you've picked fitted, the
-- categories (Shared.ModShop) and their options on the right, and one button that buys
-- (if you don't own it yet) and fits the picked option. Fitting rebuilds your car where
-- it stands. The server keeps what's owned and fitted (Garage remote).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarBuilder = require(Shared:WaitForChild("CarBuilder"))
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local ModShop = require(Shared:WaitForChild("ModShop"))
local UI = require(script.Parent:WaitForChild("UI"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")

local GarageMenu = {}
GarageMenu.__index = GarageMenu

local SIZE = Vector2.new(880, 560)
local PREVIEW_W = 460
local TAB_W = 140

local function color(v)
	return Color3.fromRGB(v[1], v[2], v[3])
end

-- A car model for the preview: wheels dropped to the ground, tilted by the camber.
local function previewModel(carId, mods)
	local model, tune = CarBuilder.Build(carId, mods)
	local drop = Vector3.new(0, tune.Suspension.MountY - tune.Wheels.Radius, 0)
	local camber = math.rad(tune.Camber or 0)
	for _, hub in model:GetChildren() do
		if string.sub(hub.Name, 1, 5) == "Wheel" and hub:IsA("BasePart") then
			local side = hub:GetAttribute("Side") or 1
			local center = hub.CFrame - drop
			local tilt = center * CFrame.Angles(0, 0, -side * camber) * center:Inverse()
			for _, p in hub:GetDescendants() do
				if p:IsA("BasePart") then
					p.CFrame = tilt * (p.CFrame - drop)
				end
			end
			hub.CFrame = center
		end
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
		end
	end
	return model
end

function GarageMenu.Build(parent)
	local self = setmetatable({}, GarageMenu)
	self.Category = ModShop.Categories[1].Id
	self.Picked = {} -- category -> option name picked (not yet fitted)
	self.OptionButtons = {}
	self.TabButtons = {}

	local window, body, close = UI.window(parent, "GARAGE", SIZE)
	self.Window = window
	close.MouseButton1Click:Connect(function()
		self:Close()
	end)

	-- left: the preview
	local preview = UI.new("Frame", {
		Size = UDim2.new(0, PREVIEW_W, 1, 0),
		BackgroundColor3 = UI.Colors.Key,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		ZIndex = 21,
		Parent = body,
	}, { UI.corner(12) })
	self.View = UI.new("ViewportFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(150, 150, 160),
		LightColor = Color3.fromRGB(255, 250, 240),
		LightDirection = Vector3.new(-0.4, -1, -0.6),
		ZIndex = 22,
		Parent = preview,
	})
	local camera = Instance.new("Camera")
	camera.FieldOfView = 36
	camera.CFrame = CFrame.lookAt(Vector3.new(15, 6.2, -19.5), Vector3.new(0, 1.9, 0))
	camera.Parent = self.View
	self.View.CurrentCamera = camera
	self.CarName = UI.label({
		Position = UDim2.fromOffset(16, 12),
		Size = UDim2.new(1, -32, 0, 24),
		FontFace = UI.FontHeavy,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 23,
		Parent = preview,
	})
	self.Cash = UI.label({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -12),
		Size = UDim2.new(1, -32, 0, 24),
		FontFace = UI.FontHeavy,
		TextSize = 18,
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 23,
		Parent = preview,
	})

	-- middle: the categories
	local tabs = UI.new("Frame", {
		Position = UDim2.fromOffset(PREVIEW_W + 16, 0),
		Size = UDim2.new(0, TAB_W, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 21,
		Parent = body,
	})
	UI.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = tabs })
	for i, c in ModShop.Categories do
		local b = UI.button({
			Name = c.Id,
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 38),
			Text = c.Label,
			TextSize = 13,
			ZIndex = 22,
			Parent = tabs,
		})
		b.MouseButton1Click:Connect(function()
			self.Category = c.Id
			self:Refresh()
		end)
		b.MouseLeave:Connect(function()
			task.defer(function()
				self:Refresh() -- (the hover color would hide which tab is open)
			end)
		end)
		self.TabButtons[c.Id] = b
		self.FirstButton = self.FirstButton or b
	end

	-- right: the options, what's picked, and the button
	local right = UI.new("Frame", {
		Name = "Right",
		Position = UDim2.fromOffset(PREVIEW_W + TAB_W + 32, 0),
		Size = UDim2.new(1, -(PREVIEW_W + TAB_W + 32), 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 21,
		Parent = body,
	})
	self.Options = UI.new("ScrollingFrame", {
		Name = "Options",
		Size = UDim2.new(1, 0, 1, -118),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ZIndex = 22,
		Parent = right,
	})
	self.PickedName = UI.label({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -82),
		Size = UDim2.new(1, 0, 0, 24),
		FontFace = UI.FontHeavy,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 22,
		Parent = right,
	})
	self.PickedState = UI.label({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -60),
		Size = UDim2.new(1, 0, 0, 20),
		TextSize = 14,
		TextColor3 = UI.Colors.Dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 22,
		Parent = right,
	})
	self.Action = UI.button({
		Name = "Action",
		Primary = true,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 46),
		TextSize = 17,
		Text = "",
		ZIndex = 22,
		Parent = right,
	})
	self.Action.MouseButton1Click:Connect(function()
		self:FitPicked()
	end)

	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal("Cash"):Connect(function()
		if self.Window.Visible then
			self:RefreshCash()
		end
	end)
	return self
end

function GarageMenu:IsOpen()
	return self.Window.Visible
end

function GarageMenu:Open()
	self.Window.Visible = true
	self.Message = nil
	table.clear(self.Picked)
	self:RefreshCash()
	task.spawn(function()
		local ok, state = pcall(remotes.Garage.InvokeServer, remotes.Garage, "State")
		if ok and state and self.Window.Visible then
			self.State = state
			self:Refresh()
		end
	end)
	if not self.Spin then
		local angle = math.rad(-30)
		self.Spin = RunService.RenderStepped:Connect(function(dt)
			angle += dt * 0.35
			if self.Model then
				self.Model:PivotTo(CFrame.Angles(0, angle, 0))
			end
		end)
	end
	self:Refresh()
end

function GarageMenu:Close()
	self.Window.Visible = false
	if self.Spin then
		self.Spin:Disconnect()
		self.Spin = nil
	end
end

function GarageMenu:RefreshCash()
	local cash = Players.LocalPlayer:GetAttribute("Cash") or 0
	self.Cash.Text = string.format('<font color="#68DE78">$</font>%s', UI.commas(cash))
end

-- The option shown for a category: the one picked, else the one fitted.
function GarageMenu:Shown(categoryId)
	local name = self.Picked[categoryId] or (self.State and self.State.Fitted[categoryId])
	return ModShop.Option(categoryId, name or "") or ModShop.ById[categoryId].Options[1]
end

function GarageMenu:RebuildPreview()
	local carId = self.State and self.State.CarId or "Starter"
	local mods, names = {}, { carId }
	for _, c in ModShop.Categories do
		local shown = self:Shown(c.Id)
		mods[c.Id] = shown.Value
		table.insert(names, shown.Name)
	end
	local signature = table.concat(names, "|")
	if self.Model and self.Model.Parent and signature == self.Signature then
		return -- (nothing about the car changed)
	end
	self.Signature = signature
	if self.Model then
		self.Model:Destroy()
	end
	self.Model = previewModel(carId, mods)
	self.Model.Parent = self.View
	self.CarName.Text = string.upper(CarConfig.Cars[carId] and CarConfig.Cars[carId].Name or carId)
end

function GarageMenu:Refresh()
	if not self.Window.Visible then
		return
	end
	local state = self.State
	-- tabs: the open one lit
	for id, b in self.TabButtons do
		local on = id == self.Category
		b.BackgroundColor3 = on and UI.Colors.Text or UI.Colors.Key
		b.TextColor3 = on and UI.Colors.Panel or UI.Colors.Text
	end
	-- the options of the open category
	local category = ModShop.ById[self.Category]
	for _, b in self.OptionButtons do
		b:Destroy()
	end
	table.clear(self.OptionButtons)
	local layout = self.Options:FindFirstChildWhichIsA("UIGridLayout") or self.Options:FindFirstChildWhichIsA("UIListLayout")
	if layout then
		layout:Destroy()
	end
	if category.Kind == "Color" then
		UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(48, 48), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = self.Options })
	else
		UI.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = self.Options })
	end
	local shown = self:Shown(self.Category)
	local fitted = state and state.Fitted[self.Category]
	for i, o in category.Options do
		local owned = state and state.Owned[ModShop.Key(self.Category, o.Name)]
		local b
		if category.Kind == "Color" then
			b = UI.new("TextButton", {
				Name = o.Name,
				LayoutOrder = i,
				AutoButtonColor = false,
				BackgroundColor3 = o.Value and color(o.Value) or UI.Colors.Key,
				BorderSizePixel = 0,
				Text = o.Value and "" or "NONE",
				FontFace = UI.FontHeavy,
				TextSize = 10,
				TextColor3 = UI.Colors.Dim,
				ZIndex = 23,
				Parent = self.Options,
			}, { UI.corner(10) })
			UI.new("UIStroke", {
				Color = UI.Colors.Text,
				Thickness = o.Name == shown.Name and 3 or 1,
				Transparency = o.Name == shown.Name and 0 or 0.8,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Parent = b,
			})
			if o.Name == fitted then
				UI.new("Frame", {
					AnchorPoint = Vector2.new(1, 1),
					Position = UDim2.new(1, -5, 1, -5),
					Size = UDim2.fromOffset(9, 9),
					BackgroundColor3 = UI.Colors.Text,
					BorderSizePixel = 0,
					ZIndex = 24,
					Parent = b,
				}, { UI.corner(0, 0.5), UI.stroke(UI.Colors.Panel, 1.5, 0) })
			end
		else
			b = UI.button({
				Name = o.Name,
				LayoutOrder = i,
				Size = UDim2.new(1, -6, 0, 40),
				Text = "",
				ZIndex = 23,
				Parent = self.Options,
			})
			UI.label({
				Position = UDim2.fromOffset(12, 0),
				Size = UDim2.new(0.6, 0, 1, 0),
				TextSize = 15,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = string.upper(o.Name),
				ZIndex = 24,
				Parent = b,
			})
			UI.label({
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -12, 0, 0),
				Size = UDim2.new(0.4, 0, 1, 0),
				TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = o.Name == fitted and UI.Colors.Green or UI.Colors.Dim,
				Text = o.Name == fitted and "FITTED" or owned and "OWNED" or ("$" .. UI.commas(o.Price)),
				ZIndex = 24,
				Parent = b,
			})
			if o.Name == shown.Name then
				local s = b:FindFirstChildOfClass("UIStroke")
				if s then
					s.Transparency = 0
					s.Thickness = 2
				end
			end
		end
		b.MouseButton1Click:Connect(function()
			self.Picked[self.Category] = o.Name
			self.Message = nil
			self:Refresh()
		end)
		table.insert(self.OptionButtons, b)
	end

	-- what's picked, and the button
	local owned = state and state.Owned[ModShop.Key(self.Category, shown.Name)]
	local cash = Players.LocalPlayer:GetAttribute("Cash") or 0
	self.PickedName.Text = string.upper(shown.Name)
	if not state then
		self.PickedState.Text = "LOADING..."
		self.Action.Text = "..."
	elseif shown.Name == fitted then
		self.PickedState.Text = self.Message or "FITTED"
		self.Action.Text = "FITTED"
	elseif owned then
		self.PickedState.Text = self.Message or "OWNED"
		self.Action.Text = "FIT"
	elseif cash < shown.Price then
		self.PickedState.Text = self.Message or string.format("$%s  -  NEED $%s MORE", UI.commas(shown.Price), UI.commas(shown.Price - cash))
		self.Action.Text = "NOT ENOUGH CASH"
	else
		self.PickedState.Text = self.Message or ("$" .. UI.commas(shown.Price))
		self.Action.Text = "BUY  $" .. UI.commas(shown.Price)
	end
	self:RebuildPreview()
end

function GarageMenu:FitPicked()
	if not self.State or self.Busy then
		return
	end
	local shown = self:Shown(self.Category)
	if shown.Name == self.State.Fitted[self.Category] then
		return
	end
	self.Busy = true
	local ok, state, message = pcall(remotes.Garage.InvokeServer, remotes.Garage, "Fit", self.Category, shown.Name)
	self.Busy = false
	if ok and state then
		self.State = state
		self.Message = message and string.upper(message) or nil
		self.Picked[self.Category] = nil
	end
	self:Refresh()
end

return GarageMenu
