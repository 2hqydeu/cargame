-- Your cash, top middle (the player list covers the top right): the bill-stack icon
-- over the left end of a dark pill, the amount
-- counting up as it comes in, and under it what you're earning a second at your
-- current speed. Reads the Player's Cash and EarnRate attributes (set by the server).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UI = require(script.Parent:WaitForChild("UI"))
local UIAssets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UIAssets"))

local CashDisplay = {}
CashDisplay.__index = CashDisplay

local GREEN_HEX = "#68DE78"

-- Until the icon image is uploaded: a small stack of bills built from frames.
local function drawnIcon(parent)
	local holder = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = parent })
	local shades = { Color3.fromRGB(56, 150, 64), Color3.fromRGB(70, 172, 78), Color3.fromRGB(92, 196, 98) }
	for i, c in shades do
		local bill = UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 12 - i * 7),
			Size = UDim2.new(0.86, 0, 0.46, 0),
			BackgroundColor3 = c,
			BorderSizePixel = 0,
			Parent = holder,
		}, { UI.corner(6), UI.stroke(Color3.fromRGB(26, 84, 34), 2, 0) })
		if i == #shades then
			local band = UI.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0),
				Size = UDim2.new(0.3, 0, 1, 0),
				BackgroundColor3 = Color3.fromRGB(244, 230, 176),
				BorderSizePixel = 0,
				Parent = bill,
			})
			UI.label({
				Size = UDim2.fromScale(1, 1),
				FontFace = UI.FontHeavy,
				TextScaled = true,
				Text = "$",
				TextColor3 = Color3.fromRGB(206, 150, 34),
				Parent = band,
			})
		end
	end
end

function CashDisplay.Build(parent)
	local self = setmetatable({}, CashDisplay)
	self.Target = 0
	self.Shown = 0

	-- top middle: the player list covers the top right
	local root = UI.new("Frame", {
		Name = "Cash",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 48),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	self.Root = root
	self.Pop = UI.new("UIScale", { Parent = root })
	-- the pill starts under the icon's middle; the amount starts past the icon
	local pill = UI.new("Frame", {
		Name = "Pill",
		Position = UDim2.fromOffset(28, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 48),
		BackgroundColor3 = UI.Colors.Panel,
		BackgroundTransparency = UI.PanelTransparency,
		BorderSizePixel = 0,
		Parent = root,
	}, { UI.corner(0, 0.5), UI.stroke(nil, 1.5, 0.84) })
	UI.new("UIPadding", { PaddingLeft = UDim.new(0, 40), PaddingRight = UDim.new(0, 20), Parent = pill })
	self.Amount = UI.label({
		Name = "Amount",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		FontFace = UI.FontHeavy,
		TextSize = 28,
		RichText = true,
		Text = "",
		Parent = pill,
	})

	local icon = UI.new("Frame", {
		Name = "Icon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(62, 62),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Parent = root,
	})
	if UIAssets.CashIcon then
		UI.new("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = UIAssets.CashIcon,
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 3,
			Parent = icon,
		})
	else
		drawnIcon(icon)
	end

	self.Rate = UI.label({
		Name = "Rate",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 14, 1, 4),
		Size = UDim2.fromOffset(160, 20),
		TextSize = 16,
		TextColor3 = UI.Colors.Green,
		TextTransparency = 1,
		Text = "",
		Parent = root,
	})
	UI.new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1.5, Transparency = 0.5, Parent = self.Rate })

	local player = Players.LocalPlayer
	local function read()
		local cash = player:GetAttribute("Cash") or 0
		if cash > self.Target and self.Target > 0 then
			self.Pop.Scale = 1.07
		end
		self.Target = cash
	end
	player:GetAttributeChangedSignal("Cash"):Connect(read)
	read()
	self.Shown = self.Target
	self:_draw()
	return self
end

function CashDisplay:_draw()
	self.Amount.Text = string.format('<font color="%s">$</font>%s', GREEN_HEX, UI.commas(self.Shown))
end

function CashDisplay:Update(dt)
	if self.Shown ~= self.Target then
		local step = (self.Target - self.Shown) * math.min(1, dt * 6)
		if math.abs(self.Target - self.Shown) < 1.5 then
			self.Shown = self.Target
		else
			self.Shown += step
		end
		self:_draw()
	end
	self.Pop.Scale += (1 - self.Pop.Scale) * math.min(1, dt * 10)

	local rate = Players.LocalPlayer:GetAttribute("EarnRate") or 0
	if rate > 0 then
		self.Rate.Text = string.format("+$%s /s", UI.commas(rate))
	end
	local want = rate > 0 and 0 or 1
	self.Rate.TextTransparency += (want - self.Rate.TextTransparency) * math.min(1, dt * 6)
	self.Rate:FindFirstChildOfClass("UIStroke").Transparency = 0.5 + 0.5 * self.Rate.TextTransparency
end

return CashDisplay
