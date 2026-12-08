-- Every car's numbers, and the mods that change them.
--
-- Units: distances in studs, speeds in studs/s. 1 stud = 0.28 m, so 1 stud/s is
-- 1.008 km/h. Pushes are given as accelerations (studs/s²) and multiplied by the car's
-- mass in the physics, so a car's mass never changes how it drives.
--
-- A player's car is CarConfig.Tuned(carId, mods): the car's own numbers with their
-- mods laid over them. Mods live in the save (Progress) and ride on the car model as
-- attributes, so every screen tunes the car the same way.

local CarConfig = {}

CarConfig.KmhPerStud = 1.008

CarConfig.Cars = {
	Starter = {
		Name = "Starter Sedan",
		Model = "StarterCar", -- Shared/CarModels/StarterCar
		Order = 1, -- (its place in the spawn menu)
		Stats = { TopMph = 110, ZeroToSixty = 7.5 }, -- shown in the spawn menu (measured, roughly)
		Drive = "RWD", -- RWD, FWD or AWD
		GaugeMax = { MPH = 160, KMH = 260 }, -- the speedometer's top number in each unit

		-- About 0-60 mph in 7.5 s and 110 mph flat out, like a real family sedan.
		Engine = {
			IdleRpm = 900,
			Redline = 7000,
			Limiter = 7300,
			-- share of peak torque at each point of the rev range (rpm / redline)
			Torque = { { 0, 0.55 }, { 0.3, 0.8 }, { 0.6, 1 }, { 0.85, 0.96 }, { 1, 0.82 }, { 1.1, 0.7 } },
			Power = 1.5, -- studs/s² of push per unit of (gear ratio x final drive) at peak torque
			EngineBrake = 3, -- studs/s² of slowing off the throttle, at redline
			LaunchRpm = 2400, -- the clutch slips up to this at a standing start
		},

		Gearbox = {
			Ratios = { 3.4, 2.25, 1.65, 1.25, 0.98 },
			Reverse = 3.3,
			FinalDrive = 3.5,
			ShiftTime = 0.22, -- seconds with no drive while a gear goes in
			UpRpm = 6500, -- the automatic shifts up here (full throttle)
			DownRpm = 2900, -- and down here
		},

		Suspension = {
			Travel = 1.3, -- studs of spring between full droop and the bump stop
			Sag = 0.42, -- share of the travel used just sitting still
			Damping = 0.5, -- share of critical damping
			AntiRoll = 0.55,
			MountY = 1.9, -- the top of each spring above the ground, car space (wheel radius + resting spring)
		},

		-- Grippy and stable: the rear holds on harder than the front, so a car pushed too
		-- hard runs wide instead of spinning, and the throttle barely loosens the rear.
		Tires = {
			Grip = 96, -- most sideways push the front tires give (studs/s²)
			RearGrip = 108,
			PeakSlip = 7, -- degrees of slip where the front's grip peaks
			RearPeakSlip = 5, -- and the rear's (lower is a stiffer, more planted rear)
			Slide = 0.86, -- share of grip left once a tire is sliding past its peak
			Combined = 0.3, -- how much the throttle and brakes eat into sideways grip (1 = all of it)
			ForceHeight = 0.9, -- tire forces act this far above the road (less body roll)
			Rolling = 0.6, -- studs/s² of rolling resistance
		},

		-- Less lock the faster you go (a keyboard steers all or nothing): half of the
		-- difference is gone by FalloffKmh.
		Steering = {
			MaxAngle = 34, -- degrees at a standstill
			MinAngle = 4, -- what's left at high speed
			FalloffKmh = 45,
			Speed = 5, -- how fast the wheels turn in (slower at speed)
			Return = 8, -- and back
		},

		Brakes = {
			Accel = 72, -- studs/s²
			FrontShare = 0.6,
			Handbrake = 0.42, -- rear grip left while the handbrake is held
		},

		Aero = {
			Drag = 0.00013, -- x speed² (studs/s²)
			Downforce = 0.0012, -- x speed² (studs/s² pushing the car onto the road)
		},

		Wheels = {
			Radius = 1.15,
			Front = -5.4, -- axle positions along the car (car space: -Z is forward)
			Rear = 5.1,
			Track = 2.92, -- half the distance between left and right wheel centers
		},

		Chassis = {
			-- the collision boxes, in car space (origin on the ground between the axles)
			Main = { Center = { 0, 1.75, 0 }, Size = { 6.8, 1.9, 16.6 } },
			Cabin = { Center = { 0, 3.95, 0.7 }, Size = { 5.6, 2.1, 7.0 } },
			Seat = { -1.35, 2.3, 0.2 }, -- the driver sits on the left (+X is the car's right)
		},
	},
}

-- Car sounds (CarVisuals plays them on every car). The engine is one steady recording:
-- its pitch climbs from IdleSpeed at idle to RedlineSpeed at the redline, and it's
-- IdleVolume of Volume off the throttle. Loop: the part of the file that loops (its first
-- 60 ms fade in). Ids nil: no sound.
CarConfig.Sounds = {
	-- the user's idle recording (SoundArt/u_bbjk721jdd-engine-idle-byte_6-229112.mp3, 3.96 s, peak 0.42)
	Engine = {
		Id = "rbxassetid://77215244922157",
		Volume = 0.6,
		IdleVolume = 0.45,
		IdleSpeed = 0.85,
		RedlineSpeed = 2.0,
		Range = 260,
		Loop = { 0.06, 3.94 },
	},
	Skid = { Id = "rbxassetid://120591681453054", Volume = 0.28, Range = 200 }, -- (SoundArt/build_car_sounds.py)
}

-- What a player can change on a car (the mod shop will sell these). Defaults are what a
-- car has before anything is bought.
CarConfig.Mods = {
	Paint = { Default = Color3.fromRGB(104, 58, 176) },
	RimColor = { Default = Color3.fromRGB(200, 202, 208) },
	Underglow = { Default = nil }, -- a Color3, or nil for none
	BodyKit = { Default = "Stock" },
	Rims = { Default = "Stock" },
	RideHeight = { Default = 0, Min = -0.45, Max = 0.6 }, -- studs, negative is lower
	Camber = { Default = 0, Min = -10, Max = 3 }, -- degrees, negative tips the tops in
	WheelSize = { Default = 1, Min = 0.9, Max = 1.15 },
	DriftKit = { Default = false },
}

-- The drift kit: a looser rear end that lets go and stays sideways (the throttle eats
-- all of the rear's sideways grip), more steering lock to hold the angle, and more power
-- to keep the rear wheels spinning.
CarConfig.DriftKit = {
	Tires = { RearGrip = 66, RearPeakSlip = 10, Slide = 0.6, Combined = 1 },
	Steering = { MaxAngle = 52, MinAngle = 16, FalloffKmh = 70 },
	Engine = { Power = 1.95 },
	Brakes = { Handbrake = 0.3 },
}

local function copy(t)
	local out = {}
	for k, v in t do
		out[k] = type(v) == "table" and copy(v) or v
	end
	return out
end

local function overlay(into, from)
	for k, v in from do
		if type(v) == "table" and type(into[k]) == "table" and #v == 0 then
			overlay(into[k], v)
		else
			into[k] = v
		end
	end
end

-- The numbers a car really drives with: its own, with its mods laid over them.
-- `mods` is anything with the mod names as keys (a save table, or the car model's
-- attributes).
function CarConfig.Tuned(carId, mods)
	local base = CarConfig.Cars[carId] or CarConfig.Cars.Starter
	local tune = copy(base)
	mods = mods or {}
	local function get(name)
		local v = mods[name]
		if v == nil then
			v = CarConfig.Mods[name].Default
		end
		local mod = CarConfig.Mods[name]
		if type(v) == "number" and mod.Min then
			v = math.clamp(v, mod.Min, mod.Max)
		elseif type(v) == "table" and #v == 3 then -- (a color from the save)
			v = Color3.fromRGB(v[1], v[2], v[3])
		end
		return v
	end
	if get("DriftKit") then
		overlay(tune, CarConfig.DriftKit)
	end
	tune.Suspension.MountY += -get("RideHeight")
	tune.Wheels.Radius *= get("WheelSize")
	tune.Camber = get("Camber")
	tune.Paint = get("Paint")
	tune.RimColor = get("RimColor")
	tune.Underglow = get("Underglow")
	tune.DriftKit = get("DriftKit")
	return tune
end

-- Mod values as car model attributes (what the server sets and every client reads).
function CarConfig.ModsFromAttributes(model)
	local mods = {}
	for name in CarConfig.Mods do
		local v = model:GetAttribute("Mod_" .. name)
		if v ~= nil then
			mods[name] = v
		end
	end
	return mods
end

function CarConfig.SetModAttributes(model, mods)
	for name in CarConfig.Mods do
		local v = mods[name]
		if typeof(v) == "table" and #v == 3 then -- colors are saved as {r, g, b}
			v = Color3.fromRGB(v[1], v[2], v[3])
		end
		model:SetAttribute("Mod_" .. name, v)
	end
end

return CarConfig
