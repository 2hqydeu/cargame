-- The speedometer, after the user's reference: a round gauge with white ticks every 10
-- and numbers every 20, a red needle on a red-rimmed hub, the speed in big digits and
-- KM/H under it. Inside the numbers, a ring of short bars is the rev counter (red past
-- the redline). Beside it, the gear box: the gear, and AUTO or MANUAL; in manual it
-- turns red and pulses when it's time to shift up.

local UI = require(script.Parent:WaitForChild("UI"))

local Speedometer = {}
Speedometer.__index = Speedometer

local SIZE = 300
local C = SIZE / 2
local START, SWEEP = -135, 270
local TICK_OUTER = 134
local NUMBER_R = 104
local RING_R = 78
local RING_BARS = 40
local NEEDLE = 122

local function polar(r, deg)
	local a = math.rad(deg)
	return C + r * math.sin(a), C - r * math.cos(a)
end

function Speedometer.Build(parent)
	local self = setmetatable({}, Speedometer)
	self.Max = 240
	self.RingMax = 8000
	self.Shown = 0
	self.Lit = -1

	local root = UI.new("Frame", {
		Name = "Speedometer",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -28, 1, -28),
		Size = UDim2.fromOffset(SIZE, SIZE),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	self.Root = root
	UI.new("Frame", {
		Name = "Disc",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = UI.Colors.Panel,
		BackgroundTransparency = UI.PanelTransparency,
		BorderSizePixel = 0,
		Parent = root,
	}, { UI.corner(0, 0.5), UI.stroke(nil, 1.5, 0.84) })
	self.Dial = UI.new("Frame", { Name = "Dial", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = root })

	self.Needle = UI.new("Frame", {
		Name = "Needle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(C, C),
		Size = UDim2.fromOffset(3, NEEDLE * 2),
		BackgroundColor3 = UI.Colors.Red,
		BorderSizePixel = 0,
		ZIndex = 5,
		Rotation = START,
		Parent = root,
	}, {
		-- only the top half shows, so the frame turns round the hub
		UI.new("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.501, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
	UI.new("Frame", {
		Name = "Hub",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(C, C),
		Size = UDim2.fromOffset(22, 22),
		BackgroundColor3 = UI.Colors.Panel,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = root,
	}, { UI.corner(0, 0.5), UI.stroke(UI.Colors.Red, 3, 0) })

	self.Speed = UI.label({
		Name = "Speed",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(C, 212),
		Size = UDim2.fromOffset(130, 50),
		FontFace = UI.FontHeavy,
		TextSize = 50,
		Text = "0",
		ZIndex = 4,
		Parent = root,
	})
	self.UnitsLabel = UI.label({
		Name = "Units",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(C, 245),
		Size = UDim2.fromOffset(80, 16),
		TextSize = 14,
		TextColor3 = UI.Colors.Dim,
		Text = "KM/H",
		ZIndex = 4,
		Parent = root,
	})

	-- the rev ring
	self.Bars = {}
	for i = 0, RING_BARS - 1 do
		local deg = START + SWEEP * (i + 0.5) / RING_BARS
		local x, y = polar(RING_R, deg)
		table.insert(self.Bars, UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(3, 10),
			Rotation = deg,
			BorderSizePixel = 0,
			BackgroundColor3 = UI.Colors.Text,
			BackgroundTransparency = 0.86,
			Parent = root,
		}))
	end

	-- the gear box, left of the gauge
	local box = UI.new("Frame", {
		Name = "Gear",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -28 - SIZE - 14, 1, -36),
		Size = UDim2.fromOffset(80, 96),
		BackgroundColor3 = UI.Colors.Panel,
		BackgroundTransparency = UI.PanelTransparency,
		BorderSizePixel = 0,
		Parent = parent,
	}, { UI.corner(12), UI.stroke(nil, 1.5, 0.84) })
	self.GearBox = box
	self.GearText = UI.label({
		Name = "Gear",
		Position = UDim2.fromOffset(0, 6),
		Size = UDim2.new(1, 0, 0, 58),
		FontFace = UI.FontHeavy,
		TextSize = 56,
		Text = "1",
		Parent = box,
	})
	self.GearScale = UI.new("UIScale", { Parent = self.GearText })
	self.Mode = UI.label({
		Name = "Mode",
		Position = UDim2.new(0, 0, 1, -30),
		Size = UDim2.new(1, 0, 0, 18),
		TextSize = 14,
		TextColor3 = UI.Colors.Dim,
		Text = "AUTO",
		Parent = box,
	})
	return self
end

-- Tick spacing per unit: a short tick every Minor, a long one every Major, a number
-- every Label.
local STEPS = {
	MPH = { Minor = 5, Major = 10, Label = 20 },
	KMH = { Minor = 10, Major = 20, Label = 20 },
}

-- The dial's ticks and numbers depend on the car's top number and the player's units,
-- so they're drawn again when either changes.
function Speedometer:SetCar(tune, units)
	units = units == "KMH" and "KMH" or "MPH"
	self.Units = units
	local gauge = tune.GaugeMax
	self.Max = type(gauge) == "table" and gauge[units] or (units == "MPH" and 160 or 260)
	self.RingMax = math.ceil((tune.Engine.Limiter + 400) / 1000) * 1000
	self.Redline = tune.Engine.Redline
	self.UnitsLabel.Text = units == "MPH" and "MPH" or "KM/H"
	self.Dial:ClearAllChildren()
	local steps = STEPS[units]
	for v = 0, self.Max, steps.Minor do
		local deg = START + SWEEP * v / self.Max
		local major = v % steps.Major == 0
		local len = major and 16 or 8
		local x, y = polar(TICK_OUTER - len / 2, deg)
		UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(major and 3 or 2, len),
			Rotation = deg,
			BorderSizePixel = 0,
			BackgroundColor3 = UI.Colors.Text,
			BackgroundTransparency = major and 0 or 0.25,
			Parent = self.Dial,
		})
		if v % steps.Label == 0 and v > 0 and v < self.Max then
			local nx, ny = polar(NUMBER_R, deg)
			UI.label({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(nx, ny),
				Size = UDim2.fromOffset(40, 20),
				TextSize = 17,
				Text = tostring(v),
				Parent = self.Dial,
			})
		end
	end
	local redFrom = self.Redline / self.RingMax
	for i, bar in self.Bars do
		bar:SetAttribute("Red", (i - 0.5) / RING_BARS >= redFrom)
	end
	self.Lit = -1
