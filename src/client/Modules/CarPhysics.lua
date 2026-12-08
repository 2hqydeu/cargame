-- The car's driving physics, run by the driver's own screen (which owns the car's
-- physics): four raycast springs hold the chassis up, and each tire pushes the chassis
-- along and across the road from its own slip. Everything is an impulse on the one
-- chassis part; the wheels you see are only drawn (CarVisuals).
--
-- Tires: sideways grip rises with slip angle up to PeakSlip, then falls to Slide of
-- itself, so a tire pushed past its peak lets go and stays loose until it slows its
-- slide. The throttle and brakes get first claim on a tire's grip and the sideways
-- push gets what's left, so power on a rear-drive car swings the tail out. That's
-- the whole drift kit: lower rear grip, a lower Slide, more lock (CarConfig.DriftKit).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarConfig = require(Shared:WaitForChild("CarConfig"))

local KMH = CarConfig.KmhPerStud
local WHEELS = { "FL", "FR", "RL", "RR" }

local CarPhysics = {}
CarPhysics.__index = CarPhysics

local function curve(points, x)
	if x <= points[1][1] then
		return points[1][2]
	end
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		if x <= b[1] then
			return a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1])
		end
	end
	return points[#points][2]
end

function CarPhysics.new(model, tune)
	local self = setmetatable({}, CarPhysics)
	self.Model = model
	self.Chassis = model.PrimaryPart
	self.Gear = 1
	self.Auto = true
	self.ShiftTimer = 0
	self.SteerAngle = 0
	self.Speed = 0
	self.Kmh = 0
	self.Braking = false
	self.Handbrake = false
	self.Limiter = false
	self.Spinning = false
	self.Grounded = 0
	self.Wheels = {}
	for _, name in WHEELS do
		local front = string.sub(name, 1, 1) == "F"
		local side = string.sub(name, 2, 2) == "R" and 1 or -1
		table.insert(self.Wheels, {
			Name = name,
			Front = front,
			Side = side,
			Compression = 0,
			CompVel = 0,
			SpringLen = 0,
			Grounded = false,
			Sliding = false,
			RollSpeed = 0,
		})
	end
	self.Params = RaycastParams.new()
	self.Params.FilterType = Enum.RaycastFilterType.Exclude
	self.Params.FilterDescendantsInstances = { model }
	self.Params.CollisionGroup = "WheelRay"
	self.Params.IgnoreWater = true
	self:SetTune(tune)
	return self
end

-- New numbers (a mod changed): the spring mounts move with ride height and wheel size.
function CarPhysics:SetTune(tune)
	self.Tune = tune
	self.Rpm = self.Rpm or tune.Engine.IdleRpm
	local center = tune.Chassis.Main.Center
	local origin = Vector3.new(center[1], center[2], center[3])
	for _, w in self.Wheels do
		local carSpace = Vector3.new(
			w.Side * tune.Wheels.Track,
			tune.Suspension.MountY,
			w.Front and tune.Wheels.Front or tune.Wheels.Rear
		)
		w.Mount = carSpace - origin -- (the chassis has no turn in car space)
		w.Driven = tune.Drive == "AWD" or (tune.Drive == "RWD" and not w.Front) or (tune.Drive == "FWD" and w.Front)
		w.SpringLen = tune.Suspension.MountY - tune.Wheels.Radius
	end
end

function CarPhysics:GearRatio(gear)
	local gb = self.Tune.Gearbox
	if gear == -1 then
		return gb.Reverse
	elseif gear == 0 then
		return 0
	end
	return gb.Ratios[gear]
end

-- What the engine would spin at in a gear at the car's speed.
function CarPhysics:RoadRpm(gear)
	local tune = self.Tune
	local perRev = 60 / (2 * math.pi * tune.Wheels.Radius)
	return math.abs(self.Speed) * self:GearRatio(gear) * tune.Gearbox.FinalDrive * perRev
end

function CarPhysics:Shift(gear)
	if gear == self.Gear then
		return
	end
	self.Gear = gear
	self.ShiftTimer = (gear == 0) and 0.05 or self.Tune.Gearbox.ShiftTime
end

-- Manual only. Returns whether the gear changed.
function CarPhysics:ShiftUp()
	if self.Auto or self.Gear >= #self.Tune.Gearbox.Ratios then
		return false
	end
	self:Shift(self.Gear + 1)
	return true
end

function CarPhysics:ShiftDown()
	if self.Auto or self.Gear <= -1 then
		return false
	end
	local gear = self.Gear - 1
	if gear == -1 and self.Speed > 2 then
		return false -- (no reverse while rolling forward)
	end
	if gear >= 1 and self:RoadRpm(gear) > self.Tune.Engine.Limiter + 300 then
		return false -- (it would over-rev)
	end
	self:Shift(gear)
	return true
end

function CarPhysics:ToggleAuto()
	self.Auto = not self.Auto
	if self.Auto and self.Gear == 0 then
		self:Shift(1)
	end
	return self.Auto
end

-- The automatic box: picks drive or reverse from the pedals and shifts on rpm.
function CarPhysics:_autoBox(input)
	local gb = self.Tune.Gearbox
	if self.Gear == -1 then
		if input.Throttle > 0 and self.Speed > -2 then
			self:Shift(1)
		end
	elseif input.Brake > 0 and input.Throttle == 0 and self.Speed < 1 then
		self:Shift(-1)
	elseif self.Gear == 0 then
		self:Shift(1)
	end
	local throttle, brake = input.Throttle, input.Brake
	if self.Gear == -1 then
		throttle, brake = input.Brake, input.Throttle
	end
	if self.Gear >= 1 and self.ShiftTimer <= 0 then
		local rpm = self:RoadRpm(self.Gear)
		local upAt = 3800 + (gb.UpRpm - 3800) * throttle
		if self.Gear < #gb.Ratios and rpm > upAt then
			self:Shift(self.Gear + 1)
		elseif self.Gear > 1 and rpm < gb.DownRpm and self:RoadRpm(self.Gear - 1) < gb.UpRpm - 500 then
			self:Shift(self.Gear - 1)
		end
	end
	return throttle, brake
end

-- input: Throttle 0..1, Brake 0..1, Steer -1..1 (right is +), Handbrake bool
function CarPhysics:Step(dt, input)
	local chassis = self.Chassis
	local tune = self.Tune
	dt = math.min(dt, 1 / 20)
	local cf = chassis.CFrame
	local up, look = cf.UpVector, cf.LookVector
	local mass = chassis.AssemblyMass
	local g = workspace.Gravity
	local vel = chassis.AssemblyLinearVelocity
	local speed = vel:Dot(look)
	self.Speed = speed
	self.Kmh = math.abs(speed) * KMH
	local share = mass / 4

	-- how far the car slides sideways: the angle between its nose and where it's going
	-- (positive when it's going to the right of its nose)
	local flatVel = vel - up * vel:Dot(up)
	local vSide = flatVel:Dot(cf.RightVector)
	local slideAngle = speed > 3 and math.atan2(vSide, speed) or 0
	self.SlideAngle = slideAngle

	-- steering: less lock, turned in more slowly, the faster you go. With the drift kit
	-- the front wheels also turn toward where the car is going (counter-steer), so
	-- holding a direction holds a drift instead of spinning.
	local st = tune.Steering
	local drift = tune.Drift
	local lock = st.MinAngle + (st.MaxAngle - st.MinAngle) / (1 + (self.Kmh / st.FalloffKmh) ^ 1.6)
	local target = input.Steer * math.rad(lock)
	if drift and speed > 4 then
		-- mid-drift, steering trims the angle (less lock) around the counter-steer
		local most = math.rad(drift.MaxAssist)
		local sliding = math.min(math.abs(slideAngle) / most, 1)
		target = target * (1 - 0.55 * sliding) + math.clamp(slideAngle, -most, most) * drift.CounterSteer
	end
	target = math.clamp(target, -math.rad(st.MaxAngle), math.rad(st.MaxAngle))
	local rate = input.Steer ~= 0 and st.Speed / (1 + self.Kmh / 120) or st.Return
	self.SteerAngle += (target - self.SteerAngle) * math.min(1, rate * dt)

	-- gearbox and engine
	local en, gb = tune.Engine, tune.Gearbox
	self.ShiftTimer = math.max(0, self.ShiftTimer - dt)
	local throttle, brake
	if self.Auto then
		throttle, brake = self:_autoBox(input)
	else
		throttle, brake = input.Throttle, input.Brake
	end
	local engaged = self.Gear ~= 0 and self.ShiftTimer <= 0
	local free = en.IdleRpm + (en.Limiter - en.IdleRpm) * throttle
	local targetRpm, follow
	if not engaged then
		targetRpm = self.Gear == 0 and free or math.max(en.IdleRpm, self:RoadRpm(self.Gear))
		follow = 10
	elseif self.Grounded == 0 or self.Spinning then
		targetRpm = math.max(self:RoadRpm(self.Gear), free)
		follow = 6
	else
		-- a standing start: the clutch slips a little above idle, so the revs (and the
		-- engine's note) climb with the car instead of jumping
		local launch = en.IdleRpm + (en.LaunchRpm - en.IdleRpm) * throttle
		local road = self:RoadRpm(self.Gear)
		targetRpm = math.max(road, launch)
		follow = road >= launch and 18 or 6
	end
	self.Rpm += (targetRpm - self.Rpm) * math.min(1, follow * dt)
	self.Rpm = math.clamp(self.Rpm, en.IdleRpm * 0.8, en.Limiter + 150)
	self.Limiter = engaged and self.Rpm >= en.Limiter - 50 and throttle > 0

	local driveAccel, engineBrake = 0, 0
	if engaged then
		if not self.Limiter then
			local torque = curve(en.Torque, self.Rpm / en.Redline)
			driveAccel = torque * throttle * self:GearRatio(self.Gear) * gb.FinalDrive * en.Power
		end
		if throttle < 0.05 then
			engineBrake = en.EngineBrake * self.Rpm / en.Redline
		end
	end
	local direction = self.Gear == -1 and -1 or 1
	self.Braking = brake > 0.05
	self.Handbrake = input.Handbrake
	self.Throttle = throttle

	-- springs
	local susp, tires, brakes = tune.Suspension, tune.Tires, tune.Brakes
	local radius = tune.Wheels.Radius
	local k = (mass * g / 4) / (susp.Sag * susp.Travel)
	local damp = 2 * susp.Damping * math.sqrt(k * share)
	local grounded, drivenGrounded = 0, 0
	for _, w in self.Wheels do
		local origin = cf:PointToWorldSpace(w.Mount)
		local hit = workspace:Raycast(origin, -up * (susp.Travel + radius), self.Params)
		if hit then
			local springLen = math.max(hit.Distance - radius, 0)
			local comp = susp.Travel - springLen
			w.CompVel = (comp - w.Compression) / dt
			w.Compression = comp
			w.SpringLen = springLen
			w.Grounded = true
			w.Hit = hit
			grounded += 1
			if w.Driven then
				drivenGrounded += 1
			end
		else
			w.Compression = 0
			w.CompVel = 0
			w.SpringLen = susp.Travel
			w.Grounded = false
			w.Hit = nil
			w.Sliding = false
		end
	end
	self.Grounded = grounded
	-- anti-roll bars: the more squashed side of an axle pushes harder, the other less
	for a = 1, 3, 2 do
		local l, r = self.Wheels[a], self.Wheels[a + 1]
		local roll = (l.Compression - r.Compression) * susp.AntiRoll * k
		l.Roll, r.Roll = roll, -roll
	end

	-- tires
	local spinning = false
	local turn = CFrame.fromAxisAngle(up, -self.SteerAngle)
	local frontPeak = math.rad(tires.PeakSlip)
	local rearPeak = math.rad(tires.RearPeakSlip or tires.PeakSlip)
	local combined = tires.Combined or 1
	for _, w in self.Wheels do
		local hit = w.Hit
		if hit then
			local load = math.max(k * w.Compression + damp * w.CompVel + w.Roll, 0)
			local n = hit.Normal
			local heading = w.Front and turn:VectorToWorldSpace(look) or look
			local fwd = heading - n * heading:Dot(n)
			if fwd.Magnitude < 1e-3 then
				fwd = look
			end
			fwd = fwd.Unit
			local right = fwd:Cross(n).Unit
			local pv = chassis:GetVelocityAtPosition(hit.Position)
			local vLong, vLat = pv:Dot(fwd), pv:Dot(right)
			w.RollSpeed = vLong

			local rear = not w.Front
			local grip = (rear and tires.RearGrip or tires.Grip) / g
			if rear and input.Handbrake then
				grip *= brakes.Handbrake
			end
			local limit = grip * load

			-- along the road: drive, then everything that slows the wheel (never past a stop)
			local long = 0
			if w.Driven and drivenGrounded > 0 then
				long = direction * driveAccel * mass / drivenGrounded
			end
			local resist = brake * brakes.Accel * mass * (w.Front and brakes.FrontShare or 1 - brakes.FrontShare) / 2
			resist += tires.Rolling * share
			if w.Driven and drivenGrounded > 0 then
				resist += engineBrake * mass / drivenGrounded
			end
			if rear and input.Handbrake then
				resist += limit * 3 -- locked
			end
			local stop = math.abs(vLong) * share / dt
			long -= math.sign(vLong) * math.min(resist, stop)

			-- across the road: grip from slip angle, falling off past the peak
			local slip = math.atan2(math.abs(vLat), math.max(math.abs(vLong), 4))
			local x = slip / (rear and rearPeak or frontPeak)
			local f = x <= 1 and x or 1 - (1 - tires.Slide) * math.min((x - 1) / 1.5, 1)
			local lat = -math.sign(vLat) * math.min(f * limit, math.abs(vLat) * share / dt)

			-- the pedals come first, and eat into the sideways grip by Combined (all of it
			-- at 1: one friction circle)
			local sliding = x > 1.15
			if math.abs(long) > limit then
				long = math.sign(long) * limit * tires.Slide
				sliding = true
				if w.Driven and driveAccel > 0 then
					spinning = true
				end
			end
			local used = limit > 0 and (long / limit) ^ 2 or 1
			local room = limit * math.sqrt(math.max(1 - combined * used, 0))
			if math.abs(lat) > room then
				lat = math.sign(lat) * room
			end
			w.Sliding = sliding

			local force = up * load + fwd * long + right * lat
			chassis:ApplyImpulseAtPosition(force * dt, hit.Position + up * tires.ForceHeight)
		end
	end
	self.Spinning = spinning

	-- Stability: past Stability.MaxAngle of slide, turning that makes the slide worse is
	-- taken away, harder the further past it is, so the car can't spin out (the stock
	-- car allows a little slide, the drift kit a lot).
	local stability = tune.Stability
	if stability and grounded >= 2 and speed > 6 then
		local over = math.abs(slideAngle) - math.rad(stability.MaxAngle)
		local yaw = chassis.AssemblyAngularVelocity:Dot(up)
		if over > 0 and yaw * slideAngle > 0 then -- (turning the same way the slide grows)
			local size = chassis.Size
			local inertia = mass * (size.X * size.X + size.Z * size.Z) / 12
			local cut = math.min(1, stability.Strength * dt * (0.4 + over / math.rad(10)))
			chassis:ApplyAngularImpulse(-up * yaw * inertia * cut)
		end
	end

	-- Drift push: while sliding on the throttle with the drift kit, a push along the
	-- way the car is going makes up for the speed the sideways tires scrub off.
	if drift and grounded >= 3 and speed > 6 and throttle > 0.1 and math.abs(slideAngle) > math.rad(drift.PushFrom) then
		local dir = flatVel.Magnitude > 0.1 and flatVel.Unit or look
		chassis:ApplyImpulse(dir * (drift.Push * throttle * mass * dt))
	end

	-- air: drag always, downforce on the ground
	local sp = vel.Magnitude
	if sp > 0.5 then
		local push = -vel.Unit * (sp * sp * tune.Aero.Drag * mass)
		if grounded > 0 then
			push += -up * (sp * sp * tune.Aero.Downforce * mass)
		end
		chassis:ApplyImpulse(push * dt)
	end
end

return CarPhysics
