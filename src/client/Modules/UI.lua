-- Small helpers for code-built UI, and the HUD's shared look: near-black glass panels
-- with a hairline white edge, white text, red only where something needs your eye.

local UI = {}

UI.Font = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
UI.FontHeavy = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
UI.FontMedium = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)

UI.Colors = {
	Panel = Color3.fromRGB(10, 11, 14),
	Key = Color3.fromRGB(28, 30, 36),
	KeyEdge = Color3.fromRGB(8, 8, 10),
	Text = Color3.fromRGB(244, 245, 248),
	Dim = Color3.fromRGB(150, 154, 166),
	Red = Color3.fromRGB(236, 54, 54),
	Amber = Color3.fromRGB(255, 186, 64),
	Green = Color3.fromRGB(104, 222, 120),
}
UI.PanelTransparency = 0.18

function UI.new(class, props, children)
	local o = Instance.new(class)
	local parent
	for k, v in props or {} do
		if k == "Parent" then
			parent = v
		else
			o[k] = v
		end
	end
	for _, c in children or {} do
		c.Parent = o
	end
	o.Parent = parent
	return o
end

function UI.corner(px, scale)
	return UI.new("UICorner", { CornerRadius = UDim.new(scale or 0, px or 0) })
end

function UI.stroke(color, thickness, transparency)
	return UI.new("UIStroke", {
		Color = color or Color3.new(1, 1, 1),
		Thickness = thickness or 1,
		Transparency = transparency or 0.86,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function UI.label(props)
	props.BackgroundTransparency = 1
	props.FontFace = props.FontFace or UI.Font
	props.TextColor3 = props.TextColor3 or UI.Colors.Text
	return UI.new("TextLabel", props)
end

-- A dark glass panel.
function UI.panel(props, radius)
	props.BackgroundColor3 = props.BackgroundColor3 or UI.Colors.Panel
	props.BackgroundTransparency = props.BackgroundTransparency or UI.PanelTransparency
	props.BorderSizePixel = 0
	local p = UI.new("Frame", props)
	UI.corner(radius or 10).Parent = p
	UI.stroke().Parent = p
	return p
end

-- A button: dark key-colored fill and bold white text, lighter under the mouse. Primary
-- buttons are white with dark text.
function UI.button(props)
	local primary = props.Primary
	props.Primary = nil
	local base = primary and UI.Colors.Text or UI.Colors.Key
	local hover = primary and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(46, 49, 58)
	props.AutoButtonColor = false
	props.BackgroundColor3 = base
	props.BackgroundTransparency = props.BackgroundTransparency or (primary and 0 or 0.05)
	props.BorderSizePixel = 0
	props.FontFace = props.FontFace or UI.FontHeavy
	props.TextSize = props.TextSize or 15
	props.TextColor3 = primary and UI.Colors.Panel or UI.Colors.Text
	local b = UI.new("TextButton", props)
	UI.corner(8).Parent = b
	UI.stroke(nil, 1, primary and 1 or 0.82).Parent = b
	b.MouseEnter:Connect(function()
		b.BackgroundColor3 = hover
	end)
	b.MouseLeave:Connect(function()
		b.BackgroundColor3 = base
	end)
	return b
end

-- A window in the middle of the screen: a dark panel, a title, a close X. Returns the
-- window and its body (below the title). Hidden until shown.
function UI.window(parent, title, size)
	local w = UI.panel({
		Name = title,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 0.06,
		Visible = false,
		ZIndex = 20,
		Parent = parent,
	}, 14)
	UI.label({
		Position = UDim2.fromOffset(24, 16),
		Size = UDim2.new(1, -80, 0, 30),
		FontFace = UI.FontHeavy,
		TextSize = 24,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = title,
		ZIndex = 21,
		Parent = w,
	})
	local close = UI.button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 14),
		Size = UDim2.fromOffset(34, 34),
		Text = "X",
		TextSize = 16,
		ZIndex = 21,
		Parent = w,
	})
	local body = UI.new("Frame", {
		Name = "Body",
		Position = UDim2.fromOffset(24, 62),
		Size = UDim2.new(1, -48, 1, -84),
		BackgroundTransparency = 1,
		ZIndex = 21,
		Parent = w,
	})
	return w, body, close
end

function UI.commas(n)
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

return UI
