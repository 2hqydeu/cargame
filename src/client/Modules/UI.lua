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

function UI.commas(n)
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

return UI