end

function Speedometer:SetVisible(on)
	self.Root.Visible = on
	self.GearBox.Visible = on
end

function Speedometer:Update(physics, dt)
	local speed = self.Units == "MPH" and physics.Kmh * 0.621371 or physics.Kmh
	self.Shown += (speed - self.Shown) * math.min(1, dt * 14)
	self.Needle.Rotation = START + SWEEP * math.clamp(self.Shown / self.Max, 0, 1.03)
	self.Speed.Text = tostring(math.floor(speed + 0.5))

	local lit = math.floor(math.clamp(physics.Rpm / self.RingMax, 0, 1) * RING_BARS + 0.5)
	if lit ~= self.Lit then
		self.Lit = lit
		for i, bar in self.Bars do
			local red = bar:GetAttribute("Red")
			local on = i <= lit
			bar.BackgroundColor3 = red and UI.Colors.Red or UI.Colors.Text
			bar.BackgroundTransparency = on and 0 or (red and 0.6 or 0.86)
		end
	end

	local gear = physics.Gear
	self.GearText.Text = gear == -1 and "R" or gear == 0 and "N" or tostring(gear)
	self.Mode.Text = physics.Auto and "AUTO" or "MANUAL"
	self.Mode.TextColor3 = physics.Auto and UI.Colors.Dim or UI.Colors.Amber
	local shiftNow = not physics.Auto
		and gear >= 1
		and gear < #physics.Tune.Gearbox.Ratios
		and physics.Rpm > self.Redline * 0.92
	if shiftNow or physics.Limiter then
		self.GearText.TextColor3 = UI.Colors.Red
		self.GearScale.Scale = 1 + 0.08 * (0.5 + 0.5 * math.sin(os.clock() * 28))
	else
		self.GearText.TextColor3 = UI.Colors.Text
		self.GearScale.Scale += (1 - self.GearScale.Scale) * math.min(1, dt * 12)
	end
end

-- A quick bump on the gear when it changes (or a red shake when a shift was refused).
function Speedometer:Bump(worked)
	self.GearScale.Scale = worked and 1.22 or 0.85
	if not worked then
		self.GearText.TextColor3 = UI.Colors.Red
	end
end

return Speedometer
