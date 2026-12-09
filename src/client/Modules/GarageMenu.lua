-- The GARAGE: your car on a showroom floor in the real world, high above the paddock,
-- so it's lit 1:1 with the track (same sun, sky, time of day and reflections: a
-- ViewportFrame has none of those, and glossy paint looked faded in it), with whatever
-- you've picked fitted. The game's camera turns round it: drag anywhere off the panel
-- (or the right stick), scroll to zoom; it turns on its own again a moment after you let
-- go. The panel on the right has the tabs (Shared.ModShop.Tabs), each with one or more
-- sections of options, and one button that buys (if you don't own it yet) and fits the
-- option picked last. A color section's Custom swatch opens a color picker. Fitting
-- rebuilds your car where it stands. The server keeps what's owned and fitted (Garage
-- remote).

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarBuilder = require(Shared:WaitForChild("CarBuilder"))
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local ModShop = require(Shared:WaitForChild("ModShop"))
local UI = require(script.Parent:WaitForChild("UI"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")

local GarageMenu = {}
GarageMenu.__index = GarageMenu

local PANEL = Vector2.new(600, 800)
local TAB_W = 170
local SWATCH = 58
-- the showroom: high above the paddock, out of everyone's way, under the same sky
local SHOWROOM = CFrame.new(-430, 600, -20)
local FOCUS_Y = 2.4 -- what the camera looks at, above the floor
local FOV = 45
local ZOOM_MIN, ZOOM_MAX, ZOOM_START = 18, 50, 30
local AUTO_DELAY, AUTO_SPEED = 2.5, 0.25 -- seconds idle before it turns on its own; rad/s
local BIND = "GarageCamera"

local function rgb(v)
	return Color3.fromRGB(v[1], v[2], v[3])
end

local function toTable(c)
	return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) }
end

local function isNight()
	local t = Lighting.ClockTime
	return t < 6.3 or t > 17.7
end

