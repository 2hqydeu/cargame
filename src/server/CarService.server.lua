-- Cars. The spawn menu builds your car (SpawnCar: in front of you, or where your old
-- one stood if you were driving it) and puts you in it; the EnterExit key gets you out
-- beside the driver's door and back in when you're near it. In a car you're hidden,
-- weightless and collide with nothing, and your screen runs the car's physics
-- (CarController). A car nobody's in is parked: your screen keeps it on its springs with
-- the brakes on until it stops, then the server holds it still (anchored) until you get
-- back in. Also pays cash for driving, once a second, more the faster you go.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarBuilder = require(Shared:WaitForChild("CarBuilder"))
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local Economy = require(Shared:WaitForChild("Economy"))
local Progress = require(script.Parent:WaitForChild("Progress"))
local Track = require(script.Parent:WaitForChild("Track"))
local Garage = require(script.Parent:WaitForChild("Garage"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")

-- (also set in the project file and the place; set here too in case the place wasn't
-- saved with it: characters are loaded by onPlayer, once the track exists)
Players.CharacterAutoLoads = false

local ENTER_RANGE = 16 -- studs from the car's middle to get in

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
local driving = {} -- player -> true while they sit in their car
local hiders = {} -- character -> DescendantAdded connection while hidden

-- Hiding a driver: invisible, weightless, colliding with nothing. What each part was is
-- kept in attributes, so getting out puts it all back.
local KEEP = { "Transparency", "Massless", "CollisionGroup", "CastShadow" }

local function hidePart(d)
	if d:IsA("BasePart") then
		if d:GetAttribute("Shown_Transparency") == nil then
			for _, prop in KEEP do
				d:SetAttribute("Shown_" .. prop, d[prop])
			end
		end
		d.Transparency = 1
		d.Massless = true
		d.CollisionGroup = "Drivers"
		d.CastShadow = false
	elseif d:IsA("Decal") then
		if d:GetAttribute("Shown_Transparency") == nil then
			d:SetAttribute("Shown_Transparency", d.Transparency)
		end
		d.Transparency = 1
	end
end

local function showPart(d)
	if d:IsA("BasePart") or d:IsA("Decal") then
		for _, prop in KEEP do
			local v = d:GetAttribute("Shown_" .. prop)
			if v ~= nil then
				d[prop] = v
				d:SetAttribute("Shown_" .. prop, nil)
			end
		end
	end
end

local function setHidden(character, on)
	if hiders[character] then
		hiders[character]:Disconnect()
		hiders[character] = nil
	end
	for _, d in character:GetDescendants() do
		if on then
			hidePart(d)
		else
			showPart(d)
		end
	end
	if on then
		hiders[character] = character.DescendantAdded:Connect(hidePart)
	end
end

local function partsOf(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return character, humanoid, root
end

local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Exclude
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function ignoreList(extra)
	local list = { carsFolder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	if extra then
		table.insert(list, extra)
	end
	return list
end

-- Is there room for something of this size here? (The track's ground and road boxes
-- don't count: everything stands on them.)
local function roomAt(cf, size, extra)
	overlapParams.FilterDescendantsInstances = { extra }
	for _, part in workspace:GetPartBoundsInBox(cf, size, overlapParams) do
		if part.Name ~= "Ground" and part.Name ~= "Road" and part.CanCollide then
			return false
		end
	end
	return true
end

local function groundBelow(p, extra)
	rayParams.FilterDescendantsInstances = ignoreList(extra)
	return workspace:Raycast(p + Vector3.new(0, 10, 0), Vector3.new(0, -60, 0), rayParams)
end

-- Where a new car goes: in front of you (or beside or behind you), on flat clear ground,
-- facing the way you face; else a free spot on the starting grid.
local function spawnSpot(player)
	local character, _, root = partsOf(player)
	if root then
		local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		look = look.Magnitude > 0.1 and look.Unit or Vector3.new(0, 0, -1)
		local side = look:Cross(Vector3.yAxis)
		for _, offset in { look * 15, side * 12, -side * 12, -look * 15 } do
			local hit = groundBelow(root.Position + offset, character)
			if hit and hit.Normal.Y > 0.95 then
				local cf = CFrame.lookAt(hit.Position, hit.Position + look)
				if roomAt(cf * CFrame.new(0, 3.4, 0), Vector3.new(8, 5, 18), character) then
					return cf + Vector3.new(0, 0.6, 0)
				end
			end
		end
	end
	for _, cf in track.Spawns do
		if roomAt(cf * CFrame.new(0, 3.4, 0), Vector3.new(8, 5, 18)) then
			return cf + Vector3.new(0, 0.6, 0)
		end
	end
	return track.Spawns[1] + Vector3.new(0, 8, 0)
end

-- Where you stand after getting out: by the driver's door, else the other door, the
-- front or the back; on the roof if all four are blocked.
local function exitSpot(car, character)
	local carCF = car:GetPivot()
	for _, offset in { Vector3.new(-6, 0, 0.5), Vector3.new(6, 0, 0.5), Vector3.new(0, 0, -12), Vector3.new(0, 0, 12) } do
		local p = carCF:PointToWorldSpace(offset)
		local hit = groundBelow(p, character)
		if hit then
			local at = hit.Position + Vector3.new(0, 3, 0)
			if roomAt(CFrame.new(at), Vector3.new(2, 4.5, 2), character) then
				return at
			end
		end
	end
	return carCF.Position + Vector3.new(0, 8, 0)
end

local function seat(player, car)
	local character, humanoid, root = partsOf(player)
	local s = car:FindFirstChild("DriverSeat")
	local chassis = car.PrimaryPart
	if not (humanoid and root and s and chassis) or humanoid.Health <= 0 then
		return false
	end
	root.CFrame = s.CFrame + Vector3.new(0, 1.5, 0)
	for _ = 1, 20 do
		if s.Occupant == humanoid then
			break
		end
		s:Sit(humanoid)
		task.wait(0.05)
	end
	if s.Occupant ~= humanoid or car.Parent == nil then
		return false
	end
	-- (hidden only once seated: a hidden body collides with nothing and would fall)
	setHidden(character, true)
	chassis.Anchored = false
	pcall(chassis.SetNetworkOwner, chassis, player)
	driving[player] = true
	car:SetAttribute("Driven", true)
	return true
end

local function unseat(player, car)
	driving[player] = nil
	car:SetAttribute("Driven", false)
	local character, humanoid, root = partsOf(player)
	local s = car:FindFirstChild("DriverSeat")
	local weld = s and s:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
	if humanoid then
		humanoid.Sit = false
	end
	if character and root then
		setHidden(character, false)
		local at = exitSpot(car, character)
		local look = car:GetPivot().LookVector * Vector3.new(1, 0, 1)
		local cf = CFrame.lookAt(at, at + (look.Magnitude > 0.1 and look.Unit or Vector3.new(0, 0, -1)))
		root.CFrame = cf
		root.AssemblyLinearVelocity = Vector3.zero
		-- the player's own screen moves them too: their character is theirs to simulate,
		-- and the server's move alone got lost (tested: they stood up inside the cabin
		-- and were pushed out onto the roof)
		remotes.EnterExit:FireClient(player, cf)
	end
end

local function removeCar(player)
	local car = cars[player]
	cars[player] = nil
	if car then
		if driving[player] then
			unseat(player, car)
		end
		car:Destroy()
	end
end

-- Builds a player's car and seats them. In place of the car they're driving if they
-- are; with `refresh` (after the garage changes it), in place of their car wherever it
-- is, seating them only if they were driving it.
local function spawnCar(player, carId, refresh)
	local data = Progress.WaitFor(player, 10) -- (a click while the save still loads waits for it)
	if not data then
		return false
	end
	if not (CarConfig.Cars[carId] and data.Cars[carId]) then
		carId = data.Selected
	end
	data.Selected = carId
	local old = cars[player]
	local wasDriving = driving[player] == true
	if refresh and not old then
		return false
	end
	local spot
	if old and (wasDriving or refresh) then
		-- swap in place, standing upright
		local pivot = old:GetPivot()
		local look = pivot.LookVector * Vector3.new(1, 0, 1)
		look = look.Magnitude > 0.1 and look.Unit or Vector3.new(0, 0, -1)
		spot = CFrame.lookAt(pivot.Position + Vector3.new(0, 1, 0), pivot.Position + Vector3.new(0, 1, 0) + look)
	end
	local headlights = old and old:GetAttribute("Headlights") -- (kept through a rebuild)
	removeCar(player)
	spot = spot or spawnSpot(player)
	local mods = data.Cars[carId] and data.Cars[carId].Mods or {}
	local car = CarBuilder.Build(carId, mods)
	car.Name = "Car_" .. player.UserId
	car:SetAttribute("Headlights", headlights)
	car:SetAttribute("Owner", player.UserId)
	car:SetAttribute("Home", spot)
	car:PivotTo(spot)
	car.PrimaryPart.Anchored = true
	car.Parent = carsFolder
	cars[player] = car
	if not refresh or wasDriving then
		seat(player, car)
	end
	return true
end

local lastSpawn, lastEnter, spawning = {}, {}, {}

remotes.SpawnCar.OnServerEvent:Connect(function(player, carId)
	-- one spawn at a time, and at most one a second (only spawns that happened count)
	if spawning[player] or os.clock() - (lastSpawn[player] or 0) < 1 or type(carId) ~= "string" then
		return
	end
	spawning[player] = true
	local ok, made = pcall(spawnCar, player, carId)
	spawning[player] = nil
	if ok and made then
		lastSpawn[player] = os.clock()
	elseif not ok then
		warn("[CarService] Spawning failed for", player.Name, made)
	end
end)

remotes.EnterExit.OnServerEvent:Connect(function(player)
	if os.clock() - (lastEnter[player] or 0) < 0.4 then
		return
	end
	lastEnter[player] = os.clock()
	local car = cars[player]
	if not car then
		return
	end
	if driving[player] then
		unseat(player, car)
	else
		local _, _, root = partsOf(player)
		if root and (root.Position - car:GetPivot().Position).Magnitude <= ENTER_RANGE then
			seat(player, car)
		end
	end
end)

-- The garage: "State" (what's owned and fitted) or "Fit" (buy if need be, then fit; the
-- car is rebuilt where it stands with its new parts). Returns the new state and a message.
local lastFit = {}
remotes.Garage.OnServerInvoke = function(player, action, categoryId, name, value)
	if action == "Fit" and type(categoryId) == "string" and type(name) == "string" then
		if os.clock() - (lastFit[player] or 0) < 0.3 then
			return Garage.State(player), "Slow down"
		end
		lastFit[player] = os.clock()
		local ok, message = Garage.Fit(player, categoryId, name, value)
		if ok and cars[player] then
			pcall(spawnCar, player, nil, true)
		end
		return Garage.State(player), message
	end
	return Garage.State(player), nil
end

-- Studio only: cash for testing the garage (set TestGiveCash on a Player, server side)
if RunService:IsStudio() then
	local function watch(player)
		player:GetAttributeChangedSignal("TestGiveCash"):Connect(function()
			local amount = player:GetAttribute("TestGiveCash")
			if type(amount) == "number" then
				Progress.AddCash(player, amount)
				player:SetAttribute("TestGiveCash", nil)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

-- Headlights: the car's Headlights attribute is nil (on at night only) until the driver
-- flips it with their key; CarVisuals draws it on every screen
remotes.Headlights.OnServerEvent:Connect(function(player)
	local car = cars[player]
	if not (car and driving[player]) then
		return
	end
	local set = car:GetAttribute("Headlights")
	local clock = game:GetService("Lighting").ClockTime
	local on = if set == nil then (clock < 6.3 or clock > 17.7) else set
	car:SetAttribute("Headlights", not on)
end)

-- Studio only: flip the drift kit on your car (the client retunes on the attribute)
remotes.StudioDrift.OnServerEvent:Connect(function(player)
	local car = cars[player]
	if RunService:IsStudio() and car then
		car:SetAttribute("Mod_DriftKit", not car:GetAttribute("Mod_DriftKit"))
	end
end)

-- steering, brake lights, revs and throttle, shared so other screens can draw and hear them
remotes.CarState.OnServerEvent:Connect(function(player, steer, braking, rpm, throttle)
	local car = cars[player]
	if not car or not driving[player] then
		return
	end
	if type(steer) == "number" and steer == steer then
		car:SetAttribute("Steer", math.clamp(steer, -1.2, 1.2))
	end
	car:SetAttribute("Brake", braking == true)
	if type(rpm) == "number" and rpm == rpm then
		car:SetAttribute("Rpm", math.clamp(rpm, 0, 12000))
	end
	if type(throttle) == "number" and throttle == throttle then
		car:SetAttribute("Throttle", math.clamp(throttle, 0, 1))
	end
end)

local function onCharacter(player, character)
	driving[player] = nil -- (a new character is on foot; the car waits where it was)
	local car = cars[player]
	if car then
		car:SetAttribute("Driven", false)
	end
	character.Destroying:Connect(function()
		if hiders[character] then
			hiders[character]:Disconnect()
			hiders[character] = nil
		end
	end)
	-- keep drivers in: if they leave the seat any other way, sit them back down
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid then
		humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
			local c = cars[player]
			if humanoid.SeatPart == nil and driving[player] and c and c.Parent then
				task.wait(0.3)
				local s = c:FindFirstChild("DriverSeat")
				if driving[player] and s and s.Occupant == nil and humanoid.Health > 0 then
					s:Sit(humanoid)
				end
			end
		end)
		-- (Players.CharacterAutoLoads is off, so respawning after a death is ours)
		humanoid.Died:Connect(function()
			task.wait(Players.RespawnTime)
			if player.Parent and player.Character == character then
				player:LoadCharacter()
			end
		end)
	end
end

local function onPlayer(player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	-- Characters only load once the track (and its paddock spawn) exists: with
	-- CharacterAutoLoads on, the first player appeared before it, at the map's middle,
	-- on the bridge. (Anyone who did appear early is reloaded onto the paddock.)
	task.spawn(player.LoadCharacter, player)
	Progress.Load(player)
end
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
Players.PlayerRemoving:Connect(function(player)
	removeCar(player)
	driving[player] = nil
	lastSpawn[player], lastEnter[player], spawning[player], lastFit[player] = nil, nil, nil, nil
end)

-- parking: a car nobody's in is held still once it has stopped
local still = {}
task.spawn(function()
	while true do
		task.wait(0.25)
		for player, car in cars do
			local chassis = car.PrimaryPart
			if chassis and not driving[player] and not chassis.Anchored then
				if chassis.AssemblyLinearVelocity.Magnitude < 0.8 and chassis.AssemblyAngularVelocity.Magnitude < 0.5 then
					still[car] = (still[car] or 0) + 0.25
				else
					still[car] = 0
				end
				if still[car] >= 1.5 then
					chassis.Anchored = true
					still[car] = nil
				end
			end
		end
	end
end)

-- cash for driving
local carry = {}
task.spawn(function()
	while true do
		task.wait(1)
		for _, player in Players:GetPlayers() do
			local car = cars[player]
			local chassis = car and car.PrimaryPart
			if chassis and driving[player] and not chassis.Anchored then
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
			elseif player:GetAttribute("EarnRate") ~= 0 then
				player:SetAttribute("EarnRate", 0)
			end
		end
	end
end)
