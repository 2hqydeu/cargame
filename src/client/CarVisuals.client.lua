-- Draws and sounds every car on this screen. Each wheel hub sits on a Motor6D at the top
-- of its spring (CarBuilder); its Transform drops the wheel down the spring, steers it,
-- tilts it by the car's camber and spins it with the road. Your own car uses
-- CarPhysics' numbers; other cars cast their own rays and read what their drivers share
-- (the car's Steer, Brake, Rpm and Throttle attributes). Brake lights, night lights
-- (headlight beams, dim taillights), tire marks and the engine only run while someone
-- drives the car (its Driven attribute).
--
-- Sounds (CarConfig.Sounds): the engine loop's pitch follows the revs and its volume the
-- throttle; the tire skid follows how fast the car slides sideways (and wheelspin or a
-- locked handbrake on your own car).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local CarState = require(script.Parent:WaitForChild("Modules"):WaitForChild("CarState"))

local carsFolder = workspace:WaitForChild("Cars")
local tracked = {}
local SOUNDS = CarConfig.Sounds

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.CollisionGroup = "WheelRay"
rayParams.IgnoreWater = true

local function retune(d)
	d.Tune = CarConfig.Tuned(d.Model:GetAttribute("CarId"), CarConfig.ModsFromAttributes(d.Model))
	local c = d.Tune.Chassis.Main.Center
	local origin = Vector3.new(c[1], c[2], c[3])
	for _, w in d.Wheels do
		w.Mount = Vector3.new(w.Side * (d.Tune.Wheels.Track + (d.Tune.WheelOffset or 0)), d.Tune.Suspension.MountY, w.Front and d.Tune.Wheels.Front or d.Tune.Wheels.Rear)
			- origin
	end
end

local function loop(parent, info)
	if not (info and info.Id) then
		return nil
	end
	local s = Instance.new("Sound")
	s.SoundId = info.Id
	s.Looped = true
	s.Volume = 0
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 14
	s.RollOffMaxDistance = info.Range or 250
	if info.Loop then -- (skip a fade at the file's start or end, so the loop doesn't dip)
		s.PlaybackRegionsEnabled = true
		s.LoopRegion = NumberRange.new(info.Loop[1], info.Loop[2])
	end
	s.Parent = parent
	s:Play()
	return s
end

local function add(model)
	if tracked[model] or not model:IsA("Model") then
		return
	end
	local chassis = model:WaitForChild("Chassis", 10)
	if not chassis then
		return
	end
	local d = { Model = model, Chassis = chassis, Wheels = {}, Lights = {}, Beams = {}, Heads = {}, Steer = 0, Braking = 0, Engine = 0, Skid = 0 }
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
		-- (and any that arrive later: the first car of a session got its headlight beams
		-- after this ran, and they never came on at night)
		local function light(p)
			if p:IsA("BasePart") and p:GetAttribute("Role") == "Taillight" then
				table.insert(d.Lights, { Part = p, Color = p.Color })
				d.Braking = nil
			elseif p:IsA("BasePart") and p:GetAttribute("Role") == "Headlight" then
				table.insert(d.Heads, { Part = p, Material = p.Material })
				d.BeamsOn, d.HeadsOff = nil, nil
			elseif p:IsA("SpotLight") and p.Parent and p.Parent.Name == "HeadlightBeams" then
				table.insert(d.Beams, p)
				d.BeamsOn = nil
			end
		end
		for _, p in body:GetDescendants() do
			light(p)
		end
		d.LateLight = body.DescendantAdded:Connect(light)
	end
	d.EngineSound = loop(chassis, SOUNDS.Engine)
	d.SkidSound = loop(chassis, SOUNDS.Skid)
	retune(d)
	-- tire smoke at the two rear tires (local to this screen)
	d.Smoke = {}
	local c = d.Tune.Chassis.Main.Center
	for _, side in { -1, 1 } do
		local at = Instance.new("Attachment")
		at.Name = "Smoke"
		at.Position = Vector3.new(side * d.Tune.Wheels.Track, 0.3, d.Tune.Wheels.Rear) - Vector3.new(c[1], c[2], c[3])
		at.Parent = chassis
		local smoke = Instance.new("ParticleEmitter")
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smoke.Color = ColorSequence.new(Color3.fromRGB(226, 226, 230))
		smoke.LightInfluence = 1
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 7) })
		smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
		smoke.Lifetime = NumberRange.new(1, 1.7)
		smoke.Speed = NumberRange.new(1, 3)
		smoke.SpreadAngle = Vector2.new(35, 35)
		smoke.Acceleration = Vector3.new(0, 2.5, 0)
		smoke.Drag = 1.5
		smoke.Rotation = NumberRange.new(0, 360)
		smoke.RotSpeed = NumberRange.new(-40, 40)
		smoke.Rate = 0
		smoke.Parent = at
		table.insert(d.Smoke, smoke)
	end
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
		if d.LateLight then
			d.LateLight:Disconnect()
		end
		for _, s in { d.EngineSound, d.SkidSound } do
			if s then
				s:Destroy()
			end
		end
		tracked[model] = nil
	end
