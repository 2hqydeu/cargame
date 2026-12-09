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
		Name = "Starter Coupe",
		-- Shared/CarModels/Coupe: a 90s German-style coupe (CarArt/build_coupe.py). It took
		-- over from the first starter car, a plain sedan that was only something to drive
		-- while the handling was worked out (2026-12-09).
		Model = "Coupe",
		Order = 1, -- (its place in the spawn menu)
		Stats = { TopMph = 115, ZeroToSixty = 4.6 }, -- shown in the spawn menu (worked out, roughly)
		Drive = "RWD", -- RWD, FWD or AWD
		GaugeMax = { MPH = 160, KMH = 260 }, -- the speedometer's top number in each unit

		-- About 0-60 mph in 4.6 s and 115 mph flat out: a quick sporty sedan. The torque is
		-- strong low down so it pulls away hard. (History: 100 km/h in 2 s was unreal; 0-60
		-- in 7.5 s was "freakishly long" to get going; at 5.5 s the user was "lucky to even
		-- reach 60" on the track, next to the drift kit's extra power and push.) The drift
		-- kit uses this same engine.
		Engine = {
			IdleRpm = 900,
			Redline = 7000,
			Limiter = 7300,
			-- share of peak torque at each point of the rev range (rpm / redline)
			Torque = { { 0, 0.72 }, { 0.2, 0.86 }, { 0.45, 1 }, { 0.8, 0.97 }, { 1, 0.85 }, { 1.1, 0.7 } },
			Power = 2.4, -- studs/s² of push per unit of (gear ratio x final drive) at peak torque
			EngineBrake = 3, -- studs/s² of slowing off the throttle, at redline
			LaunchRpm = 1500, -- the clutch slips up to this at a standing start (low, so the revs build)
		},

		Gearbox = {
			Ratios = { 3.6, 2.3, 1.68, 1.27, 0.98 },
			Reverse = 3.3,
			FinalDrive = 3.5,
			ShiftTime = 0.22, -- seconds with no drive while a gear goes in
			-- the automatic (CarPhysics:_autoBox): it shifts up past UpRpm on full throttle
			-- (CoastUpRpm off it, never while braking), and down to the lowest gear that keeps
			-- the revs under KickdownRpm on full throttle, CoastDownRpm off it, or
			-- BrakeDownRpm while braking (high, so it's in a low gear for the corner exit)
			UpRpm = 6500,
			CoastUpRpm = 5200,
			KickdownRpm = 5800,
			CoastDownRpm = 2400,
			BrakeDownRpm = 5000,
		},

		Suspension = {
			Travel = 1.3, -- studs of spring between full droop and the bump stop
			Sag = 0.42, -- share of the travel used just sitting still
			Damping = 0.5, -- share of critical damping
			AntiRoll = 0.55,
			MountY = 1.9, -- the top of each spring above the ground, car space (wheel radius + resting spring)
		},

		-- Grippy and stable: the rear holds on a little harder than the front, so a car
		-- pushed too hard mostly runs wide; but a lift, a stab of the handbrake or too much
		-- throttle in a low gear can still swing the tail (the user wants oversteer to be
		-- possible, just not easy).
		-- (Grip was 96/102, about 2.8 g at this scale: the user took every corner at 70 mph
		-- without braking. At 58/62, 1.6 g, it "hardly turns at all". Now 70/70, about 2 g,
		-- with the steering assist keeping the fronts at their peak.)
		Tires = {
			Grip = 70, -- most sideways push the front tires give (studs/s²)
			RearGrip = 70,
			PeakSlip = 7, -- degrees of slip where the front's grip peaks
			RearPeakSlip = 6, -- and the rear's (lower is a stiffer, more planted rear)
			Slide = 0.86, -- share of grip left once a tire is sliding past its peak
			Combined = 0.4, -- how much the throttle and brakes eat into sideways grip (1 = all of it)
			ForceHeight = 0.9, -- tire forces act this far above the road (less body roll)
			Rolling = 0.6, -- studs/s² of rolling resistance
		},

		-- Less lock the faster you go (a keyboard steers all or nothing): half of the
		-- difference is gone by FalloffKmh. (At 6° and 55 km/h the user found the steering
		-- "stiff as hell".)
		Steering = {
			MaxAngle = 34, -- degrees at a standstill
			MinAngle = 9, -- what's left at high speed
			FalloffKmh = 70,
			Speed = 7, -- how fast the wheels turn in (slower at speed)
			Return = 8, -- and back
			Assist = 1.3, -- never more lock than the grip can use (CarPhysics' steering assist)
		},

		Brakes = {
			Accel = 60, -- studs/s² (about what the tires can take)
			FrontShare = 0.6,
			Handbrake = 0.42, -- rear grip left while the handbrake is held
		},

		Aero = {
			Drag = 0.00022, -- x speed² (studs/s²)
			Downforce = 0.0012, -- x speed² (studs/s² pushing the car onto the road)
		},

		-- Past MaxAngle degrees of sideways slide, turning that would make it worse is eased
		-- off (Strength: how hard), up to SpinAngle: slide further and you spin out. (At
		-- MaxAngle 14 with no SpinAngle the user found it wouldn't oversteer at all.)
		Stability = { MaxAngle = 22, Strength = 3, SpinAngle = 55 },

		-- The share of gravity's pull along a slope the car feels on the ground (Roblox's
		-- gravity is ~5.6x real at this scale: a gentle incline stopped the car dead).
		SlopeGravity = 0.25,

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
		Volume = 0.42, -- (0.6, idle 0.45, was "way loud" at idle)
		IdleVolume = 0.28,
		IdleSpeed = 0.85,
		RedlineSpeed = 2.0,
		Range = 260,
		Loop = { 0.06, 3.94 },
	},
	-- (SoundArt/build_car_sounds.py; the first, 120591681453054 at 0.28, was "a little loud
	-- and repetitive")
	Skid = { Id = "rbxassetid://74485202397809", Volume = 0.14, Range = 200 },
}

-- Finishes (the PaintFinish and RimFinish mods): the material and how much it reflects the
-- sky (Future lighting makes a high Reflectance look glossy or chrome).
CarConfig.Finishes = {
	Stock = { Material = "SmoothPlastic", Reflectance = 0.04 },
	Matte = { Material = "Plastic", Reflectance = 0 },
	Satin = { Material = "SmoothPlastic", Reflectance = 0.1 },
	Gloss = { Material = "SmoothPlastic", Reflectance = 0.2 },
	Pearl = { Material = "Glass", Reflectance = 0.28 },
	Chrome = { Material = "SmoothPlastic", Reflectance = 0.6 },
}

-- What a player can change on a car (the mod shop will sell these). Defaults are what a
-- car has before anything is bought.
CarConfig.Mods = {
	Paint = { Default = Color3.fromRGB(104, 58, 176) },
	RimColor = { Default = Color3.fromRGB(200, 202, 208) },
	Underglow = { Default = nil }, -- a Color3, or nil for none
	UnderglowStrength = { Default = 0.7, Min = 0.2, Max = 1 }, -- how bright the underglow is
	PaintFinish = { Default = "Stock" }, -- a key of CarConfig.Finishes
	RimFinish = { Default = "Stock" }, -- a key of CarConfig.Finishes
	HeadlightColor = { Default = nil }, -- a Color3, or nil for the car's own
	-- body kit parts (CarKits): the option fitted in each, "Stock" for none (looks only)
	KitFront = { Default = "Stock" },
	KitSides = { Default = "Stock" },
	KitRear = { Default = "Stock" },
	Spoiler = { Default = "Stock" },
	Fenders = { Default = "Stock" },
	Hood = { Default = "Stock" },
	Roof = { Default = "Stock" },
	Exhaust = { Default = "Stock" },
	MudFlaps = { Default = "Stock" },
	TowHook = { Default = "Stock" },
	Rims = { Default = "Stock" },
	RideHeight = { Default = 0, Min = -0.45, Max = 0.6 }, -- studs, negative is lower
	Camber = { Default = 0, Min = -10, Max = 3 }, -- degrees, negative tips the tops in
	WheelSize = { Default = 1, Min = 0.9, Max = 1.15 },
	WheelOffset = { Default = 0, Min = 0, Max = 0.4 }, -- studs the wheels are drawn further out (looks only)
	DriftKit = { Default = false },
}

-- The body kit mods, in the order CarBuilder adds their parts.
CarConfig.KitMods = { "KitFront", "KitSides", "KitRear", "Spoiler", "Fenders", "Hood", "Roof", "Exhaust", "MudFlaps", "TowHook" }

-- The drift kit: an arcade drift (CarPhysics' drift block). Out of a drift the car grips
-- much like the stock one, a little looser. A drift starts from the handbrake above
-- MinKmh (with a Kick of turn, rad/s, toward your steering), from full throttle and full
-- lock held PowerTime seconds above PowerKmh (PowerKick), or once the car slides past
-- EnterAngle degrees; it ends under ExitAngle. In a drift:
--   Grip / OffThrottleGrip  the tires' sideways friction (studs/s²) against the slide,
--                           along the car's sideways axis: bends the path toward the nose
--                           at small angles, scrubs speed at big ones; more when you lift
--   MaxBend                 the fastest the hold turns the car with its path (rad/s)
--   PowerAngle              how much the throttle grows the angle
--   SteerRate               rad/s of turn from the steering (into the turn tightens)
--   MaxAngle                past this (degrees) the throttle stops growing the angle and
--                           the steering bites less (PastLimitSteer); nothing stops it
--   SpinAngle               past this the drift lets go and you spin out
--   MaxYawAccel             how fast the car's turning can change (rad/s²): its weight
--   SteerSmooth             how quickly the drift's steering follows the keys (a flick
--                           from one side to the other swings across, not jerks)
--   YawResponse             how quickly the turning follows (higher is twitchier)
--   Push                    the throttle's extra push along the nose (studs/s²): power
--                           pulls the car the way it points
--   ScrubShare              how much of the friction's slowing (along the path) is kept:
--                           at 1, wide drifts lost "almost all speed" (round seven); at
--                           0.35 the car kept its speed but ran wide of the line, "not
--                           going in the direction I'm trying to drift" (round eight:
--                           0.55, with more Grip to bend the path)
--   Redirect, RedirectMax   at big angles the slide's momentum swings toward where the
--   RedirectFrom, ...Full   nose points: from RedirectFrom degrees, fully by RedirectFull,
--                           the path turns up to Redirect rad/s (at most RedirectMax
--                           studs/s² sideways). Sideways friction alone bends the path
--                           less and less as the car turns side-on (at 90° it only
--                           brakes), so in round nine "im full sideways... still full
--                           speed ahead going forwards"
--   DeepScrubShare          ScrubShare from RedirectFull on: deep angles lose more speed
-- Round six (2026-12-08: "you have to be at pretty high speeds to begin drifting", and
-- the momentum didn't shift the right way next to CarX): drifts start from 10 km/h, and
-- momentum is real sliding friction plus a push along the nose, instead of the path
-- swinging toward the nose at a set rate and a push along the path.
-- History: a slippery rear ("dog shit"), then counter-steer helpers on the tire model
-- ("too stiff at times, then way too sharp, not flowy"); the third, this arcade drift,
-- the user loved ("way better now wow"), then asked for smoother left-to-right
-- transitions and for spin-outs to be possible. The game the user has in mind is CarX.
-- Round four (the user: "so slow to actually turn and begin drifting... really resistant,
-- especially in transitions"): everything quicker. A looser rear and more lock at speed
-- so a drift starts easily, harder kicks, a snappier turn (YawResponse, SteerRate,
-- SteerSmooth), a shorter hold fade, and in a transition (steering against the slide)
-- the hold lets go (TransitionRelease) and the steering gets stronger (TransitionBoost).
-- Round five (round four was "insanely slippery and unrealistic... I can turn left right
-- left right like rapid fire", and holding into a drift stopped at an angle): halfway
-- back on looseness and snap, a cap on how fast the car's turning can change
-- (MaxYawAccel: it has weight), and no angle limit any more. Past MaxAngle the
-- throttle stops growing the angle and the steering bites less (PastLimitSteer), but
-- holding into a drift keeps rotating it, and past SpinAngle you spin out for real (the
-- user wants 180s and 360s possible, just not easy).
CarConfig.DriftKit = {
	-- (no Engine here: the drift kit has the regular car's engine, so the two modes pull
	-- the same; it was 15% stronger and out-ran the regular car)
	Tires = { RearGrip = 60, RearPeakSlip = 7, Slide = 0.8, Combined = 0.65 },
	Steering = { MaxAngle = 45, MinAngle = 14, FalloffKmh = 80, Speed = 7 },
	Stability = { MaxAngle = 30, Strength = 2.5, SpinAngle = 60 },
	Drift = {
		MinKmh = 10,
		PowerKmh = 15,
		PowerTime = 0.12,
		EnterAngle = 9,
		ExitAngle = 6,
		Kick = 1.6,
		PowerKick = 1.1,
		Grip = 50,
		OffThrottleGrip = 40,
		MaxBend = 2.4,
		PowerAngle = 0.35,
		SteerRate = 2.1,
		SteerSmooth = 9,
		HoldFade = 9,
		TransitionRelease = 0.5,
		TransitionBoost = 1.3,
		MaxAngle = 48,
		PastLimitSteer = 0.6,
		SpinAngle = 100,
		YawResponse = 7,
		MaxYawAccel = 7,
		Push = 15,
		ScrubShare = 0.55,
		Redirect = 0.9,
		RedirectMax = 28,
		RedirectFrom = 35,
		RedirectFull = 75,
		DeepScrubShare = 0.6,
	},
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
	tune.WheelOffset = get("WheelOffset")
	tune.Kit = {}
	for _, name in CarConfig.KitMods do
		tune.Kit[name] = get(name)
	end
	tune.Camber = get("Camber")
	tune.Paint = get("Paint")
	tune.RimColor = get("RimColor")
	tune.Underglow = get("Underglow")
	tune.UnderglowStrength = get("UnderglowStrength")
	tune.PaintFinish = get("PaintFinish")
	tune.RimFinish = get("RimFinish")
	tune.HeadlightColor = get("HeadlightColor")
	tune.Rims = get("Rims")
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
