-- Draws every car's wheels and brake lights on this screen. Each wheel hub sits on a
-- Motor6D at the top of its spring (CarBuilder); its Transform drops the wheel down the
-- spring, steers it, tilts it by the car's camber and spins it with the road. Your own
-- car uses CarPhysics' numbers; other cars cast their own rays and read the steering and
-- braking their drivers share (the car's Steer and Brake attributes).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local CarState = require(script.Parent:WaitForChild("Modules"):WaitForChild("CarState"))

local carsFolder = workspace:WaitForChild("Cars")
local tracked = {}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.CollisionGroup = "WheelRay"
rayParams.IgnoreWater = true

local function retune(d)
	d.Tune = CarConfig.Tuned(d.Model:GetAttribute("CarId"), CarConfig.ModsFromAttributes(d.Model))
	local c = d.Tune.Chassis.Main.Center
	local origin = Vector3.new(c[1], c[2], c[3])
	for _, w in d.Wheels do
		w.Mount = Vector3.new(w.Side * d.Tune.Wheels.Track, d.Tune.Suspension.MountY, w.Front and d.Tune.Wheels.Front or d.Tune.Wheels.Rear)
			- origin
	end
end

local function add(model)
	if tracked[model] or not model:IsA("Model") then
		return
	end
	local chassis = model:WaitForChild("Chassis", 10)
	if not chassis then
		return
	end
	local d = { Model = model, Chassis = chassis, Wheels = {}, Lights = {}, Steer = 0, Braking = false }
	for _, name in { "FL", "FR", "RL", "RR" } do
		local hub = model:WaitForChild("Wheel" .. name, 10)
		local motor = hub and hub:WaitForChild("Spring", 10)
		if motor then
			table.insert(d.Wheels, {
				Motor = motor,
				Side = hub:GetAttribute("Side") or 1,
				Front = hub:GetAttribute("Front") == true,
				Spin = 0,
				Len = nil,
			})
		end
	end
	local body = model:WaitForChild("Body", 10)
	if body then
		for _, p in body:GetDescendants() do
			if p:IsA("BasePart") and p:GetAttribute("Role") == "Taillight" then
				table.insert(d.Lights, { Part = p, Color = p.Color })
			end
		end
	end
	retune(d)
	d.Changed = model.AttributeChanged:Connect(function(name)
		if string.sub(name, 1, 4) == "Mod_" then
			retune(d)
		end
	end)
	tracked[model] = d
end

local function remove(model)
	local d = tracked[model]
	if d then
		d.Changed:Disconnect()
		tracked[model] = nil
	end
end

local function setBrakeLights(d, on)
	if d.Braking == on then
		return
	end
	d.Braking = on
	for _, l in d.Lights do
		l.Part.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
		l.Part.Color = on and Color3.fromRGB(255, 40, 40) or l.Color
	end
end

local function update(d, dt)
	local chassis = d.Chassis
	if not chassis.Parent then
		return
	end
	local tune = d.Tune
	local mine = CarState.Car == d.Model and CarState.Physics
	local cf = chassis.CFrame
	local up, look = cf.UpVector, cf.LookVector
	local radius = tune.Wheels.Radius
	local travel = tune.Suspension.Travel
	local steer
	if mine then
		steer = mine.SteerAngle
		setBrakeLights(d, mine.Braking or mine.Handbrake)
	else
		local want = d.Model:GetAttribute("Steer") or 0
		d.Steer += (want - d.Steer) * math.min(1, dt * 12)
		steer = d.Steer
		setBrakeLights(d, d.Model:GetAttribute("Brake") == true)
	end
	local camber = math.rad(tune.Camber or 0)
	for i, w in d.Wheels do
		local len
		if mine then
			len = mine.Wheels[i].SpringLen
		else
			rayParams.FilterDescendantsInstances = { d.Model }
			local origin = cf:PointToWorldSpace(w.Mount)
			local hit = workspace:Raycast(origin, -up * (travel + radius), rayParams)
			len = hit and math.max(hit.Distance - radius, 0) or travel
		end
		-- smooth a little so other cars' wheels don't jitter on the network
		w.Len = w.Len and w.Len + (len - w.Len) * math.min(1, dt * (mine and 30 or 15)) or len
		local at = cf:PointToWorldSpace(w.Mount)
		local roll = chassis:GetVelocityAtPosition(at):Dot(look)
		w.Spin = (w.Spin - roll / radius * dt) % (2 * math.pi)
		local turn = w.Front and CFrame.Angles(0, -steer, 0) or CFrame.identity
		w.Motor.Transform = CFrame.new(0, -w.Len, 0) * turn * CFrame.Angles(0, 0, -w.Side * camber) * CFrame.Angles(w.Spin, 0, 0)
	end
end

carsFolder.ChildAdded:Connect(function(model)
	task.spawn(add, model)
end)
carsFolder.ChildRemoved:Connect(remove)
for _, model in carsFolder:GetChildren() do
	task.spawn(add, model)
end

RunService.PreRender:Connect(function(dt)
	for model, d in tracked do
		if model.Parent then
			update(d, dt)
		else
			remove(model)
		end
	end
end)
