-- Player settings (speed units and key bindings), kept in their save. The client asks for
-- them when it starts (GetSettings) and sends them back when they change (SaveSettings).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Controls = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Controls"))
local Progress = require(script.Parent:WaitForChild("Progress"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")

remotes.GetSettings.OnServerInvoke = function(player)
	local data = Progress.WaitFor(player)
	return data and data.Settings or nil
end

local last = {}
remotes.SaveSettings.OnServerEvent:Connect(function(player, settings)
	if os.clock() - (last[player] or 0) < 0.5 or type(settings) ~= "table" then
		return
	end
	last[player] = os.clock()
	local data = Progress.Get(player)
	if not data then
		return
	end
	local clean = { Units = settings.Units == "KMH" and "KMH" or "MPH", Keys = {} }
	if type(settings.Keys) == "table" then
		for action, name in settings.Keys do
			if Controls.ByAction[action] and type(name) == "string" and #name < 40 then
				local ok, code = pcall(function()
					return Enum.KeyCode[name]
				end)
				if ok and code and not Controls.Reserved[code] then
					clean.Keys[action] = name
				end
			end
		end
	end
	data.Settings = clean
end)

game:GetService("Players").PlayerRemoving:Connect(function(player)
	last[player] = nil
end)