end

local function isNight()
	local t = Lighting.ClockTime
	return t < 6.3 or t > 17.7
end

-- Whether a car's headlights are on: its Headlights attribute once the driver has used
-- the key (CarService), else on at night only.
local function headlightsOn(d, night)
	local set = d.Model:GetAttribute("Headlights")
	if set == nil then
		return night
	end
	return set == true
end

-- The lights: braking lights the taillights bright red; with the headlights on, while
-- someone drives, the taillights glow dim red and the headlights throw beams down the
-- road. Switched off with the key, the headlights go dark (by default they glow by day).
local function setLights(d, braking, lamps, off)
	local level = braking and 2 or lamps and 1 or 0
	if d.Braking ~= level then
		d.Braking = level
		for _, l in d.Lights do
			l.Part.Material = level > 0 and Enum.Material.Neon or Enum.Material.SmoothPlastic
			l.Part.Color = level == 2 and Color3.fromRGB(255, 40, 40) or level == 1 and Color3.fromRGB(120, 14, 18) or l.Color
		end
	end
	if d.BeamsOn ~= lamps then
		d.BeamsOn = lamps
		for _, b in d.Beams do
			b.Enabled = lamps
		end
	end
	if d.HeadsOff ~= off then
		d.HeadsOff = off
		for _, h in d.Heads do
			h.Part.Material = off and Enum.Material.SmoothPlastic or h.Material
		end
	end
end

-- Tire marks: dark strips laid on the road behind a sliding tire, from a pool that
-- recycles the oldest (they fade out in steps as they near the end of the pool).
local MARK_POOL = 700
local MARK_STEP = 1.1 -- studs of road per strip
local MARK_BASE = 0.35 -- a new strip's transparency
local MARK_FADE = { [560] = 0.55, [595] = 0.7, [630] = 0.82, [665] = 0.92 } -- age in strips -> transparency
local marksFolder = Instance.new("Folder")
marksFolder.Name = "TireMarks"
marksFolder.Parent = workspace
local marks, markHead = {}, 0

local function layMark(from, to, up, width)
	markHead = markHead % MARK_POOL + 1
	local p = marks[markHead]
	if not p then
		p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.fromRGB(24, 24, 26)
		p.Parent = marksFolder
		marks[markHead] = p
	end
	local along = to - from
	local mid = (from + to) / 2 + up * 0.04
	-- (end to end: overlapping see-through strips showed dark bars across the mark)
	p.Size = Vector3.new(width, 0.05, along.Magnitude)
	p.CFrame = CFrame.lookAt(mid, mid + along, up)
	p.Transparency = MARK_BASE
	for age, t in MARK_FADE do
		local older = marks[(markHead - age - 1) % MARK_POOL + 1]
		if older then
			older.Transparency = t
		end
	end
end

