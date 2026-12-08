-- What the garage sells. Each category sets one of a car's mods (CarConfig.Mods); each
-- option has a name, the mod's value and a price in cash. Price 0 is free and always
-- owned (the stock look). Bought options are kept per car in the save, so switching
-- back to one costs nothing.
--
-- Colors are { r, g, b }. Kind says how the garage shows the options: Color (swatches)
-- or Choice (named buttons).

local ModShop = {}

ModShop.Categories = {
	{
		Id = "Paint",
		Label = "PAINT",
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
			{ Name = "Snow", Value = { 236, 238, 240 }, Price = 600 },
			{ Name = "Graphite", Value = { 60, 62, 68 }, Price = 600 },
			{ Name = "Midnight", Value = { 22, 24, 30 }, Price = 800 },
			{ Name = "Gold", Value = { 206, 160, 64 }, Price = 1200 },
		},
	},
	{
		Id = "RimColor",
		Label = "RIMS",
		Kind = "Color",
		Options = {
			{ Name = "Silver", Value = { 200, 202, 208 }, Price = 0 },
			{ Name = "Black", Value = { 30, 30, 34 }, Price = 300 },
			{ Name = "White", Value = { 240, 240, 240 }, Price = 300 },
			{ Name = "Bronze", Value = { 160, 112, 60 }, Price = 500 },
			{ Name = "Gold", Value = { 212, 170, 70 }, Price = 600 },
			{ Name = "Red", Value = { 200, 40, 44 }, Price = 500 },
			{ Name = "Blue", Value = { 50, 110, 220 }, Price = 500 },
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
		Label = "WHEEL SIZE",
		Kind = "Choice",
		Options = {
			{ Name = "Stock", Value = 1, Price = 0 },
			{ Name = "Small", Value = 0.92, Price = 700 },
			{ Name = "Big", Value = 1.1, Price = 1000 },
		},
	},
	{
		Id = "DriftKit",
		Label = "DRIFT KIT",
		Kind = "Choice",
		Options = {
			{ Name = "Off", Value = false, Price = 0 },
			{ Name = "Drift Kit", Value = true, Price = 5000 },
		},
	},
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

-- Which option a mod value is (the stock one when there's no value yet).
function ModShop.Current(categoryId, value)
	local c = ModShop.ById[categoryId]
	if value == nil then
		return c.Options[1]
	end
	for _, o in c.Options do
		if same(value, o.Value) then
			return o
		end
	end
	return c.Options[1]
end

return ModShop
