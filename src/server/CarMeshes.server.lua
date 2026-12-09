-- Loads each car's uploaded meshes (Shared/CarModels/*.lua with a MeshAssetId) into
-- ReplicatedStorage.CarMeshes.<Model> for CarBuilder to copy. A car whose meshes don't
-- load is built from blocks instead. LoadAsset needs the place to belong to the same
-- creator as the asset, so this only works once the place is published.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarModels = Shared:WaitForChild("CarModels")

local folder = Instance.new("Folder")
folder.Name = "CarMeshesLoading"
folder.Parent = ReplicatedStorage

-- each car's own pack, the pack its wheels come from (if another car's) and its rim
-- styles' pack go in one folder per car
for _, module in CarModels:GetChildren() do
	local data = require(module)
	local meshes = Instance.new("Folder")
	meshes.Name = module.Name
	local ids = {}
	for _, key in { "MeshAssetId", "WheelPackId", "RimPackId", "KitPackId" } do
		if data[key] then
			table.insert(ids, data[key])
		end
	end
	for _, id in ids do
		local loaded
		for attempt = 1, 3 do
			local ok, result = pcall(InsertService.LoadAsset, InsertService, id)
			if ok then
				loaded = result
				break
			end
			warn(string.format("[CarMeshes] Loading %s (%d) failed (try %d): %s", module.Name, id, attempt, tostring(result)))
			task.wait(1)
		end
		if loaded then
			for _, part in loaded:GetDescendants() do
				if part:IsA("MeshPart") then
					part.Anchored = true
					part.CanCollide = false
					part.CanQuery = false
					part.CanTouch = false
					part.Parent = meshes
				end
			end
			loaded:Destroy()
		end
	end
	if #meshes:GetChildren() > 0 then
		meshes.Parent = folder
	end
end

-- (renamed when done, so CarService can wait for it either way)
folder.Name = "CarMeshes"
