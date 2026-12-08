-- This player's settings: speed units and key bindings. Loaded from their save when the
-- game starts and saved back (a moment after the last change). Everything that shows or
-- uses a key asks Settings.Key(action) and listens to Settings.Changed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Controls = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Controls"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local Settings = {
	Units = "MPH", -- "MPH" or "KMH"
	Keys = {}, -- action -> Enum.KeyCode (only the ones changed from the default)
	Changed = Instance.new("BindableEvent"),
	Loaded = false,
}

local saveToken = 0

local function save()
	saveToken += 1
	local token = saveToken
	task.delay(1, function()
		if token ~= saveToken then
			return
		end
		local keys = {}
		for action, code in Settings.Keys do
			keys[action] = code.Name
		end
		remotes.SaveSettings:FireServer({ Units = Settings.Units, Keys = keys })
	end)
end

function Settings.Key(action)
	local a = Controls.ByAction[action]
	return Settings.Keys[action] or (a and a.Key)
end

-- Binds a key to an action. A key that another action had goes to it in swap.
function Settings.SetKey(action, code)
	if Controls.Reserved[code] or not Controls.ByAction[action] then
		return false
	end
	local old = Settings.Key(action)
	for _, a in Controls.Actions do
		if a.Action ~= action and Settings.Key(a.Action) == code then
			Settings.Keys[a.Action] = old
		end
	end
	Settings.Keys[action] = code
	-- keep only what differs from the default
	for _, a in Controls.Actions do
		if Settings.Keys[a.Action] == a.Key then
			Settings.Keys[a.Action] = nil
		end
	end
	Settings.Changed:Fire("Keys")
	save()
	return true
end

function Settings.ResetKeys()
	table.clear(Settings.Keys)
	Settings.Changed:Fire("Keys")
	save()
end

function Settings.SetUnits(units)
	if units ~= "MPH" and units ~= "KMH" then
		return
	end
	Settings.Units = units
	Settings.Changed:Fire("Units")
	save()
end

-- speed in studs/s -> the player's units
function Settings.Speed(studsPerSecond)
	local kmh = math.abs(studsPerSecond) * 1.008
	return Settings.Units == "MPH" and kmh * 0.621371 or kmh
end

function Settings.UnitLabel()
	return Settings.Units == "MPH" and "MPH" or "KM/H"
end

task.spawn(function()
	local ok, saved = pcall(remotes.GetSettings.InvokeServer, remotes.GetSettings)
	if ok and type(saved) == "table" then
		if saved.Units == "MPH" or saved.Units == "KMH" then
			Settings.Units = saved.Units
		end
		if type(saved.Keys) == "table" then
			for action, name in saved.Keys do
				local okKey, code = pcall(function()
					return Enum.KeyCode[name]
				end)
				if okKey and code and Controls.ByAction[action] and not Controls.Reserved[code] then
					Settings.Keys[action] = code
				end
			end
		end
	end
	Settings.Loaded = true
	Settings.Changed:Fire("Loaded")
end)

return Settings