-- Where the mouse or a finger is, in the HUD's pixels (it ignores the top bar's inset).
local function pointer(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		return Vector2.new(input.Position.X, input.Position.Y) + GuiService:GetGuiInset()
	end
	return UserInputService:GetMouseLocation()
end

local function anchorAll(model)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
		end
	end
end

-- A car model for the showroom, standing as it does on the road: wheels hung where the
-- springs rest, tilted by the camber, and the whole car lifted or dropped so the tires
-- touch the floor at `at` (so ride height and wheel size show).
local function previewModel(carId, mods, at)
	local model, tune = CarBuilder.Build(carId, mods)
	local susp = tune.Suspension
	local rest = susp.Travel * (1 - susp.Sag)
	local drop = Vector3.new(0, rest, 0)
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
	local ground = susp.MountY - rest - tune.Wheels.Radius -- (the road, in car space)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
		end
	end
	anchorAll(model)
	model:PivotTo(at * CFrame.new(0, -ground, 0))
	return model
end

-- The showroom floor, and a light over it that only matters at night (so the car can
-- still be seen; its own headlights and underglow show then too).
local function buildShowroom()
	local folder = Instance.new("Folder")
	folder.Name = "GarageShowroom"
	local function disc(size, y, colorValue)
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false -- (or it shadows the track far below)
		p.Size = size
		p.CFrame = SHOWROOM * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90))
		p.Color = colorValue
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = folder
		return p
	end
	disc(Vector3.new(0.5, 40, 40), -0.25, Color3.fromRGB(34, 36, 42))
	disc(Vector3.new(0.5, 41, 41), -0.3, Color3.fromRGB(78, 82, 94))
	local lamp = Instance.new("Part")
	lamp.Anchored = true
	lamp.CanCollide = false
	lamp.CanQuery = false
	lamp.CanTouch = false
	lamp.Transparency = 1
	lamp.Size = Vector3.new(1, 1, 1)
	lamp.CFrame = SHOWROOM * CFrame.new(4, 18, 6)
	lamp.Parent = folder
	local fill = Instance.new("PointLight")
	fill.Range = 34
	fill.Brightness = 0
	fill.Shadows = false -- (Roblox only shadows a few lights at once; the car's own need them)
	fill.Parent = lamp
	return folder, fill
end

function GarageMenu.Build(parent)
	local self = setmetatable({}, GarageMenu)
	self.Tab = 1
	-- what's picked and not yet fitted, per category ({ Name, Value }): the car shows all of
	-- them together; the button acts on the one picked last (LastPick)
	self.Picks = {}
	self.LastPick = nil
	self.TabButtons = {}
	self.Yaw, self.Pitch, self.Zoom = math.rad(140), math.rad(12), ZOOM_START
	self.LastTouch = 0
	self.Showroom, self.Fill = buildShowroom()

	local window, body, close = UI.window(parent, "GARAGE", PANEL)
	window.AnchorPoint = Vector2.new(1, 0.5)
	window.Active = true -- (a click on the panel isn't a drag of the camera)
	window.Position = UDim2.new(1, -24, 0.5, 0)
	self.Window = window
	close.MouseButton1Click:Connect(function()
		self:Close()
	end)

	-- bottom left, over the world: the car's name and how to turn the camera
	self.Info = UI.panel({
		Name = "GarageInfo",
		Active = true,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 28, 1, -28),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 76),
		Visible = false,
		ZIndex = 20,
		Parent = parent,
	}, 12)
	UI.new("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18), Parent = self.Info })
	self.CarName = UI.label({
		Position = UDim2.fromOffset(0, 10),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 32),
		FontFace = UI.FontHeavy,
		TextSize = 28,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 21,
		Parent = self.Info,
	})
	self.Hint = UI.label({
		Position = UDim2.fromOffset(0, 44),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 20),
		TextSize = 15,
		TextColor3 = UI.Colors.Dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 21,
		Parent = self.Info,
	})

	-- left of the panel: the tabs
	local tabs = UI.new("Frame", {
		Size = UDim2.new(0, TAB_W, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 21,
		Parent = body,
	})
	UI.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = tabs })
	for i, tab in ModShop.Tabs do
		local b = UI.button({
			Name = tab.Sections[1],
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 48),
			Text = tab.Label,
			TextSize = 16,
			ZIndex = 22,
			Parent = tabs,
		})
		b.MouseButton1Click:Connect(function()
			self.Tab = i
			self.Options.CanvasPosition = Vector2.zero -- (a new tab starts at its top)
			self:Refresh()
		end)
		b.MouseLeave:Connect(function()
			task.defer(function()
				self:LightTabs() -- (the hover color would hide which tab is open)
			end)
		end)
		self.TabButtons[i] = b
		self.FirstButton = self.FirstButton or b
	end

	-- right: the options, what's picked, and the button
	local right = UI.new("Frame", {
		Name = "Right",
		Position = UDim2.fromOffset(TAB_W + 16, 0),
		Size = UDim2.new(1, -(TAB_W + 16), 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 21,
		Parent = body,
	})
	self.Options = UI.new("ScrollingFrame", {
		Name = "Options",
		Size = UDim2.new(1, 0, 1, -150),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ZIndex = 22,
		Parent = right,
	})
	-- (room for the picked swatch's outline, which the list's edge cut off)
	UI.new("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3), Parent = self.Options })
	UI.new("UIListLayout", { Padding = UDim.new(0, 24), SortOrder = Enum.SortOrder.LayoutOrder, Parent = self.Options })
	self.PickedName = UI.label({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -100),
		Size = UDim2.new(1, 0, 0, 30),
		FontFace = UI.FontHeavy,
		TextSize = 24,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 22,
		Parent = right,
	})
	self.PickedState = UI.label({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -72),
		Size = UDim2.new(1, 0, 0, 24),
		TextSize = 16,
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
		Size = UDim2.new(1, 0, 0, 56),
		TextSize = 20,
		Text = "",
		ZIndex = 22,
		Parent = right,
	})
	self.Action.MouseButton1Click:Connect(function()
		self:FitPicked()
	end)

	-- the camera: drag anywhere off the panel, scroll to zoom, or the right stick
	UserInputService.InputBegan:Connect(function(input, processed)
		if not self.Active or processed then
			return
		end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			self.Dragging = true
			self.DragMouse = kind == Enum.UserInputType.MouseButton1
			self.DragFrom = Vector2.new(input.Position.X, input.Position.Y)
			self.LastTouch = os.clock()
		end
	end)
	UserInputService.InputChanged:Connect(function(input, processed)
		if not self.Active then
			return
		end
		local kind = input.UserInputType
		if self.PickerDrag and (kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch) then
			self:PickerMove(input)
		elseif self.Dragging and (kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch) then
			-- (by how far the pointer moved since last time: Delta came through tiny)
			local at = Vector2.new(input.Position.X, input.Position.Y)
			local moved = at - (self.DragFrom or at)
			self.DragFrom = at
			self.Yaw -= moved.X * 0.009
			self.Pitch = math.clamp(self.Pitch + moved.Y * 0.006, math.rad(2), math.rad(60))
			self.LastTouch = os.clock()
		elseif kind == Enum.UserInputType.MouseWheel and not processed then
			self.Zoom = math.clamp(self.Zoom - input.Position.Z * 2.5, ZOOM_MIN, ZOOM_MAX)
			self.LastTouch = os.clock()
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			-- (let go of the stick and it reads near zero: forget it, or the camera never
			-- went back to turning on its own)
			local x = input.Position.X
			self.StickX = math.abs(x) > 0.2 and x or nil
			if self.StickX then
				self.LastTouch = os.clock()
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			self.Dragging = false
			if self.PickerDrag then
				self.PickerDrag = nil
				self.Dirty = true
			end
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			self.StickX = nil
		end
	end)
	UserInputService.LastInputTypeChanged:Connect(function()
		self:RefreshHint()
	end)

	Players.LocalPlayer:GetAttributeChangedSignal("Cash"):Connect(function()
		if self.Active then
			self:RefreshFooter()
		end
	end)
	return self
