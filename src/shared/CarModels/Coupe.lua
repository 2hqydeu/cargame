-- The coupe's meshes (CarArt/build_coupe.py), in car space like StarterCar: the origin on
-- the ground midway between the axles, -Z forward, +X the car's right. It runs on the
-- starter car's frame (same wheels, wheelbase and collision boxes), so its wheel meshes
-- come from the starter car's pack (WheelPackId) and its rim styles from the rim pack.
-- The user wants the shape redone completely later: this is the first pass.

return {
	MeshAssetId = 129337285825865, -- the body (a Model asset)
	WheelPackId = 132611236173633, -- the starter car's pack, for Wheel_Tire, Wheel_Rim, Wheel_RimBack
	MeshRotation = { 0, 180, 0 }, -- (the upload comes in turned round)

	Colors = {
		Glass = { 20, 22, 30 },
		Trim = { 34, 34, 38 },
		Headlight = { 246, 244, 232 },
		Taillight = { 206, 34, 40 },
		Indicator = { 255, 160, 40 },
		Fog = { 255, 214, 90 },
		Chrome = { 196, 200, 208 },
		Well = { 16, 16, 18 },
		Tire = { 30, 30, 33 },
		RimBack = { 58, 60, 66 },
		-- Paint and Rim come from the car's mods
	},

	Body = {
		{ Name = "Coupe_Paint", Color = "Paint", Center = { 0, 2.845, 0.03 }, Size = { 7.56, 4.41, 17.74 } },
		{ Name = "Coupe_Glass", Color = "Glass", Center = { 0, 3.875, 0.55 }, Size = { 6.52, 2.025, 9.0 }, Reflectance = 0.03 },
		{ Name = "Coupe_Trim", Color = "Trim", Center = { 0, 2.762, 0.05 }, Size = { 7.4, 4.245, 18.0 } },
		{ Name = "Coupe_Well", Color = "Well", Center = { 0, 1.582, -0.15 }, Size = { 7.34, 1.884, 13.148 } },
		{ Name = "Coupe_Chrome", Color = "Chrome", Center = { 0, 1.483, 0.16 }, Size = { 5.895, 1.59, 17.92 }, Reflectance = 0.25 },
		{ Name = "Coupe_Headlight", Color = "Headlight", Center = { 0, 1.93, -8.785 }, Size = { 5.799, 0.599, 0.05 }, Material = "Neon" },
		{ Name = "Coupe_Fog", Color = "Fog", Center = { 0, 1.08, -8.835 }, Size = { 5.24, 0.2, 0.07 }, Material = "Neon" },
		{ Name = "Coupe_Indicator", Color = "Indicator", Center = { 0, 1.9, 0.01 }, Size = { 6.64, 1.32, 17.74 } },
		{ Name = "Coupe_Taillight", Color = "Taillight", Center = { 0, 2.52, 8.77 }, Size = { 6.64, 0.44, 0.18 }, Role = "Taillight" },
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

	RimPackId = 77180837520261,
	RimStyles = {
		FiveSpoke = { Name = "Rim_FiveSpoke", Color = "Rim", Center = { 3.345, 1.15, -5.4 }, Size = { 0.15, 1.52, 1.52 } },
		Mesh = { Name = "Rim_Mesh", Color = "Rim", Center = { 3.345, 1.15, -5.4 }, Size = { 0.13, 1.52, 1.52 } },
		DeepDish = { Name = "Rim_DeepDish", Color = "Rim", Center = { 3.28, 1.15, -5.4 }, Size = { 0.28, 1.54, 1.54 } },
		Turbine = { Name = "Rim_Turbine", Color = "Rim", Center = { 3.304, 1.15, -5.4 }, Size = { 0.273, 1.52, 1.52 } },
	},

	-- Used while the meshes aren't loaded (or never uploaded): plain blocks.
	Blocks = {
		{ Color = "Paint", Center = { 0, 1.9, 0 }, Size = { 7.1, 2.4, 17.4 } },
		{ Color = "Paint", Center = { 0, 4.0, -0.3 }, Size = { 5.2, 2.0, 6.8 } },
		{ Color = "Glass", Center = { 0, 3.85, -0.3 }, Size = { 5.3, 1.3, 5.8 } },
		{ Color = "Headlight", Center = { -2.2, 1.93, -8.8 }, Size = { 1.2, 0.5, 0.1 }, Material = "Neon" },
		{ Color = "Headlight", Center = { 2.2, 1.93, -8.8 }, Size = { 1.2, 0.5, 0.1 }, Material = "Neon" },
		{ Color = "Taillight", Center = { 0, 2.52, 8.8 }, Size = { 6.4, 0.44, 0.1 }, Role = "Taillight" },
	},
}
