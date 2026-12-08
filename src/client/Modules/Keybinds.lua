-- The keybinds, small and bottom left while you drive: a keycap and what it does, for
-- the actions marked Hud in Shared.Controls, with each player's own keys (Settings).
-- The shift rows only show in manual. A key lights up while held (red if what it asked
-- for couldn't happen).

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Controls = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Controls"))
local UI = require(script.Parent:WaitForChild("UI"))
local Settings = require(script.Parent:WaitForChild("Settings"))

local Keybinds = {}
Keybinds.__index = Keybinds

local CAP = 26
local LABELS = { EnterExit = "GET OUT" } -- (what a row says while driving, if not its own label)

function Keybinds.Build(parent)
	local self = setmetatable({}, Keybinds)
	self.Rows = {}
	local panel = UI.panel({
		Name = "Keybinds",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -24),
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		Parent = parent,
	}, 10)
	self.Root = panel
	UI.new("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 12),
		Parent = panel,
	})
	UI.new("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder, Parent = panel })

	local order = 0
	for _, bind in Controls.Actions do
		if bind.Hud then
			order += 1
			local row = UI.new("Frame", {
				Name = bind.Action,
				LayoutOrder = order,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, CAP),
				BackgroundTransparency = 1,
				Parent = panel,
			})
			UI.new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
				Parent = row,
			})
			local cap = UI.new("Frame", {
				Name = "Cap",
				LayoutOrder = 1,
				Size = UDim2.fromOffset(CAP, CAP),
				BackgroundColor3 = UI.Colors.KeyEdge,
				BorderSizePixel = 0,
				Parent = row,
			}, { UI.corner(6) })
			local face = UI.new("Frame", {
				Name = "Face",
				Size = UDim2.new(1, 0, 1, -3),
				BackgroundColor3 = UI.Colors.Key,
				BorderSizePixel = 0,
				Parent = cap,
			}, { UI.corner(6), UI.stroke(nil, 1, 0.8) })
			local text = UI.label({ Size = UDim2.fromScale(1, 1), FontFace = UI.FontHeavy, TextSize = 12, Parent = face })
			UI.label({
				LayoutOrder = 2,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, CAP),
				TextSize = 13,
				Text = LABELS[bind.Action] or bind.Label,
				Parent = row,
			})
			local value
			if bind.Action == "Transmission" then
				value = UI.label({
					LayoutOrder = 3,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, CAP),
					TextSize = 13,
					TextColor3 = UI.Colors.Dim,
					Text = "AUTO",
					Parent = row,
				})
			end
			self.Rows[bind.Action] = { Row = row, Cap = cap, Face = face, Text = text, Value = value, ManualOnly = bind.ManualOnly, Pad = bind.Pad }
		end
	end
	self:RefreshKeys()
	Settings.Changed.Event:Connect(function()
		self:RefreshKeys()
	end)
	-- on a controller the caps show its buttons
	local onPad = Controls.UsingPad()
	game:GetService("UserInputService").LastInputTypeChanged:Connect(function()
		if Controls.UsingPad() ~= onPad then
			onPad = not onPad
			self:RefreshKeys()
		end
	end)
	return self
end

-- Puts each player's own keys (or their controller's buttons) on the caps.
function Keybinds:RefreshKeys()
	local pad = Controls.UsingPad()
	for action, r in self.Rows do
		local name = Controls.KeyName(pad and r.Pad or Settings.Key(action))
		r.Text.Text = name
		r.Cap.Size = UDim2.fromOffset(#name > 1 and math.max(CAP, 12 + #name * 8) or CAP, CAP)
	end
end

function Keybinds:SetVisible(on)
	self.Root.Visible = on
end

function Keybinds:SetAuto(auto)
	if self.Auto == auto then
		return
	end
	self.Auto = auto
	for _, r in self.Rows do
		if r.ManualOnly then
			r.Row.Visible = not auto
		end
		if r.Value then
			r.Value.Text = auto and "AUTO" or "MANUAL"
			r.Value.TextColor3 = auto and UI.Colors.Dim or UI.Colors.Amber
		end
	end
end

-- Held keys stay lit; a press that didn't work flashes red.
function Keybinds:SetHeld(action, held, worked)
	local r = self.Rows[action]
	if not r then
		return
	end
	if held then
		r.Face.BackgroundColor3 = worked == false and UI.Colors.Red or UI.Colors.Text
		r.Text.TextColor3 = worked == false and UI.Colors.Text or UI.Colors.Panel
		r.Face.Position = UDim2.fromOffset(0, 2)
	else
		local info = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(r.Face, info, { BackgroundColor3 = UI.Colors.Key, Position = UDim2.fromOffset(0, 0) }):Play()
		TweenService:Create(r.Text, info, { TextColor3 = UI.Colors.Text }):Play()
	end
end

return Keybinds
