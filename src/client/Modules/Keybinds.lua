-- The keybinds, laid out bottom left: a keycap and what it does, from Shared.Controls.
-- A key lights up while held (red if what it asked for couldn't happen). The shift keys
-- only work in manual, so they dim while the box is automatic; the transmission row
-- says which it is.

local TweenService = game:GetService("TweenService")

local UI = require(script.Parent:WaitForChild("UI"))

local Keybinds = {}
Keybinds.__index = Keybinds

local NAMES = {
	Space = "SPACE",
	LeftShift = "SHIFT",
	LeftControl = "CTRL",
	Return = "ENTER",
}

local function keyName(code)
	return NAMES[code.Name] or string.upper(code.Name)
end

function Keybinds.Build(parent, controls)
	local self = setmetatable({}, Keybinds)
	self.Rows = {}
	local panel = UI.panel({
		Name = "Keybinds",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 28, 1, -28),
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		Parent = parent,
	}, 12)
	self.Root = panel
	UI.new("UIPadding", {
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 12),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 16),
		Parent = panel,
	})
	UI.new("UIListLayout", {
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = panel,
	})

	for i, bind in controls do
		local row = UI.new("CanvasGroup", {
			Name = bind.Action,
			LayoutOrder = i,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 37),
			BackgroundTransparency = 1,
			Parent = panel,
		})
		UI.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 12),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = row,
		})
		local name = keyName(bind.Key)
		local width = #name > 1 and math.max(34, 16 + #name * 10) or 34
		local cap = UI.new("Frame", {
			Name = "Cap",
			LayoutOrder = 1,
			Size = UDim2.fromOffset(width, 37),
			BackgroundColor3 = UI.Colors.KeyEdge,
			BorderSizePixel = 0,
			Parent = row,
		}, { UI.corner(8) })
		local face = UI.new("Frame", {
			Name = "Face",
			Size = UDim2.new(1, 0, 1, -4),
			BackgroundColor3 = UI.Colors.Key,
			BorderSizePixel = 0,
			Parent = cap,
		}, { UI.corner(8), UI.stroke(nil, 1, 0.8) })
		local text = UI.label({
			Size = UDim2.fromScale(1, 1),
			FontFace = UI.FontHeavy,
			TextSize = 15,
			Text = name,
			Parent = face,
		})
		UI.label({
			LayoutOrder = 2,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 37),
			TextSize = 16,
			Text = bind.Label,
			Parent = row,
		})
		local value
		if bind.Action == "Transmission" then
			value = UI.label({
				LayoutOrder = 3,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 37),
				TextSize = 16,
				TextColor3 = UI.Colors.Dim,
				Text = "AUTO",
				Parent = row,
			})
		end
		self.Rows[bind.Action] = { Row = row, Face = face, Text = text, Value = value, ManualOnly = bind.ManualOnly }
	end
	return self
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
			r.Row.GroupTransparency = auto and 0.6 or 0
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
	local lit = worked == false and UI.Colors.Red or UI.Colors.Text
	if held then
		r.Face.BackgroundColor3 = lit
		r.Text.TextColor3 = worked == false and UI.Colors.Text or UI.Colors.Panel
		r.Face.Position = UDim2.fromOffset(0, 2)
	else
		local info = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(r.Face, info, { BackgroundColor3 = UI.Colors.Key, Position = UDim2.fromOffset(0, 0) }):Play()
		TweenService:Create(r.Text, info, { TextColor3 = UI.Colors.Text }):Play()
	end
end

return Keybinds
