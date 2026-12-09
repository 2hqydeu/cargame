-- The starter car's meshes: the coupe (CarArt/build_coupe.py), in car space: the origin
-- on the ground midway between the axles, -Z forward, +X the car's right. Its wheel
-- meshes come from the first starter car's pack (WheelPackId: that car's body is gone,
-- its wheel stays) and its rim styles from the rim pack.
-- History (2026-12-09): the first pass (129337285825865) "looks legit identical to the
-- already existing car"; the second (88594254014233), curved with flares, became the
-- starter, but its wheels sat "really set inwards" under "a lot of fender sticking out";
-- this third pack slims the body so stock wheels sit nearly flush (the Wheel Offset mod
-- pushes them out further).

return {
	MeshAssetId = 89586260839121, -- the body (a Model asset)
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
		{ Name = "Coupe_Paint", Color = "Paint", Center = { 0, 2.845, 0.02 }, Size = { 7.945, 4.57, 18.0 } },
		{ Name = "Coupe_Glass", Color = "Glass", Center = { 0, 3.954, 0.675 }, Size = { 6.476, 2.251, 9.35 }, Reflectance = 0.05 },
		{ Name = "Coupe_Trim", Color = "Trim", Center = { 0, 2.649, 0.035 }, Size = { 7.856, 4.277, 18.15 } },
		{ Name = "Coupe_Well", Color = "Well", Center = { 0, 1.607, -0.15 }, Size = { 7.115, 2.026, 13.34 } },
		{ Name = "Coupe_Chrome", Color = "Chrome", Center = { 0, 1.386, 0.103 }, Size = { 5.7, 1.511, 18.134 }, Reflectance = 0.25 },
		{ Name = "Coupe_Headlight", Color = "Headlight", Center = { 0, 1.862, -8.876 }, Size = { 5.6, 0.483, 0.204 }, Material = "Neon" },
		{ Name = "Coupe_Fog", Color = "Fog", Center = { 0, 0.98, -9.0 }, Size = { 4.9, 0.16, 0.08 }, Material = "Neon" },
		{ Name = "Coupe_Indicator", Color = "Indicator", Center = { 0, 1.773, 0.105 }, Size = { 6.054, 0.995, 18.01 } },
		{ Name = "Coupe_Taillight", Color = "Taillight", Center = { 0, 2.385, 8.844 }, Size = { 6.211, 0.47, 0.512 }, Role = "Taillight" },
	},

	-- Where the underglow's LED strips go (CarBuilder): under the sills between the wheels
	-- and behind the front lip and the rear diffuser, just under the body.
	Underglow = { Height = 0.5, SideX = 3.1, SideLength = 7.2, FrontZ = -8.05, RearZ = 8.15, EndWidth = 4.6 },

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
