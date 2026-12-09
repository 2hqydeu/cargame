-- Your car. Finds it (workspace.Cars, Owner = you) and runs its physics on your screen:
-- your pedals and keys while you drive, brakes and handbrake while it's parked (until the
-- server holds it still). The EnterExit key gets you in when you're near it and out when
-- you're in (the server does the moving). While you drive: the chase camera, your keys
-- bound (from Settings), Roblox's own walking controls off, and the car righted if it
-- ends up on its roof or falls off the world.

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
local Settings = require(Modules:WaitForChild("Settings"))

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local carsFolder = workspace:WaitForChild("Cars")

local FLIP_TIME = 1.6 -- seconds on its side or roof (and nearly still) before it's righted
local SEND_EVERY = 0.1
local ENTER_RANGE = 15 -- (the server allows 16)
local PARKED = { Throttle = 0, Brake = 1, Steer = 0, Handbrake = true }
local DRIVE_ACTIONS = { "Handbrake", "Transmission", "ShiftUp", "ShiftDown", "Headlights" }

local car, physics, center
local driving = false
local carConnections = {}
local handbrake = false
local pad = { Steer = 0, Throttle = 0, Brake = 0 }
local flipTime, sendTimer = 0, 0
local lastSent = {}

local function down(action)
	local a = Controls.ByAction[action]
	if UserInputService:IsKeyDown(Settings.Key(action)) then
		return true
	end
	return a.Alt ~= nil and UserInputService:IsKeyDown(a.Alt)
end

-- Studio only: a test drive. While the Player's TestDrive attribute holds
-- "throttle,brake,steer,handbrake" (say "1,0,0.5,0"), it drives instead of the keys, and
-- the car shows its state in Test_ attributes (local to this screen). For driving tests
-- run through Studio's assistant.
local IS_STUDIO = RunService:IsStudio()
local function testInput()
	local test = IS_STUDIO and player:GetAttribute("TestDrive")
	if type(test) ~= "string" then
		return nil
	end
	local t, b, s, h = string.match(test, "^([%d%.%-]+),([%d%.%-]+),([%d%.%-]+),([%d%.%-]+)$")
	if not t then
		return nil
	end
	return { Throttle = tonumber(t), Brake = tonumber(b), Steer = tonumber(s), Handbrake = tonumber(h) == 1 }
end

local function readInput()
	local test = testInput()
	if test then
		return test
	end
	if UserInputService:GetFocusedTextBox() or CarState.MenuOpen then
		return { Throttle = 0, Brake = 0, Steer = 0, Handbrake = handbrake }
	end
	local throttle = math.max(down("Throttle") and 1 or 0, pad.Throttle)
	local brake = math.max(down("Brake") and 1 or 0, pad.Brake)
	local steer = (down("SteerRight") and 1 or 0) - (down("SteerLeft") and 1 or 0)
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
	if not (physics and car and car.Parent) then
		return
	end
	local chassis = car.PrimaryPart
	if not chassis then
		return
	end
	if not chassis.Anchored then
		physics:Step(dt, driving and readInput() or PARKED)
	end
	if IS_STUDIO and player:GetAttribute("TestDrive") then
		car:SetAttribute("Test_Gear", physics.Gear)
		car:SetAttribute("Test_Rpm", math.floor(physics.Rpm))
		car:SetAttribute("Test_Kmh", physics.FlatKmh or physics.Kmh)
		car:SetAttribute("Test_Slide", math.deg(physics.SlideAngle or 0))
		car:SetAttribute("Test_Drifting", physics.Drifting == true)
		car:SetAttribute("Test_Steer", math.deg(physics.SteerAngle))
		car:SetAttribute("Test_Grounded", physics.Grounded)
	end

	-- how far you are from your car (for getting in, and the hint)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	CarState.Near = not driving and root ~= nil and (root.Position - car:GetPivot().Position).Magnitude <= ENTER_RANGE

	if not driving then
		return
	end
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

	-- other screens draw your steering and brake lights, and hear your engine, from these
	sendTimer += dt
	if sendTimer >= SEND_EVERY then
		sendTimer = 0
		local state = {
			math.round(physics.SteerAngle * 100) / 100,
			physics.Braking or physics.Handbrake,
			math.round(physics.Rpm / 50) * 50,
			math.round((physics.Throttle or 0) * 10) / 10,
		}
		local changed = false
		for i, v in state do
			if lastSent[i] ~= v then
				changed = true
			end
		end
		if changed then
			lastSent = state
			remotes.CarState:FireServer(table.unpack(state))
		end
	end
end

