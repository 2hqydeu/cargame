-- The car's driving physics, run by the driver's own screen (which owns the car's
-- physics): four raycast springs hold the chassis up, and each tire pushes the chassis
-- along and across the road from its own slip. Everything is an impulse on the one
-- chassis part; the wheels you see are only drawn (CarVisuals).
--
-- Tires: sideways grip rises with slip angle up to PeakSlip, then falls to Slide of
-- itself, so a tire pushed past its peak lets go and stays loose until it slows its
-- slide. The throttle and brakes get first claim on a tire's grip and eat into the
-- sideways push by Combined.
--
-- Drifting (the drift kit, tune.Drift) is an arcade drift on top: once a drift starts
-- (_driftState), the tires stop pushing sideways and the drift block steers the car,
-- smoothly, from your steering and throttle (see the comment there).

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
	self.Drifting = false
	self.DriftBlend = 0
	self.SlideAngle = 0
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
	-- Reverse only on a fresh press: a brake held down since the car was moving just holds
	-- it still. (Holding the brake to stop used to roll straight on into reverse, and
	-- the user thought the car was rolling downhill by itself.)
	if input.Brake <= 0 then
		self.StopHold = false
	elseif self.Speed > 1.5 then
		self.StopHold = true
	end
	if self.Gear == -1 then
		if input.Throttle > 0 and self.Speed > -2 then
			self:Shift(1)
		end
	elseif input.Brake > 0 and input.Throttle == 0 and self.Speed < 1 and not self.StopHold then
		self:Shift(-1)
	elseif self.Gear == 0 then
		self:Shift(1)
	end
	local throttle, brake = input.Throttle, input.Brake
	if self.Gear == -1 then
		throttle, brake = input.Brake, input.Throttle
	end
	-- Choosing the gear. Upshift only once the revs pass UpCeiling (higher the more
	-- throttle; never while braking); downshift straight to the lowest gear whose revs stay
	-- under DownCeiling (high while braking, so you come out of a corner in a low gear
	-- ready to pull; high on full throttle, a kickdown). The two ceilings never cross, so
	-- it can't hunt between gears. (The first box upshifted the moment you braked, since
	-- off the throttle anything over 3,800 rpm counted as time to shift up, and then came
	-- down one slow gear at a time: the user found it "stays in 3rd... if I'm lucky
	-- it'll go down to 2nd".)
	if self.Gear >= 1 and self.ShiftTimer <= 0 then
		local braking = brake > 0.05
		local upCeiling = gb.CoastUpRpm + (gb.UpRpm - gb.CoastUpRpm) * throttle
		local downCeiling
		if braking then
			downCeiling = gb.BrakeDownRpm
		else
			downCeiling = gb.CoastDownRpm + (gb.KickdownRpm - gb.CoastDownRpm) * throttle
		end
		if not braking and self.Gear < #gb.Ratios and self:RoadRpm(self.Gear) > upCeiling then
			self:Shift(self.Gear + 1)
		elseif self.Gear > 1 then
			local best = self.Gear
			for gear = self.Gear - 1, 1, -1 do
				if self:RoadRpm(gear) <= downCeiling then
					best = gear
				else
					break
				end
			end
			if best < self.Gear then
				self:Shift(best)
			end
		end
	end
	return throttle, brake
end

