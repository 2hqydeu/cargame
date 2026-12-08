-- The test track. Its art is one uploaded mesh pack (TrackArt/track_build.py: a mesh
-- per color, placed by Layout.Meshes); what you drive on and bump into is invisible
-- boxes from Layout.Boxes, so a car never catches on a detail. Without the pack the
-- boxes are shown instead, in plain colors, so the track always drives.
--
-- Layout.lua is written by TrackArt/track_build.py: don't edit it by hand.

local InsertService = game:GetService("InsertService")

local Layout = require(script:WaitForChild("Layout"))

local Track = {}

local FALLBACK = { -- what the boxes look like when there's no art
	Road = { Color3.fromRGB(78, 80, 86), Enum.Material.SmoothPlastic },
	Ground = { Color3.fromRGB(104, 168, 76), Enum.Material.SmoothPlastic },
	Wall = { Color3.fromRGB(196, 198, 202), Enum.Material.SmoothPlastic },
	Prop = { Color3.fromRGB(110, 84, 60), Enum.Material.SmoothPlastic },
}

local function loadArt(parent)
	if not Layout.Pack then
		return false
	end
	local loaded
	for attempt = 1, 3 do
		local ok, result = pcall(InsertService.LoadAsset, InsertService, Layout.Pack)
		if ok then
			loaded = result
			break
		end
		warn(string.format("[Track] Loading the art failed (try %d): %s", attempt, tostring(result)))
		task.wait(1)
	end
	if not loaded then
		return false
	end
	local turn = CFrame.fromOrientation(math.rad(Layout.MeshRotation[1]), math.rad(Layout.MeshRotation[2]), math.rad(Layout.MeshRotation[3]))
	local byName = {}
	for _, d in loaded:GetDescendants() do
		if d:IsA("MeshPart") then
			byName[d.Name] = d
		end
	end
	for _, info in Layout.Meshes do
		local part = byName[info.Name]
		if part then
			local c = Layout.Colors[info.Color]
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Size = Vector3.new(info.Size[1], info.Size[2], info.Size[3])
			part.CFrame = CFrame.new(info.Center[1], info.Center[2], info.Center[3]) * turn
			part.Color = Color3.fromRGB(c[1], c[2], c[3])
			part.Material = Enum.Material[info.Material or "SmoothPlastic"]
			part.Reflectance = info.Reflectance or 0
			part.CastShadow = info.Shadow ~= false
			part.Parent = parent
		end
	end
	loaded:Destroy()
	return true
end

-- Builds the track in workspace.Track. Returns { Spawns = { CFrame, ... } } (the grid,
-- front first; each CFrame is where a car's ground point goes, facing down the track).
function Track.Build()
	local old = workspace:FindFirstChild("Track")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Track"
	local art = Instance.new("Folder")
	art.Name = "Art"
	art.Parent = folder
	local collision = Instance.new("Folder")
	collision.Name = "Collision"
	collision.Parent = folder
	folder.Parent = workspace

	local hasArt = loadArt(art)
	for i, b in Layout.Boxes do
		local kind = b[10] or "Road"
		local p = Instance.new("Part")
		p.Name = kind
		p.Anchored = true
		p.CanTouch = false
		p.CastShadow = false
		p.Size = Vector3.new(b[4], b[5], b[6])
		p.CFrame = CFrame.new(b[1], b[2], b[3]) * CFrame.fromEulerAnglesYXZ(math.rad(b[7]), math.rad(b[8]), math.rad(b[9]))
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		local look = FALLBACK[kind] or FALLBACK.Prop
		p.Material = look[2]
		p.Color = look[1]
		p.Transparency = hasArt and 1 or 0
		if kind == "Road" or kind == "Ground" then
			p.CustomPhysicalProperties = PhysicalProperties.new(1, 0.6, 0, 1, 1)
		else
			p.CustomPhysicalProperties = PhysicalProperties.new(1, 0.15, 0.1, 1, 1) -- walls: slide along them
		end
		p.Parent = collision
		if i % 300 == 0 then
			task.wait()
		end
	end

	local spawns = {}
	for _, s in Layout.Spawns do
		table.insert(spawns, CFrame.new(s[1], s[2], s[3]) * CFrame.Angles(0, math.rad(s[4]), 0))
	end
	if #spawns == 0 then
		spawns = { CFrame.new(0, 2, 0) }
	end

	-- players appear on the paddock pad (Layout.Lobby), on foot
	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Name = "TrackSpawn"
	spawnPad.Anchored = true
	spawnPad.CanCollide = false
	spawnPad.CanQuery = false
	spawnPad.Transparency = 1
	spawnPad.Size = Vector3.new(6, 1, 6)
	local lobby = Layout.Lobby
	spawnPad.CFrame = lobby and CFrame.new(lobby[1], lobby[2] + 3, lobby[3]) * CFrame.Angles(0, math.rad(lobby[4] or 0), 0)
		or spawns[1] * CFrame.new(-26, 6, 0)
	spawnPad.Neutral = true
	spawnPad.Duration = 0
	local decal = spawnPad:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	spawnPad.Parent = folder

	return { Spawns = spawns }
end

return Track
