-- Builds a car model: an invisible collision chassis (the physics body), the driver's
-- seat, the body meshes welded on, and four wheel hubs on Motor6Ds that every client
-- moves for suspension, steering, spin and camber (CarVisuals). The wheels never touch
-- anything: raycasts do the suspension (CarPhysics).
--
-- Meshes come from ReplicatedStorage.CarMeshes.<Model> (CarMeshes.server.lua loads
-- them); without them the car is plain blocks, so it always drives.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarConfig = require(Shared:WaitForChild("CarConfig"))
local CarModels = Shared:WaitForChild("CarModels")

local CarBuilder = {}

CarBuilder.WheelNames = { "FL", "FR", "RL", "RR" }

local function v3(t)
	return Vector3.new(t[1], t[2], t[3])
end

local function color(manifest, tune, key)
	if key == "Paint" then
		return tune.Paint
	elseif key == "Rim" then
		return tune.RimColor
	elseif key == "Headlight" and typeof(tune.HeadlightColor) == "Color3" then
		return tune.HeadlightColor
	end
	local c = manifest.Colors[key] or { 255, 0, 255 }
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function dress(part, castShadow)
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = castShadow ~= false
	part.CollisionGroup = "Cars"
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local function weld(a, b)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
	return w
end

local function meshFolder(modelName)
	local all = ReplicatedStorage:FindFirstChild("CarMeshes")
	return all and all:FindFirstChild(modelName)
end

-- One visual piece: a copy of the uploaded mesh, or a block when there's none.
local function piece(source, info, manifest, tune, cframe, scale)
	local part
	if source then
		part = source:Clone()
		part.Size = v3(info.Size) * scale
	else
		part = Instance.new("Part")
		part.Size = v3(info.Size) * scale
	end
	dress(part)
	part.Name = info.Name or (info.Color .. "Block")
	part.Color = color(manifest, tune, info.Color)
	part.Material = Enum.Material[info.Material or "SmoothPlastic"]
	part.Reflectance = info.Reflectance or 0
	-- the paint's and the rims' finish: matte to chrome
	local finishName = info.Color == "Paint" and tune.PaintFinish or info.Color == "Rim" and tune.RimFinish
	if finishName then
		local finish = CarConfig.Finishes[finishName] or CarConfig.Finishes.Stock
		part.Material = Enum.Material[finish.Material]
		part.Reflectance = finish.Reflectance
	end
	part.CFrame = cframe
	if info.Role then
		part:SetAttribute("Role", info.Role)
	elseif info.Color == "Headlight" then
		part:SetAttribute("Role", "Headlight") -- (CarVisuals switches it off with the key)
	end
	return part
end