local function sounds(d, dt, mine, driven)
	local chassis = d.Chassis
	local engine = d.EngineSound
	if engine then
		local info = SOUNDS.Engine
		local en = d.Tune.Engine
		-- starting up: getting in winds the engine up from a low growl to idle over a second
		if driven and not d.Running then
			d.Running, d.Start = true, 0
		elseif not driven then
			d.Running = false
		end
		d.Start = math.min(1, (d.Start or 1) + dt / 1.1)
		local start = 1 - (1 - d.Start) ^ 3
		local rpm = mine and mine.Rpm or d.Model:GetAttribute("Rpm") or en.IdleRpm
		local throttle = mine and (mine.Throttle or 0) or d.Model:GetAttribute("Throttle") or 0
		-- the note follows the revs (smoothed: other cars' arrive 10 times a second), and
		-- the loudness mostly follows the revs too, so it builds as the car pulls away
		d.Rpm = d.Rpm and d.Rpm + (rpm - d.Rpm) * math.min(1, dt * 12) or rpm
		d.Throttle = (d.Throttle or 0) + (throttle - (d.Throttle or 0)) * math.min(1, dt * 5)
		local revs = math.clamp((d.Rpm - en.IdleRpm) / (en.Redline - en.IdleRpm), 0, 1.1)
		local loud = info.IdleVolume + (1 - info.IdleVolume) * math.min(1, 0.6 * revs + 0.4 * d.Throttle)
		-- Life in the note (one steady recording droned "burrrr endlessly"): at idle a
		-- slow uneven lope in pitch and loudness, like a real engine hunting; on the
		-- throttle a little wander; lifting off drops it quieter than holding revs.
		d.Seed = d.Seed or math.random() * 100
		local t = os.clock()
		local idle = 1 - math.clamp(revs * 3, 0, 1)
		local lope = idle * (0.035 * math.sin(t * 5.3 + d.Seed) + 0.025 * math.noise(t * 2.1, d.Seed))
		local wander = 0.012 * math.noise(t * 0.9, d.Seed + 7)
		local offLoad = (1 - d.Throttle) * revs * 0.25
		local want = driven and info.Volume * loud * start * (1 + lope * 3 - offLoad) or 0
		d.Engine += (want - d.Engine) * math.min(1, dt * (driven and 6 or 3))
		engine.Volume = math.max(0, d.Engine)
		engine.PlaybackSpeed = (info.IdleSpeed + (info.RedlineSpeed - info.IdleSpeed) * revs) * (0.55 + 0.45 * start) * (1 + lope + wander)
	end
	-- how hard the tires are sliding: the skid's loudness and the smoke
	local v = chassis.AssemblyLinearVelocity
	local slide = math.abs(v:Dot(chassis.CFrame.RightVector))
	local amount = math.clamp((slide - 5) / 16, 0, 1)
	local sliding = driven and amount or 0 -- (the slide alone: the front tires mark only on this)
	if mine then
		if mine.Grounded == 0 then
			amount = 0
		elseif mine.Spinning then
			amount = math.max(amount, 0.6)
		elseif mine.Handbrake and mine.Kmh > 15 then
			amount = math.max(amount, 0.7)
		end
	end
	if not driven then
		amount = 0
	end
	local skid = d.SkidSound
	if skid then
		d.Skid += (SOUNDS.Skid.Volume * amount - d.Skid) * math.min(1, dt * 10)
		skid.Volume = d.Skid
		-- (a slow drift in pitch, different per car, so the loop doesn't sound repeated)
		d.Seed = d.Seed or math.random() * 10
		skid.PlaybackSpeed = 0.9 + 0.12 * amount + 0.035 * math.sin(os.clock() * 0.8 + d.Seed)
	end
	local rate = amount > 0.25 and (amount - 0.25) / 0.75 * 45 or 0
	for _, smoke in d.Smoke do
		smoke.Rate = rate
	end
	return amount, sliding
end

local function update(d, dt)
	local chassis = d.Chassis
	if not chassis.Parent then
		return
	end
	local tune = d.Tune
	local mine = CarState.Car == d.Model and CarState.Physics or nil
	local driven = (mine and CarState.Driving) or (not mine and d.Model:GetAttribute("Driven") == true)
	local cf = chassis.CFrame
	local up, look = cf.UpVector, cf.LookVector
	local radius = tune.Wheels.Radius
	local travel = tune.Suspension.Travel
	local steer
	local lamps = headlightsOn(d, isNight())
	local off = d.Model:GetAttribute("Headlights") == false
	if mine then
		steer = mine.SteerAngle
		setLights(d, driven and (mine.Braking or mine.Handbrake), driven and lamps, off)
	else
		local want = driven and d.Model:GetAttribute("Steer") or 0
		d.Steer += (want - d.Steer) * math.min(1, dt * 12)
		steer = d.Steer
		setLights(d, driven and d.Model:GetAttribute("Brake") == true, driven and lamps, off)
	end
	local camber = math.rad(tune.Camber or 0)
	for i, w in d.Wheels do
		local len
		if mine and not chassis.Anchored then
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
	local amount, sliding = sounds(d, dt, mine, driven)

	-- tire marks: the rear tires mark when the car slides, spins its wheels or locks the
	-- handbrake; the fronts only in a hard slide
	local width = 0.85 * radius / 1.15
	for _, w in d.Wheels do
		local contact = cf:PointToWorldSpace(w.Mount) - up * (w.Len + radius)
		local grounded = w.Len < travel - 0.05
		local marking = grounded and (w.Front and sliding > 0.55 or not w.Front and amount > 0.3)
		if not marking or (w.Mark and (contact - w.Mark).Magnitude > 6) then
			w.Mark = marking and contact or nil -- (stopped marking, or jumped: start afresh)
		elseif not w.Mark then
			w.Mark = contact
		elseif (contact - w.Mark).Magnitude >= MARK_STEP then
			layMark(w.Mark, contact, up, width)
			w.Mark = contact
		end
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