local function onDriveAction(action, state)
	if CarState.MenuOpen and state == Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Pass -- (A presses menu buttons on a controller)
	end
	if state == Enum.UserInputState.Begin then
		CarState.Held[action] = true
		local worked = true
		if action == "Handbrake" then
			handbrake = true
		elseif action == "Transmission" then
			physics:ToggleAuto()
		elseif action == "Headlights" then
			remotes.Headlights:FireServer() -- (the server keeps it on the car, so everyone sees)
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

local function bindDriving()
	for _, action in DRIVE_ACTIONS do
		local a = Controls.ByAction[action]
		ContextActionService:BindActionAtPriority(action, onDriveAction, false, Enum.ContextActionPriority.High.Value, Settings.Key(action), a.Pad)
	end
end

local function unbindDriving()
	for _, action in DRIVE_ACTIONS do
		ContextActionService:UnbindAction(action)
	end
end

-- getting in and out: bound all the time, but it only takes the key near your car
local function onEnterExit(_, state)
	if state ~= Enum.UserInputState.Begin or CarState.MenuOpen then
		return Enum.ContextActionResult.Pass
	end
	if driving or (car and CarState.Near) then
		CarState.Pressed:Fire("EnterExit", true)
		remotes.EnterExit:FireServer()
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end

local function bindEnterExit()
	ContextActionService:UnbindAction("EnterExit")
	ContextActionService:BindActionAtPriority("EnterExit", onEnterExit, false, Enum.ContextActionPriority.High.Value, Settings.Key("EnterExit"), Controls.ByAction.EnterExit.Pad)
end

local function walkingControls()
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

local function startDriving(humanoid)
	if driving or not car then
		return
	end
	driving = true
	CarState.Driving = true
	flipTime = 0
	local ctl = walkingControls()
	if ctl then
		ctl:Disable()
	end
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	bindDriving()
	ChaseCam.Start(car, center)
end

local function stopDriving()
	if not driving then
		return
	end
	driving = false
	CarState.Driving = false
	handbrake = false
	unbindDriving()
	ChaseCam.Stop()
	local ctl = walkingControls()
	if ctl then
		ctl:Enable()
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	end
end

local function tuneFor(model)
	return CarConfig.Tuned(model:GetAttribute("CarId"), CarConfig.ModsFromAttributes(model))
end

local function clearCar()
	stopDriving()
	for _, c in carConnections do
		c:Disconnect()
	end
	table.clear(carConnections)
	car, physics = nil, nil
	CarState.Car, CarState.Physics, CarState.Near = nil, nil, false
end

local function checkSeat()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if car and seat and seat.Parent == car then
		startDriving(humanoid)
	else
		stopDriving()
	end
end

local function setCar(model)
	if model == car then
		return
	end
	clearCar()
	model:WaitForChild("Chassis", 10)
	if not model.Parent then
		return
	end
	car = model
	local tune = tuneFor(model)
	local c = tune.Chassis.Main.Center
	center = Vector3.new(c[1], c[2], c[3])
	physics = CarPhysics.new(model, tune)
	CarState.Car, CarState.Physics = model, physics
	table.insert(carConnections, model.AttributeChanged:Connect(function(name)
		if string.sub(name, 1, 4) == "Mod_" and physics then
			physics:SetTune(tuneFor(model))
		end
	end))
	table.insert(carConnections, model.Destroying:Connect(clearCar))
	table.insert(carConnections, model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			clearCar()
		end
	end))
	checkSeat()
end

local function consider(model)
	if model:GetAttribute("Owner") == player.UserId then
		setCar(model)
	end
end

carsFolder.ChildAdded:Connect(function(model)
	task.defer(consider, model)
end)
for _, model in carsFolder:GetChildren() do
	task.spawn(consider, model)
end

local function watchCharacter(character)
	local humanoid = character:WaitForChild("Humanoid")
	humanoid:GetPropertyChangedSignal("SeatPart"):Connect(checkSeat)
	checkSeat()
end
player.CharacterAdded:Connect(watchCharacter)
if player.Character then
	task.spawn(watchCharacter, player.Character)
end
player.CharacterRemoving:Connect(stopDriving)

-- getting out: the server says where you stand (by the door), and you move there
remotes.EnterExit.OnClientEvent:Connect(function(cf)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root and typeof(cf) == "CFrame") then
		return
	end
	humanoid.Sit = false
	for _ = 1, 3 do -- (again over a few frames, in case the seat let go late)
		root.CFrame = cf
		root.AssemblyLinearVelocity = Vector3.zero
		RunService.Heartbeat:Wait()
	end
end)

Settings.Changed.Event:Connect(function()
	bindEnterExit()
	if driving then
		unbindDriving()
		bindDriving()
	end
end)
bindEnterExit()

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

RunService.PreSimulation:Connect(onStep)
