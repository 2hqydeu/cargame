-- The starter car's meshes (CarArt/build_starter_car.py), in car space: the origin is on
-- the ground midway between the axles, -Z is forward, +X is the car's right. Centers and
-- sizes come from Blender ((x, y, z) there is (x, z, -y) here). One wheel is exported,
-- the front right; CarBuilder copies it to all four, turned round for the left side.

return {
	MeshAssetId = 132611236173633, -- the uploaded FBX (a Model asset); without it the car is built from blocks
	MeshRotation = { 0, 180, 0 }, -- (the upload comes in turned round)

	Colors = {
		Glass = { 20, 22, 30 },
		Trim = { 36, 36, 40 },
		Headlight = { 246, 244, 232 },
		Taillight = { 206, 34, 40 },
		Well = { 16, 16, 18 },
		Tire = { 30, 30, 33 },
		RimBack = { 58, 60, 66 },
		-- Paint and Rim come from the car's mods
	},

	Body = {
		{ Name = "Car_Paint", Color = "Paint", Center = { 0, 2.875, -0.025 }, Size = { 7.24, 4.25, 17.05 } },
		{ Name = "Car_Glass", Color = "Glass", Center = { 0, 3.773, 0.7 }, Size = { 6.28, 1.805, 7.4 }, Reflectance = 0.03 },
		{ Name = "Car_Trim", Color = "Trim", Center = { 0, 1.39, -0.02 }, Size = { 7.12, 1.18, 17.4 } },
		{ Name = "Car_Headlight", Color = "Headlight", Center = { 0, 1.93, -8.48 }, Size = { 6.04, 0.3, 0.36 }, Material = "Neon" },
		{ Name = "Car_Taillight", Color = "Taillight", Center = { 0, 2.21, 8.46 }, Size = { 6.1, 0.38, 0.32 }, Role = "Taillight" },
		{ Name = "Car_Well", Color = "Well", Center = { 0, 1.675, -0.15 }, Size = { 7.0, 1.85, 13.258 } },
	},

	Wheel = {
		Center = { 2.92, 1.15, -5.4 },
		Radius = 1.15,
		Parts = {
			{ Name = "Wheel_Tire", Color = "Tire", Center = { 2.92, 1.15, -5.4 }, Size = { 1.06, 2.3, 2.3 } },
			{ Name = "Wheel_Rim", Color = "Rim", Center = { 3.335, 1.15, -5.4 }, Size = { 0.15, 1.52, 1.52 } },
			{ Name = "Wheel_RimBack", Color = "RimBack", Center = { 2.905, 1.15, -5.4 }, Size = { 0.69, 1.5, 1.5 } },
		},
	},

	-- Rim styles (the Rims mod): each replaces Wheel_Rim. From CarArt/build_starter_car.py
	-- (build_rims, export_rims), uploaded as their own pack.
	RimPackId = 77180837520261,
	RimStyles = {
		FiveSpoke = { Name = "Rim_FiveSpoke", Color = "Rim", Center = { 3.345, 1.15, -5.4 }, Size = { 0.15, 1.52, 1.52 } },
		Mesh = { Name = "Rim_Mesh", Color = "Rim", Center = { 3.345, 1.15, -5.4 }, Size = { 0.13, 1.52, 1.52 } },
		DeepDish = { Name = "Rim_DeepDish", Color = "Rim", Center = { 3.28, 1.15, -5.4 }, Size = { 0.28, 1.54, 1.54 } },
		Turbine = { Name = "Rim_Turbine", Color = "Rim", Center = { 3.304, 1.15, -5.4 }, Size = { 0.273, 1.52, 1.52 } },
	},

	-- Used while the meshes aren't loaded (or never uploaded): plain blocks.
	Blocks = {
		{ Color = "Paint", Center = { 0, 1.95, 0 }, Size = { 7, 2.3, 17 } },
		{ Color = "Paint", Center = { 0, 4.0, 0.7 }, Size = { 5.4, 2.0, 7.4 } },
		{ Color = "Glass", Center = { 0, 3.85, 0.7 }, Size = { 5.5, 1.3, 6.4 } },
		{ Color = "Headlight", Center = { -2.5, 1.95, -8.52 }, Size = { 1.1, 0.3, 0.1 }, Material = "Neon" },
		{ Color = "Headlight", Center = { 2.5, 1.95, -8.52 }, Size = { 1.1, 0.3, 0.1 }, Material = "Neon" },
		{ Color = "Taillight", Center = { 0, 2.2, 8.52 }, Size = { 6, 0.35, 0.1 }, Role = "Taillight" },
	},
}