-- carId: a key of CarConfig.Cars. mods: the car's mods (save table or attributes).
-- The model is built at the origin; PivotTo it where it should stand (its pivot is the
-- ground between the axles).
function CarBuilder.Build(carId, mods)
	local base = CarConfig.Cars[carId] or CarConfig.Cars.Starter
	carId = CarConfig.Cars[carId] and carId or "Starter"
	local tune = CarConfig.Tuned(carId, mods)
	local manifest = require(CarModels:WaitForChild(base.Model))
	local meshes = meshFolder(base.Model)
	local turn = CFrame.fromOrientation(
		math.rad(manifest.MeshRotation[1]),
		math.rad(manifest.MeshRotation[2]),
		math.rad(manifest.MeshRotation[3])
	)

	local model = Instance.new("Model")
	model:SetAttribute("CarId", carId)
	CarConfig.SetModAttributes(model, mods or {})

	-- the physics body
	local c = base.Chassis
	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = v3(c.Main.Size)
	chassis.CFrame = CFrame.new(v3(c.Main.Center))
	chassis.Transparency = 1
	chassis.CanTouch = false
	chassis.CollisionGroup = "Cars"
	chassis.CustomPhysicalProperties = PhysicalProperties.new(1, 0.25, 0, 1, 1)
	chassis.RootPriority = 10
	chassis.CastShadow = false
	chassis.PivotOffset = chassis.CFrame:Inverse() -- pivot = car-space origin
	chassis.Parent = model
	model.PrimaryPart = chassis

	local cabin = Instance.new("Part")
	cabin.Name = "Cabin"
	cabin.Size = v3(c.Cabin.Size)
	cabin.CFrame = CFrame.new(v3(c.Cabin.Center))
	cabin.Transparency = 1
	cabin.Massless = true
	cabin.CanTouch = false
	cabin.CollisionGroup = "Cars"
	cabin.CustomPhysicalProperties = PhysicalProperties.new(1, 0.25, 0, 1, 1)
	cabin.CastShadow = false
	cabin.Parent = model
	weld(chassis, cabin)

	local seat = Instance.new("Seat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2, 1, 2)
	seat.CFrame = CFrame.new(v3(c.Seat))
	seat.Transparency = 1
	seat.CanCollide = false
	seat.CanTouch = false
	seat.CanQuery = false
	seat.Massless = true
	seat.CollisionGroup = "Cars"
	seat.Parent = model
	weld(chassis, seat)

	-- the body
	local body = Instance.new("Model")
	body.Name = "Body"
	body.Parent = model
	if meshes then
		for _, info in manifest.Body do
			local source = meshes:FindFirstChild(info.Name)
			if source then
				local p = piece(source, info, manifest, tune, CFrame.new(v3(info.Center)) * turn, 1)
				p.Parent = body
				weld(chassis, p)
			end
		end
	else
		for _, info in manifest.Blocks do
			local p = piece(nil, info, manifest, tune, CFrame.new(v3(info.Center)), 1)
			p.Parent = body
			weld(chassis, p)
		end
	end

	-- Body kit parts (the kit mods): the pieces of the option fitted in each, from the car's
	-- kit pack (manifest.Kits; the "Stock" options have none). Paint pieces take the paint.
	if meshes and manifest.Kits then
		for _, modName in CarConfig.KitMods do
			local options = manifest.Kits[modName]
			for _, info in options and options[tune.Kit[modName]] or {} do
				local source = meshes:FindFirstChild(info.Name)
				if source then
					local p = piece(source, info, manifest, tune, CFrame.new(v3(info.Center)) * turn, 1)
					p.Parent = body
					weld(chassis, p)
				end
			end
		end
	end

	-- Headlight beams: off until CarVisuals turns them on (at night, while someone drives),
	-- in the headlights' color (a mod), tipped a little down at the road.
	local beams = Instance.new("Part")
	dress(beams, false)
	beams.Name = "HeadlightBeams"
	beams.Transparency = 1
	beams.Size = Vector3.new(5, 0.3, 0.2)
	local beamAt = manifest.Beams or { Height = 1.93, Z = -8.8 } -- (the car's own lamps, or the first car's)
	beams.CFrame = CFrame.new(0, beamAt.Height, beamAt.Z) * CFrame.Angles(math.rad(-7), 0, 0)
	local beam = Instance.new("SpotLight")
	beam.Face = Enum.NormalId.Front
	beam.Color = color(manifest, tune, "Headlight")
	beam.Brightness = 4
	beam.Range = 60
	beam.Angle = 75
	beam.Shadows = true
	beam.Enabled = false
	beam.Parent = beams
	beams.Parent = body
	weld(chassis, beams)

	-- Underglow (a mod): skinny LED strip lights along the bottom edge of the sills
	-- (between the wheels) and under both bumpers, each shining down on the road; how
	-- bright is the UnderglowStrength mod. History: one flat glowing slab ("looks like a
	-- flat rectangle"); thick strips that ran through the tires and wheel wells; hidden
	-- strips with point lights just under the floor, which lit the whole underside white
	-- ("youve made the entire underside of the car under glow"). The user wants "skinny
	-- strips, like led strip lights youd put in a bedroom".
	-- The light: a point light just outside and below each strip, with shadows, so the
	-- car's own body keeps it off the car and it pools on the road (tested at night on
	-- 2026-12-08: downward surface and spot lights this close to the road lit nothing at
	-- all, and point lights without shadows lit the whole car white, roof included).
	if typeof(tune.Underglow) == "Color3" then
		local c = tune.Underglow
		local strength = tune.UnderglowStrength or 0.7
		local strips = Instance.new("Model")
		strips.Name = "Underglow"
		strips.Parent = body
		local function strip(size, pos, out)
			local s = Instance.new("Part")
			dress(s, false)
			s.Name = "Strip"
			s.Size = size
			s.CFrame = CFrame.new(pos)
			s.Material = Enum.Material.Neon
			s.Color = c
			s.Transparency = (1 - strength) * 0.5 -- (a dimmer strip glows less)
			s.Parent = strips
			weld(chassis, s)
			local at = Instance.new("Attachment")
			at.Position = out * 0.6 + Vector3.new(0, -0.15, 0)
			at.Parent = s
			local light = Instance.new("PointLight")
			light.Color = c
			light.Brightness = 0.8 + 3 * strength -- (past about 4 a white car blew out to glare)
			light.Range = 6 + 5 * strength
			light.Shadows = true
			light.Parent = at
		end
		-- where the strips go: the car's own (manifest.Underglow) or the first car's
		local at = manifest.Underglow or { Height = 0.72, SideX = 3.45, SideLength = 7.6, FrontZ = -8.3, RearZ = 8.3, EndWidth = 5.2 }
		local y = at.Height
		strip(Vector3.new(0.05, 0.05, at.SideLength), Vector3.new(-at.SideX, y, 0), Vector3.new(-1, 0, 0))
		strip(Vector3.new(0.05, 0.05, at.SideLength), Vector3.new(at.SideX, y, 0), Vector3.new(1, 0, 0))
		strip(Vector3.new(at.EndWidth, 0.05, 0.05), Vector3.new(0, y, at.FrontZ), Vector3.new(0, 0, -1))
		strip(Vector3.new(at.EndWidth, 0.05, 0.05), Vector3.new(0, y, at.RearZ), Vector3.new(0, 0, 1))
	end

	-- the wheels: a hub on a Motor6D at the top of each spring, the tire and rim welded to it
	local w = base.Wheels
	local scale = tune.Wheels.Radius / w.Radius
	local wheelCenter = v3(manifest.Wheel.Center)
	for _, name in CarBuilder.WheelNames do
		local front = string.sub(name, 1, 1) == "F"
		local side = string.sub(name, 2, 2) == "R" and 1 or -1
		-- (the Wheel Offset mod draws the wheels further out; the physics keeps w.Track)
		local mount = Vector3.new(side * (w.Track + (tune.WheelOffset or 0)), tune.Suspension.MountY, front and w.Front or w.Rear)
		local hub = Instance.new("Part")
		dress(hub, false)
		hub.Name = "Wheel" .. name
		hub.Size = Vector3.new(0.2, 0.2, 0.2)
		hub.Transparency = 1
		hub.CFrame = CFrame.new(mount)
		hub:SetAttribute("Side", side)
		hub:SetAttribute("Front", front)
		hub.Parent = model
		local motor = Instance.new("Motor6D")
		motor.Name = "Spring"
		motor.Part0 = chassis
		motor.Part1 = hub
		motor.C0 = chassis.CFrame:Inverse() * CFrame.new(mount)
		motor.C1 = CFrame.new()
		motor.Parent = hub
		-- The hub is the wheel's center: the meshes sit round it, and CarVisuals sets
		-- Spring.Transform to drop it down the spring, steer it, tilt it and spin it.
		local flip = side < 0 and CFrame.Angles(0, math.pi, 0) or CFrame.new()
		for _, info in manifest.Wheel.Parts do
			-- a rim style (the Rims mod) swaps the stock rim, if its mesh has loaded
			local style = manifest.RimStyles and manifest.RimStyles[tune.Rims]
			if info.Name == "Wheel_Rim" and style and meshes and meshes:FindFirstChild(style.Name) then
				info = style
			end
			local offset = (v3(info.Center) - wheelCenter) * scale
			local source = meshes and meshes:FindFirstChild(info.Name)
			local p
			if source then
				p = piece(source, info, manifest, tune, CFrame.new(mount) * flip * CFrame.new(offset) * turn, scale)
			elseif info.Name == "Wheel_Tire" or info.Name == "Wheel_Rim" then
				p = Instance.new("Part")
				p.Shape = Enum.PartType.Cylinder
				local tire = info.Name == "Wheel_Tire"
				local r = tune.Wheels.Radius * (tire and 1 or 0.62)
				p.Size = Vector3.new(tire and 1.0 or 1.04, r * 2, r * 2)
				dress(p)
				p.Name = info.Name
				p.Color = color(manifest, tune, info.Color)
				p.Material = Enum.Material.SmoothPlastic
				p.CFrame = CFrame.new(mount)
			end
			if p then
				p.Parent = hub
				weld(hub, p)
			end
		end
	end

	model.WorldPivot = CFrame.new()
	return model, tune
end

return CarBuilder
