-- Puts every player in their car: builds it on a free grid slot, sits them in it (hidden,
-- weightless, colliding with nothing), then hands its physics to their screen, which
-- drives it (CarController). Also pays cash for driving, once a second, more the faster
-- the car is going (Shared.Economy).

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarBuilder = require(Shared:WaitForChild("CarBuilder"))
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local Economy = require(Shared:WaitForChild("Economy"))
local Progress = require(script.Parent:WaitForChild("Progress"))
local Track = require(script.Parent:WaitForChild("Track"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")

-- Collision groups: cars hit the world and each other; drivers (hidden inside) hit
-- nothing; the wheels' rays only see the world.
for _, name in { "Cars", "Drivers", "WheelRay" } do
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
end
for _, other in { "Default", "Cars", "Drivers", "WheelRay" } do
	PhysicsService:CollisionGroupSetCollidable("Drivers", other, false)
end
PhysicsService:CollisionGroupSetCollidable("WheelRay", "Cars", false)
PhysicsService:CollisionGroupSetCollidable("WheelRay", "WheelRay", false)

local carsFolder = Instance.new("Folder")
carsFolder.Name = "Cars"
carsFolder.Parent = workspace

local track = Track.Build()
ReplicatedStorage:WaitForChild("CarMeshes", 30) -- (so the first cars get their meshes)

local cars = {} -- player -> car model

local function hideDriver(character)
	local function hide(d)
		if d:IsA("BasePart") then
			d.Massless = true
			d.CollisionGroup = "Drivers"
			d.Transparency = 1
			d.CastShadow = false
		elseif d:IsA("Decal") then
			d.Transparency = 1
		end
	end
	for _, d in character:GetDescendants() do
		hide(d)
	end
	return character.DescendantAdded:Connect(hide)
end

-- The spawn nearest the front of the grid with no car on it.
local function freeSpawn()
	for _, cf in track.Spawns do
		local taken = false
		for _, car in cars do
			local chassis = car.PrimaryPart
			if chassis and (chassis.Position - cf.Position).Magnitude < 14 then
				taken = true
				break
			end
		end
		if not taken then
			return cf
		end
	end
	return track.Spawns[1] + Vector3.new(0, 8, 0)
end

local function removeCar(player)
	local car = cars[player]
	cars[player] = nil
	if car then
		car:Destroy()
	end
end

local function spawnCar(player, character)
	removeCar(player)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not (humanoid and root) or character.Parent == nil then
		return
	end
	local mods, carId = Progress.Mods(player)
	local car = CarBuilder.Build(carId, mods)
	car.Name = "Car_" .. player.UserId
	car:SetAttribute("Owner", player.UserId)
	local spot = freeSpawn()
	car:SetAttribute("Home", spot)
	car:PivotTo(spot)
	local chassis = car.PrimaryPart
	chassis.Anchored = true
	car.Parent = carsFolder
	cars[player] = car

	local hiding = hideDriver(character)
	car.Destroying:Connect(function()
		hiding:Disconnect()
	end)
	local seat = car:WaitForChild("DriverSeat")
	root.CFrame = seat.CFrame + Vector3.new(0, 1.5, 0)
	for _ = 1, 30 do
		if seat.Occupant == humanoid then
			break
		end
		seat:Sit(humanoid)
		task.wait(0.1)
	end
	if car.Parent == nil then
		return
	end
	chassis.Anchored = false
	pcall(chassis.SetNetworkOwner, chassis, player)

	-- keep them in: if they ever leave the seat, sit them back down
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if seat.Occupant == nil then
			task.wait(0.3)
			if car.Parent and humanoid.Parent and humanoid.Health > 0 and seat.Occupant == nil then
				seat:Sit(humanoid)
				pcall(chassis.SetNetworkOwner, chassis, player)
			end
		end
	end)
end

Players.PlayerAdded:Connect(function(player)
	Progress.Load(player)
	player.CharacterAdded:Connect(function(character)
		spawnCar(player, character)
	end)
	if player.Character then
		task.spawn(spawnCar, player, player.Character)
	end
end)
for _, player in Players:GetPlayers() do
	task.spawn(function()
		Progress.Load(player)
		player.CharacterAdded:Connect(function(character)
			spawnCar(player, character)
		end)
		if player.Character then
			spawnCar(player, player.Character)
		end
	end)
end
Players.PlayerRemoving:Connect(removeCar)

-- steering angle and brake lights, shared so other screens can draw them
remotes.CarState.OnServerEvent:Connect(function(player, steer, braking)
	local car = cars[player]
	if not car or type(steer) ~= "number" or steer ~= steer then
		return
	end
	car:SetAttribute("Steer", math.clamp(steer, -1.2, 1.2))
	car:SetAttribute("Brake", braking == true)
end)

-- a fresh car on the grid (used after mods change, and by anything stuck for good)
local lastReset = {}
remotes.ResetCar.OnServerEvent:Connect(function(player)
	if os.clock() - (lastReset[player] or 0) < 3 or not player.Character then
		return
	end
	lastReset[player] = os.clock()
	spawnCar(player, player.Character)
end)

-- cash for driving
local carry = {}
task.spawn(function()
	while true do
		task.wait(1)
		for player, car in cars do
			local chassis = car.PrimaryPart
			if chassis and car.Parent and not chassis.Anchored then
				local v = chassis.AssemblyLinearVelocity
				local kmh = Vector3.new(v.X, 0, v.Z).Magnitude * CarConfig.KmhPerStud
				local rate = kmh <= Economy.MaxKmh * 1.25 and Economy.PerSecond(kmh) or 0
				carry[player] = (carry[player] or 0) + rate
				local whole = math.floor(carry[player])
				if whole > 0 then
					carry[player] -= whole
					Progress.AddCash(player, whole)
				end
				player:SetAttribute("EarnRate", math.floor(rate + 0.5))
				local data = Progress.Get(player)
				if data then
					data.Stats.Distance += kmh / 3.6 / 0.28 -- (studs this second)
					data.Stats.TopKmh = math.max(data.Stats.TopKmh, math.floor(kmh))
				end
			else
				player:SetAttribute("EarnRate", 0)
			end
		end
	end
end)
