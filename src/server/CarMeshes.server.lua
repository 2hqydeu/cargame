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

for _, module in CarModels:GetChildren() do
	local data = require(module)
	if data.MeshAssetId then
		local loaded
		for attempt = 1, 3 do
			local ok, result = pcall(InsertService.LoadAsset, InsertService, data.MeshAssetId)
			if ok then
				loaded = result
				break
			end
			warn(string.format("[CarMeshes] Loading %s failed (try %d): %s", module.Name, attempt, tostring(result)))
			task.wait(1)
		end
		if loaded then
			local meshes = Instance.new("Folder")
			meshes.Name = module.Name
			for _, part in loaded:GetDescendants() do
				if part:IsA("MeshPart") then
					part.Anchored = true
					part.CanCollide = false
					part.CanQuery = false
					part.CanTouch = false
					part.Parent = meshes
				end
			end
			meshes.Parent = folder
			loaded:Destroy()
		end
	end
end

-- (renamed when done, so CarService can wait for it either way)
folder.Name = "CarMeshes"
