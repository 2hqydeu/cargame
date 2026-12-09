-- Day and night: the clock runs, a day (6:00 to 18:00) in DAY_MINUTES real minutes and
-- a night in NIGHT_MINUTES, and the light's color and strength follow it (bluish and dim
-- at night, so the track can still be seen; cars light the road with their headlights,
-- CarVisuals). In Studio only, the StudioTime remote flips between day and night (the
-- TIME button under DRIFT) and the clock carries on from there.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local remotes = ReplicatedStorage:WaitForChild("Remotes")

local DAY_MINUTES, NIGHT_MINUTES = 12, 6
local STEP = 0.2 -- seconds between clock moves (small enough that shadows glide)

local DAY = {
	Ambient = Color3.new(0.42, 0.44, 0.5),
	OutdoorAmbient = Color3.new(0.55, 0.58, 0.64),
	Brightness = 2.6,
}
local NIGHT = {
	Ambient = Color3.fromRGB(44, 50, 70),
	OutdoorAmbient = Color3.fromRGB(64, 74, 104),
	Brightness = 1.1,
}

local function smooth(a, b, x)
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- 1 at noon, 0 at night, easing through dawn (5:30 to 7:00) and dusk (17:00 to 18:30)
local function daylight(clock)
	return smooth(5.5, 7, clock) * (1 - smooth(17, 18.5, clock))
end

local function apply(clock)
	Lighting.ClockTime = clock
	local k = daylight(clock)
	Lighting.Ambient = NIGHT.Ambient:Lerp(DAY.Ambient, k)
	Lighting.OutdoorAmbient = NIGHT.OutdoorAmbient:Lerp(DAY.OutdoorAmbient, k)
	Lighting.Brightness = NIGHT.Brightness + (DAY.Brightness - NIGHT.Brightness) * k
end

local clock = Lighting.ClockTime
apply(clock)

if RunService:IsStudio() then
	remotes:WaitForChild("StudioTime").OnServerEvent:Connect(function()
		clock = daylight(clock) > 0.5 and 22 or 13
		apply(clock)
	end)
end

local last = os.clock()
while true do
	task.wait(STEP)
	local now = os.clock()
	local dt = now - last
	last = now
	local isDay = clock >= 6 and clock < 18
	local hoursPerSecond = 12 / ((isDay and DAY_MINUTES or NIGHT_MINUTES) * 60)
	clock = (clock + dt * hoursPerSecond) % 24
	apply(clock)
end
