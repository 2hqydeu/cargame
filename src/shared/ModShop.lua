-- What the garage sells. Each category sets one of a car's mods (CarConfig.Mods); each
-- option has a name, the mod's value and a price in cash. Price 0 is free and always
-- owned (the stock look). Bought options are kept per car in the save, so switching
-- back to one costs nothing.
--
-- Colors are { r, g, b }. Kind says how the garage shows the options: Color (swatches),
-- Choice (named buttons) or Slider (a free bar from Min to Max; its one option takes the
-- number). A Color category's Custom option is the color picker: bought once (per car),
-- then any color is free; its value is the color picked.
--
-- The garage's tabs (Tabs) each show one or more categories as sections under their
-- Label (paint and its finish share a tab, so do the rims' color and finish).

local ModShop = {}

local CUSTOM_PRICE = 1000

ModShop.Categories = {
	{
		Id = "Paint",
		Label = "COLOR",
		Kind = "Color",
		Options = {
			{ Name = "Violet", Value = { 104, 58, 176 }, Price = 0 },
			{ Name = "Crimson", Value = { 196, 36, 44 }, Price = 400 },
			{ Name = "Sunset", Value = { 236, 118, 36 }, Price = 400 },
			{ Name = "Lemon", Value = { 238, 200, 48 }, Price = 400 },
			{ Name = "Lime", Value = { 110, 196, 64 }, Price = 400 },
			{ Name = "Teal", Value = { 32, 158, 150 }, Price = 400 },
			{ Name = "Ocean", Value = { 36, 96, 196 }, Price = 400 },
			{ Name = "Pink", Value = { 232, 98, 168 }, Price = 400 },
			{ Name = "Coral", Value = { 240, 110, 96 }, Price = 400 },
			{ Name = "Burgundy", Value = { 110, 24, 40 }, Price = 500 },
			{ Name = "Plum", Value = { 86, 40, 100 }, Price = 500 },
			{ Name = "Magenta", Value = { 200, 40, 160 }, Price = 500 },
			{ Name = "Mint", Value = { 140, 224, 180 }, Price = 400 },
			{ Name = "Forest", Value = { 34, 92, 52 }, Price = 500 },
			{ Name = "Olive", Value = { 112, 118, 58 }, Price = 400 },
			{ Name = "Sky", Value = { 120, 190, 240 }, Price = 400 },
			{ Name = "Navy", Value = { 24, 38, 88 }, Price = 500 },
			{ Name = "Cyan", Value = { 40, 200, 220 }, Price = 400 },
			{ Name = "Sand", Value = { 214, 190, 140 }, Price = 400 },
			{ Name = "Brown", Value = { 100, 64, 40 }, Price = 400 },
			{ Name = "Snow", Value = { 236, 238, 240 }, Price = 600 },
			{ Name = "Silver", Value = { 170, 174, 182 }, Price = 600 },
			{ Name = "Graphite", Value = { 60, 62, 68 }, Price = 600 },
			{ Name = "Midnight", Value = { 22, 24, 30 }, Price = 800 },
			{ Name = "Gold", Value = { 206, 160, 64 }, Price = 1200 },
			{ Name = "Custom", Custom = true, Price = CUSTOM_PRICE },
		},
	},
	{
		Id = "PaintFinish",
		Label = "FINISH",
		Kind = "Choice",
		Options = {
			{ Name = "Stock", Value = "Stock", Price = 0 },
			{ Name = "Matte", Value = "Matte", Price = 800 },
			{ Name = "Satin", Value = "Satin", Price = 600 },
			{ Name = "Gloss", Value = "Gloss", Price = 1000 },
			{ Name = "Pearl", Value = "Pearl", Price = 1500 },
			{ Name = "Chrome", Value = "Chrome", Price = 4000 },
		},
	},
	{
		Id = "Rims",
		Label = "STYLE",
		Kind = "Choice",
		Options = {
			{ Name = "Stock", Value = "Stock", Price = 0 },
			{ Name = "Five Spoke", Value = "FiveSpoke", Price = 900 },
			{ Name = "Mesh", Value = "Mesh", Price = 1200 },
			{ Name = "Deep Dish", Value = "DeepDish", Price = 1500 },
			{ Name = "Turbine", Value = "Turbine", Price = 1800 },
		},
	},
	{
		Id = "RimColor",
		Label = "COLOR",
		Kind = "Color",
		Options = {
			{ Name = "Silver", Value = { 200, 202, 208 }, Price = 0 },
			{ Name = "Black", Value = { 30, 30, 34 }, Price = 300 },
			{ Name = "Gunmetal", Value = { 80, 84, 92 }, Price = 300 },
			{ Name = "White", Value = { 240, 240, 240 }, Price = 300 },
			{ Name = "Bronze", Value = { 160, 112, 60 }, Price = 500 },
			{ Name = "Gold", Value = { 212, 170, 70 }, Price = 600 },
			{ Name = "Red", Value = { 200, 40, 44 }, Price = 500 },
			{ Name = "Blue", Value = { 50, 110, 220 }, Price = 500 },
			{ Name = "Lime", Value = { 140, 220, 60 }, Price = 500 },
			{ Name = "Pink", Value = { 232, 98, 168 }, Price = 500 },
			{ Name = "Custom", Custom = true, Price = CUSTOM_PRICE },
		},
	},
	{
		Id = "RimFinish",
		Label = "FINISH",
		Kind = "Choice",
		Options = {
			{ Name = "Stock", Value = "Stock", Price = 0 },
			{ Name = "Matte", Value = "Matte", Price = 400 },
			{ Name = "Satin", Value = "Satin", Price = 400 },
			{ Name = "Gloss", Value = "Gloss", Price = 600 },
			{ Name = "Pearl", Value = "Pearl", Price = 800 },
			{ Name = "Chrome", Value = "Chrome", Price = 2000 },
		},
	},
	{
		Id = "Underglow",
		Label = "UNDERGLOW",
		Kind = "Color",
		Options = {
			{ Name = "None", Value = false, Price = 0 },
			{ Name = "Ice", Value = { 120, 220, 255 }, Price = 1500 },
			{ Name = "Blue", Value = { 50, 110, 255 }, Price = 1500 },
			{ Name = "Purple", Value = { 170, 80, 255 }, Price = 1500 },
			{ Name = "Pink", Value = { 255, 80, 200 }, Price = 1500 },
			{ Name = "Red", Value = { 255, 50, 50 }, Price = 1500 },
			{ Name = "Green", Value = { 60, 255, 120 }, Price = 1500 },
			{ Name = "Custom", Custom = true, Price = CUSTOM_PRICE },
		},
	},
	{
		-- a slider, free: how bright the underglow is (0.2 to 1)
		Id = "UnderglowStrength",
		Label = "STRENGTH",
		Kind = "Slider",
		Min = 0.2,
		Max = 1,
		Step = 0.05,
		Options = {
			{ Name = "Strength", Slider = true, Price = 0 },
		},
	},
	{
		Id = "HeadlightColor",
		Label = "HEADLIGHTS",
		Kind = "Color",
		Options = {
			{ Name = "Stock", Value = false, Price = 0 },
			{ Name = "Warm", Value = { 255, 210, 140 }, Price = 600 },
			{ Name = "Ice", Value = { 170, 220, 255 }, Price = 600 },
			{ Name = "Blue", Value = { 90, 140, 255 }, Price = 800 },
			{ Name = "Yellow", Value = { 255, 220, 70 }, Price = 600 },
			{ Name = "Green", Value = { 110, 255, 150 }, Price = 800 },
			{ Name = "Pink", Value = { 255, 120, 210 }, Price = 800 },
			{ Name = "Red", Value = { 255, 70, 70 }, Price = 800 },
			{ Name = "Custom", Custom = true, Price = CUSTOM_PRICE },
		},
	},
	{
		Id = "RideHeight",
		Label = "RIDE HEIGHT",
		Kind = "Choice",
		Options = {
			{ Name = "Stock", Value = 0, Price = 0 },
			{ Name = "Lowered", Value = -0.25, Price = 800 },
			{ Name = "Slammed", Value = -0.45, Price = 2000 },
			{ Name = "Lifted", Value = 0.45, Price = 800 },
		},
	},
	{
		Id = "Camber",
		Label = "CAMBER",
		Kind = "Choice",
		Options = {
			{ Name = "Stock", Value = 0, Price = 0 },
			{ Name = "-3°", Value = -3, Price = 600 },
			{ Name = "-6°", Value = -6, Price = 1200 },
			{ Name = "-10°", Value = -10, Price = 2500 },
		},
	},
	{
		Id = "WheelSize",
		Label = "SIZE",
		Kind = "Choice",
		Options = {
			{ Name = "Stock", Value = 1, Price = 0 },
			{ Name = "Small", Value = 0.92, Price = 700 },
			{ Name = "Big", Value = 1.1, Price = 1000 },
		},
	},
	{
		-- how far out the wheels sit (looks only: the user found the stock wheels "really
		-- set inwards" under the fenders)
		Id = "WheelOffset",
		Label = "OFFSET",
		Kind = "Choice",
		Options = {
			{ Name = "Stock", Value = 0, Price = 0 },
			{ Name = "Spacers", Value = 0.08, Price = 600 },
			{ Name = "Flush", Value = 0.16, Price = 900 },
			{ Name = "Poke", Value = 0.28, Price = 1200 },
		},
	},
	-- Body kit parts (CarKits, CarArt/build_coupe_kit.py): mix and match, looks only.
	{
		Id = "KitFront",
		Label = "FRONT",
		Kind = "Choice",
		Options = {
			{ Name = "Stock", Value = "Stock", Price = 0 },
			{ Name = "Lip", Value = "Lip", Price = 800 },
			{ Name = "Splitter", Value = "Splitter", Price = 1500 },
			{ Name = "Splitter + Canards", Value = "Canards", Price = 2200 },
		},
	},
	{
		Id = "KitSides",
		Label = "SIDES",
		Kind = "Choice",
		Options = {
			{ Name = "Stock", Value = "Stock", Price = 0 },
			{ Name = "Skirts", Value = "Skirts", Price = 900 },
			{ Name = "Aero Skirts", Value = "Aero", Price = 1600 },
		},
	},
	{
		Id = "KitRear",
		Label = "REAR",
		Kind = "Choice",
		Options = {
			{ Name = "Stock", Value = "Stock", Price = 0 },
			{ Name = "Diffuser", Value = "Diffuser", Price = 900 },
			{ Name = "Race Diffuser", Value = "Race", Price = 1800 },
		},
	},
	{
		Id = "Spoiler",
		Label = "SPOILER",
		Kind = "Choice",
		Options = {
			{ Name = "Stock Lip", Value = "Stock", Price = 0 },
			{ Name = "Ducktail", Value = "Ducktail", Price = 700 },
			{ Name = "Low Wing", Value = "LowWing", Price = 1500 },
			{ Name = "GT Wing", Value = "GTWing", Price = 3000 },
			{ Name = "Swan Neck", Value = "SwanNeck", Price = 3500 },
		},
	},
	{
		Id = "Fenders",
		Label = "FENDERS",
		Kind = "Choice",
		Options = {
			{ Name = "Stock", Value = "Stock", Price = 0 },
			{ Name = "Widebody", Value = "Widebody", Price = 4000 }, -- (pairs with the Poke wheel offset)
		},
	},
	{
		Id = "Hood",
		Label = "HOOD",
		Kind = "Choice",
		Options = {
			{ Name = "Stock", Value = "Stock", Price = 0 },
			{ Name = "Vented", Value = "Vented", Price = 1200 },
			{ Name = "Carbon", Value = "Carbon", Price = 1800 },
		},
	},
	{
		Id = "Roof",
		Label = "ROOF",
		Kind = "Choice",
		Options = {
			{ Name = "Stock", Value = "Stock", Price = 0 },
			{ Name = "Roof Scoop", Value = "Scoop", Price = 900 },
		},
	},
	{
		Id = "Exhaust",
		Label = "EXHAUST",
		Kind = "Choice",
		Options = {
			{ Name = "Twin", Value = "Stock", Price = 0 },
			{ Name = "Quad", Value = "Quad", Price = 800 },
		},
	},
	{
		Id = "MudFlaps",
		Label = "MUD FLAPS",
		Kind = "Choice",
		Options = {
			{ Name = "None", Value = "Stock", Price = 0 },
			{ Name = "Mud Flaps", Value = "On", Price = 500 },
		},
	},
	{
		Id = "TowHook",
		Label = "TOW HOOK",
		Kind = "Choice",
		Options = {
			{ Name = "None", Value = "Stock", Price = 0 },
			{ Name = "Tow Hook", Value = "On", Price = 300 },
		},
	},
	{
		Id = "DriftKit",
		Label = "DRIFT KIT",
		Kind = "Choice",
		Options = {
			{ Name = "Off", Value = false, Price = 0 },
			{ Name = "Drift Kit", Value = true, Price = 500 }, -- (cheap on purpose: the user wants drifting easy to get into)
		},
	},
}

-- The garage's tabs, in order, and the categories each shows.
ModShop.Tabs = {
	{ Label = "PAINT", Sections = { "Paint", "PaintFinish" } },
	{ Label = "RIM STYLE", Sections = { "Rims" } },
	{ Label = "RIM COLOR", Sections = { "RimColor", "RimFinish" } },
	{ Label = "UNDERGLOW", Sections = { "Underglow", "UnderglowStrength" } },
	{ Label = "HEADLIGHTS", Sections = { "HeadlightColor" } },
	{ Label = "RIDE HEIGHT", Sections = { "RideHeight" } },
	{ Label = "CAMBER", Sections = { "Camber" } },
	{ Label = "WHEEL FIT", Sections = { "WheelSize", "WheelOffset" } },
	{ Label = "AERO KIT", Sections = { "KitFront", "KitSides", "KitRear", "Spoiler" } },
	{ Label = "BODY PARTS", Sections = { "Fenders", "Hood", "Roof", "Exhaust", "MudFlaps", "TowHook" } },
	{ Label = "DRIFT KIT", Sections = { "DriftKit" } },
}

ModShop.ById = {}
for _, c in ModShop.Categories do
	ModShop.ById[c.Id] = c
end

function ModShop.Option(categoryId, name)
	local c = ModShop.ById[categoryId]
	if not c then
		return nil
	end
	for _, o in c.Options do
		if o.Name == name then
			return o
		end
	end
	return nil
end

-- The key an owned option is saved under.
function ModShop.Key(categoryId, name)
	return categoryId .. ":" .. name
end

local function same(a, b)
	if type(a) == "table" and type(b) == "table" then
		return a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
	end
	if typeof(a) == "Color3" and type(b) == "table" then
		return math.round(a.R * 255) == b[1] and math.round(a.G * 255) == b[2] and math.round(a.B * 255) == b[3]
	end
	return a == b
end
ModShop.Same = same

-- A color from the picker, as it's saved: { r, g, b } whole numbers 0-255, or nil if
-- it isn't one.
function ModShop.CleanColor(value)
	if type(value) ~= "table" then
		return nil
	end
	local out = {}
	for i = 1, 3 do
		local n = value[i]
		if type(n) ~= "number" or n ~= n then
			return nil
		end
		out[i] = math.clamp(math.round(n), 0, 255)
	end
	return out
end

-- A slider's value as it's saved: within its range, on its steps, or nil if it isn't a
-- number.
function ModShop.CleanSlider(categoryId, value)
	local c = ModShop.ById[categoryId]
	if not (c and c.Kind == "Slider") or type(value) ~= "number" or value ~= value then
		return nil
	end
	local steps = math.round((math.clamp(value, c.Min, c.Max) - c.Min) / c.Step)
	return c.Min + steps * c.Step
end

-- Which option a mod value is (the stock one when there's no value yet). A color that
-- isn't one of the presets is the Custom option's.
function ModShop.Current(categoryId, value)
	local c = ModShop.ById[categoryId]
	if value == nil then
		return c.Options[1]
	end
	local custom
	for _, o in c.Options do
		if o.Custom then
			custom = o
		elseif same(value, o.Value) then
			return o
		end
	end
	if custom and (type(value) == "table" or typeof(value) == "Color3") then
		return custom
	end
	return c.Options[1]
end

return ModShop