end

function GarageMenu:IsOpen()
	return self.Window.Visible
end

function GarageMenu:RefreshHint()
	local pad = UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1
	self.Hint.Text = pad and "RIGHT STICK TO TURN" or "DRAG TO TURN  ·  SCROLL TO ZOOM"
end

function GarageMenu:Open()
	self.Window.Visible = true
	self.Info.Visible = true
	self.Active = true
	self.Message = nil
	table.clear(self.Picks)
	self.LastPick = nil
	self.LastTouch = 0
	self:RefreshHint()
	self.Showroom.Parent = workspace
	local camera = workspace.CurrentCamera
	self.SavedCamera = camera.CameraType
	camera.CameraType = Enum.CameraType.Scriptable
	-- (after every other camera script, the chase cam included, so this one wins)
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Last.Value, function(dt)
		self:Step(dt)
	end)
	task.spawn(function()
		local ok, state = pcall(remotes.Garage.InvokeServer, remotes.Garage, "State")
		if ok and state and self.Active then
			self.State = state
			self:Refresh()
		end
	end)
	self:Refresh()
end

function GarageMenu:Close()
	self.Window.Visible = false
	self.Info.Visible = false
	if not self.Active then
		return
	end
	self.Active = false
	self.Dragging, self.PickerDrag, self.StickX = false, nil, nil
	pcall(RunService.UnbindFromRenderStep, RunService, BIND)
	self.Showroom.Parent = nil
	local camera = workspace.CurrentCamera
	camera.CameraType = self.SavedCamera or Enum.CameraType.Custom
	camera.FieldOfView = 70
end

