# CarGame (working title)

A Roblox driving game in flat low-poly color (the look of NOCTURNE's guns and Oasis map). You drive; the faster you go, the more cash each second pays. The plan: a mod shop selling paint, rims, underglow, body kits, suspension (ride height, camber) and a drift kit, then more cars. Everything is built in code and synced to Studio with Rojo; meshes are made in Blender.

- Place: "vehicle experience", placeId 106396451120192 (universe 10782262007). Owner: hqydeu, userId 1548584680. Rojo serves on port **34880** (NOCTURNE is 34872).
- Repo: github.com/2hqydeu/cargame (branch main). Commit and push after each piece of work.
- Uploaded: starter car 132611236173633, track 114848372837635 (both Models, turned 180° on upload: `MeshRotation` { 0, 180, 0 }), cash icon 81846925515362.
- This file is the current truth. Keep it short and correct: when something here changes, update it in the same change.

## Where things are

| Path | What |
|---|---|
| `src/shared/CarConfig.lua` | Every car's numbers (engine, gearbox, springs, tires, steering, brakes, aero), the mods and their limits, the drift kit, and `Tuned(carId, mods)`. Start here |
| `src/shared/CarBuilder.lua` | Builds a car model: collision chassis, seat, body meshes, four wheel hubs on Motor6Ds |
| `src/shared/CarModels/StarterCar.lua` | The starter car's mesh manifest (from `CarArt/build_starter_car.py`) |
| `src/shared/Controls.lua` | The keybinds (T, E, Q, Space; gamepad Y, R1, L1, A), in HUD order |
| `src/shared/Economy.lua` | Cash a second by speed |
| `src/shared/UIAssets.lua` | Uploaded UI image ids (nil falls back to code-drawn) |
| `src/client/CarController.client.lua` | Your car: input, `CarPhysics` each `PreSimulation`, flip and fall recovery |
| `src/client/Modules/CarPhysics.lua` | The raycast car: springs, tires, gearbox, engine |
| `src/client/CarVisuals.client.lua` | Every car's wheels (suspension, steer, spin, camber) and brake lights |
| `src/client/Modules/ChaseCam.lua` | The chase camera |
| `src/client/Hud.client.lua` | The HUD: `Speedometer`, `Keybinds`, `CashDisplay` in `Modules/` (helpers in `UI.lua`) |
| `src/server/CarService.server.lua` | Spawns and seats players, network ownership, cash payouts, collision groups |
| `src/server/Progress.lua` | The save: cash, cars, each car's mods, stats |
| `src/server/Track/` | The test track: `init.lua` loads the art and builds collision; `Layout.lua` is generated |
| `CarArt/build_starter_car.py` | The starter car in Blender |
| `TrackArt/track_build.py` | The track in Blender: writes `Track/Layout.lua` and `out/TrackPack.fbx` |
| `UIArt/` | HTML/SVG art rendered to PNG by `render.sh` (`cash.html`) |

Rojo maps `src/client` to StarterPlayerScripts, `src/server` to ServerScriptService and `src/shared` to ReplicatedStorage.Shared.

## How it works

- **Driving:** the driver's screen owns the car's physics. `CarPhysics` casts four rays from the spring tops (`Suspension.MountY` in car space), pushes the one chassis part up with springs and dampers, and pushes it along and across the road from each tire. Sideways grip rises with slip angle to `PeakSlip`, then falls to `Slide` of itself; the throttle and brakes take their share of a tire's grip first and sideways gets what's left, so power swings a rear-drive car's tail. Handbrake: rear grip times `Brakes.Handbrake`, rear wheels locked. Anti-roll bars and downforce keep it planted. Pushes are accelerations times mass, so mass never matters.
- **Units:** 1 stud = 0.28 m, so 1 stud/s = 1.008 km/h. Car space: origin on the ground midway between the axles, -Z forward, +X right.
- **Gearbox:** 5 speeds, `Auto` by default. T switches auto/manual; E/Q shift in manual (R, N, 1-5; no reverse while rolling forward, no downshift that over-revs). In auto, S brakes, then reverses once stopped. The gear box beside the speedometer pulses red when it's time to shift up in manual.
- **Wheels** are only drawn: each hub is a Motor6D at its spring's top, and `CarVisuals` sets its `Transform` every frame. Other players' cars cast their own rays and read the `Steer` and `Brake` attributes their drivers share (`CarState` remote, 10 a second at most).
- **Seating:** the server builds the car anchored on a free grid slot, sits the character in `DriverSeat` (hidden, massless, collision group `Drivers`), unanchors it and gives the player network ownership. Leaving the seat re-seats you. Space is the handbrake and is sunk before Roblox's jump; jump power is 0 anyway.
- **Collision groups:** `Cars` (chassis and cabin boxes), `Drivers` (collide with nothing), `WheelRay` (the suspension's rays: see only the world, not cars).
- **Recovery:** on its side or roof and nearly still for 1.6 s, the car is set back on its wheels; 120 studs below its spawn, it goes back to the grid. No key for it: the user wants only the four keys.
- **Cash:** the server pays every second from the car's flat speed (`Economy.PerSecond`: nothing under 25 km/h, 10 at 100, about 30 at 180, capped at 320). `Cash` and `EarnRate` are Player attributes; the HUD counts up and shows `+$N /s` while earning.
- **Save:** DataStore `CarGame_Progress_v1`, key `u<userId>`. A save that failed to load is never written over. Unpublished places can't save, and that's fine.
- **Mods** (`CarConfig.Mods`, ready for a shop): Paint, RimColor, Underglow, BodyKit, Rims, RideHeight, Camber, WheelSize, DriftKit. Saved per car in `Progress`, put on the car model as `Mod_<Name>` attributes, and every screen tunes the car with `CarConfig.Tuned`. Ride height moves the spring tops, wheel size scales the wheels and their rays, camber tilts the drawn wheels. Changing a `Mod_` attribute mid-drive retunes the physics; changing the look needs a fresh car (`ResetCar` remote). To try the drift kit in Studio: in Play, run `workspace.Cars["Car_<userId>"]:SetAttribute("Mod_DriftKit", true)` on the server.
- **HUD:** dark glass panels with a hairline white edge, Builder Sans, white text, red only for the needle, hub, rev ring past the redline and shift cue. Bottom right: the speedometer (after the user's reference: ticks every 10, numbers every 20, a red needle, KM/H) with a rev ring inside, and the gear box beside it. Bottom left: the keybinds; the shift keys dim in auto. Top right: cash with the bill-stack icon.
- **Track:** a figure-8 about 3,100 studs round, 34 wide, with an overpass (deck 14 up, 50 span), curbs on corners tighter than 170, tire walls on the three tightest, a white fence and a lake past it. Art never collides: invisible boxes do (`Road`, `Ground`, `Wall`, `Prop`). Without the art pack the boxes are shown in plain colors. The grid is 8 slots behind the start line on the west straight.

## Working on it

- Start the sync from this folder with `rojo serve` (in the background). The user clicks Connect in the Rojo plugin, on port 34880 (the plugin remembers the last port typed: check Studio's log, `%LOCALAPPDATA%/Roblox/logs`, for the URL it really tried). Reopening the place disconnects it; if Studio's scripts don't change after an edit, that's why.
- While the plugin is disconnected, `tools/studio_patch.py` patches Studio from the git diff (see its header). Python isn't on PATH: use Blender's, `"C:/Program Files/Blender Foundation/Blender 5.2/5.2/python/bin/python.exe"`.
- **Rojo can silently miss edits.** After a sync, compare each script's size in Studio with disk.
- The Studio assistant can't read or write `Lighting.Technology` (it's `Future`, set by the project file).
- Don't run routine Studio playtests: the user tests the feel. Ask first, and only for big changes. Studio only renders while its window is in front.
- Client scripts load at Play: stop and restart Play to test changes.

**Assets**
- Upload through the Studio MCP's `open_cloud_invoke` (`/assets/v1/assets`), `assetType` Image, Audio or Model, creator userId 1548584680. The file's folder must be approved in Studio's Assistant Settings → MCP Permissions. Never put an API key in this folder or print it.
- Meshes: upload the FBX as a Model; the game loads it with `InsertService:LoadAsset`, which only works in a published place owned by the same user. Uploads come in turned 180° about Y (`MeshRotation` { 0, 180, 0 }); check a new pack by loading it in Edit and comparing two parts' positions with the manifest. To see a car or the track without playing, build them in Edit with `execute_luau` (load the pack into a temporary `ReplicatedStorage.CarMeshes`, `require` Track and CarBuilder), take a screen capture, then delete what you made.
- Blender: build in the user's live Blender through the MCP (`exec(open(path).read(), {"__file__": path})`, then `build()` and `export()`), each in its own scene. Headless also works: `blender -b --factory-startup --python <script>`. 1 Blender unit = 1 stud; Roblox (x, y, z) is Blender (x, z, -y). Export with `global_scale=0.01`.
- Roblox draws only a face's front: build faces wound outward. Keep any one mesh under about 1,700 studs wide (Roblox shrinks bigger packs) and 18,000 triangles.
