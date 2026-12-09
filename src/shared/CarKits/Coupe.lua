-- The coupe's body kit pieces (written by CarArt/build_coupe_kit.py: don't edit by hand).
-- Kit mod -> option -> pieces (like the car manifest's Body), in car space.
return {
	KitFront = {
		Lip = {
			{ Name = "Kit_KitFront_Lip_Trim", Color = "Trim", Center = { 0.000, 0.405, -8.395 }, Size = { 6.240, 0.090, 1.170 } },
		},
		Splitter = {
			{ Name = "Kit_KitFront_Splitter_Trim", Color = "Trim", Center = { 0.000, 0.435, -8.645 }, Size = { 6.600, 0.230, 1.170 } },
		},
		Canards = {
			{ Name = "Kit_KitFront_Canards_Trim", Color = "Trim", Center = { 0.000, 0.839, -8.645 }, Size = { 6.821, 1.038, 1.170 } },
		},
	},
	KitSides = {
		Skirts = {
			{ Name = "Kit_KitSides_Skirts_Paint", Color = "Paint", Center = { 0.000, 0.480, -0.150 }, Size = { 6.605, 0.320, 7.400 } },
		},
		Aero = {
			{ Name = "Kit_KitSides_Aero_Paint", Color = "Paint", Center = { 0.000, 0.480, -0.150 }, Size = { 6.605, 0.320, 7.400 } },
			{ Name = "Kit_KitSides_Aero_Trim", Color = "Trim", Center = { 0.000, 0.305, -0.150 }, Size = { 6.923, 0.070, 7.200 } },
		},
	},
	KitRear = {
		Diffuser = {
			{ Name = "Kit_KitRear_Diffuser_Trim", Color = "Trim", Center = { 0.000, 0.570, 8.550 }, Size = { 5.000, 0.340, 0.900 } },
		},
		Race = {
			{ Name = "Kit_KitRear_Race_Trim", Color = "Trim", Center = { -0.000, 0.610, 8.675 }, Size = { 5.640, 0.500, 1.350 } },
		},
	},
	Spoiler = {
		Ducktail = {
			{ Name = "Kit_Spoiler_Ducktail_Paint", Color = "Paint", Center = { 0.000, 3.844, 7.875 }, Size = { 6.240, 0.551, 1.250 } },
		},
		LowWing = {
			{ Name = "Kit_Spoiler_LowWing_Trim", Color = "Trim", Center = { 0.000, 3.991, 7.980 }, Size = { 5.900, 0.553, 0.720 } },
		},
		GTWing = {
			{ Name = "Kit_Spoiler_GTWing_Trim", Color = "Trim", Center = { 0.000, 4.428, 8.250 }, Size = { 6.610, 1.463, 1.150 } },
		},
		SwanNeck = {
			{ Name = "Kit_Spoiler_SwanNeck_Trim", Color = "Trim", Center = { -0.000, 4.354, 8.180 }, Size = { 6.410, 1.292, 1.439 } },
		},
	},
	Fenders = {
		Widebody = {
			{ Name = "Kit_Fenders_Widebody_Chrome", Color = "Chrome", Center = { -0.000, 2.134, -0.190 }, Size = { 7.460, 1.230, 13.475 }, Reflectance = 0.25 },
			{ Name = "Kit_Fenders_Widebody_Paint", Color = "Paint", Center = { 0.000, 2.090, -0.150 }, Size = { 7.600, 1.600, 13.872 } },
		},
	},
	Hood = {
		Vented = {
			{ Name = "Kit_Hood_Vented_Paint", Color = "Paint", Center = { -0.000, 3.378, -6.100 }, Size = { 2.820, 0.050, 0.850 } },
			{ Name = "Kit_Hood_Vented_Trim", Color = "Trim", Center = { -0.000, 3.348, -6.100 }, Size = { 2.900, 0.050, 1.000 } },
		},
		Carbon = {
			{ Name = "Kit_Hood_Carbon_Carbon", Color = "Carbon", Center = { -0.000, 3.277, -6.000 }, Size = { 5.960, 0.611, 4.600 }, Reflectance = 0.15 },
		},
	},
	Roof = {
		Scoop = {
			{ Name = "Kit_Roof_Scoop_Paint", Color = "Paint", Center = { 0.000, 5.403, 0.300 }, Size = { 1.240, 0.263, 1.240 } },
			{ Name = "Kit_Roof_Scoop_Trim", Color = "Trim", Center = { 0.000, 5.402, -0.300 }, Size = { 1.000, 0.180, 0.040 } },
		},
	},
	Exhaust = {
		Quad = {
			{ Name = "Kit_Exhaust_Quad_Chrome", Color = "Chrome", Center = { 1.810, 0.660, 8.830 }, Size = { 0.700, 0.280, 0.420 }, Reflectance = 0.25 },
			{ Name = "Kit_Exhaust_Quad_Well", Color = "Well", Center = { 1.810, 0.660, 9.040 }, Size = { 0.620, 0.200, 0.020 } },
		},
	},
	MudFlaps = {
		On = {
			{ Name = "Kit_MudFlaps_On_Trim", Color = "Trim", Center = { 0.000, 0.600, 1.220 }, Size = { 6.790, 0.840, 10.550 } },
		},
	},
	TowHook = {
		On = {
			{ Name = "Kit_TowHook_On_Tow", Color = "Tow", Center = { 2.250, 0.980, -8.740 }, Size = { 0.245, 0.416, 0.080 } },
		},
	},
}