-- Every frame while open: the camera, the night light, and a rebuild of the car if
-- something changed (at most about 12 a second while the picker is dragged).
function GarageMenu:Step(dt)
	if self.Dragging and self.DragMouse and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
		self.Dragging = false -- (a release we never heard about)
	end
	local now = os.clock()
	if self.StickX then
		self.Yaw -= self.StickX * dt * 2.2
	elseif not self.Dragging and now - self.LastTouch > AUTO_DELAY then
		-- turns on its own again a moment after you let go, easing in
		self.Yaw += dt * AUTO_SPEED * math.min(1, (now - self.LastTouch - AUTO_DELAY) / 1.5)
	end
	local camera = workspace.CurrentCamera
	local focus = SHOWROOM.Position + Vector3.new(0, FOCUS_Y, 0)
	local turn = CFrame.Angles(0, self.Yaw, 0) * CFrame.Angles(-self.Pitch, 0, 0)
	local cf = CFrame.lookAt(focus + turn:VectorToWorldSpace(Vector3.new(0, 0, self.Zoom)), focus)
	-- slide the camera sideways so the car sits in the middle of the screen left of the
	-- panel, not behind it
	local view = camera.ViewportSize
	local share = math.clamp((self.Window.AbsolutePosition.X / 2 - view.X / 2) / (view.X / 2), -0.6, 0)
	local tanH = math.tan(math.rad(FOV / 2)) * view.X / math.max(view.Y, 1)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = cf * CFrame.new(-share * self.Zoom * tanH, 0, 0)
	camera.FieldOfView = FOV

	local night = isNight()
	self.Fill.Brightness = night and 0.7 or 0 -- (1.3 blew a white car out)
	if self.Model and self.ModelNight ~= night then
		self.ModelNight = night
		for _, l in self.Model:GetDescendants() do
			if l:IsA("SpotLight") and l.Parent.Name == "HeadlightBeams" then
				l.Enabled = night
			end
		end
	end
	if self.Dirty and now - (self.LastBuild or 0) > 0.08 then
		self:RebuildPreview()
	end
end

-- The value a category shows: the pick's, else the one fitted.
function GarageMenu:ShownValue(categoryId)
	local pick = self.Picks[categoryId]
	if pick then
		return pick.Value
	end
	return self.State and self.State.Values[categoryId]
end

-- The option a category shows: the pick's, else the one fitted.
function GarageMenu:Shown(categoryId)
	local pick = self.Picks[categoryId]
	if pick then
		return ModShop.Option(categoryId, pick.Name)
	end
	local name = self.State and self.State.Fitted[categoryId]
	return ModShop.Option(categoryId, name or "") or ModShop.ById[categoryId].Options[1]
end

-- A category's color as { r, g, b } (for the picker to start from).
function GarageMenu:ColorOf(categoryId)
	local v = self:ShownValue(categoryId)
	if type(v) == "table" then
		return v
	end
	local default = CarConfig.Mods[categoryId] and CarConfig.Mods[categoryId].Default
	if typeof(default) == "Color3" then
		return toTable(default)
	end
	return { 246, 244, 232 }
end

local function signatureOf(carId, mods)
	local parts = { carId }
	for _, c in ModShop.Categories do
		local v = mods[c.Id]
		table.insert(parts, type(v) == "table" and table.concat(v, ",") or tostring(v))
	end
	return table.concat(parts, "|")
end

function GarageMenu:RebuildPreview()
	self.Dirty = false
	self.LastBuild = os.clock()
	local carId = self.State and self.State.CarId or "Starter"
	local mods = {}
	for _, c in ModShop.Categories do
		mods[c.Id] = self:ShownValue(c.Id)
	end
	local signature = signatureOf(carId, mods)
	if self.Model and self.Model.Parent and signature == self.Signature then
		return -- (nothing about the car changed)
	end
	self.Signature = signature
	if self.Model then
		self.Model:Destroy()
	end
	self.Model = previewModel(carId, mods, SHOWROOM)
	self.ModelNight = nil
	self.Model.Parent = self.Showroom
	self.CarName.Text = string.upper(CarConfig.Cars[carId] and CarConfig.Cars[carId].Name or carId)
