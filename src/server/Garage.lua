-- The garage's rules: what a player owns and has fitted on their car, buying (paid from
-- their cash) and fitting. Kept per car in the save (Progress: Cars[carId].Owned and
-- .Mods). CarService wires this to the Garage remote and rebuilds the car after a change.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModShop = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ModShop"))
local Progress = require(script.Parent:WaitForChild("Progress"))

local Garage = {}

local function carRecord(data, carId)
	local car = data.Cars[carId]
	car.Mods = car.Mods or {}
	car.Owned = car.Owned or {}
	return car
end

-- What the garage shows: for each category, the options owned and the one fitted.
function Garage.State(player)
	local data = Progress.WaitFor(player)
	if not data then
		return nil
	end
	local carId = data.Selected
	local car = carRecord(data, carId)
	-- (Values: the fitted values themselves, so a custom color shows as it is)
	local state = { CarId = carId, Cash = data.Cash, Owned = {}, Fitted = {}, Values = {} }
	for _, c in ModShop.Categories do
		state.Fitted[c.Id] = ModShop.Current(c.Id, car.Mods[c.Id]).Name
		state.Values[c.Id] = car.Mods[c.Id]
		for _, o in c.Options do
			if o.Price == 0 or car.Owned[ModShop.Key(c.Id, o.Name)] then
				state.Owned[ModShop.Key(c.Id, o.Name)] = true
			end
		end
	end
	return state
end

-- Buys an option if it isn't owned yet, then fits it. A Custom color option takes the
-- color picked (value: { r, g, b }). Returns ok, message.
function Garage.Fit(player, categoryId, name, value)
	local data = Progress.Get(player)
	local option = ModShop.Option(categoryId, name)
	if not (data and option) then
		return false, "Not for sale"
	end
	local color = option.Custom and ModShop.CleanColor(value)
	if option.Custom and not color then
		return false, "Pick a color"
	end
	local number = option.Slider and ModShop.CleanSlider(categoryId, value)
	if option.Slider and not number then
		return false, "Not a setting"
	end
	local car = carRecord(data, data.Selected)
	local key = ModShop.Key(categoryId, name)
	if option.Price > 0 and not car.Owned[key] then
		if data.Cash < option.Price then
			return false, "Not enough cash"
		end
		Progress.AddCash(player, -option.Price)
		car.Owned[key] = true
	end
	if number then
		car.Mods[categoryId] = number
	else
		car.Mods[categoryId] = color or option.Value
	end
	return true, (option.Price > 0 or option.Slider) and "Fitted" or "Back to stock"
end

return Garage
