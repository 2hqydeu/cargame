-- What this screen knows about the car you're driving, shared by the client scripts
-- (CarController writes it; the HUD and CarVisuals read it).

local CarState = {
	Car = nil, -- your car model (driven or parked)
	Physics = nil, -- its CarPhysics
	Driving = false, -- true while you sit in it
	Near = false, -- true on foot within reach of it
	Held = {}, -- action name -> true while its key is down
	-- fires (action, worked) when a key from Controls is pressed
	Pressed = Instance.new("BindableEvent"),
}

return CarState