end

function GarageMenu:LightTabs()
	for i, b in self.TabButtons do
		local on = i == self.Tab
		b.BackgroundColor3 = on and UI.Colors.Text or UI.Colors.Key
		b.TextColor3 = on and UI.Colors.Panel or UI.Colors.Text
	end
end

function GarageMenu:PickOption(categoryId, option, value)
	self.Picks[categoryId] = { Name = option.Name, Value = value }
	self.LastPick = categoryId
	self.Message = nil
	self:Refresh()
end

-- One section: its header (when the tab has more than one), then its options.
function GarageMenu:BuildSection(categoryId, order, header)
	local category = ModShop.ById[categoryId]
	local state = self.State
	local shown = self:Shown(categoryId)
	local fitted = state and state.Fitted[categoryId]
	local section = UI.new("Frame", {
		Name = categoryId,
		LayoutOrder = order,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, -8, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 22,
		Parent = self.Options,
	})
	UI.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = section })
	if header then
		UI.label({
			LayoutOrder = 0,
			Size = UDim2.new(1, 0, 0, 20),
			FontFace = UI.FontHeavy,
			TextSize = 15,
			TextColor3 = UI.Colors.Dim,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = category.Label,
			ZIndex = 23,
			Parent = section,
		})
	end
	if category.Kind == "Slider" then
		self:BuildSlider(section, categoryId)
		return
	end
	local list = UI.new("Frame", {
		Name = "List",
		LayoutOrder = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 22,
		Parent = section,
	})
	if category.Kind == "Color" then
		UI.new("UIGridLayout", {
			CellSize = UDim2.fromOffset(SWATCH, SWATCH),
			CellPadding = UDim2.fromOffset(10, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = list,
		})
	else
		UI.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	end

	for i, o in category.Options do
		local owned = state and state.Owned[ModShop.Key(categoryId, o.Name)]
		local b
		if category.Kind == "Color" then
			b = UI.new("TextButton", {
				Name = o.Name,
				LayoutOrder = i,
				AutoButtonColor = false,
				BackgroundColor3 = o.Value and rgb(o.Value) or UI.Colors.Key,
				BorderSizePixel = 0,
				Text = o.Custom and "+" or o.Value and "" or string.upper(o.Name),
				FontFace = UI.FontHeavy,
				TextSize = o.Custom and 26 or 12,
				TextColor3 = o.Custom and Color3.new(1, 1, 1) or UI.Colors.Dim,
				TextStrokeTransparency = o.Custom and 0.5 or 1,
				ZIndex = 23,
				Parent = list,
			}, { UI.corner(10) })
			if o.Custom then -- (the picker's swatch: a rainbow, or your color once picked)
				if shown.Name == "Custom" then
					b.BackgroundColor3 = rgb(self:ColorOf(categoryId))
					b.Text = ""
				else
					b.BackgroundColor3 = Color3.new(1, 1, 1)
					UI.new("UIGradient", {
						Rotation = 45,
						Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 70)),
							ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 220, 60)),
							ColorSequenceKeypoint.new(0.66, Color3.fromRGB(60, 210, 255)),
							ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 80, 255)),
						}),
						Parent = b,
					})
				end
			end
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
				Size = UDim2.new(1, 0, 0, 50),
				Text = "",
				ZIndex = 23,
				Parent = list,
			})
			UI.label({
				Position = UDim2.fromOffset(12, 0),
				Size = UDim2.new(0.6, 0, 1, 0),
				TextSize = 18,
				TextXAlignment = Enum.TextXAlignment.Left,
				Text = string.upper(o.Name),
				ZIndex = 24,
				Parent = b,
			})
			UI.label({
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -12, 0, 0),
				Size = UDim2.new(0.4, 0, 1, 0),
				TextSize = 15,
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
			if o.Custom then
				self:PickOption(categoryId, o, self:ColorOf(categoryId))
			else
				self:PickOption(categoryId, o, o.Value)
			end
		end)
	end

	if category.Kind == "Color" and shown.Custom then
		self:BuildPicker(section, categoryId)
	end
