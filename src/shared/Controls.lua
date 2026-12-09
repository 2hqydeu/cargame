-- Every action a player can bind, its default key and its label. Players rebind them in
-- the settings menu (saved with their progress, client Modules/Settings). The arrow
-- keys always drive as well. Hud = shown in the keybinds panel while driving;
-- ManualOnly = only while the gearbox is in manual.

local Controls = {}

local K = Enum.KeyCode

Controls.Actions = {
	{ Action = "Throttle", Label = "ACCELERATE", Key = K.W, Alt = K.Up },
	{ Action = "Brake", Label = "BRAKE / REVERSE", Key = K.S, Alt = K.Down },
	{ Action = "SteerLeft", Label = "STEER LEFT", Key = K.A, Alt = K.Left },
	{ Action = "SteerRight", Label = "STEER RIGHT", Key = K.D, Alt = K.Right },
	{ Action = "Handbrake", Label = "HANDBRAKE", Key = K.Space, Pad = K.ButtonA, Hud = true },
	{ Action = "Transmission", Label = "TRANSMISSION", Key = K.T, Pad = K.ButtonY, Hud = true },
	{ Action = "ShiftUp", Label = "SHIFT UP", Key = K.E, Pad = K.ButtonR1, Hud = true, ManualOnly = true },
	{ Action = "ShiftDown", Label = "SHIFT DOWN", Key = K.Q, Pad = K.ButtonL1, Hud = true, ManualOnly = true },
	{ Action = "EnterExit", Label = "GET IN / OUT", Key = K.F, Pad = K.ButtonX, Hud = true },
	{ Action = "Headlights", Label = "HEADLIGHTS", Key = K.L, Pad = K.DPadRight, Hud = true },
	-- the menus (also the buttons on the left, which show these keys)
	{ Action = "CarsMenu", Label = "CARS MENU", Key = K.C, Pad = K.DPadDown },
	{ Action = "GarageMenu", Label = "GARAGE MENU", Key = K.G, Pad = K.DPadLeft },
	{ Action = "SettingsMenu", Label = "SETTINGS MENU", Key = K.P, Pad = K.DPadUp },
}

Controls.ByAction = {}
for _, a in Controls.Actions do
	Controls.ByAction[a.Action] = a
end

-- Keys that can't be bound (menus, chat, the Roblox menu).
Controls.Reserved = {
	[K.Escape] = true,
	[K.Slash] = true,
	[K.Backquote] = true,
	[K.Tab] = true,
	[K.Unknown] = true,
}

local NAMES = {
	Space = "SPACE",
	LeftShift = "L SHIFT",
	RightShift = "R SHIFT",
	LeftControl = "L CTRL",
	RightControl = "R CTRL",
	LeftAlt = "L ALT",
	RightAlt = "R ALT",
	Return = "ENTER",
	Backspace = "BKSP",
	Up = "UP",
	Down = "DOWN",
	Left = "LEFT",
	Right = "RIGHT",
	Zero = "0", One = "1", Two = "2", Three = "3", Four = "4",
	Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9",
	-- controller buttons
	ButtonA = "A", ButtonB = "B", ButtonX = "X", ButtonY = "Y",
	ButtonR1 = "RB", ButtonL1 = "LB", ButtonR2 = "RT", ButtonL2 = "LT",
	DPadUp = "D-UP", DPadDown = "D-DOWN", DPadLeft = "D-LEFT", DPadRight = "D-RIGHT",
	ButtonSelect = "VIEW", ButtonStart = "MENU",
}

-- What a keycap shows for a key or controller button.
function Controls.KeyName(code)
	if not code then
		return "-"
	end
	return NAMES[code.Name] or string.upper(code.Name)
end

-- Whether the player is on a controller right now (their last input was one).
function Controls.UsingPad()
	local kind = game:GetService("UserInputService"):GetLastInputType()
	return string.sub(kind.Name, 1, 7) == "Gamepad"
end

return Controls
