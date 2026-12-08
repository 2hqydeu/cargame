-- Drives your car: reads the pedals and keys, steps CarPhysics before each physics
-- step, and rights the car if it ends up on its roof or falls off the world. Starts
-- when you're sat in your own car (the server seats you; see CarService).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local Controls = require(Shared:WaitForChild("Controls"))
local Modules = script.Parent:WaitForChild("Modules")
local CarPhysics = require(Modules:WaitForChild("CarPhysics"))
local CarState = require(Modules:WaitForChild("CarState"))
local ChaseCam = require(Modules:WaitForChild("ChaseCam"))

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local carsFolder = workspace:WaitForChild("Cars")

local FLIP_TIME = 1.6 -- seconds on its side or roof (and nearly still) before it's righted
local SEND_EVERY = 0.1

local physics, car, center
local connections = {}
local handbrake = false
local pad = { Steer = 0, Throttle = 0, Brake = 0 }
local flipTime, sendTimer = 0, 0
local lastSent = { 0, false }

local function key(...)
	for _, k in { ... } do
		if UserInputService:IsKeyDown(k) then
			return true
		end
	end
	return false
end

local function readInput()
	local focused = UserInputService:GetFocusedTextBox() ~= nil
	local K = Enum.KeyCode
	local throttle = (not focused and key(K.W, K.Up)) and 1 or 0
	local brake = (not focused and key(K.S, K.Down)) and 1 or 0
	local steer = 0
	if not focused then
		steer = (key(K.D, K.Right) and 1 or 0) - (key(K.A, K.Left) and 1 or 0)
	end
	throttle = math.max(throttle, pad.Throttle)
	brake = math.max(brake, pad.Brake)
	if steer == 0 then
		steer = pad.Steer
	end
	return { Throttle = throttle, Brake = brake, Steer = steer, Handbrake = handbrake }
end

-- Rights the car where it stands (or at its spawn), facing the way it was going.
local function rightCar(home)
	local chassis = car and car.PrimaryPart
	if not chassis then
		return
	end
	local carCF = chassis.CFrame * CFrame.new(-center)
	local at, look
	if home then
		at, look = home.Position, home.LookVector
	else
		at, look = carCF.Position, carCF.LookVector
	end
	look = Vector3.new(look.X, 0, look.Z)
	look = look.Magnitude > 0.05 and look.Unit or Vector3.new(0, 0, -1)
	local lift = at + Vector3.new(0, 3, 0)
	chassis.AssemblyLinearVelocity = Vector3.zero
	chassis.AssemblyAngularVelocity = Vector3.zero
	car:PivotTo(CFrame.lookAt(lift, lift + look))
end

local function onStep(dt)
	if not physics then
		return
	end
	local chassis = car.PrimaryPart
	if not chassis or not chassis.Parent then
		return
	end
	physics:Step(dt, readInput())

	local up = chassis.CFrame.UpVector
	if up.Y < 0.35 and chassis.AssemblyLinearVelocity.Magnitude < 12 then
		flipTime += dt
	else
		flipTime = 0
	end
	local home = car:GetAttribute("Home")
	if flipTime > FLIP_TIME then
		flipTime = 0
		rightCar()
	elseif typeof(home) == "CFrame" and chassis.Position.Y < home.Position.Y - 120 then
		rightCar(home)
	end

	-- other screens draw your wheels' steering and your brake lights from these
	sendTimer += dt
	if sendTimer >= SEND_EVERY then
		sendTimer = 0
		local steer = math.round(physics.SteerAngle * 100) / 100
		local braking = physics.Braking or physics.Handbrake
		if steer ~= lastSent[1] or braking ~= lastSent[2] then
			lastSent = { steer, braking }
			remotes.CarState:FireServer(steer, braking)
		end
	end
end

local function onAction(action, state)
	if state == Enum.UserInputState.Begin then
		CarState.Held[action] = true
		local worked = true
		if action == "Handbrake" then
			handbrake = true
		elseif action == "Transmission" then
			physics:ToggleAuto()
		elseif action == "ShiftUp" then
			worked = physics:ShiftUp()
		elseif action == "ShiftDown" then
			worked = physics:ShiftDown()
		end
		CarState.Pressed:Fire(action, worked)
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		CarState.Held[action] = false
		if action == "Handbrake" then
			handbrake = false
		end
	end
	return Enum.ContextActionResult.Sink
end

local function controls()
	local module = player:FindFirstChild("PlayerScripts") and player.PlayerScripts:FindFirstChild("PlayerModule")
	if module then
		local ok, result = pcall(function()
			return require(module):GetControls()
		end)
		if ok then
			return result
		end
	end
	return nil
end

local function tuneFor(model)
	return CarConfig.Tuned(model:GetAttribute("CarId"), CarConfig.ModsFromAttributes(model))
end

local function stop()
	if not physics then
		return
	end
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	for _, bind in Controls do
		ContextActionService:UnbindAction(bind.Action)
	end
	ChaseCam.Stop()
	local ctl = controls()
	if ctl then
		ctl:Enable()
	end
	handbrake = false
	physics, car = nil, nil
	CarState.Car, CarState.Physics = nil, nil
end

local function start(model, humanoid)
	stop()
	car = model
	local tune = tuneFor(model)
	local c = tune.Chassis.Main.Center
	center = Vector3.new(c[1], c[2], c[3])
	physics = CarPhysics.new(model, tune)
	CarState.Car, CarState.Physics = model, physics
	flipTime = 0

	local ctl = controls()
	if ctl then
		ctl:Disable()
	end
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	for _, bind in Controls do
		ContextActionService:BindActionAtPriority(
			bind.Action,
			onAction,
			false,
			Enum.ContextActionPriority.High.Value,
			bind.Key,
			bind.Pad
		)
	end
	ChaseCam.Start(model, center)

	table.insert(connections, RunService.PreSimulation:Connect(onStep))
	table.insert(connections, model.AttributeChanged:Connect(function(name)
		if string.sub(name, 1, 4) == "Mod_" and physics then
			physics:SetTune(tuneFor(model))
		end
	end))
	table.insert(connections, model.Destroying:Connect(stop))
	table.insert(connections, humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
		if humanoid.SeatPart == nil then
			stop()
		end
	end))
end

-- gamepad: triggers and the left stick
UserInputService.InputChanged:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Thumbstick1 then
		local x = input.Position.X
		pad.Steer = math.abs(x) > 0.15 and (x - math.sign(x) * 0.15) / 0.85 or 0
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
		pad.Throttle = input.Position.Z
	elseif input.KeyCode == Enum.KeyCode.ButtonL2 then
		pad.Brake = input.Position.Z
	end
end)

-- start when the server sits you in your car
local function watchCharacter(character)
	local humanoid = character:WaitForChild("Humanoid")
	local function check()
		local seat = humanoid.SeatPart
		local model = seat and seat.Parent
		if model and model.Parent == carsFolder and model:GetAttribute("Owner") == player.UserId then
			if model ~= car then
				start(model, humanoid)
			end
		end
	end
	humanoid:GetPropertyChangedSignal("SeatPart"):Connect(check)
	check()
end

player.CharacterAdded:Connect(watchCharacter)
if player.Character then
	task.spawn(watchCharacter, player.Character)
end