end

-- The color picker, under a color section's swatches: saturation and brightness in the
-- square, the hue in the bar under it.
function GarageMenu:BuildPicker(section, categoryId)
	local h, s, v = rgb(self:ColorOf(categoryId)):ToHSV()
	self.Hsv = { h, s, v }
	local picker = UI.new("Frame", {
		Name = "Picker",
		LayoutOrder = 2,
		Size = UDim2.new(1, -6, 0, 196),
		BackgroundTransparency = 1,
		ZIndex = 23,
		Parent = section,
	})
	local square = UI.new("Frame", {
		Name = "Square",
		Size = UDim2.new(1, 0, 0, 150),
		BackgroundColor3 = Color3.fromHSV(h, 1, 1),
		BorderSizePixel = 0,
		ZIndex = 23,
		Parent = picker,
	}, { UI.corner(8) })
	local white = UI.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = 24,
		Parent = square,
	}, {
		UI.corner(8),
		UI.new("UIGradient", { Transparency = NumberSequence.new(0, 1) }),
	})
	local black = UI.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		ZIndex = 25,
		Parent = square,
	}, {
		UI.corner(8),
		UI.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0) }),
	})
	local knob = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(16, 16),
		BackgroundTransparency = 1,
		ZIndex = 27,
		Parent = square,
	}, { UI.corner(0, 0.5), UI.stroke(Color3.new(1, 1, 1), 3, 0) })
	local bar = UI.new("Frame", {
		Name = "Hue",
		Position = UDim2.fromOffset(0, 162),
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = 23,
		Parent = picker,
	}, { UI.corner(6) })
	local keys = {}
	for i = 0, 6 do
		table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6 % 1, 1, 1)))
	end
	UI.new("UIGradient", { Color = ColorSequence.new(keys), Parent = bar })
	local hueKnob = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(h, 0.5),
		Size = UDim2.new(0, 8, 1, 6),
		BackgroundTransparency = 1,
		ZIndex = 24,
		Parent = bar,
	}, { UI.corner(3), UI.stroke(Color3.new(1, 1, 1), 3, 0) })
	self.PickerParts = { Category = categoryId, Square = square, Knob = knob, Bar = bar, HueKnob = hueKnob }
	self:PickerShow()
	-- (the overlays and knobs too: a press lands on whichever is on top)
	for target, which in { [square] = "Square", [white] = "Square", [black] = "Square", [knob] = "Square", [bar] = "Hue", [hueKnob] = "Hue" } do
		target.Active = true
		target.InputBegan:Connect(function(input)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				self.PickerDrag = which
				self:PickerMove(input)
			end
		end)
	end
end

function GarageMenu:PickerShow()
	local parts = self.PickerParts
	local h, s, v = self.Hsv[1], self.Hsv[2], self.Hsv[3]
	parts.Square.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
	parts.Knob.Position = UDim2.fromScale(s, 1 - v)
	parts.HueKnob.Position = UDim2.fromScale(h, 0.5)
end

-- A slider section (free): a bar with a knob, and the value as a percentage.
function GarageMenu:SliderValue(categoryId)
	local v = self:ShownValue(categoryId)
	if type(v) ~= "number" then
		v = CarConfig.Mods[categoryId].Default
	end
	return v
end