-- The drift state (drift kit). A drift starts from the handbrake at speed (with a kick
-- of turn toward where you're steering), from full throttle and full lock held a
-- moment (a smaller kick), or by itself once the car slides past EnterAngle. It ends
-- once the slide is under ExitAngle and the car has stopped rotating, for a moment, with
-- the handbrake off (so a left-to-right transition, which passes through straight while
-- still swinging, stays one drift), or when the car slows right down. Rotate past
-- SpinAngle and the drift lets go: you spin out, and no drift can start until it's over.
-- DriftBlend eases in fast and out slowly, so grip comes back smoothly.
function CarPhysics:_driftState(dt, input, slideAngle, yaw)
	local d = self.Tune.Drift
	local kmh = self.FlatKmh -- (how fast the car moves whichever way it points: sideways counts)
	local steer = input.Steer
	local forward = self.Speed > 0
	self.DriftTime = (self.DriftTime or 0) + dt
	self.SpinTimer = math.max(0, (self.SpinTimer or 0) - dt)
	-- the drift's own steering eases toward the keys, so flicking left to right swings
	-- the car across instead of jerking it
	self.DriftSteer = (self.DriftSteer or 0) + (steer - (self.DriftSteer or 0)) * math.min(1, d.SteerSmooth * dt)
	if not self.Drifting then
		local start, kick = false, 0
		if self.SpinTimer > 0 or not forward then
			self.PowerHold = 0
		elseif input.Handbrake and kmh > d.MinKmh then
			start, kick = true, d.Kick
		elseif input.Throttle > 0.85 and math.abs(steer) > 0.85 and kmh > d.PowerKmh then
			self.PowerHold = (self.PowerHold or 0) + dt
			if self.PowerHold > d.PowerTime then
				start, kick = true, d.PowerKick
			end
		else
			self.PowerHold = 0
		end
		if self.SpinTimer <= 0 and forward and kmh > d.MinKmh and math.abs(slideAngle) > math.rad(d.EnterAngle) then
			start = true
		end
		if start then
			self.Drifting = true
			self.DriftTime = 0
			self.ExitTimer = 0
			self.PowerHold = 0
			self.DriftSteer = steer
			if kick > 0 and steer ~= 0 then
				self.KickPending = -math.sign(steer) * kick
			end
		end
	elseif math.abs(slideAngle) > math.rad(d.SpinAngle) then
		self.Drifting = false -- (spun out)
		self.SpinTimer = 1.5
	elseif kmh < d.MinKmh * 0.5 then
		self.Drifting = false
	elseif self.DriftTime > 0.6 and math.abs(slideAngle) < math.rad(d.ExitAngle) and math.abs(yaw) < 0.45 and not input.Handbrake then
		self.ExitTimer = (self.ExitTimer or 0) + dt
		if self.ExitTimer > 0.4 then
			self.Drifting = false
		end
	else
		self.ExitTimer = 0
	end
	local want = self.Drifting and 1 or 0
	local rate = self.Drifting and 6 or 2.5
	self.DriftBlend = (self.DriftBlend or 0) + (want - (self.DriftBlend or 0)) * math.min(1, rate * dt)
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
	-- (positive when it's going to the right of its nose; past 90 degrees when spinning)
	local flatVel = vel - up * vel:Dot(up)
	local vSide = flatVel:Dot(cf.RightVector)
	local vAhead = flatVel:Dot(look)
	local slideAngle = flatVel.Magnitude > 3 and math.atan2(vSide, vAhead) or 0
	if self.Gear == -1 and speed < -3 then
		slideAngle = 0 -- (reversing on purpose isn't a slide; spinning past 90 degrees is)
	end
	self.SlideAngle = slideAngle
	self.FlatKmh = flatVel.Magnitude * KMH
	local yaw = chassis.AssemblyAngularVelocity:Dot(up)

	-- drifting (drift kit only): starts, holds and ends the drift state
	local drift = tune.Drift
	if drift then
		self:_driftState(dt, input, slideAngle, yaw)
	else
		self.Drifting, self.DriftBlend = false, 0
	end
	local blend = drift and self.DriftBlend or 0

	-- steering: less lock, turned in more slowly, the faster you go. Mid-drift the front
	-- wheels show counter-steer (toward where the car is going): the drift itself is
	-- steered by the drift block below, not by the tires.
	local st = tune.Steering
	local lock = st.MinAngle + (st.MaxAngle - st.MinAngle) / (1 + (self.Kmh / st.FalloffKmh) ^ 1.6)
	-- Steering assist: no more lock than the front tires can use at this speed (the turn
	-- the grip allows, plus Assist x the peak slip). A held key used to turn the wheels
	-- 19 degrees at 70 mph: the fronts slid, the car ran wide and scrubbed speed
	-- (measured 1.4 g of a possible 1.9), and the user called it "stiff as hell".
	if st.Assist and speed > 10 then
		local wheelbase = math.abs(tune.Wheels.Front - tune.Wheels.Rear)
		local useful = math.deg(math.atan(wheelbase * tune.Tires.Grip / (speed * speed))) + tune.Tires.PeakSlip * st.Assist
		lock = math.min(lock, useful)
	end
	local target = input.Steer * math.rad(lock)
	local rate = input.Steer ~= 0 and st.Speed / (1 + self.Kmh / 120) or st.Return
	if self.Drifting then
		target = slideAngle * 0.85 + input.Steer * math.rad(10)
		rate = 10
	end
	target = math.clamp(target, -math.rad(st.MaxAngle), math.rad(st.MaxAngle))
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

	-- Slopes: Roblox's gravity is about 5.6 times real at this scale (1 stud = 0.28 m),
	-- so a gentle incline stopped the car dead. On the ground, only SlopeGravity of the
	-- pull along the slope is kept; the push into the road (and jumps) stay as they are.
	if grounded >= 2 and tune.SlopeGravity then
		local n = Vector3.zero
		for _, w in self.Wheels do
			if w.Hit then
				n += w.Hit.Normal
			end
		end
		n = n.Unit
		local pull = Vector3.new(0, -g, 0)
		local along = pull - n * pull:Dot(n)
		chassis:ApplyImpulse(-along * (1 - tune.SlopeGravity) * mass * dt)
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
			lat *= 1 - blend -- (mid-drift the drift block steers the car, not the tires)
			w.Sliding = sliding or blend > 0.5

			local force = up * load + fwd * long + right * lat
			chassis:ApplyImpulseAtPosition(force * dt, hit.Position + up * tires.ForceHeight)
		end
	end
	self.Spinning = spinning

	-- Stability: past Stability.MaxAngle of slide, turning that makes the slide worse is
	-- taken away, harder the further past it is, so the car can't spin out (the stock
	-- car allows a little slide, the drift kit a lot).
	local size = chassis.Size
	local inertia = mass * (size.X * size.X + size.Z * size.Z) / 12 -- (turning about up)
	local stability = tune.Stability
	if stability and blend < 0.5 and grounded >= 2 and speed > 6 then
		-- (past SpinAngle it lets go: you can spin out, it just takes some doing)
		local over = math.abs(slideAngle) - math.rad(stability.MaxAngle)
		if over > 0 and math.abs(slideAngle) < math.rad(stability.SpinAngle) and yaw * slideAngle > 0 then -- (turning the same way the slide grows)
			local cut = math.min(1, stability.Strength * dt * (0.4 + over / math.rad(10)))
			chassis:ApplyAngularImpulse(-up * yaw * inertia * cut)
		end
	end

	-- The drift (drift kit). Arcade turning on top of real momentum:
	--   * momentum: the tires' sideways friction (Grip studs/s², more when you lift:
	--     OffThrottleGrip) pushes against the car's sideways slide, along its own
	--     sideways axis, as real sliding tires do. At a small angle that mostly bends
	--     where the car is going toward its nose; at a big angle it mostly scrubs speed.
	--     The throttle pushes along the nose (Push, on top of the engine), so power pulls
	--     the car the way it points. Lifting off straightens you out;
	--   * the car's turning holds its angle (it turns as fast as its path is bending), a
	--     little more on the throttle (PowerAngle, only up to MaxAngle), plus your
	--     steering (SteerRate rad/s: into the turn tightens, away opens it). Nothing
	--     holds the angle back: past MaxAngle the steering only bites less
	--     (PastLimitSteer), so holding into a drift keeps rotating it until you spin out
	--     (past SpinAngle: _driftState lets go);
	--   * the turning eases toward that (YawResponse) but can only change so fast
	--     (MaxYawAccel, rad/s²): the car has weight, so it can't flick left-right-left.
	if self.KickPending then
		chassis:ApplyAngularImpulse(up * self.KickPending * inertia)
		self.KickPending = nil
	end
	if drift and blend > 0.001 and grounded >= 2 then
		local spd = flatVel.Magnitude
		if spd > 1 then
			local right = cf.RightVector
			local side = flatVel:Dot(right)
			local stopSide = math.abs(side) / dt -- (friction never pushes past stopping the slide)
			local path = flatVel.Unit
			local function sideways(grip)
				return right * (-math.sign(side) * math.min(grip, stopSide))
			end
			-- how deep the angle is, from RedirectFrom (0) to RedirectFull (1), fading out
			-- again past side-on (going backwards is a spin, not a drift)
			local degrees = math.deg(math.abs(slideAngle))
			local deep = math.clamp((degrees - drift.RedirectFrom) / (drift.RedirectFull - drift.RedirectFrom), 0, 1)
			deep = deep * deep * (3 - 2 * deep) * (1 - math.clamp((degrees - 95) / 25, 0, 1))
			-- the part of the friction that slows the car (along its path) is cut to
			-- ScrubShare (whole, wide drifts stopped dead), less so at deep angles
			local friction = sideways(drift.Grip + drift.OffThrottleGrip * (1 - throttle))
			local slowing = path * friction:Dot(path)
			local scrub = drift.ScrubShare + (drift.DeepScrubShare - drift.ScrubShare) * deep
			friction += slowing * (scrub - 1)
			-- (only as much push as the car is sideways: it makes up for the slide's drag,
			-- it isn't extra power; at full strength straight on, drift mode out-ran the
			-- regular car by 30 mph)
			local push = look * (drift.Push * throttle * math.abs(math.sin(slideAngle)))
			-- at deep angles the momentum swings toward the nose (round nine: side-on, the
			-- friction only braked, and the car slid straight on at speed)
			local leftOfPath = up:Cross(path)
			local noseSide = math.sign(look:Dot(leftOfPath))
			local redirect = leftOfPath
				* (noseSide * deep * math.min(spd * drift.Redirect, drift.RedirectMax) * (0.6 + 0.4 * throttle))
			chassis:ApplyImpulse((friction + push + redirect) * mass * dt * blend)

			-- how fast the path bends on the throttle (positive is turning left): the hold
			-- turns the car that fast, so the angle stays put
			local bend = (sideways(drift.Grip) + push + redirect):Dot(leftOfPath) / math.max(spd, 6)
			bend = math.clamp(bend, -drift.MaxBend, drift.MaxBend)

			-- (the hold fades in over the first HoldFade degrees, so swinging through
			-- straight in a transition hands over from one side to the other gently)
			local fade = math.clamp(math.abs(slideAngle) / math.rad(drift.HoldFade), 0, 1)
			-- steering against the slide is a transition (or a catch): the hold lets go and
			-- the steering gets stronger, so the car swings across freely
			local against = math.max(0, self.DriftSteer * math.sign(slideAngle))
			local past = math.abs(slideAngle) > math.rad(drift.MaxAngle)
			local power = past and 0 or drift.PowerAngle * throttle
			local hold = bend * (1 + power) * fade
			local want = hold * (1 - drift.TransitionRelease * against)
			local steering = self.DriftSteer * drift.SteerRate * (1 + (drift.TransitionBoost - 1) * against)
			if past and against == 0 then
				steering *= drift.PastLimitSteer
			end
			want -= steering * math.clamp(self.FlatKmh / 50, 0.5, 1)
			if self.Drifting then -- (a drift that's ending, or spun out, no longer steers)
				local change = (want - yaw) * math.min(1, drift.YawResponse * dt)
				local most = drift.MaxYawAccel * dt
				change = math.clamp(change, -most, most)
				chassis:ApplyAngularImpulse(up * change * inertia * blend)
			end
		end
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
