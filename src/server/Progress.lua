-- Each player's save: cash, the cars they own and each car's mods, and a few stats.
-- Shown to clients as Player attributes (Cash). Saves every minute, on leaving and on
-- shutdown. If the DataStore can't be reached (an unpublished place, or Studio without
-- API access), the game still runs and nothing is saved; a save that failed to LOAD is
-- never written over, so an outage can't wipe anyone.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Progress = {}

local STORE_NAME = "CarGame_Progress_v1"
local AUTOSAVE = 60

local store
do
	local ok, result = pcall(DataStoreService.GetDataStore, DataStoreService, STORE_NAME)
	if ok then
		store = result
	else
		warn("[Progress] No DataStore, so nothing will save this session:", result)
	end
end

local profiles = {} -- player -> data
local loadedOk = {} -- player -> true when their save really loaded (or they're new)

local function defaults()
	return {
		Version = 1,
		Cash = 0,
		Selected = "Starter",
		Cars = {
			Starter = { Mods = {} },
		},
		Stats = { Distance = 0, TopKmh = 0 },
		Settings = { Units = "MPH", Keys = {} },
	}
end

-- For a while the coupe was its own free car (Cars.Coupe); now it's the starter car's
-- body (2026-12-09). Fold it in: everything bought on either stays owned, and the
-- coupe's look wins if it was the car in use. A selected car that no longer exists
-- goes back to the starter.
local function migrate(data)
	local coupe = data.Cars.Coupe
	if coupe then
		local starter = data.Cars.Starter
		starter.Owned = starter.Owned or {}
		for key, v in coupe.Owned or {} do
			starter.Owned[key] = v
		end
		if data.Selected == "Coupe" then
			starter.Mods = coupe.Mods or {}
		end
		data.Cars.Coupe = nil
	end
	if not data.Cars[data.Selected] then
		data.Selected = "Starter"
	end
	return data
end

local function fill(data, template)
	for k, v in template do
		if data[k] == nil then
			data[k] = v
		elseif type(v) == "table" and type(data[k]) == "table" then
			fill(data[k], v)
		end
	end
	return data
end

function Progress.Load(player)
	local data
	local ok = true
	if store then
		local success, result
		for attempt = 1, 3 do
			success, result = pcall(store.GetAsync, store, "u" .. player.UserId)
			-- (Studio without API access will never answer: don't keep the player waiting)
			if success or string.find(tostring(result), "not allowed", 1, true) then
				break
			end
			task.wait(attempt)
		end
		if success then
			data = result
		else
			ok = false
			warn("[Progress] Couldn't load", player.Name, "- this session won't save:", result)
		end
	else
		ok = false
	end
	data = migrate(fill(type(data) == "table" and data or {}, defaults()))
	profiles[player] = data
	loadedOk[player] = ok
	player:SetAttribute("Cash", data.Cash)
	return data
end

function Progress.Get(player)
	return profiles[player]
end

-- The player's data once it has loaded (nil if they leave or it takes too long).
function Progress.WaitFor(player, timeout)
	local t = 0
	while not profiles[player] and player.Parent and t < (timeout or 15) do
		t += task.wait(0.1)
	end
	return profiles[player]
end

function Progress.AddCash(player, amount)
	local data = profiles[player]
	if not data then
		return
	end
	data.Cash = math.max(0, math.floor(data.Cash + amount))
	player:SetAttribute("Cash", data.Cash)
end

-- The mods on the car a player drives (a table; colors as {r, g, b}).
function Progress.Mods(player)
	local data = profiles[player]
	if not data then
		return {}, "Starter"
	end
	local car = data.Cars[data.Selected] or data.Cars.Starter
	return car.Mods or {}, data.Cars[data.Selected] and data.Selected or "Starter"
end

function Progress.Save(player)
	local data = profiles[player]
	if not (store and data and loadedOk[player]) then
		return
	end
	local ok, err = pcall(store.SetAsync, store, "u" .. player.UserId, data)
	if not ok then
		warn("[Progress] Save failed for", player.Name, err)
	end
end

Players.PlayerRemoving:Connect(function(player)
	Progress.Save(player)
	profiles[player] = nil
	loadedOk[player] = nil
end)

game:BindToClose(function()
	for player in profiles do
		task.spawn(Progress.Save, player)
	end
	task.wait(2)
end)

task.spawn(function()
	while true do
		task.wait(AUTOSAVE)
		for player in profiles do
			task.spawn(Progress.Save, player)
		end
	end
end)

return Progress