function GarageMenu:BuildSlider(section, categoryId)
	local row = UI.new("Frame", {
		Name = "Slider",
		LayoutOrder = 1,
		Size = UDim2.new(1, -6, 0, 44),
		BackgroundTransparency = 1,
		ZIndex = 23,
		Parent = section,
	})
	local bar = UI.new("TextButton", {
		Name = "Bar",
		AutoButtonColor = false,
		Text = "",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.new(1, -96, 0, 12),
		BackgroundColor3 = UI.Colors.Key,
		BorderSizePixel = 0,
		ZIndex = 23,
		Parent = row,
	}, { UI.corner(0, 0.5), UI.stroke(nil, 1, 0.7) })
	local fill = UI.new("Frame", {
		BackgroundColor3 = UI.Colors.Text,
		BorderSizePixel = 0,
		ZIndex = 24,
		Parent = bar,
	}, { UI.corner(0, 0.5) })
	local knob = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = UI.Colors.Text,
		BorderSizePixel = 0,
		ZIndex = 25,
		Parent = bar,
	}, { UI.corner(0, 0.5), UI.stroke(UI.Colors.Panel, 2, 0) })
	local label = UI.label({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(64, 30),
		FontFace = UI.FontHeavy,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 23,
		Parent = row,
	})
	self.SliderParts = { Category = categoryId, Bar = bar, Fill = fill, Knob = knob, Label = label }
	self:SliderShow(self:SliderValue(categoryId))
	for _, target in { bar, fill, knob } do
		target.Active = true
		target.InputBegan:Connect(function(input)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				self.PickerDrag = "Slider"
				self:SliderMove(input)
			end
		end)
	end
end

function GarageMenu:SliderShow(value)
	local parts = self.SliderParts
	local c = ModShop.ById[parts.Category]
	local t = (value - c.Min) / (c.Max - c.Min)
	parts.Fill.Size = UDim2.fromScale(t, 1)
	parts.Knob.Position = UDim2.fromScale(t, 0.5)
	parts.Label.Text = math.round(value * 100) .. "%"
end

function GarageMenu:SliderMove(input)
	local parts = self.SliderParts
	if not parts then
		return
	end
	local c = ModShop.ById[parts.Category]
	local rel = math.clamp((pointer(input).X - parts.Bar.AbsolutePosition.X) / parts.Bar.AbsoluteSize.X, 0, 1)
	local value = ModShop.CleanSlider(parts.Category, c.Min + rel * (c.Max - c.Min))
	self.Picks[parts.Category] = { Name = c.Options[1].Name, Value = value }
	self.LastPick = parts.Category
	self.Message = nil
	self:SliderShow(value)
	self.Dirty = true
	self:RefreshFooter()
end

function GarageMenu:PickerMove(input)
	if self.PickerDrag == "Slider" then
		self:SliderMove(input)
		return
	end
	local parts = self.PickerParts
	if not parts then
		return
	end
	local at = pointer(input)
	if self.PickerDrag == "Square" then
		local rel = (at - parts.Square.AbsolutePosition) / parts.Square.AbsoluteSize
		self.Hsv[2] = math.clamp(rel.X, 0, 1)
		self.Hsv[3] = 1 - math.clamp(rel.Y, 0, 1)
	else
		local rel = (at - parts.Bar.AbsolutePosition) / parts.Bar.AbsoluteSize
		self.Hsv[1] = math.clamp(rel.X, 0, 0.999)
	end
	self:PickerShow()
	local c = toTable(Color3.fromHSV(self.Hsv[1], self.Hsv[2], self.Hsv[3]))
	local option = ModShop.Option(parts.Category, "Custom")
	self.Picks[parts.Category] = { Name = option.Name, Value = c }
	self.LastPick = parts.Category
	self.Message = nil
	local swatch = parts.Square.Parent.Parent:FindFirstChild("List")
	swatch = swatch and swatch:FindFirstChild("Custom")
	if swatch then
		swatch.BackgroundColor3 = rgb(c)
		local g = swatch:FindFirstChildOfClass("UIGradient")
		if g then
			g:Destroy()
		end
		swatch.Text = ""
	end
	self.Dirty = true
	self:RefreshFooter()
