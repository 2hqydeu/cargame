-- Key bindings. Driving itself is W/S/A/D or the arrows (a gamepad's triggers and left
-- stick); these are the extra keys, in the order the HUD lists them. A settings menu can
-- rebind them later by changing Key here at runtime.

return {
	{ Action = "Transmission", Key = Enum.KeyCode.T, Pad = Enum.KeyCode.ButtonY, Label = "TRANSMISSION" },
	{ Action = "ShiftUp", Key = Enum.KeyCode.E, Pad = Enum.KeyCode.ButtonR1, Label = "SHIFT UP", ManualOnly = true },
	{ Action = "ShiftDown", Key = Enum.KeyCode.Q, Pad = Enum.KeyCode.ButtonL1, Label = "SHIFT DOWN", ManualOnly = true },
	{ Action = "Handbrake", Key = Enum.KeyCode.Space, Pad = Enum.KeyCode.ButtonA, Label = "HANDBRAKE" },
}
