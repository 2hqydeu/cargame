-- The chase camera: behind and above the car, swinging round after it a moment late,
-- leaning toward where the car is actually going (so a drift reads from outside), and
-- widening with speed. Hold the right mouse button to look round (drag down to look
-- down on the car, as Roblox's own camera does); let go and it stays put for a moment,
-- then eases back behind the car (only once the car moves: stopped, it stays put). The
-- wheel zooms. A gamepad looks round with the
-- right stick.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CarState = require(script.Parent:WaitForChild("CarState"))

local ChaseCam = {}

local BIND = "CarChaseCam"
local HEIGHT = 3.4 -- what the camera looks at, above the car's ground point
local PITCH = math.rad(13)
-- What looking round adds to PITCH (radians): down to about 40 degrees below the car (the
-- camera stops at the ground and looks up at the underside) and up to 80 above it.
local PITCH_MIN, PITCH_MAX = -0.93, 1.17
local DIST_MIN, DIST_MAX = 13, 32
local HOLD = 0.9 -- seconds a look round holds after you stop moving it
local SETTLE = 2.6 -- how quickly it eases back after that

local camera = workspace.CurrentCamera
local car, center
local yaw, orbitYaw, orbitPitch = 0, 0, 0
local dist = 19
local focusY
local fov = 70
local looking = false
local lastLook = 0
local stick = Vector2.zero
local connections = {}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function angleTo(a, b)
	return (b - a + math.pi) % (2 * math.pi) - math.pi
end

local function step(dt)
	local chassis = car and car.PrimaryPart
	if not chassis or not chassis.Parent then
		return
	end
	camera = workspace.CurrentCamera
	local carCF = chassis.CFrame * CFrame.new(-center)
	local pos = carCF.Position
	local look = carCF.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = flat.Magnitude > 0.05 and flat.Unit or Vector3.new(0, 0, -1)
	local vel = chassis.AssemblyLinearVelocity
	local flatVel = Vector3.new(vel.X, 0, vel.Z)
	local dir = flat
	if flatVel.Magnitude > 14 and flatVel.Unit:Dot(flat) > 0 then
		dir = (flat * 0.6 + flatVel.Unit * 0.4).Unit
	end
	local targetYaw = math.atan2(-dir.X, -dir.Z)
	yaw += angleTo(yaw, targetYaw) * (1 - math.exp(-dt * 5.5))

	local now = os.clock()
	if looking then
		local delta = UserInputService:GetMouseDelta()
		orbitYaw -= delta.X * 0.006
		orbitPitch = math.clamp(orbitPitch + delta.Y * 0.005, PITCH_MIN, PITCH_MAX)
		lastLook = now
	end
	if stick.Magnitude > 0.15 and not CarState.MenuOpen then -- (the stick turns the garage preview then)
		orbitYaw -= stick.X * dt * 2.6
		orbitPitch = math.clamp(orbitPitch - stick.Y * dt * 1.8, PITCH_MIN, PITCH_MAX)
		lastLook = now
	end
	-- Stopped, it stays where you left it; once the car moves it eases back behind
	-- (the user: when not driving "the camera doesn't auto correct itself, instead it
	-- stays, and once the player begins driving it returns to normal").
	local moving = flatVel.Magnitude > 4
	if not looking and moving and now - lastLook > HOLD then
		local settle = 1 - math.exp(-dt * SETTLE)
		orbitYaw += angleTo(orbitYaw, 0) * settle
		orbitPitch += (0 - orbitPitch) * settle
	end

	focusY = focusY and focusY + (pos.Y - focusY) * (1 - math.exp(-dt * 12)) or pos.Y
	local focus = Vector3.new(pos.X, focusY + HEIGHT, pos.Z)
	local turn = CFrame.Angles(0, yaw + orbitYaw, 0) * CFrame.Angles(-(PITCH + orbitPitch), 0, 0)
	local kmh = flatVel.Magnitude * 1.008
	local d = dist + math.clamp(kmh / 200, 0, 1) * 3
	local want = focus + turn:VectorToWorldSpace(Vector3.new(0, 0, d))

	-- keep walls and the bridge out from between the camera and the car
	local filter = { car }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(filter, p.Character)
		end
	end
	local cars = workspace:FindFirstChild("Cars")
	if cars then
		table.insert(filter, cars)
	end
	rayParams.FilterDescendantsInstances = filter
	local hit = workspace:Raycast(focus, want - focus, rayParams)
	if hit then
		want = hit.Position + hit.Normal * 0.6
	end

	local ahead = focus + turn:VectorToWorldSpace(Vector3.new(0, 0, -8)) * Vector3.new(1, 0, 1) + Vector3.new(0, -0.6, 0)
	-- looking up from low down, aim at the car's belly instead of the road ahead
	local low = math.clamp(-(PITCH + orbitPitch) / 0.5, 0, 1)
	ahead = ahead:Lerp(focus + Vector3.new(0, -2, 0), low)
	-- the sense of speed: the view widens from 30 km/h up, and a faint rumble shakes it at
	-- speed (the user found 70 mph didn't feel like 70)
	local fast = math.clamp((kmh - 60) / 140, 0, 1)
	if fast > 0 then
		local t = os.clock() * 11
		local shake = Vector3.new(math.noise(t, 1.3), math.noise(t, 7.1), math.noise(t, 4.7)) * (0.09 * fast)
		want += shake
		ahead += shake * 0.5
	end
	camera.CFrame = CFrame.lookAt(want, ahead)
	local targetFov = 70 + 20 * math.clamp((kmh - 30) / 150, 0, 1)
	fov += (targetFov - fov) * (1 - math.exp(-dt * 3))
	camera.FieldOfView = fov
end

function ChaseCam.Start(model, centerOffset)
	ChaseCam.Stop()
	car = model
	center = centerOffset
	camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	local chassis = model.PrimaryPart
	if chassis then
		local look = chassis.CFrame.LookVector
		yaw = math.atan2(-look.X, -look.Z)
	end
	focusY = nil
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 1, step)
	table.insert(connections, UserInputService.InputBegan:Connect(function(input, processed)
		if input.UserInputType == Enum.UserInputType.MouseButton2 and not processed and not CarState.MenuOpen then
			looking = true
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		end
	end))
	table.insert(connections, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			looking = false
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
	end))
	table.insert(connections, UserInputService.InputChanged:Connect(function(input, processed)
		if input.UserInputType == Enum.UserInputType.MouseWheel and not processed and not CarState.MenuOpen then
			-- (scrolling in the garage zoomed this camera too)
			dist = math.clamp(dist - input.Position.Z * 2, DIST_MIN, DIST_MAX)
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			stick = Vector2.new(input.Position.X, input.Position.Y)
		end
	end))
end

function ChaseCam.Stop()
	if not car then
		return
	end
	car = nil
	pcall(RunService.UnbindFromRenderStep, RunService, BIND)
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	looking = false
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = 70
end

return ChaseCam