end

function GarageMenu:Refresh()
	if not self.Active then
		return
	end
	self:LightTabs()
	for _, child in self.Options:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	self.PickerParts, self.SliderParts = nil, nil
	local tab = ModShop.Tabs[self.Tab]
	for i, categoryId in tab.Sections do
		self:BuildSection(categoryId, i, #tab.Sections > 1)
	end
	self:RefreshFooter()
	self.Dirty = true
	if not self.Model then
		self:RebuildPreview()
	end
end

-- The category the button acts on: the one picked last if it's on this tab, else the
-- tab's first.
function GarageMenu:ActiveCategory()
	local sections = ModShop.Tabs[self.Tab].Sections
	return table.find(sections, self.LastPick) and self.LastPick or sections[1]
end

function GarageMenu:IsFitted(categoryId)
	local state = self.State
	local shown = self:Shown(categoryId)
	if not state or shown.Name ~= state.Fitted[categoryId] then
		return false
	end
	if shown.Slider then
		local fitted = state.Values[categoryId]
		if type(fitted) ~= "number" then
			fitted = CarConfig.Mods[categoryId].Default
		end
		return math.abs(self:SliderValue(categoryId) - fitted) < 0.001
	end
	return not shown.Custom or ModShop.Same(self:ShownValue(categoryId), state.Values[categoryId])
end

function GarageMenu:RefreshFooter()
	local state = self.State
	local categoryId = self:ActiveCategory()
	local shown = self:Shown(categoryId)
	local owned = state and state.Owned[ModShop.Key(categoryId, shown.Name)]
	local cash = Players.LocalPlayer:GetAttribute("Cash") or 0
	local name = string.upper(shown.Name)
	if shown.Custom then
		local c = self:ColorOf(categoryId)
		name = string.format("CUSTOM  #%02X%02X%02X", c[1], c[2], c[3])
	elseif shown.Slider then
		name = ModShop.ById[categoryId].Label .. "  " .. math.round(self:SliderValue(categoryId) * 100) .. "%"
	end
	self.PickedName.Text = name
	if not state then
		self.PickedState.Text = "LOADING..."
		self.Action.Text = "..."
	elseif self:IsFitted(categoryId) then
		self.PickedState.Text = self.Message or "FITTED"
		self.Action.Text = "FITTED"
	elseif owned then
		self.PickedState.Text = self.Message or (shown.Custom and "ANY COLOR, FREE" or shown.Slider and "FREE" or "OWNED")
		self.Action.Text = shown.Slider and "SET" or "FIT"
	elseif cash < shown.Price then
		self.PickedState.Text = self.Message or string.format("$%s  -  NEED $%s MORE", UI.commas(shown.Price), UI.commas(shown.Price - cash))
		self.Action.Text = "NOT ENOUGH CASH"
	else
		self.PickedState.Text = self.Message or (shown.Custom and ("$" .. UI.commas(shown.Price) .. "  -  THEN ANY COLOR FREE") or ("$" .. UI.commas(shown.Price)))
		self.Action.Text = "BUY  $" .. UI.commas(shown.Price)
	end
end

function GarageMenu:FitPicked()
	local categoryId = self:ActiveCategory()
	local pick = self.Picks[categoryId]
	if not self.State or self.Busy or not pick or self:IsFitted(categoryId) then
		return
	end
	self.Busy = true
	local ok, state, message = pcall(remotes.Garage.InvokeServer, remotes.Garage, "Fit", categoryId, pick.Name, pick.Value)
	self.Busy = false
	if ok and state then
		self.State = state
		self.Message = message and string.upper(message) or nil
		if state.Fitted[categoryId] == pick.Name then
			self.Picks[categoryId] = nil -- (fitted: the car shows it from the state now)
		end
	end
	self:Refresh()
end

return GarageMenu
