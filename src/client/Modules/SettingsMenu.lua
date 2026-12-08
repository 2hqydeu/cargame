-- The SETTINGS menu: speed units (MPH or KM/H) and every key binding. Click a key, then
-- press the new one (Escape cancels); a key another action had moves to the old one.
-- Saved with your progress (Modules/Settings).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Controls = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Controls"))
local UI = require(script.Parent:WaitForChild("UI"))
local Settings = require(script.Parent:WaitForChild("Settings"))

local SettingsMenu = {}
SettingsMenu.__index = SettingsMenu

local ROW = 31

local function heading(parent, order, text)
	UI.label({
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 24),
		TextSize = 13,
		TextColor3 = UI.Colors.Dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
		ZIndex = 22,
		Parent = parent,
	})
end

function SettingsMenu.Build(parent)
	local self = setmetatable({}, SettingsMenu)
	self.KeyButtons = {}
	local window, body, close = UI.window(parent, "SETTINGS", Vector2.new(480, 640))
	self.Window = window
	close.MouseButton1Click:Connect(function()
		self:Close()
	end)
	UI.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = body })

	-- units
	heading(body, 1, "SPEED")
	local units = UI.new("Frame", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, ROW), BackgroundTransparency = 1, ZIndex = 22, Parent = body })
	UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), Parent = units })
	self.UnitButtons = {}
	for _, u in { "MPH", "KMH" } do
		local b = UI.button({
			Size = UDim2.new(0.5, -4, 1, 0),
			Text = u == "MPH" and "MPH" or "KM/H",
			ZIndex = 22,
			Parent = units,
		})
		b.MouseButton1Click:Connect(function()
			Settings.SetUnits(u)
		end)
		b.MouseLeave:Connect(function()
			task.defer(function()
				self:Refresh() -- (the hover color would hide which one is picked)
			end)
		end)
		self.UnitButtons[u] = b
		self.FirstButton = self.FirstButton or b -- (a controller starts here)
	end

	-- keys
	heading(body, 3, "KEYBINDS")
	for i, a in Controls.Actions do
		if not a.Key then
			continue -- (controller-only actions)
		end
		local row = UI.new("Frame", { LayoutOrder = 3 + i, Size = UDim2.new(1, 0, 0, ROW), BackgroundTransparency = 1, ZIndex = 22, Parent = body })
		UI.label({
			Size = UDim2.new(1, -130, 1, 0),
			TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = a.Label,
			ZIndex = 22,
			Parent = row,
		})
		local b = UI.button({
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, 120, 1, 0),
			TextSize = 14,
			ZIndex = 22,
			Parent = row,
		})
		b.MouseButton1Click:Connect(function()
			self:Listen(a.Action)
		end)
		self.KeyButtons[a.Action] = b
	end

	local reset = UI.button({
		LayoutOrder = 100,
		Size = UDim2.new(1, 0, 0, ROW),
		Text = "RESET KEYBINDS",
		TextSize = 14,
		ZIndex = 22,
		Parent = body,
	})
	reset.MouseButton1Click:Connect(function()
		self:StopListening()
		Settings.ResetKeys()
	end)

	UserInputService.InputBegan:Connect(function(input)
		if not self.Listening or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		local action = self.Listening
		self:StopListening()
		if input.KeyCode ~= Enum.KeyCode.Escape then
			if not Settings.SetKey(action, input.KeyCode) then
				local b = self.KeyButtons[action]
				b.TextColor3 = UI.Colors.Red
				task.delay(0.4, function()
					self:Refresh()
				end)
			end
		end
	end)
	Settings.Changed.Event:Connect(function()
		self:Refresh()
	end)
	self:Refresh()
	return self
end

function SettingsMenu:Refresh()
	for action, b in self.KeyButtons do
		if self.Listening ~= action then
			b.Text = Controls.KeyName(Settings.Key(action))
			b.TextColor3 = UI.Colors.Text
		end
	end
	for u, b in self.UnitButtons do
		local on = Settings.Units == u
		b.BackgroundColor3 = on and UI.Colors.Text or UI.Colors.Key
		b.TextColor3 = on and UI.Colors.Panel or UI.Colors.Text
	end
end

function SettingsMenu:Listen(action)
	self:StopListening()
	self.Listening = action
	local b = self.KeyButtons[action]
	b.Text = "PRESS A KEY"
	b.TextColor3 = UI.Colors.Amber
end

function SettingsMenu:StopListening()
	self.Listening = nil
	self:Refresh()
end

function SettingsMenu:IsOpen()
	return self.Window.Visible
end

function SettingsMenu:Open()
	self.Window.Visible = true
	self:Refresh()
end

function SettingsMenu:Close()
	self:StopListening()
	self.Window.Visible = false
end

return SettingsMenu
